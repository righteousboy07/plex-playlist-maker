"""Watch Party session engine and localhost-only host API.

The room clock is independent of the playback implementation. Guest/device
admission must be backed by verified Plex media access before network exposure.
"""
from __future__ import annotations

import secrets
import threading
import time
from dataclasses import dataclass, field
from typing import Callable, Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field


@dataclass(frozen=True)
class Media:
    server_id: str
    rating_key: int
    title: str
    duration_ms: int

    def __post_init__(self):
        if not self.server_id or self.rating_key <= 0 or not self.title or self.duration_ms <= 0:
            raise ValueError("Invalid playable media.")


@dataclass
class Participant:
    member_id: str
    principal_id: str
    device_id: str
    platform: str
    ready: bool = False


@dataclass
class Room:
    room_id: str
    name: str
    media: Media
    created_at: float
    anchor_at: float
    position_ms: int = 0
    state: str = "lobby"
    revision: int = 0
    playback_revision: int = 0
    last_action: str | None = None
    members: dict[str, Participant] = field(default_factory=dict)


class RoomError(Exception):
    def __init__(self, status: int, detail: str):
        super().__init__(detail)
        self.status = status
        self.detail = detail


class RoomRegistry:
    """Bounded in-memory sessions; use one coordinator process for this prototype."""

    def __init__(
        self,
        *,
        clock: Callable[[], float] = time.monotonic,
        wall_clock: Callable[[], float] = time.time,
        max_rooms: int = 32,
        max_members: int = 16,
        lifetime_seconds: int = 12 * 60 * 60,
    ):
        self._clock = clock
        self._wall_clock = wall_clock
        self._max_rooms = max_rooms
        self._max_members = max_members
        self._lifetime = lifetime_seconds
        self._rooms: dict[str, Room] = {}
        self._lock = threading.RLock()

    def _prune(self, now: float):
        for key in list(self._rooms):
            if now - self._rooms[key].created_at >= self._lifetime:
                del self._rooms[key]

    def _get(self, room_id: str, now: float) -> Room:
        self._prune(now)
        room = self._rooms.get(room_id)
        if room is None:
            raise RoomError(404, "Watch room not found or expired.")
        self._advance(room, now)
        return room

    @staticmethod
    def _position(room: Room, now: float) -> int:
        elapsed = max(0, int((now - room.anchor_at) * 1000)) if room.state == "playing" else 0
        return min(room.media.duration_ms, room.position_ms + elapsed)

    def _advance(self, room: Room, now: float):
        if room.state == "playing" and self._position(room, now) >= room.media.duration_ms:
            room.position_ms = room.media.duration_ms
            room.anchor_at = now
            room.state = "ended"
            room.revision += 1
            room.playback_revision += 1
            room.last_action = "end"

    def _snapshot(self, room: Room, now: float) -> dict:
        return {
            "id": room.room_id,
            "name": room.name,
            "revision": room.revision,
            "playback_revision": room.playback_revision,
            "last_action": room.last_action,
            "state": room.state,
            "position_ms": self._position(room, now),
            "server_time_ms": int(self._wall_clock() * 1000),
            "media": {
                "server_id": room.media.server_id,
                "rating_key": room.media.rating_key,
                "title": room.media.title,
                "duration_ms": room.media.duration_ms,
            },
            "participants": [
                {"id": member.member_id, "platform": member.platform, "ready": member.ready}
                for member in room.members.values()
            ],
        }

    def create(self, name: str, media: Media) -> dict:
        name = name.strip()
        if not name or len(name) > 120:
            raise RoomError(422, "Enter a room name (1–120 characters).")
        with self._lock:
            now = self._clock()
            self._prune(now)
            if len(self._rooms) >= self._max_rooms:
                raise RoomError(409, "Watch room capacity reached.")
            room = Room(secrets.token_urlsafe(18), name, media, now, now)
            self._rooms[room.room_id] = room
            return self._snapshot(room, now)

    def list(self) -> list[dict]:
        with self._lock:
            now = self._clock()
            self._prune(now)
            for room in self._rooms.values():
                self._advance(room, now)
            return [self._snapshot(room, now) for room in self._rooms.values()]

    def get(self, room_id: str) -> dict:
        with self._lock:
            now = self._clock()
            return self._snapshot(self._get(room_id, now), now)

    def command(self, room_id: str, action: str, expected_revision: int, position_ms: int | None = None) -> dict:
        with self._lock:
            now = self._clock()
            room = self._get(room_id, now)
            if room.revision != expected_revision:
                raise RoomError(409, "Room changed; refresh before sending another command.")
            if room.state == "ended":
                raise RoomError(409, "This watch room has ended.")
            if action not in {"play", "pause", "seek", "end"}:
                raise RoomError(422, "Unknown playback command.")
            if action == "seek":
                if position_ms is None or not 0 <= position_ms < room.media.duration_ms:
                    raise RoomError(422, "Seek must be within the media duration.")
            elif position_ms is not None:
                raise RoomError(422, "Only a seek command accepts a position.")
            current = self._position(room, now)
            if action == "play":
                room.state = "playing"
            elif action == "pause":
                room.state = "paused"
            elif action == "seek":
                current = position_ms
            elif action == "end":
                room.state = "ended"
            room.position_ms = current
            room.anchor_at = now
            room.revision += 1
            room.playback_revision += 1
            room.last_action = action
            return self._snapshot(room, now)

    def remove(self, room_id: str):
        with self._lock:
            room = self._get(room_id, self._clock())
            if room.state != "ended":
                raise RoomError(409, "End the room before removing it.")
            del self._rooms[room_id]

    def admit_verified(self, room_id: str, principal_id: str, device_id: str, platform: str) -> tuple[str, dict]:
        """Internal only: caller must first authorize THIS media using the user's Plex identity.

        Never pass identities or access decisions directly from untrusted request bodies.
        A future participant gateway must also bind each device to its authenticated session.
        """
        if not principal_id or not device_id or len(principal_id) > 256 or len(device_id) > 256:
            raise RoomError(422, "A verified principal and device are required.")
        if platform not in {"tvos", "ios", "web", "macos", "plex-native", "other"}:
            raise RoomError(422, "Unsupported platform identifier.")
        with self._lock:
            now = self._clock()
            room = self._get(room_id, now)
            if room.state == "ended":
                raise RoomError(409, "This watch room has ended.")
            for member in room.members.values():
                if (member.principal_id, member.device_id) == (principal_id, device_id):
                    return member.member_id, self._snapshot(room, now)
            if len(room.members) >= self._max_members:
                raise RoomError(409, "Watch room is full.")
            member = Participant(secrets.token_urlsafe(18), principal_id, device_id, platform)
            room.members[member.member_id] = member
            room.revision += 1
            return member.member_id, self._snapshot(room, now)

    def set_ready_verified(self, room_id: str, member_id: str, principal_id: str, device_id: str, ready: bool) -> dict:
        with self._lock:
            now = self._clock()
            room = self._get(room_id, now)
            member = room.members.get(member_id)
            if member is None or (member.principal_id, member.device_id) != (principal_id, device_id):
                raise RoomError(404, "Participant not found.")
            if room.state == "ended":
                raise RoomError(409, "This watch room has ended.")
            if member.ready != ready:
                member.ready = ready
                room.revision += 1
            return self._snapshot(room, now)

    def leave_verified(self, room_id: str, member_id: str, principal_id: str, device_id: str) -> dict:
        with self._lock:
            now = self._clock()
            room = self._get(room_id, now)
            member = room.members.get(member_id)
            if member is None or (member.principal_id, member.device_id) != (principal_id, device_id):
                raise RoomError(404, "Participant not found.")
            del room.members[member_id]
            room.revision += 1
            return self._snapshot(room, now)


class CreateRoomRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    rating_key: int = Field(gt=0, strict=True)


class CommandRequest(BaseModel):
    action: Literal["play", "pause", "seek", "end"]
    expected_revision: int = Field(ge=0, strict=True)
    position_ms: int | None = Field(default=None, ge=0, strict=True)


def host_router(registry: RoomRegistry, authorize_host: Callable, resolve_media: Callable[[int], Media], *, native_playback: bool = False) -> APIRouter:
    router = APIRouter(
        prefix="/api/v1/watch-party",
        tags=["Watch Party (local prototype)"],
        dependencies=[Depends(authorize_host)],
    )

    def call(fn, *args):
        try:
            return fn(*args)
        except RoomError as exc:
            raise HTTPException(status_code=exc.status, detail=exc.detail) from exc

    @router.get("/capabilities")
    def capabilities():
        return {
            "protocol_version": 1,
            "host_rooms": True,
            "remote_join": False,
            "playback_control": native_playback,
            "playback_mode": "plex_companion_local_beta" if native_playback else "clock_only",
            "requires_manual_media_start": True,
            "apple_tv": "planned",
            "session_storage": "memory",
        }

    @router.get("/rooms")
    def rooms():
        return {"rooms": registry.list()}

    @router.post("/rooms", status_code=201)
    def create(request: CreateRoomRequest):
        if not request.name.strip():
            raise HTTPException(status_code=422, detail="Enter a room name.")
        media = resolve_media(request.rating_key)
        return call(registry.create, request.name, media)

    @router.get("/rooms/{room_id}")
    def get(room_id: str):
        return call(registry.get, room_id)

    @router.post("/rooms/{room_id}/commands")
    def command(room_id: str, request: CommandRequest):
        return call(registry.command, room_id, request.action, request.expected_revision, request.position_ms)

    @router.delete("/rooms/{room_id}")
    def remove(room_id: str):
        call(registry.remove, room_id)
        return {"ok": True}

    return router
