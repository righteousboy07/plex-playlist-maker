"""Opt-in, server-proxied Plex Companion playback for local Watch Party hosts.

No media URL, access token, player address or delegated playback credential is
returned to participants. Players must already be playing the chosen title under
their own Plex authorization. This adapter never launches a title on a device.
"""
from __future__ import annotations

import re
import threading
import time
from dataclasses import dataclass, field
from typing import Callable
from urllib.parse import urlencode

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, StrictBool

from watch_party import RoomError, RoomRegistry


PLAYER_ID = re.compile(r"^[A-Za-z0-9_.:-]{1,128}$")
POLL_SECONDS = 2.0
REQUEST_TIMEOUT = 4
DRIFT_THRESHOLD_MS = 1500
SEEK_COOLDOWN_SECONDS = 5.0
MAX_FAILURES = 3


def valid_player_id(value: str) -> bool:
    return bool(PLAYER_ID.fullmatch(value)) and value not in {".", ".."}


class ConfigurationChanged(RuntimeError):
    """The Plex connection was changed; never reuse the previous credential."""



@dataclass(frozen=True)
class Observation:
    server_id: str
    rating_key: int
    position_ms: int
    state: str
    queue_id: str | None = None


@dataclass(frozen=True)
class PlayerInfo:
    id: str
    name: str
    platform: str

    def payload(self):
        return {"id": self.id, "name": self.name, "platform": self.platform}


class CompanionPlayer:
    """Use only PMS proxy commands to a server-discovered client identifier.

    PlexAPI's PlexClient uses the same target-client header and /player paths.
    We use the public PlexServer.query method with a bounded timeout and fresh
    timeline XML (no SDK timeline cache). No direct requests to client IPs.
    """

    def __init__(self, server, info: PlayerInfo, configuration_stamp=None, initial_stamp=None):
        self.server = server
        self.info = info
        self.configuration_stamp = configuration_stamp
        self.initial_stamp = initial_stamp
        self._command_id = int(time.time() * 1000) % 2_000_000_000

    def _send(self, command: str, **params):
        if self.configuration_stamp is not None:
            try:
                current_stamp = self.configuration_stamp()
            except OSError as exc:
                raise ConfigurationChanged("Plex connection configuration unavailable.") from exc
            if current_stamp != self.initial_stamp:
                raise ConfigurationChanged("Plex connection configuration changed.")
        self._command_id += 1
        key = f"/player/{command}?{urlencode({**params, 'commandID': self._command_id})}"
        response = self.server.query(
            key,
            headers={"X-Plex-Target-Client-Identifier": self.info.id},
            timeout=REQUEST_TIMEOUT,
            allow_redirects=False,
        )
        if response is not None and getattr(response, "tag", "") == "Response":
            code = response.attrib.get("code", "200")
            if code != "200":
                raise RuntimeError("Plex client rejected the command.")
        return response

    def observe(self) -> Observation | None:
        response = self._send("timeline/poll", wait=0)
        if response is None:
            return None
        timelines = [response] if response.tag == "Timeline" else response.findall("Timeline")
        # Multiple non-stopped video timelines are ambiguous; never control one.
        active = [t.attrib for t in timelines if t.attrib.get("type") == "video"
                  and t.attrib.get("state") in {"playing", "paused", "buffering"}]
        if len(active) != 1:
            return None
        timeline = active[0]
        try:
            server_id = timeline["machineIdentifier"]
            rating_key = int(timeline["ratingKey"])
            position_ms = int(timeline["time"])
            if not server_id or rating_key <= 0 or position_ms < 0:
                return None
        except (KeyError, TypeError, ValueError):
            return None
        return Observation(server_id, rating_key, position_ms, timeline["state"],
                           timeline.get("playQueueID") or None)

    def play(self):
        self._send("playback/play", type="video")

    def pause(self):
        self._send("playback/pause", type="video")

    def seek(self, position_ms: int):
        self._send("playback/seekTo", type="video", offset=position_ms)


class PlexCompanionDiscovery:
    def __init__(self, connect, configuration_stamp=None):
        self._connect = connect
        self._configuration_stamp = configuration_stamp

    def _discover(self, server_id: str):
        try:
            stamp = self._configuration_stamp() if self._configuration_stamp else None
            server = self._connect()
            if str(server.machineIdentifier) != server_id:
                raise RoomError(409, "The configured Plex server has changed.")
            candidates = {}
            for client in server.clients():
                identifier = str(getattr(client, "machineIdentifier", "") or "")
                if not valid_player_id(identifier):
                    continue
                caps = getattr(client, "protocolCapabilities", []) or []
                if isinstance(caps, str):
                    caps = caps.split(",")
                if not {"timeline", "playback"}.issubset(set(caps)):
                    continue
                info = PlayerInfo(identifier, str(getattr(client, "title", "") or "Plex player")[:120],
                                  str(getattr(client, "platform", "") or getattr(client, "product", "") or "Plex")[:80])
                candidates[identifier] = info
            if self._configuration_stamp and self._configuration_stamp() != stamp:
                raise RoomError(409, "The Plex connection changed during discovery. Try again.")
            return server, candidates, stamp
        except RoomError:
            raise
        except (Exception, SystemExit) as exc:
            raise RoomError(503, "Could not discover Plex Companion players.") from exc

    def list(self, server_id: str) -> list[PlayerInfo]:
        _, candidates, _ = self._discover(server_id)
        return list(candidates.values())

    def connect_player(self, server_id: str, player_id: str) -> CompanionPlayer:
        server, candidates, stamp = self._discover(server_id)
        if player_id not in candidates:
            raise RoomError(404, "Player is not available for Plex Companion control.")
        return CompanionPlayer(server, candidates[player_id], self._configuration_stamp, stamp)


@dataclass
class LinkedPlayer:
    room_id: str
    player: CompanionPlayer
    queue_id: str | None
    stop: threading.Event = field(default_factory=threading.Event)
    worker: threading.Thread | None = None
    status: str = "linked"
    position_ms: int | None = None
    drift_ms: int | None = None
    failures: int = 0
    last_seek_at: float = float("-inf")
    last_command_revision: int | None = None
    last_seek_revision: int | None = None


class PlaybackCoordinator:
    """One bounded worker per explicitly linked player, with isolated failures."""

    def __init__(self, rooms: RoomRegistry, discovery, *, threaded=True, clock: Callable[[], float] = time.monotonic,
                 max_players=8, poll_seconds=POLL_SECONDS):
        self.rooms = rooms
        self.discovery = discovery
        self.threaded = threaded
        self.clock = clock
        self.max_players = max_players
        self.poll_seconds = poll_seconds
        self._lock = threading.RLock()
        self._links: dict[tuple[str, str], LinkedPlayer] = {}
        self._closed = False

    @staticmethod
    def _matches(observation: Observation | None, room: dict, queue_id: str | None = None) -> bool:
        if observation is None:
            return False
        media = room["media"]
        return (observation.server_id == media["server_id"]
                and observation.rating_key == media["rating_key"]
                and 0 <= observation.position_ms <= media["duration_ms"] + 5000
                and (queue_id is None or observation.queue_id == queue_id))

    def _payload(self, link: LinkedPlayer) -> dict:
        return {**link.player.info.payload(), "status": link.status, "position_ms": link.position_ms,
                "drift_ms": link.drift_ms, "failure_count": link.failures,
                "active": not link.stop.is_set()}

    def _prune_locked(self):
        for key, link in list(self._links.items()):
            try:
                self.rooms.get(link.room_id)
            except RoomError:
                link.stop.set()
                if not link.worker or not link.worker.is_alive():
                    del self._links[key]

    def available(self, room_id: str) -> list[dict]:
        room = self.rooms.get(room_id)
        if room["state"] == "ended":
            return []
        return [item.payload() for item in self.discovery.list(room["media"]["server_id"])]

    def list(self, room_id: str) -> list[dict]:
        self.rooms.get(room_id)
        with self._lock:
            self._prune_locked()
            return [self._payload(link) for link in self._links.values() if link.room_id == room_id]

    def attach(self, room_id: str, player_id: str, consent_confirmed: bool) -> dict:
        if not consent_confirmed:
            raise RoomError(422, "Confirm the viewer has agreed to synchronize this device.")
        if not valid_player_id(player_id):
            raise RoomError(422, "Invalid player identifier.")
        room = self.rooms.get(room_id)
        if room["state"] == "ended":
            raise RoomError(409, "This watch room has ended.")
        player = self.discovery.connect_player(room["media"]["server_id"], player_id)
        try:
            observation = player.observe()
        except Exception as exc:
            raise RoomError(503, "Player timeline could not be reached through Plex.") from exc
        if not self._matches(observation, room):
            raise RoomError(409, "Open the selected movie or episode in this Plex player first.")
        if observation.state == "buffering":
            raise RoomError(409, "Wait until the player is ready, then link it.")
        # Reserve one active sync controller per physical client.
        with self._lock:
            if self._closed:
                raise RoomError(503, "Playback coordinator is shutting down.")
            self._prune_locked()
            room = self.rooms.get(room_id)
            if room["state"] == "ended":
                raise RoomError(409, "This watch room has ended.")
            for key, old in self._links.items():
                if key[1] != player_id:
                    continue
                if not old.stop.is_set() or (old.worker and old.worker.is_alive()):
                    raise RoomError(409, "Player is already linked or finishing a previous session.")
            active = sum(not item.stop.is_set() or bool(item.worker and item.worker.is_alive())
                         for item in self._links.values())
            if active >= self.max_players:
                raise RoomError(409, "Linked-player capacity reached.")
            # Keep a bounded number of inactive status rows, and remove stale
            # rows for this player from an earlier room.
            for key, old in list(self._links.items()):
                if key[1] == player_id and old.stop.is_set():
                    del self._links[key]
            if len(self._links) >= self.max_players * 4:
                for key, old in list(self._links.items()):
                    if old.stop.is_set() and not (old.worker and old.worker.is_alive()):
                        del self._links[key]
                        break
            if len(self._links) >= self.max_players * 4:
                raise RoomError(409, "Linked-player status capacity reached; unlink old players.")
            link = LinkedPlayer(room_id, player, observation.queue_id, position_ms=observation.position_ms)
            self._links[(room_id, player_id)] = link
            if self.threaded:
                link.worker = threading.Thread(target=self._run, args=(link,), daemon=True,
                                               name="watch-party-player")
                link.worker.start()
            return self._payload(link)

    def detach(self, room_id: str, player_id: str):
        with self._lock:
            link = self._links.get((room_id, player_id))
            if link is None:
                raise RoomError(404, "Player is not linked to this room.")
            link.stop.set()
            link.status = "unlinked"
        # In-flight HTTP requests have bounded timeouts. Keep reservation while
        # worker exits so a new room cannot race it.
        if link.worker:
            link.worker.join(timeout=REQUEST_TIMEOUT * 2 + 1)
        with self._lock:
            if not link.worker or not link.worker.is_alive():
                if self._links.get((room_id, player_id)) is link:
                    del self._links[(room_id, player_id)]

    def close(self):
        with self._lock:
            self._closed = True
            links = list(self._links.values())
            for link in links:
                link.stop.set()
        # Worker threads are daemonized, but signal them before API shutdown.
        deadline = self.clock() + REQUEST_TIMEOUT
        for link in links:
            if link.worker:
                link.worker.join(timeout=max(0, deadline - self.clock()))

    def _run(self, link: LinkedPlayer):
        while not link.stop.is_set():
            self.step(link)
            link.stop.wait(self.poll_seconds)

    def _update(self, link: LinkedPlayer, **values):
        with self._lock:
            if not link.stop.is_set():
                for name, value in values.items():
                    setattr(link, name, value)

    def _release(self, link: LinkedPlayer, status: str):
        with self._lock:
            if not link.stop.is_set():
                link.status = status
                link.stop.set()

    def step(self, link: LinkedPlayer):
        """Poll, verify exact media, then dispatch at most one corrective command.

        The position comes from real player timeline reports. A player is
        considered in sync only after a subsequent successful observation.
        """
        if link.stop.is_set():
            return
        try:
            room = self.rooms.get(link.room_id)
        except RoomError:
            self._release(link, "room_expired")
            return
        if room["state"] == "ended":
            self._release(link, "room_ended")
            return  # Ending a room relinquishes control; never stop another film.

        started = self.clock()
        try:
            observation = link.player.observe()
            observed_at = self.clock()
            room = self.rooms.get(link.room_id)
            if room["state"] == "ended":
                self._release(link, "room_ended")
                return
            if not self._matches(observation, room, link.queue_id):
                # Do not auto-launch, seek, pause, or stop unrelated media.
                self._release(link, "media_changed_or_unavailable")
                return
            if observation.state == "buffering":
                self._update(link, status="buffering", position_ms=observation.position_ms, drift_ms=None, failures=0)
                return
            # Playing positions are reported mid-request. Compensate only for
            # the observed round-trip sample (not unsynchronized wall clocks).
            latency_ms = max(0, int((observed_at - started) * 500))
            target = room["position_ms"]
            actual = observation.position_ms + (latency_ms if observation.state == "playing" else 0)
            drift = actual - target
            self._update(link, position_ms=observation.position_ms, drift_ms=drift)
            desired_playing = room["state"] == "playing"
            revision = room["revision"]
            playback_revision = room["playback_revision"]
            explicit_seek = room["last_action"] == "seek" and link.last_seek_revision != playback_revision
            action = None
            if not desired_playing and observation.state == "playing":
                action = "pause"
            elif explicit_seek or abs(drift) > DRIFT_THRESHOLD_MS:
                # Explicit seeks apply even below the drift threshold. Seek
                # before resume so a late joiner never starts far behind.
                if explicit_seek or observed_at - link.last_seek_at >= SEEK_COOLDOWN_SECONDS or link.last_command_revision != playback_revision:
                    action = "seek"
                else:
                    self._update(link, status="correcting")
                    return
            elif desired_playing and observation.state == "paused":
                action = "play"
            else:
                self._update(link, status="in_sync", failures=0)
                return

            # A newer host command or unlink supersedes this observation.
            latest = self.rooms.get(link.room_id)
            if link.stop.is_set() or latest["revision"] != revision or latest["state"] == "ended":
                return
            if action == "pause":
                link.player.pause()
            elif action == "play":
                link.player.play()
            elif action == "seek":
                position = min(latest["position_ms"], max(0, latest["media"]["duration_ms"] - 1))
                link.player.seek(position)
                self._update(link, last_seek_at=self.clock(), last_seek_revision=playback_revision)
            self._update(link, status="correcting", last_command_revision=playback_revision, failures=0)
        except RoomError:
            self._release(link, "room_expired")
        except ConfigurationChanged:
            self._release(link, "configuration_changed")
        except Exception:
            # Never expose raw Plex exceptions; server responses can contain URLs or tokens.
            with self._lock:
                if not link.stop.is_set():
                    link.failures += 1
                    link.drift_ms = None
                    link.status = "unreachable"
                    if link.failures >= MAX_FAILURES:
                        link.stop.set()
                        link.status = "disconnected"


class LinkPlayerRequest(BaseModel):
    player_id: str = Field(min_length=1, max_length=128)
    consent_confirmed: StrictBool = False


def playback_router(coordinator: PlaybackCoordinator, authorize_host: Callable) -> APIRouter:
    router = APIRouter(prefix="/api/v1/watch-party/rooms", tags=["Watch Party playback (local beta)"],
                       dependencies=[Depends(authorize_host)])

    def invoke(fn, *args):
        try:
            return fn(*args)
        except RoomError as exc:
            raise HTTPException(status_code=exc.status, detail=exc.detail) from exc

    @router.get("/{room_id}/available-players")
    def available(room_id: str):
        return {"players": invoke(coordinator.available, room_id)}

    @router.get("/{room_id}/players")
    def players(room_id: str):
        return {"players": invoke(coordinator.list, room_id)}

    @router.post("/{room_id}/players", status_code=201)
    def attach(room_id: str, request: LinkPlayerRequest):
        return invoke(coordinator.attach, room_id, request.player_id, request.consent_confirmed)

    @router.delete("/{room_id}/players/{player_id}")
    def detach(room_id: str, player_id: str):
        invoke(coordinator.detach, room_id, player_id)
        return {"ok": True}

    return router
