import unittest

from fastapi import FastAPI, Header, HTTPException
from fastapi.testclient import TestClient

from watch_party import Media, RoomError, RoomRegistry, host_router


class WatchPartyTests(unittest.TestCase):
    def setUp(self):
        self.now = 10.0
        self.wall = 100.0
        self.store = RoomRegistry(clock=lambda: self.now, wall_clock=lambda: self.wall,
                                  max_rooms=2, max_members=2, lifetime_seconds=60)
        self.media = Media("server-a", 42, "Test Film", 30_000)
        self.room = self.store.create("Family night", self.media)
        self.id = self.room["id"]

    def test_clock_pause_seek_and_end(self):
        self.assertEqual(self.room["state"], "lobby")
        room = self.store.command(self.id, "play", 0)
        self.now += 3
        self.assertEqual(self.store.get(self.id)["position_ms"], 3000)
        room = self.store.command(self.id, "pause", room["revision"])
        self.now += 4
        self.wall -= 100  # wall clock corrections do not modify playback time
        self.assertEqual(self.store.get(self.id)["position_ms"], 3000)
        room = self.store.command(self.id, "seek", room["revision"], 25_000)
        self.assertEqual(room["position_ms"], 25_000)
        room = self.store.command(self.id, "play", room["revision"])
        self.now += 6
        self.assertEqual(self.store.get(self.id)["state"], "ended")
        self.assertEqual(self.store.get(self.id)["position_ms"], 30_000)
        self.store.remove(self.id)

    def test_stale_command_and_invalid_position(self):
        self.store.command(self.id, "play", 0)
        with self.assertRaises(RoomError) as exc:
            self.store.command(self.id, "pause", 0)
        self.assertEqual(exc.exception.status, 409)
        for position in (-1, 30_000, None):
            with self.assertRaises(RoomError):
                self.store.command(self.id, "seek", 1, position)

    def test_same_plex_account_separate_devices_and_late_join(self):
        tv, _ = self.store.admit_verified(self.id, "account-a", "device-tv", "tvos")
        room = self.store.get(self.id)
        self.store.command(self.id, "play", room["revision"])
        self.now += 7
        phone, room = self.store.admit_verified(self.id, "account-a", "device-ios", "ios")
        self.assertNotEqual(tv, phone)
        self.assertEqual(room["position_ms"], 7000)
        self.assertNotIn("principal_id", room["participants"][0])
        self.assertNotIn("device_id", room["participants"][0])
        self.assertEqual(self.store.admit_verified(self.id, "account-a", "device-tv", "tvos")[0], tv)
        with self.assertRaises(RoomError):
            self.store.admit_verified(self.id, "other-account", "device", "web")
        with self.assertRaises(RoomError):
            self.store.set_ready_verified(self.id, tv, "account-a", "device-ios", True)
        with self.assertRaises(RoomError):
            self.store.leave_verified(self.id, tv, "other-account", "device-tv")
        room = self.store.set_ready_verified(self.id, tv, "account-a", "device-tv", True)
        self.assertTrue(room["participants"][0]["ready"])
        room = self.store.leave_verified(self.id, phone, "account-a", "device-ios")
        self.assertEqual(len(room["participants"]), 1)

    def test_limits_expiration_and_room_isolation(self):
        other = self.store.create("Other", Media("server-a", 43, "Other movie", 10_000))
        self.store.command(self.id, "play", 0)
        self.assertEqual(self.store.get(other["id"])["state"], "lobby")
        with self.assertRaises(RoomError):
            self.store.create("At capacity", self.media)
        self.now += 60
        self.assertEqual(self.store.list(), [])
        with self.assertRaises(RoomError) as exc:
            self.store.get(self.id)
        self.assertEqual(exc.exception.status, 404)

    def test_host_api_is_key_protected_and_never_claims_playback(self):
        app = FastAPI()

        def require_key(x_plex_curator_key: str | None = Header(default=None)):
            if x_plex_curator_key != "test-key":
                raise HTTPException(status_code=401, detail="Unauthorized")

        def resolve(key):
            if key != 42:
                raise HTTPException(status_code=404, detail="Media not found")
            return self.media

        app.include_router(host_router(self.store, require_key, resolve))
        client = TestClient(app)
        prefix = "/api/v1/watch-party"
        path = f"{prefix}/rooms/{self.id}"
        headers = {"X-Plex-Curator-Key": "test-key"}
        for method, url, payload in (
            ("GET", prefix + "/capabilities", None),
            ("GET", prefix + "/rooms", None),
            ("GET", path, None),
            ("POST", prefix + "/rooms", {"name": "A", "rating_key": 42}),
            ("POST", path + "/commands", {"action": "play", "expected_revision": 0}),
            ("DELETE", path, None),
        ):
            kwargs = {"json": payload} if payload is not None else {}
            self.assertEqual(client.request(method, url, **kwargs).status_code, 401)
        caps = client.get(prefix + "/capabilities", headers=headers).json()
        self.assertFalse(caps["remote_join"])
        self.assertFalse(caps["playback_control"])
        self.assertEqual(caps["apple_tv"], "planned")
        self.assertEqual(client.post(prefix + "/rooms", headers=headers, json={"name": "A", "rating_key": 99}).status_code, 404)
        response = client.post(path + "/commands", headers=headers, json={"action": "play", "expected_revision": 0})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["state"], "playing")
        self.assertEqual(client.post(path + "/commands", headers=headers, json={"action": "pause", "expected_revision": 0}).status_code, 409)
        self.assertEqual(client.delete(path, headers=headers).status_code, 409)
        self.assertEqual(client.post(path + "/commands", headers=headers, json={"action": "end", "expected_revision": 1}).status_code, 200)
        self.assertEqual(client.delete(path, headers=headers).status_code, 200)
        self.assertEqual(client.get(path, headers=headers).status_code, 404)


if __name__ == "__main__":
    unittest.main()
