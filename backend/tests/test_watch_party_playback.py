"""Exercise the real Companion command shape and reconciliation against a fake PMS.

The fake server models timeline responses and commands. It does not establish
compatibility with physical Plex players, which requires the device test matrix.
"""
import importlib.util
import threading
import time
import unittest
from types import SimpleNamespace
from urllib.parse import urlsplit, parse_qs
from xml.etree.ElementTree import Element, SubElement

from fastapi import FastAPI, Header, HTTPException
from fastapi.testclient import TestClient

from watch_party import Media, RoomError, RoomRegistry
from watch_party_playback import (
    CompanionPlayer, MAX_FAILURES, PlayerInfo, PlexCompanionDiscovery,
    PlaybackCoordinator, playback_router,
)


class FakeServer:
    machineIdentifier = "server-1"

    def __init__(self):
        self.devices = {
            "tv-1": dict(state="paused", time=0, ratingKey=42, machineIdentifier="server-1", playQueueID="1"),
            "phone-2": dict(state="paused", time=0, ratingKey=42, machineIdentifier="server-1", playQueueID="2"),
        }
        self.commands = []
        self.fail_poll = False
        self.fail_command = False
        self.before_poll = None
        self.lock = threading.Lock()

    def clients(self):
        return [
            SimpleNamespace(machineIdentifier="tv-1", title="Living room", platform="tvOS",
                            protocolCapabilities=["timeline", "playback"]),
            SimpleNamespace(machineIdentifier="phone-2", title="Phone", platform="iOS",
                            protocolCapabilities=["timeline", "playback"]),
            SimpleNamespace(machineIdentifier="no-control", title="Unsupported", platform="TV",
                            protocolCapabilities=["navigation"]),
            SimpleNamespace(machineIdentifier="not/a/device", title="Unsafe ID", platform="TV",
                            protocolCapabilities=["timeline", "playback"]),
            SimpleNamespace(machineIdentifier="..", title="Unsafe path segment", platform="TV",
                            protocolCapabilities=["timeline", "playback"]),
        ]

    def query(self, path, headers, timeout, allow_redirects):
        assert timeout == 4
        assert allow_redirects is False
        identifier = headers["X-Plex-Target-Client-Identifier"]
        assert set(headers) == {"X-Plex-Target-Client-Identifier"}
        uri = urlsplit(path)
        args = parse_qs(uri.query)
        assert "commandID" in args
        assert not any("token" in key.lower() for key in args)
        with self.lock:
            device = self.devices[identifier]
            if uri.path == "/player/timeline/poll":
                if self.fail_poll:
                    raise OSError("fake secret URL not to be logged")
                if self.before_poll:
                    self.before_poll()
                root = Element("MediaContainer")
                SubElement(root, "Timeline", {**{k: str(v) for k, v in device.items()}, "type": "video"})
                return root
            if self.fail_command:
                raise OSError("fake command failure")
            self.commands.append((identifier, uri.path, args.get("offset", [None])[0]))
            if uri.path.endswith("/play"):
                device["state"] = "playing"
            elif uri.path.endswith("/pause"):
                device["state"] = "paused"
            elif uri.path.endswith("/seekTo"):
                device["time"] = int(args["offset"][0])
            else:
                raise AssertionError("Unexpected command")
            return Element("Response", {"code": "200"})


class PlaybackTests(unittest.TestCase):
    def setUp(self):
        self.now = 10.0
        self.server = FakeServer()
        self.rooms = RoomRegistry(clock=lambda: self.now)
        self.room_id = self.rooms.create("Movie night", Media("server-1", 42, "Film", 90_000))["id"]
        self.coordinator = PlaybackCoordinator(self.rooms, PlexCompanionDiscovery(lambda: self.server),
                                               threaded=False, clock=lambda: self.now)

    def attach(self, player="tv-1"):
        self.coordinator.attach(self.room_id, player, True)
        return self.coordinator._links[(self.room_id, player)]

    def command(self, action, position=None):
        room = self.rooms.get(self.room_id)
        return self.rooms.command(self.room_id, action, room["revision"], position)

    def step(self, link):
        self.coordinator.step(link)

    def test_discovery_uses_server_and_filters_capabilities(self):
        self.assertEqual([p["id"] for p in self.coordinator.available(self.room_id)], ["tv-1", "phone-2"])
        self.server.machineIdentifier = "wrong-server"
        with self.assertRaises(RoomError) as exc:
            self.coordinator.available(self.room_id)
        self.assertEqual(exc.exception.status, 409)

    def test_consent_and_exact_media_required(self):
        with self.assertRaises(RoomError):
            self.coordinator.attach(self.room_id, "tv-1", False)
        self.server.devices["tv-1"]["ratingKey"] = 999
        with self.assertRaises(RoomError):
            self.attach()
        self.server.devices["tv-1"]["ratingKey"] = 42
        self.server.devices["tv-1"]["machineIdentifier"] = "different-server"
        with self.assertRaises(RoomError):
            self.attach()
        self.assertEqual(self.server.commands, [])

    def test_two_devices_play_pause_and_seek(self):
        tv = self.attach()
        phone = self.attach("phone-2")
        self.command("play")
        self.step(tv)
        self.step(phone)
        self.assertEqual([c[1] for c in self.server.commands], ["/player/playback/play"] * 2)
        self.assertEqual(tv.status, "correcting")
        self.now += 2
        for device in self.server.devices.values():
            device["time"] = 2000
        self.step(tv)
        self.step(phone)
        self.assertEqual(tv.status, "in_sync")
        self.assertEqual(phone.status, "in_sync")
        self.command("pause")
        self.step(tv)
        self.step(phone)
        self.assertEqual([c[1] for c in self.server.commands[-2:]], ["/player/playback/pause"] * 2)
        self.command("seek", 15_000)
        self.step(tv)
        self.step(phone)
        self.assertEqual([c[2] for c in self.server.commands[-2:]], ["15000", "15000"])
        self.step(tv)
        self.assertEqual(tv.status, "in_sync")

    def test_late_join_seeks_before_resume_and_drift_is_corrected(self):
        self.command("play")
        self.now += 10
        tv = self.attach()
        self.step(tv)
        self.assertEqual(self.server.commands[-1][1:], ("/player/playback/seekTo", "10000"))
        self.step(tv)
        self.assertEqual(self.server.commands[-1][1], "/player/playback/play")
        self.now += 6
        self.server.devices["tv-1"]["time"] = 12_000
        self.step(tv)
        self.assertEqual(self.server.commands[-1][1:], ("/player/playback/seekTo", "16000"))
        self.server.devices["tv-1"]["time"] = 12_000
        self.now += 1
        count = len(self.server.commands)
        self.step(tv)
        self.assertEqual(len(self.server.commands), count)  # seek cooldown
        self.command("seek", 35_000)
        self.step(tv)
        self.assertEqual(self.server.commands[-1][2], "35000")  # new host command bypasses cooldown

    def test_explicit_small_seek_is_not_ignored_and_is_not_repeated(self):
        tv = self.attach()
        self.command("seek", 700)
        self.step(tv)
        self.assertEqual(self.server.commands[-1][1:], ("/player/playback/seekTo", "700"))
        count = len(self.server.commands)
        self.step(tv)
        self.assertEqual(len(self.server.commands), count)
        self.assertEqual(tv.status, "in_sync")

    def test_changed_server_configuration_revokes_link_before_any_command(self):
        stamp = [1]
        self.coordinator.discovery = PlexCompanionDiscovery(lambda: self.server, lambda: stamp[0])
        tv = self.attach()
        self.command("play")
        stamp[0] = 2
        self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(tv.status, "configuration_changed")
        self.assertEqual(self.server.commands, [])

    def test_out_of_range_observation_releases_device(self):
        tv = self.attach()
        self.command("play")
        self.server.devices["tv-1"]["time"] = 999_999_999
        self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(self.server.commands, [])

    def test_wrong_media_or_queue_releases_without_commands(self):
        tv = self.attach()
        self.command("play")
        self.server.devices["tv-1"]["playQueueID"] = "new-queue"
        self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(self.server.commands, [])
        tv = self.attach()
        self.server.devices["tv-1"]["ratingKey"] = 999
        self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(self.server.commands, [])

    def test_buffering_is_not_interrupted_and_recovery_resyncs(self):
        tv = self.attach()
        self.command("play")
        self.now += 10
        self.server.devices["tv-1"]["state"] = "buffering"
        self.step(tv)
        self.assertEqual(tv.status, "buffering")
        self.assertEqual(self.server.commands, [])
        self.server.devices["tv-1"]["state"] = "playing"
        self.step(tv)
        self.assertEqual(self.server.commands[-1][2], "10000")

    def test_poll_and_command_failure_stop_bounded_retries(self):
        tv = self.attach()
        self.command("play")
        self.server.fail_poll = True
        for _ in range(MAX_FAILURES):
            self.step(tv)
        self.assertEqual(tv.status, "disconnected")
        self.assertTrue(tv.stop.is_set())
        self.server.fail_poll = False
        tv = self.attach()
        self.server.fail_command = True
        for _ in range(MAX_FAILURES):
            self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(tv.status, "disconnected")

    def test_stale_revision_and_ended_room_do_not_issue_commands(self):
        tv = self.attach()
        self.command("play")
        # Simulate a host update during the gap between planning and issuing.
        original_get = self.rooms.get
        calls = 0
        def changed_get(room_id):
            nonlocal calls
            calls += 1
            if calls == 3:
                room = original_get(room_id)
                self.rooms.command(room_id, "pause", room["revision"])
            return original_get(room_id)
        self.rooms.get = changed_get
        self.step(tv)
        self.rooms.get = original_get
        self.assertEqual(self.server.commands, [])
        self.command("end")
        self.step(tv)
        self.assertTrue(tv.stop.is_set())
        self.assertEqual(self.server.commands, [])

    def test_same_player_cannot_be_linked_to_two_rooms(self):
        self.attach()
        other = self.rooms.create("Other", Media("server-1", 42, "Film", 90_000))["id"]
        with self.assertRaises(RoomError):
            self.coordinator.attach(other, "tv-1", True)
        self.coordinator.detach(self.room_id, "tv-1")
        self.coordinator.attach(other, "tv-1", True)

    def test_api_all_routes_require_host_key(self):
        app = FastAPI()
        def auth(x_plex_curator_key: str | None = Header(default=None)):
            if x_plex_curator_key != "test-key":
                raise HTTPException(status_code=401)
        app.include_router(playback_router(self.coordinator, auth))
        client = TestClient(app)
        path = f"/api/v1/watch-party/rooms/{self.room_id}"
        body = {"player_id": "tv-1", "consent_confirmed": True}
        self.assertEqual(client.get(path + "/available-players").status_code, 401)
        self.assertEqual(client.get(path + "/players").status_code, 401)
        self.assertEqual(client.post(path + "/players", json=body).status_code, 401)
        self.assertEqual(client.delete(path + "/players/tv-1").status_code, 401)
        headers = {"X-Plex-Curator-Key": "test-key"}
        self.assertEqual(client.post(path + "/players", headers=headers,
                                     json={"player_id": "tv-1", "consent_confirmed": "yes"}).status_code, 422)
        self.assertEqual(client.post(path + "/players", headers=headers, json=body).status_code, 201)
        self.assertEqual(client.get(path + "/players", headers=headers).json()["players"][0]["status"], "linked")
        self.assertEqual(client.delete(path + "/players/tv-1", headers=headers).status_code, 200)

    @unittest.skipUnless(importlib.util.find_spec("plexapi"), "PlexAPI is required for full integration")
    def test_real_local_api_registers_both_routers(self):
        import plex_curator_api as api

        # The installed API must advertise actual implemented mode, not remote
        # access or Apple TV verification. Override the key dependency only in
        # this test; no live server, tokens or files are needed.
        api.app.dependency_overrides[api.require_api_key] = lambda: True
        try:
            client = TestClient(api.app, base_url="http://127.0.0.1")
            cap = client.get("/api/v1/watch-party/capabilities")
            self.assertEqual(cap.status_code, 200)
            self.assertEqual(client.get("/api/v1/ping", headers={"Host": "untrusted.example"}).status_code, 400)
            self.assertTrue(cap.json()["playback_control"])
            self.assertEqual(cap.json()["playback_mode"], "plex_companion_local_beta")
            self.assertFalse(cap.json()["remote_join"])
            self.assertEqual(cap.json()["apple_tv"], "planned")
            paths = set(api.app.openapi()["paths"])
            self.assertIn("/api/v1/watch-party/rooms/{room_id}/available-players", paths)
            self.assertIn("/api/v1/watch-party/rooms/{room_id}/players", paths)
        finally:
            api.app.dependency_overrides.pop(api.require_api_key, None)

    def test_worker_dispatches_without_ui_polling_and_unlink_stops_it(self):
        coordinator = PlaybackCoordinator(self.rooms, PlexCompanionDiscovery(lambda: self.server),
                                          threaded=True, poll_seconds=0.02)
        try:
            coordinator.attach(self.room_id, "tv-1", True)
            self.command("play")
            deadline = time.monotonic() + 2
            while not self.server.commands and time.monotonic() < deadline:
                time.sleep(0.02)
            self.assertEqual(self.server.commands[0][1], "/player/playback/play")
            coordinator.detach(self.room_id, "tv-1")
            self.command("pause")
            count = len(self.server.commands)
            time.sleep(0.08)
            self.assertEqual(len(self.server.commands), count)
        finally:
            coordinator.close()


if __name__ == "__main__":
    unittest.main()
