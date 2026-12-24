#!/usr/bin/env python3
from __future__ import annotations

import contextlib
import io
import json
import os
import re
import sqlite3
import subprocess
import sys
import threading
import time
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

import requests
from fastapi import Depends, FastAPI, Header, HTTPException, Query
from fastapi.responses import FileResponse, Response
from starlette.middleware.trustedhost import TrustedHostMiddleware
from pydantic import BaseModel, Field

import plex_curator as core
from local_api_key import key_matches, read_or_create_api_key
from watch_party import Media as WatchPartyMedia, RoomRegistry, host_router
from watch_party_playback import PlaybackCoordinator, PlexCompanionDiscovery, playback_router

API_VERSION = "1.18"
API_KEY_FILE = core.CONFIG_DIR / "api.key"
LAUNCHD_MANAGER = (
    core.APP_DIR / "plex-curator-launchd"
    if (core.APP_DIR / "plex-curator-launchd").exists()
    else core.APP_DIR / "launchd-manager.py"
)
KIDS_SCARY_WISHLIST = core.CONFIG_DIR / "kids-scary-wishlist.txt"
KIDS_SCARY_WISHLIST_SEED = core.EXAMPLES_DIR / "kids-scary-missing-wishlist.txt"
WISHLISTS_FILE = core.CONFIG_DIR / "wishlists.json"
TITLE_ALIASES_FILE = core.EXAMPLES_DIR / "title-aliases.json"

app = FastAPI(
    title="Plex Curator Local API",
    version=API_VERSION,
    description="Localhost-only API for Plex Curator.",
)

# Bind only to loopback, and reject arbitrary Host headers (DNS rebinding).
app.add_middleware(TrustedHostMiddleware, allowed_hosts=["127.0.0.1", "localhost"], www_redirect=False)

MEDIA_SCAN_JOB_LIMIT = 20
_media_scan_jobs = {}
_media_scan_cancel_events = {}
_media_scan_jobs_lock = threading.Lock()
_wishlists_lock = threading.RLock()

STORE_AUTOMATION_JOBS = {
    "saturday-morning": {
        "calendar": {"weekday": 7, "hour": 7, "minute": 30},
        "args": ["schedule-build", "saturday-morning", "--create", "--replace", "--avoid-recent", "180", "--min-show-gap", "2", "--seasonal", "auto"],
        "description": "Saturday at 7:30 AM",
    },
    "retro-toon-night": {
        "calendar": {"weekday": 6, "hour": 17, "minute": 0},
        "args": ["schedule-build", "retro-toon-night", "--create", "--replace", "--avoid-recent", "120", "--min-show-gap", "2"],
        "description": "Friday at 5:00 PM",
    },
    "80s-cartoon-refresh": {
        "calendar": {"weekday": 2, "hour": 4, "minute": 15},
        "args": ["channel", "--preset", "80s-cartoons", "--create", "--replace", "--avoid-recent", "150", "--min-show-gap", "2", "--seasonal", "auto"],
        "description": "Monday at 4:15 AM",
    },
    "90s-cartoon-refresh": {
        "calendar": {"weekday": 3, "hour": 4, "minute": 15},
        "args": ["channel", "--preset", "90s-cartoons", "--create", "--replace", "--avoid-recent", "150", "--min-show-gap", "2", "--seasonal", "auto"],
        "description": "Tuesday at 4:15 AM",
    },
    "all-cartoon-refresh": {
        "calendar": {"weekday": 4, "hour": 4, "minute": 15},
        "args": ["channel", "--preset", "all-cartoons", "--create", "--replace", "--avoid-recent", "200", "--min-show-gap", "3", "--seasonal", "auto"],
        "description": "Wednesday at 4:15 AM",
    },
    "october-kids": {
        "calendar": {"month": 10, "hour": 7, "minute": 0},
        "args": ["schedule-build", "october-kids", "--create", "--replace", "--seasonal", "halloween", "--avoid-recent", "200"],
        "description": "Daily at 7:00 AM during October",
    },
    "kids-scary-wishlist": {
        "calendar": {"weekday": 1, "hour": 9, "minute": 0},
        "wishlist_id": "kids-scary",
        "description": "Sunday at 9:00 AM",
    },
    "stations-nightly": {
        "calendar": {"hour": 3, "minute": 30},
        "args": ["station-refresh-all"],
        "description": "Daily at 3:30 AM; refresh every enabled station profile",
    },
    "log-cleanup": {
        "calendar": {"hour": 2, "minute": 45},
        "args": ["logs-cleanup"],
        "description": "Daily retention check; clears Plex Curator logs every 30 days",
    },
}

class PlexConfigRequest(BaseModel):
    url: str = Field(min_length=1, max_length=2048)
    token: Optional[str] = Field(default=None, max_length=4096)

class PreviewRequest(BaseModel):
    total: Optional[int] = Field(default=None, ge=1, le=1000)

class RefreshRequest(BaseModel):
    total: Optional[int] = Field(default=None, ge=1, le=1000)
    dry_run: bool = False
    force: bool = False

class RefreshAllRequest(BaseModel):
    dry_run: bool = False
    include_disabled: bool = False

class MediaOrganizerPresetRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str = Field(default="", max_length=500)
    exclude_patterns: list[str] = Field(default_factory=list)

class MediaOrganizerRequest(BaseModel):
    path: str = Field(min_length=1, max_length=4096)
    destination: Optional[str] = Field(default=None, max_length=4096)
    recursive: bool = True
    exclude_patterns: list[str] = Field(default_factory=list)
    folder_mode: str = Field(default="type", pattern="^(none|alpha|type)$")

class MediaOrganizerScanJobRequest(MediaOrganizerRequest):
    pass

class MediaOrganizerOverride(BaseModel):
    source: str = Field(min_length=1, max_length=4096)
    title: Optional[str] = Field(default=None, max_length=240)
    type: Optional[str] = None

class MediaOrganizerAnalyzeRequest(BaseModel):
    source: str = Field(min_length=1, max_length=4096)
    destination: Optional[str] = Field(default=None, max_length=4096)
    folder_mode: str = Field(default="type", pattern="^(none|alpha|type)$")

class MediaOrganizerApplyRequest(MediaOrganizerRequest):
    include_low_confidence: bool = False
    delete_excluded: bool = False
    rescan_plex: bool = False
    overrides: list[MediaOrganizerOverride] = Field(default_factory=list)


class ArchiveImportRequest(BaseModel):
    source: str = Field(min_length=1, max_length=4096)
    destination: str = Field(min_length=1, max_length=4096)
    recursive: bool = True
    media_only: bool = True

class BackupRequest(BaseModel):
    reason: str = Field(default="api", min_length=1, max_length=80)

class MovieFilterRequest(BaseModel):
    library: str = Field(default="Movies", min_length=1, max_length=120)
    genre: Optional[str] = Field(default=None, max_length=80)
    year_min: Optional[int] = Field(default=None, ge=1880, le=2200)
    year_max: Optional[int] = Field(default=None, ge=1880, le=2200)
    max_runtime: Optional[int] = Field(default=None, ge=1, le=1000)
    content_ratings: list[str] = Field(default_factory=list)
    min_audience: Optional[float] = Field(default=None, ge=0, le=10)
    min_critic: Optional[float] = Field(default=None, ge=0, le=10)
    watched: bool = False
    unwatched: bool = False
    random: bool = False
    limit: Optional[int] = Field(default=50, ge=1, le=500)

class MoviePlaylistRequest(MovieFilterRequest):
    playlist: str = Field(min_length=1, max_length=120)
    replace: bool = True

class WishlistItemRequest(BaseModel):
    title: str = Field(min_length=1, max_length=240)
    year: Optional[int] = Field(default=None, ge=1880, le=2200)

class WishlistUpdateRequest(BaseModel):
    entries: list[WishlistItemRequest] = Field(default_factory=list, max_length=1000)

class WishlistDefinitionRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str = Field(default="", max_length=500)
    library: str = Field(default="Movies", min_length=1, max_length=120)
    keywords: list[str] = Field(default_factory=list, max_length=50)
    entries: list[WishlistItemRequest] = Field(default_factory=list, max_length=2000)

class WishlistImportRequest(BaseModel):
    playlist_names: list[str] = Field(default_factory=list, max_length=200)

class PlaylistCreateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    rating_keys: list[int] = Field(min_length=1, max_length=500)

class PlaylistAddRequest(BaseModel):
    rating_keys: list[int] = Field(min_length=1, max_length=500)

class PlaylistRenameRequest(BaseModel):
    current_name: str = Field(min_length=1, max_length=120)
    new_name: str = Field(min_length=1, max_length=120)

class PlaylistItemMutationRequest(BaseModel):
    playlist_item_id: int = Field(gt=0)

class PlaylistItemsMutationRequest(BaseModel):
    playlist_item_ids: list[int] = Field(min_length=1, max_length=1000)

class PlaylistItemMoveRequest(PlaylistItemMutationRequest):
    direction: str = Field(pattern="^(up|down)$")

class PlaylistCopyRequest(BaseModel):
    current_name: str = Field(min_length=1, max_length=120)
    new_name: str = Field(min_length=1, max_length=120)

class PlaylistSelectionCopyRequest(PlaylistCopyRequest):
    playlist_item_ids: list[int] = Field(min_length=1, max_length=1000)

class ScheduleOptionsRequest(BaseModel):
    playlist: Optional[str] = Field(default=None, min_length=1, max_length=120)
    avoid_recent: int = Field(default=150, ge=0, le=100000)
    min_show_gap: int = Field(default=2, ge=0, le=100)
    seasonal: str = Field(default="auto")
    special_every: int = Field(default=8, ge=1, le=1000)
    unwatched: bool = False
    ignore_watch_progress: bool = False

class ScheduleBuildRequest(ScheduleOptionsRequest):
    replace: bool = True

class ScheduleBlockUpdateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    type: str = Field(min_length=1, max_length=40)
    preset: Optional[str] = Field(default=None, max_length=120)
    minutes: int = Field(ge=1, le=1440)
    seasonal: Optional[str] = Field(default=None, max_length=40)

class ScheduleUpdateRequest(BaseModel):
    description: str = Field(default="", max_length=500)
    playlist: str = Field(min_length=1, max_length=120)
    blocks: list[ScheduleBlockUpdateRequest] = Field(min_length=1, max_length=48)


class InterstitialPoolRequest(BaseModel):
    playlist: str = Field(min_length=1, max_length=120)
    type: str = Field(default="general")
    weight: int = Field(default=1, ge=1, le=1000)

class InterstitialBreakRequest(BaseModel):
    after: int = Field(ge=1, le=1000)
    sequence: list[str] = Field(min_length=1, max_length=20)

class StationCreateRequest(BaseModel):
    station_id: str = Field(min_length=1, max_length=80)
    name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    description: Optional[str] = Field(default=None, max_length=500)
    playlist: Optional[str] = Field(default=None, min_length=1, max_length=120)
    preset: str = Field(default="all-cartoons")
    enabled: bool = True
    adult: bool = False

class StationCloneRequest(BaseModel):
    new_station_id: str = Field(min_length=1, max_length=80)
    name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    playlist: Optional[str] = Field(default=None, min_length=1, max_length=120)
    enabled: bool = False

class StationUpdateRequest(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    description: Optional[str] = Field(default=None, max_length=500)
    enabled: Optional[bool] = None
    playlist: Optional[str] = Field(default=None, min_length=1, max_length=120)
    preset: Optional[str] = None
    year_min: Optional[int] = Field(default=None, ge=1900, le=2200)
    year_max: Optional[int] = Field(default=None, ge=1900, le=2200)
    kids_only: Optional[bool] = None
    adult: Optional[bool] = None
    per_show: Optional[int] = Field(default=None, ge=1, le=100)
    total: Optional[int] = Field(default=None, ge=1, le=1000)
    avoid_recent: Optional[int] = Field(default=None, ge=0, le=100000)
    min_show_gap: Optional[int] = Field(default=None, ge=0, le=100)
    seasonal: Optional[str] = None
    special_every: Optional[int] = Field(default=None, ge=1, le=1000)
    interstitial_playlists: Optional[list[str]] = None
    interstitial_pools: Optional[list[InterstitialPoolRequest]] = None
    interstitial_sequence: Optional[list[str]] = Field(default=None, max_length=20)
    interstitial_break_pattern: Optional[list[InterstitialBreakRequest]] = Field(default=None, max_length=12)
    interstitial_every: Optional[int] = Field(default=None, ge=0, le=1000)
    interstitial_count: Optional[int] = Field(default=None, ge=1, le=20)
    runtime_block_minutes: Optional[int] = Field(default=None, ge=0, le=1440)
    runtime_block_count: Optional[int] = Field(default=None, ge=1, le=96)
    unwatched: Optional[bool] = None
    sync_watch_progress: Optional[bool] = None
    include_shows: Optional[list[str]] = None
    exclude_shows: Optional[list[str]] = None
    genres_any: Optional[list[str]] = None

def ensure_api_key() -> str:
    core.ensure_config()
    return read_or_create_api_key(API_KEY_FILE)


def require_api_key(
    x_plex_curator_key: Optional[str] = Header(default=None, alias="X-Plex-Curator-Key"),
):
    try:
        expected = ensure_api_key()
    except (OSError, ValueError) as exc:
        raise HTTPException(status_code=503, detail="Local API key is unavailable.") from exc
    if not key_matches(x_plex_curator_key, expected):
        raise HTTPException(status_code=401, detail="Missing or invalid Plex Curator API key.")
    return True

def station_or_404(station_id: str):
    stations = core.load_stations()
    if station_id not in stations:
        raise HTTPException(status_code=404, detail=f'Unknown station "{station_id}".')
    try:
        return core.normalize_station(station_id, stations[station_id])
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

def serialize_item(item, position: Optional[int] = None):
    rating_key = str(getattr(item, "ratingKey", "") or "")
    duration_ms = getattr(item, "duration", None)
    data = {
        "rating_key": rating_key,
        "playlist_item_id": getattr(item, "playlistItemID", None),
        "type": getattr(item, "type", None),
        "title": getattr(item, "title", None),
        "year": getattr(item, "year", None),
        "content_rating": getattr(item, "contentRating", None),
        "view_count": getattr(item, "viewCount", 0) or 0,
        "watched": core.is_watched(item),
        "summary": getattr(item, "summary", None),
        "duration_minutes": round(duration_ms / 60000) if duration_ms else None,
        "thumb_available": bool(getattr(item, "thumb", None)),
        "artwork_url": f"/api/v1/artwork/{rating_key}" if rating_key and getattr(item, "thumb", None) else None,
    }
    if position is not None:
        data["position"] = position
    if getattr(item, "type", "") == "episode":
        data.update({
            "show_title": getattr(item, "grandparentTitle", None),
            "season_number": getattr(item, "parentIndex", None),
            "episode_number": getattr(item, "index", None),
        })
    return data

def station_summary(station_id: str, raw: dict):
    cfg = core.normalize_station(station_id, raw)
    return {
        "id": station_id,
        **cfg,
    }

def update_station_config(station_id: str, changes: dict):
    with core.edit_configuration():
        stations = core.load_stations()
        if station_id not in stations:
            raise HTTPException(status_code=404, detail=f'Unknown station "{station_id}".')

        current = core.normalize_station(station_id, stations[station_id])
        merged = {**current, **changes}
        if "interstitial_playlists" in changes and "interstitial_pools" not in changes:
            merged["interstitial_pools"] = [
                {"playlist": name, "type": "general", "weight": 1}
                for name in (changes.get("interstitial_playlists") or [])
            ]
        if "interstitial_pools" in changes:
            merged["interstitial_pools"] = [
                pool.model_dump() if hasattr(pool, "model_dump") else pool
                for pool in (changes.get("interstitial_pools") or [])
            ]

        if merged.get("preset") not in core.CHANNEL_PRESETS:
            raise HTTPException(status_code=422, detail=f'Unknown station preset "{merged.get("preset")}".')
        if merged.get("seasonal") not in {"auto", "none", "halloween", "christmas"}:
            raise HTTPException(status_code=422, detail="Invalid seasonal setting.")

        try:
            normalized = core.normalize_station(station_id, merged)
        except SystemExit as exc:
            raise HTTPException(status_code=422, detail=str(exc))

        # Persist normalized data so partial updates cannot leave incompatible types
        # or omit fields expected by the CLI and future API clients.
        stations[station_id] = normalized
        core.save_stations(stations)
        return station_summary(station_id, normalized)

def movie_request_options(request: MovieFilterRequest):
    if request.watched and request.unwatched:
        raise HTTPException(status_code=422, detail="watched and unwatched cannot both be true.")
    if request.year_min is not None and request.year_max is not None and request.year_min > request.year_max:
        raise HTTPException(status_code=422, detail="year_min cannot be greater than year_max.")
    return {
        "genre": request.genre,
        "year_min": request.year_min,
        "year_max": request.year_max,
        "max_runtime": request.max_runtime,
        "content_ratings": request.content_ratings,
        "min_audience": request.min_audience,
        "min_critic": request.min_critic,
        "watched": request.watched,
        "unwatched": request.unwatched,
        "random": request.random,
        "limit": request.limit,
    }

def select_movies(plex, request: MovieFilterRequest):
    try:
        section = core.get_section(plex, request.library)
    except SystemExit as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    return core.movie_filter(section.all(), movie_request_options(request))

def load_title_aliases():
    if not TITLE_ALIASES_FILE.exists():
        return {}
    try:
        data = json.loads(TITLE_ALIASES_FILE.read_text(encoding="utf-8"))
    except Exception:
        return {}
    return data if isinstance(data, dict) else {}

def resolve_title_with_aliases(section, title, year=None):
    item = core.resolve_title(section, title, year)
    if item:
        return item
    for alias in load_title_aliases().get(title, []):
        item = core.resolve_title(section, alias, year)
        if item:
            return item
    return None

def schedule_summary(schedule_id: str, cfg: dict):
    blocks = []
    total_minutes = 0
    for index, block in enumerate(cfg.get("blocks", []), 1):
        minutes = int(block.get("minutes", 60))
        total_minutes += minutes
        blocks.append({
            "index": index,
            "name": block.get("name", f"Block {index}"),
            "type": block.get("type"),
            "preset": block.get("preset"),
            "minutes": minutes,
            "seasonal": block.get("seasonal"),
        })
    return {
        "id": schedule_id,
        "description": cfg.get("description", ""),
        "playlist": cfg.get("playlist") or schedule_id.replace("-", " ").title(),
        "total_minutes": total_minutes,
        "blocks": blocks,
    }

def schedule_or_404(schedule_id: str):
    schedules = core.load_schedules()
    if schedule_id not in schedules:
        raise HTTPException(status_code=404, detail=f'Unknown schedule "{schedule_id}".')
    return schedules[schedule_id]

def schedule_options(request: ScheduleOptionsRequest):
    if request.seasonal not in {"auto", "none", "halloween", "christmas"}:
        raise HTTPException(status_code=422, detail="Invalid seasonal setting.")
    return {
        "avoid_recent": request.avoid_recent,
        "min_show_gap": request.min_show_gap,
        "seasonal": request.seasonal,
        "special_every": request.special_every,
        "unwatched": request.unwatched,
        "sync_watch_progress": not request.ignore_watch_progress,
    }

def build_schedule_payload(plex, schedule_id: str, request: ScheduleOptionsRequest):
    cfg = schedule_or_404(schedule_id)
    options = schedule_options(request)
    items = []
    pending_cursor_updates = {}
    block_results = []

    for index, block in enumerate(cfg.get("blocks", []), 1):
        block_name = block.get("name", f"Block {index}")
        block_type = block.get("type")
        minutes = int(block.get("minutes", 60))

        if block_type == "cartoons":
            estimated = max(1, round(minutes / 22))
            picked, _shows, mode, block_cursor_updates, _runtime_blocks = core.build_channel(
                plex=plex,
                preset_name=block.get("preset", "all-cartoons"),
                channel_name=f"schedule:{schedule_id}:{block_name}",
                per_show=max(2, min(8, estimated)),
                total=estimated,
                unwatched=options["unwatched"],
                avoid_recent=options["avoid_recent"],
                sync_watch_progress=options["sync_watch_progress"],
                min_show_gap=options["min_show_gap"],
                seasonal=block.get("seasonal", options["seasonal"]),
                special_every=options["special_every"],
                adult=False,
            )
            pending_cursor_updates.update(block_cursor_updates)
        elif block_type == "movie":
            picked = core.choose_movie_block(
                plex,
                block.get("preset", "friday-movie-night"),
                minutes,
            )
            mode = block.get("seasonal", options["seasonal"])
        else:
            picked = []
            mode = block.get("seasonal", options["seasonal"])

        serialized = [
            serialize_item(item, len(items) + offset)
            for offset, item in enumerate(picked, 1)
        ]
        block_results.append({
            "index": index,
            "name": block_name,
            "type": block_type,
            "preset": block.get("preset"),
            "minutes": minutes,
            "seasonal_mode": mode,
            "item_count": len(picked),
            "items": serialized,
        })
        items.extend(picked)

    playlist = request.playlist or cfg.get("playlist") or schedule_id.replace("-", " ").title()
    return cfg, playlist, items, pending_cursor_updates, block_results

def build_station_payload(station_id: str, total: Optional[int] = None):
    cfg = station_or_404(station_id)
    plex = core.connect()
    items, shows, mode, cursor_updates, runtime_blocks = core.station_build_items(
        plex, station_id, cfg, total
    )
    return plex, cfg, items, shows, mode, cursor_updates, runtime_blocks

def playlist_diff_payload(plex, cfg, proposed_items):
    existing = core.find_playlist(plex, cfg["playlist"])
    current_items = list(existing.items()) if existing else []
    return core.calculate_playlist_diff(current_items, proposed_items)

def run_launchd_manager(*args):
    if not core.LAUNCHD_ENABLED:
        raise HTTPException(
            status_code=501,
            detail="External LaunchAgent automation is unavailable in the App Store edition.",
        )

    command = (
        [sys.executable, str(LAUNCHD_MANAGER), *args]
        if LAUNCHD_MANAGER.suffix == ".py"
        else [str(LAUNCHD_MANAGER), *args]
    )
    result = subprocess.run(
        command,
        cwd=str(core.APP_DIR),
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout or "launchd manager failed").strip()
        raise HTTPException(status_code=500, detail=detail)
    return result.stdout.strip()

def launchd_jobs_payload():
    try:
        return json.loads(run_launchd_manager("list-json"))
    except json.JSONDecodeError as exc:
        raise HTTPException(status_code=500, detail=f"Invalid launchd manager JSON: {exc}")

def fetch_artwork_bytes(rating_key: int, width: int, height: int):
    plex = core.connect()
    try:
        item = plex.fetchItem(rating_key)
    except Exception as exc:
        raise HTTPException(status_code=404, detail=f"Media item {rating_key} was not found.") from exc

    thumb = getattr(item, "thumb", None)
    if not thumb:
        raise HTTPException(status_code=404, detail="No artwork is available for this media item.")

    source_url = plex.url(thumb, includeToken=True)
    image_url = plex.transcodeImage(
        source_url,
        height=height,
        width=width,
        imageFormat="jpeg",
    )

    try:
        result = requests.get(image_url, timeout=15)
        result.raise_for_status()
    except requests.RequestException as exc:
        raise HTTPException(status_code=502, detail="Plex artwork request failed.") from exc

    return result.content, result.headers.get("Content-Type", "image/jpeg")

@app.get("/api/v1/artwork/{rating_key}")
def artwork(
    rating_key: str,
    width: int = Query(default=240, ge=32, le=1200),
    height: int = Query(default=360, ge=32, le=1200),
):
    try:
        numeric_key = int(rating_key)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail="rating_key must be numeric.") from exc

    content, media_type = fetch_artwork_bytes(numeric_key, width, height)
    return Response(
        content=content,
        media_type=media_type,
        headers={"Cache-Control": "private, max-age=3600"},
    )

@app.get("/api/v1/ping")
def ping():
    return {
        "ok": True,
        "api_version": API_VERSION,
        "curator_version": getattr(core, "APP_VERSION", "unknown"),
        "time": datetime.now(timezone.utc).isoformat(),
    }

@app.get("/api/v1/config/plex")
def plex_config():
    return core.plex_config_status()

def _save_and_test_plex_config(request: PlexConfigRequest):
    try:
        payload = core.save_plex_config(request.url, token=request.token)
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

    try:
        plex = core.connect()
        payload.update({
            "connected": True,
            "server_name": plex.friendlyName,
            "server_version": plex.version,
            "error": None,
        })
    except (Exception, SystemExit) as exc:
        message = str(exc).strip() or exc.__class__.__name__
        lower = message.casefold()
        if "401" in lower or "unauthorized" in lower or "not authorized" in lower:
            message = "Plex rejected the token. Verify that you copied the X-Plex-Token value from the same Plex account that owns or can access this server."
        elif "timed out" in lower or "timeout" in lower:
            message = "Plex did not respond before the connection timed out. Verify the server IP/hostname, port 32400, and that Plex Media Server is running."
        elif "connection refused" in lower:
            message = "The Plex server refused the connection. Verify Plex Media Server is running and listening on port 32400."
        elif "name or service not known" in lower or "nodename nor servname" in lower:
            message = "The Plex server address could not be resolved. Check the IP address or hostname."
        payload.update({
            "connected": False,
            "server_name": None,
            "server_version": None,
            "error": message,
        })
    return payload

@app.put("/api/v1/setup/plex")
def plex_setup_bootstrap(request: PlexConfigRequest):
    # The API binds only to 127.0.0.1. This bootstrap route intentionally
    # avoids the internal mutation key so first-run setup cannot fail before
    # the app and backend have agreed on api.key state.
    return _save_and_test_plex_config(request)

@app.put("/api/v1/config/plex")
def plex_config_update(
    request: PlexConfigRequest,
    _authorized: bool = Depends(require_api_key),
):
    return _save_and_test_plex_config(request)

@app.get("/api/v1/status")
def status():
    core.ensure_config()
    stations = core.load_stations()
    enabled = 0
    for sid, raw in stations.items():
        try:
            if core.normalize_station(sid, raw)["enabled"]:
                enabled += 1
        except Exception:
            pass

    plex_status = {
        "connected": False,
        "server_name": None,
        "server_version": None,
        "libraries": [],
        "error": None,
    }
    try:
        plex = core.connect()
        plex_status.update({
            "connected": True,
            "server_name": plex.friendlyName,
            "server_version": plex.version,
            "libraries": [
                {"name": s.title, "type": s.type}
                for s in plex.library.sections()
            ],
        })
    except BaseException as exc:
        plex_status["error"] = str(exc)

    return {
        "api_version": API_VERSION,
        "curator_version": getattr(core, "APP_VERSION", "unknown"),
        "distribution": getattr(core, "DISTRIBUTION", "direct"),
        "plex": plex_status,
        "station_count": len(stations),
        "enabled_station_count": enabled,
        "paths": {
            "config_dir": str(core.CONFIG_DIR),
            "state_db": str(core.STATE_DB),
            "stations": str(core.STATIONS_FILE),
            "schedules": str(core.SCHEDULES_FILE),
            "backups": str(core.BACKUP_DIR),
            "logs": str(core.LOG_DIR),
        },
    }

@app.get("/api/v1/doctor")
def doctor():
    if getattr(core, "DISTRIBUTION", "direct") == "app-store":
        args = type(
            "DoctorArgs",
            (),
            {"json": True, "fix": False, "verbose": False},
        )()
        output = io.StringIO()
        try:
            with contextlib.redirect_stdout(output):
                core.cmd_doctor(args)
            return json.loads(output.getvalue())
        except BaseException as exc:
            return {
                "result": "ERROR",
                "return_code": 1,
                "stdout": output.getvalue(),
                "stderr": str(exc),
            }

    result = subprocess.run(
        [str(core.APP_DIR / "plex-curator"), "doctor", "--json"],
        cwd=str(core.APP_DIR),
        capture_output=True,
        text=True,
    )
    try:
        payload = json.loads(result.stdout)
    except Exception:
        payload = {
            "result": "ERROR",
            "return_code": result.returncode,
            "stdout": result.stdout,
            "stderr": result.stderr,
        }
    return payload

@app.get("/api/v1/stations")
def stations():
    raw = core.load_stations()
    return {
        "stations": [
            station_summary(sid, raw[sid])
            for sid in sorted(raw)
        ]
    }

@app.post("/api/v1/stations")
def station_create(
    request: StationCreateRequest,
    _authorized: bool = Depends(require_api_key),
):
    overrides = request.model_dump(exclude={"station_id"}, exclude_none=True)
    try:
        cfg = core.create_station_profile(request.station_id, overrides)
    except SystemExit as exc:
        status = 409 if "already exists" in str(exc) else 422
        raise HTTPException(status_code=status, detail=str(exc))
    return {
        "ok": True,
        "station": {"id": request.station_id, **cfg},
    }

@app.get("/api/v1/stations/{station_id}")
def station_detail(station_id: str):
    return station_summary(station_id, core.load_stations().get(station_id, {})) if station_id in core.load_stations() else station_or_404(station_id)

@app.post("/api/v1/stations/{station_id}/clone")
def station_clone(
    station_id: str,
    request: StationCloneRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        cfg = core.clone_station_profile(
            station_id,
            request.new_station_id,
            name=request.name,
            playlist=request.playlist,
            enabled=request.enabled,
        )
    except SystemExit as exc:
        message = str(exc)
        status = 404 if "Unknown source station" in message else (
            409 if "already exists" in message else 422
        )
        raise HTTPException(status_code=status, detail=message)
    return {
        "ok": True,
        "station": {"id": request.new_station_id, **cfg},
    }

@app.delete("/api/v1/stations/{station_id}")
def station_delete(
    station_id: str,
    _authorized: bool = Depends(require_api_key),
):
    try:
        result = core.delete_station_profile(station_id)
    except SystemExit as exc:
        raise HTTPException(status_code=404, detail=str(exc))
    return {
        "ok": True,
        **result,
    }

@app.put("/api/v1/stations/{station_id}")
def station_update(
    station_id: str,
    request: StationUpdateRequest,
    _authorized: bool = Depends(require_api_key),
):
    changes = request.model_dump(exclude_unset=True)
    return {
        "ok": True,
        "station": update_station_config(station_id, changes),
    }

@app.post("/api/v1/stations/{station_id}/preview")
def station_preview(station_id: str, request: PreviewRequest):
    _plex, cfg, items, shows, mode, _cursor_updates, runtime_blocks = build_station_payload(
        station_id, request.total
    )
    return {
        "station": {"id": station_id, **cfg},
        "show_count": len(shows),
        "seasonal_mode": mode,
        "item_count": len(items),
        "runtime_blocks": runtime_blocks,
        "items": [
            serialize_item(item, i)
            for i, item in enumerate(items, 1)
        ],
        "read_only": True,
    }

@app.get("/api/v1/stations/{station_id}/diff")
def station_diff(station_id: str, total: Optional[int] = Query(default=None, ge=1, le=1000)):
    plex, cfg, items, shows, mode, _cursor_updates, _runtime_blocks = build_station_payload(
        station_id, total
    )
    diff = playlist_diff_payload(plex, cfg, items)
    return {
        "station": {"id": station_id, **cfg},
        "show_count": len(shows),
        "seasonal_mode": mode,
        "diff": diff,
        "proposed_items": [
            serialize_item(item, i)
            for i, item in enumerate(items, 1)
        ],
        "read_only": True,
    }

@app.post("/api/v1/stations/{station_id}/refresh")
def station_refresh(
    station_id: str,
    request: RefreshRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex, cfg, items, shows, mode, cursor_updates, runtime_blocks = build_station_payload(
        station_id, request.total
    )
    if not cfg["enabled"] and not request.force:
        raise HTTPException(
            status_code=409,
            detail=f'Station "{station_id}" is disabled.',
        )
    if not items:
        raise HTTPException(status_code=409, detail="No station items were selected.")

    diff = playlist_diff_payload(plex, cfg, items)
    if request.dry_run:
        return {
            "ok": True,
            "dry_run": True,
            "station": {"id": station_id, **cfg},
            "diff": diff,
            "item_count": len(items),
            "runtime_blocks": runtime_blocks,
            "read_only": True,
        }

    try:
        core.replace_playlist_with_rollback(plex, cfg["playlist"], items)
        core.apply_cursor_updates(cursor_updates)
        for ep in items:
            core.remember_episode(ep, f"station:{station_id}")
        core.remember_build(f"station:{station_id}", cfg["playlist"], len(items))
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc))

    return {
        "ok": True,
        "dry_run": False,
        "station_id": station_id,
        "playlist": cfg["playlist"],
        "item_count": len(items),
        "runtime_blocks": runtime_blocks,
        "seasonal_mode": mode,
        "diff": diff,
    }

@app.post("/api/v1/stations/refresh-all")
def station_refresh_all(
    request: RefreshAllRequest,
    _authorized: bool = Depends(require_api_key),
):
    raw = core.load_stations()
    plex = core.connect()
    results = []

    for station_id in sorted(raw):
        cfg = core.normalize_station(station_id, raw[station_id])
        if not cfg["enabled"] and not request.include_disabled:
            continue
        try:
            items, shows, mode, cursor_updates, runtime_blocks = core.station_build_items(
                plex, station_id, cfg, None
            )
            diff = playlist_diff_payload(plex, cfg, items)
            if request.dry_run:
                results.append({
                    "station_id": station_id,
                    "ok": True,
                    "dry_run": True,
                    "item_count": len(items),
                    "runtime_blocks": runtime_blocks,
                    "diff": diff,
                })
                continue

            if not items:
                results.append({
                    "station_id": station_id,
                    "ok": False,
                    "error": "No items selected.",
                })
                continue

            core.replace_playlist_with_rollback(plex, cfg["playlist"], items)
            core.apply_cursor_updates(cursor_updates)
            for ep in items:
                core.remember_episode(ep, f"station:{station_id}")
            core.remember_build(f"station:{station_id}", cfg["playlist"], len(items))
            results.append({
                "station_id": station_id,
                "ok": True,
                "dry_run": False,
                "item_count": len(items),
                "runtime_blocks": runtime_blocks,
                "playlist": cfg["playlist"],
            })
        except Exception as exc:
            results.append({
                "station_id": station_id,
                "ok": False,
                "error": str(exc),
            })

    return {
        "ok": all(r.get("ok") for r in results) if results else True,
        "dry_run": request.dry_run,
        "results": results,
    }

def _iso_now():
    return datetime.now(timezone.utc).isoformat()

def _media_scan_job_payload(job):
    payload = {
        key: value
        for key, value in job.items()
        if not key.startswith("_")
    }
    started_mono = job.get("_started_monotonic")
    finished_mono = job.get("_finished_monotonic")
    if started_mono is not None:
        end = finished_mono if finished_mono is not None else time.monotonic()
        payload["elapsed_seconds"] = round(max(0.0, end - started_mono), 2)
    else:
        payload["elapsed_seconds"] = 0.0
    return payload

def _trim_media_scan_jobs():
    with _media_scan_jobs_lock:
        completed = [
            (job_id, job)
            for job_id, job in _media_scan_jobs.items()
            if job.get("status") in {"completed", "cancelled", "failed"}
        ]
        completed.sort(key=lambda pair: pair[1].get("updated_at") or "")
        while len(_media_scan_jobs) > MEDIA_SCAN_JOB_LIMIT and completed:
            job_id, _job = completed.pop(0)
            _media_scan_jobs.pop(job_id, None)
            _media_scan_cancel_events.pop(job_id, None)

def _run_media_scan_job(job_id, request_data):
    cancel_event = _media_scan_cancel_events[job_id]

    with _media_scan_jobs_lock:
        job = _media_scan_jobs[job_id]
        job["status"] = "running"
        job["phase"] = "discovering"
        job["started_at"] = _iso_now()
        job["updated_at"] = job["started_at"]
        job["_started_monotonic"] = time.monotonic()

    def progress(update):
        with _media_scan_jobs_lock:
            job = _media_scan_jobs.get(job_id)
            if not job:
                return
            phase = update.get("phase") or job.get("phase")
            current = int(update.get("current") or 0)
            total = update.get("total")
            job["phase"] = phase
            job["current"] = current
            job["total"] = int(total) if total is not None else None
            if phase == "discovering":
                job["discovered_count"] = current
            elif total is not None:
                job["processed_count"] = current
                job["total_count"] = int(total)
            job["excluded_count"] = int(update.get("excluded_count") or job.get("excluded_count") or 0)
            job["detail"] = update.get("detail")
            job["updated_at"] = _iso_now()

    try:
        plan = core.plan_media_organization(
            request_data["path"],
            destination=request_data.get("destination"),
            recursive=request_data.get("recursive", True),
            extract_review_frames=False,
            metadata_workers=8,
            exclude_patterns=request_data.get("exclude_patterns") or [],
            folder_mode=request_data.get("folder_mode") or "type",
            progress_callback=progress,
            cancel_check=cancel_event.is_set,
        )
        if cancel_event.is_set():
            raise core.MediaOrganizerCancelled()

        with _media_scan_jobs_lock:
            job = _media_scan_jobs[job_id]
            job["status"] = "completed"
            job["phase"] = "complete"
            job["current"] = plan["count"]
            job["total"] = plan["count"]
            job["processed_count"] = plan["count"]
            job["total_count"] = plan["count"]
            job["discovered_count"] = plan["total_found"]
            job["excluded_count"] = plan["excluded_count"]
            job["result"] = {**plan, "read_only": True}
            job["updated_at"] = _iso_now()
            job["_finished_monotonic"] = time.monotonic()
    except core.MediaOrganizerCancelled:
        with _media_scan_jobs_lock:
            job = _media_scan_jobs.get(job_id)
            if job:
                job["status"] = "cancelled"
                job["phase"] = "cancelled"
                job["cancel_requested"] = True
                job["updated_at"] = _iso_now()
                job["_finished_monotonic"] = time.monotonic()
    except Exception as exc:
        with _media_scan_jobs_lock:
            job = _media_scan_jobs.get(job_id)
            if job:
                job["status"] = "failed"
                job["phase"] = "failed"
                job["error"] = str(exc)
                job["updated_at"] = _iso_now()
                job["_finished_monotonic"] = time.monotonic()
    finally:
        _trim_media_scan_jobs()

def _media_scan_job_or_404(job_id):
    with _media_scan_jobs_lock:
        job = _media_scan_jobs.get(job_id)
        if not job:
            raise HTTPException(status_code=404, detail="Media Organizer scan job not found.")
        return _media_scan_job_payload(job)

@app.get("/api/v1/media-organizer/presets")
def media_organizer_presets():
    return {"presets": list(core.load_media_organizer_presets().values())}

@app.post("/api/v1/media-organizer/presets")
def media_organizer_preset_create(
    request: MediaOrganizerPresetRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        return {
            "ok": True,
            "preset": core.upsert_media_organizer_preset(
                name=request.name,
                description=request.description,
                exclude_patterns=request.exclude_patterns,
            ),
        }
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

@app.put("/api/v1/media-organizer/presets/{preset_id}")
def media_organizer_preset_update(
    preset_id: str,
    request: MediaOrganizerPresetRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        return {
            "ok": True,
            "preset": core.upsert_media_organizer_preset(
                name=request.name,
                description=request.description,
                exclude_patterns=request.exclude_patterns,
                preset_id=preset_id,
            ),
        }
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

@app.delete("/api/v1/media-organizer/presets/{preset_id}")
def media_organizer_preset_delete(
    preset_id: str,
    _authorized: bool = Depends(require_api_key),
):
    try:
        deleted = core.delete_media_organizer_preset(preset_id)
        return {"ok": True, "preset": deleted}
    except SystemExit as exc:
        raise HTTPException(status_code=404, detail=str(exc))

@app.post("/api/v1/media-organizer/scan-jobs")
def media_organizer_scan_job_start(request: MediaOrganizerScanJobRequest):
    _trim_media_scan_jobs()
    job_id = uuid.uuid4().hex
    created_at = _iso_now()
    job = {
        "id": job_id,
        "status": "queued",
        "phase": "queued",
        "current": 0,
        "total": None,
        "discovered_count": 0,
        "processed_count": 0,
        "total_count": None,
        "excluded_count": 0,
        "detail": None,
        "cancel_requested": False,
        "created_at": created_at,
        "started_at": None,
        "updated_at": created_at,
        "result": None,
        "error": None,
        "_started_monotonic": None,
        "_finished_monotonic": None,
    }
    cancel_event = threading.Event()
    with _media_scan_jobs_lock:
        _media_scan_jobs[job_id] = job
        _media_scan_cancel_events[job_id] = cancel_event

    thread = threading.Thread(
        target=_run_media_scan_job,
        args=(job_id, request.model_dump()),
        daemon=True,
        name=f"plex-curator-media-scan-{job_id[:8]}",
    )
    thread.start()
    return _media_scan_job_or_404(job_id)

@app.get("/api/v1/media-organizer/scan-jobs/{job_id}")
def media_organizer_scan_job_status(job_id: str):
    return _media_scan_job_or_404(job_id)

@app.post("/api/v1/media-organizer/scan-jobs/{job_id}/cancel")
def media_organizer_scan_job_cancel(
    job_id: str,
    _authorized: bool = Depends(require_api_key),
):
    with _media_scan_jobs_lock:
        job = _media_scan_jobs.get(job_id)
        event = _media_scan_cancel_events.get(job_id)
        if not job or not event:
            raise HTTPException(status_code=404, detail="Media Organizer scan job not found.")
        if job.get("status") in {"completed", "cancelled", "failed"}:
            return _media_scan_job_payload(job)
        event.set()
        job["cancel_requested"] = True
        job["status"] = "cancelling"
        job["updated_at"] = _iso_now()
        return _media_scan_job_payload(job)

class DuplicateScanRequest(BaseModel):
    path: str = Field(min_length=1, max_length=4096)
    recursive: bool = True


_duplicate_jobs = {}
_duplicate_lock = threading.Lock()


def _duplicate_job_snapshot(job):
    return {key: value for key, value in job.items() if key != "cancel_event"}


def _run_duplicate_job(job_id, path, recursive, event):
    from duplicate_scan import ScanCancelled, scan

    def progress(phase, current, total):
        with _duplicate_lock:
            job = _duplicate_jobs[job_id]
            job.update(phase=phase, current=current, total=total)
            if not event.is_set():
                job["status"] = "running"

    try:
        result = scan(path, recursive=recursive, ffprobe=core.find_media_tool("ffprobe"),
                      progress=progress, cancel_check=event.is_set)
        with _duplicate_lock:
            job = _duplicate_jobs[job_id]
            if event.is_set():
                job.update(status="cancelled", phase="cancelled")
            else:
                job.update(status="completed", phase="complete", result=result)
    except ScanCancelled:
        with _duplicate_lock:
            _duplicate_jobs[job_id].update(status="cancelled", phase="cancelled")
    except Exception as exc:
        with _duplicate_lock:
            _duplicate_jobs[job_id].update(status="failed", phase="failed", error=str(exc))


@app.post("/api/v1/media-organizer/duplicate-jobs")
def duplicate_job_start(request: DuplicateScanRequest, _authorized: bool = Depends(require_api_key)):
    with _duplicate_lock:
        if any(job["status"] in {"queued", "running", "cancelling"} for job in _duplicate_jobs.values()):
            raise HTTPException(status_code=409, detail="A duplicate scan is already active.")
        while len(_duplicate_jobs) >= 5:
            _duplicate_jobs.pop(next(iter(_duplicate_jobs)))
        job_id = uuid.uuid4().hex
        event = threading.Event()
        job = {
            "id": job_id,
            "status": "queued",
            "phase": "queued",
            "current": 0,
            "total": None,
            "result": None,
            "error": None,
            "cancel_event": event,
        }
        _duplicate_jobs[job_id] = job
        snapshot = _duplicate_job_snapshot(job)
    threading.Thread(target=_run_duplicate_job,
                     args=(job_id, request.path, request.recursive, event), daemon=True).start()
    return snapshot


@app.get("/api/v1/media-organizer/duplicate-jobs/{job_id}")
def duplicate_job_status(job_id: str, _authorized: bool = Depends(require_api_key)):
    with _duplicate_lock:
        job = _duplicate_jobs.get(job_id)
        if job is None:
            raise HTTPException(status_code=404, detail="Duplicate scan not found.")
        return _duplicate_job_snapshot(job)


@app.post("/api/v1/media-organizer/duplicate-jobs/{job_id}/cancel")
def duplicate_job_cancel(job_id: str, _authorized: bool = Depends(require_api_key)):
    with _duplicate_lock:
        job = _duplicate_jobs.get(job_id)
        if job is None:
            raise HTTPException(status_code=404, detail="Duplicate scan not found.")
        if job["status"] in {"queued", "running", "cancelling"}:
            job["cancel_event"].set()
            job["status"] = "cancelling"
        return _duplicate_job_snapshot(job)


@app.get("/api/v1/media-organizer/archive-import/status")
def archive_import_status():
    extractor = core.rar_extractor()
    return {
        "available": extractor is not None,
        "extractor": extractor["name"] if extractor else None,
        "path": extractor["path"] if extractor else None,
    }


@app.post("/api/v1/media-organizer/archive-import/preview")
def archive_import_preview(request: ArchiveImportRequest):
    try:
        return core.plan_rar_import(
            request.source,
            request.destination,
            recursive=request.recursive,
            media_only=request.media_only,
        )
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc


@app.post("/api/v1/media-organizer/archive-import/apply")
def archive_import_apply(
    request: ArchiveImportRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        return core.apply_rar_import(
            request.source,
            request.destination,
            recursive=request.recursive,
            media_only=request.media_only,
        )
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc


@app.post("/api/v1/media-organizer/scan")
def media_organizer_scan(request: MediaOrganizerRequest):
    try:
        plan = core.plan_media_organization(
            request.path,
            destination=request.destination,
            recursive=request.recursive,
            extract_review_frames=False,
            metadata_workers=8,
            exclude_patterns=request.exclude_patterns,
            folder_mode=request.folder_mode,
        )
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))
    return {**plan, "read_only": True}

@app.post("/api/v1/media-organizer/analyze")
def media_organizer_analyze(request: MediaOrganizerAnalyzeRequest):
    try:
        return core.analyze_media_organizer_file(
            request.source,
            destination=request.destination,
            folder_mode=request.folder_mode,
        )
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

@app.get("/api/v1/media-organizer/frame/{cache_key}/{frame_name}")
def media_organizer_frame(cache_key: str, frame_name: str):
    if not re.fullmatch(r"[a-f0-9]{24}", cache_key):
        raise HTTPException(status_code=404, detail="Unknown review frame.")
    if not re.fullmatch(r"frame-[1-5]\.jpg", frame_name):
        raise HTTPException(status_code=404, detail="Unknown review frame.")

    candidate = (core.REVIEW_FRAMES_DIR / cache_key / frame_name).resolve()
    root = core.REVIEW_FRAMES_DIR.resolve()
    try:
        candidate.relative_to(root)
    except ValueError:
        raise HTTPException(status_code=404, detail="Unknown review frame.")
    if not candidate.exists() or not candidate.is_file():
        raise HTTPException(status_code=404, detail="Review frame not found.")
    return FileResponse(candidate, media_type="image/jpeg")

def _normalized_media_path(value):
    try:
        text = os.fspath(value)
        if not text:
            return None
        return Path(os.path.abspath(os.path.normpath(os.path.expanduser(text))))
    except (OSError, TypeError, ValueError):
        return None


def _path_is_within_normalized(path, root):
    try:
        path.relative_to(root)
        return True
    except ValueError:
        return False


def _changed_media_paths(result):
    paths = set()
    for item in result.get("applied_items", []):
        for key in ("source", "target"):
            value = item.get(key)
            if value:
                paths.add(str(value))
    for item in result.get("deleted_excluded_items", []):
        value = item.get("source")
        if value:
            paths.add(str(value))
    return sorted(paths)


def refresh_plex_libraries(changed_paths=None):
    plex = core.connect()
    refreshed = []
    errors = []
    try:
        sections = list(plex.library.sections())
    except Exception as exc:
        return {
            "refreshed": refreshed,
            "errors": [str(exc)],
            "scope": "error",
        }

    selected_sections = sections
    scope = "all"
    if changed_paths is not None:
        normalized_changes = tuple(
            path for path in (_normalized_media_path(value) for value in changed_paths)
            if path is not None
        )
        matched = []
        mapping_uncertain = False

        for section in sections:
            try:
                locations = tuple(
                    path
                    for path in (
                        _normalized_media_path(value)
                        for value in (getattr(section, "locations", []) or [])
                    )
                    if path is not None
                )
            except Exception:
                mapping_uncertain = True
                break

            if not locations:
                mapping_uncertain = True
                break

            if any(
                _path_is_within_normalized(changed_path, location)
                for changed_path in normalized_changes
                for location in locations
            ):
                matched.append(section)

        if mapping_uncertain:
            selected_sections = sections
            scope = "all-fallback"
        else:
            selected_sections = matched
            scope = "targeted" if matched else "none"

    for section in selected_sections:
        try:
            section.update()
            refreshed.append(getattr(section, "title", "Library"))
        except Exception as exc:
            errors.append(f'{getattr(section, "title", "Library")}: {exc}')

    return {
        "refreshed": refreshed,
        "errors": errors,
        "scope": scope,
    }


@app.post("/api/v1/media-organizer/apply")
def media_organizer_apply(
    request: MediaOrganizerApplyRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        plan = core.plan_media_organization(
            request.path,
            destination=request.destination,
            recursive=request.recursive,
            overrides=[override.model_dump() for override in request.overrides],
            extract_review_frames=False,
            metadata_workers=8,
            exclude_patterns=request.exclude_patterns,
            folder_mode=request.folder_mode,
        )
        result = core.apply_media_organization(
            plan,
            include_low_confidence=request.include_low_confidence,
            delete_excluded=request.delete_excluded,
        )
        changed_count = (
            result.get("applied_count", 0)
            + result.get("deleted_excluded_count", 0)
        )
        if request.rescan_plex and changed_count > 0:
            refresh = refresh_plex_libraries(_changed_media_paths(result))
            result["plex_rescan_requested"] = True
            result["plex_libraries_refreshed"] = refresh["refreshed"]
            result["plex_rescan_errors"] = refresh["errors"]
            result["plex_rescan_scope"] = refresh["scope"]
        else:
            result["plex_rescan_requested"] = bool(request.rescan_plex)
            result["plex_libraries_refreshed"] = []
            result["plex_rescan_errors"] = []
            result["plex_rescan_scope"] = "none"
        return result
    except SystemExit as exc:
        raise HTTPException(status_code=422, detail=str(exc))

def _store_distribution() -> bool:
    return os.environ.get("PLEX_CURATOR_DISTRIBUTION", "").strip().lower() == "app-store"


def _format_wishlist_check_entry(prefix, entry):
    year = entry.get("requested_year")
    suffix = f" ({year})" if year else ""
    return f'{prefix} {entry["requested_title"]}{suffix}'


def _wishlist_check_output(wishlist):
    resolved = resolved_wishlist(wishlist)
    found = [entry for entry in resolved["entries"] if entry["found"]]
    missing = [entry for entry in resolved["entries"] if not entry["found"]]

    lines = ["Now in Plex:"]
    lines.extend(_format_wishlist_check_entry(" +", entry) for entry in found)
    if not found:
        lines.append("  none")

    lines.append("")
    lines.append("Still missing:")
    lines.extend(_format_wishlist_check_entry(" -", entry) for entry in missing)
    if not missing:
        lines.append("  none")
    return "\n".join(lines)


def _run_store_automation_job(job_name: str):
    job = STORE_AUTOMATION_JOBS.get(job_name)
    if not job:
        raise HTTPException(status_code=404, detail=f'Unknown Store automation job "{job_name}".')

    wishlist_id = job.get("wishlist_id")
    if wishlist_id:
        _data, wishlist = wishlist_or_404(wishlist_id)
        return _wishlist_check_output(wishlist)

    parser = core.build_parser()
    try:
        args = parser.parse_args(job["args"])
        with contextlib.redirect_stdout(io.StringIO()) as stdout:
            args.func(args)
        return stdout.getvalue().strip()
    except SystemExit as exc:
        code = exc.code if isinstance(exc.code, int) else 1
        if code != 0:
            raise HTTPException(
                status_code=500,
                detail=f'Store automation job "{job_name}" exited with code {code}.',
            ) from exc
        return ""


@app.get("/api/v1/store-automation")
def store_automation_jobs():
    if not _store_distribution():
        raise HTTPException(status_code=404, detail="Store automation is only available in the App Store distribution.")
    return {
        "jobs": [
            {
                "name": name,
                "description": job["description"],
                "calendar": job["calendar"],
            }
            for name, job in STORE_AUTOMATION_JOBS.items()
        ]
    }


@app.post("/api/v1/store-automation/{job_name}/run")
def store_automation_run(
    job_name: str,
    _authorized: bool = Depends(require_api_key),
):
    if not _store_distribution():
        raise HTTPException(status_code=404, detail="Store automation is only available in the App Store distribution.")
    output = _run_store_automation_job(job_name)
    return {"ok": True, "job_name": job_name, "output": output}


@app.get("/api/v1/automation")
def automation_jobs():
    if not core.LAUNCHD_ENABLED:
        return {"jobs": [], "available": False}
    return launchd_jobs_payload()

@app.post("/api/v1/automation/{job_name}/install")
def automation_install(
    job_name: str,
    _authorized: bool = Depends(require_api_key),
):
    payload = launchd_jobs_payload()
    known = {job["name"] for job in payload.get("jobs", [])}
    if job_name not in known:
        raise HTTPException(status_code=404, detail=f'Unknown automation job "{job_name}".')
    run_launchd_manager("install", job_name)
    return {"ok": True, "job": json.loads(run_launchd_manager("status-json", job_name))}

@app.post("/api/v1/automation/{job_name}/uninstall")
def automation_uninstall(
    job_name: str,
    _authorized: bool = Depends(require_api_key),
):
    if job_name == "api-server":
        raise HTTPException(
            status_code=409,
            detail="The API server cannot uninstall its own LaunchAgent. Use launchd-manager.py from Terminal.",
        )
    payload = launchd_jobs_payload()
    known = {job["name"] for job in payload.get("jobs", [])}
    if job_name not in known:
        raise HTTPException(status_code=404, detail=f'Unknown automation job "{job_name}".')
    run_launchd_manager("uninstall", job_name)
    return {"ok": True, "job": json.loads(run_launchd_manager("status-json", job_name))}

@app.post("/api/v1/automation/{job_name}/run-now")
def automation_run_now(
    job_name: str,
    _authorized: bool = Depends(require_api_key),
):
    payload = launchd_jobs_payload()
    known = {job["name"] for job in payload.get("jobs", [])}
    if job_name not in known:
        raise HTTPException(status_code=404, detail=f'Unknown automation job "{job_name}".')
    run_launchd_manager("run-now", job_name)
    return {"ok": True, "job": json.loads(run_launchd_manager("status-json", job_name))}

@app.get("/api/v1/schedules")
def schedules_list():
    schedules = core.load_schedules()
    return {
        "schedules": [
            schedule_summary(schedule_id, schedules[schedule_id])
            for schedule_id in sorted(schedules)
        ]
    }

@app.get("/api/v1/schedules/{schedule_id}")
def schedule_detail(schedule_id: str):
    return schedule_summary(schedule_id, schedule_or_404(schedule_id))

@app.put("/api/v1/schedules/{schedule_id}")
def schedule_update(
    schedule_id: str,
    request: ScheduleUpdateRequest,
    _authorized: bool = Depends(require_api_key),
):
    with core.edit_configuration():
        schedules = core.load_schedules()
        if schedule_id not in schedules:
            raise HTTPException(status_code=404, detail=f'Unknown schedule "{schedule_id}".')

        blocks = []
        for block in request.blocks:
            block_type = block.type.strip().casefold()
            if block_type not in {"cartoons", "movie"}:
                raise HTTPException(status_code=422, detail="Schedule block type must be cartoons or movie.")
            seasonal = block.seasonal.strip().casefold() if block.seasonal else None
            if seasonal and seasonal not in {"auto", "none", "halloween", "christmas"}:
                raise HTTPException(status_code=422, detail="Invalid seasonal setting.")
            payload = {
                "name": block.name.strip(),
                "type": block_type,
                "minutes": block.minutes,
            }
            if block.preset:
                payload["preset"] = block.preset.strip()
            if seasonal:
                payload["seasonal"] = seasonal
            blocks.append(payload)

        schedules[schedule_id] = {
            "description": request.description.strip(),
            "playlist": request.playlist.strip(),
            "blocks": blocks,
        }
        core.save_schedules(schedules)
        return {"ok": True, "schedule": schedule_summary(schedule_id, schedules[schedule_id])}

@app.post("/api/v1/schedules/{schedule_id}/preview")
def schedule_preview(schedule_id: str, request: ScheduleOptionsRequest):
    plex = core.connect()
    cfg, playlist, items, _cursor_updates, blocks = build_schedule_payload(
        plex, schedule_id, request
    )
    return {
        "schedule": schedule_summary(schedule_id, cfg),
        "playlist": playlist,
        "item_count": len(items),
        "blocks": blocks,
        "items": [serialize_item(item, i) for i, item in enumerate(items, 1)],
        "read_only": True,
    }

@app.post("/api/v1/schedules/{schedule_id}/build")
def schedule_build(
    schedule_id: str,
    request: ScheduleBuildRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    cfg, playlist_name, items, cursor_updates, blocks = build_schedule_payload(
        plex, schedule_id, request
    )
    if not items:
        raise HTTPException(status_code=409, detail="No schedule items were selected.")

    try:
        if request.replace:
            playlist = core.replace_playlist_with_rollback(plex, playlist_name, items)
        else:
            playlist = core.create_playlist(plex, playlist_name, items, replace=False)

        core.apply_cursor_updates(cursor_updates)
        for item in items:
            if getattr(item, "type", "") == "episode":
                core.remember_episode(item, f"schedule:{schedule_id}")
        core.remember_build(f"schedule:{schedule_id}", playlist.title, len(items))
    except SystemExit as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc

    return {
        "ok": True,
        "schedule": schedule_summary(schedule_id, cfg),
        "playlist": playlist.title,
        "item_count": len(items),
        "blocks": blocks,
    }

@app.post("/api/v1/movies/preview")
def movies_preview(request: MovieFilterRequest):
    plex = core.connect()
    items = select_movies(plex, request)
    return {
        "count": len(items),
        "items": [serialize_item(item, i) for i, item in enumerate(items, 1)],
        "read_only": True,
    }

@app.post("/api/v1/movies/playlist")
def movies_create_playlist(
    request: MoviePlaylistRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    items = select_movies(plex, request)
    if not items:
        raise HTTPException(status_code=409, detail="No movies matched the requested filters.")

    try:
        if request.replace:
            playlist = core.replace_playlist_with_rollback(plex, request.playlist, items)
        else:
            playlist = core.create_playlist(plex, request.playlist, items, replace=False)
    except SystemExit as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc

    return {
        "ok": True,
        "playlist": playlist.title,
        "item_count": len(items),
    }

def ensure_kids_scary_wishlist_file():
    core.CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    if KIDS_SCARY_WISHLIST.exists():
        return
    if KIDS_SCARY_WISHLIST_SEED.exists():
        KIDS_SCARY_WISHLIST.write_text(
            KIDS_SCARY_WISHLIST_SEED.read_text(encoding="utf-8"),
            encoding="utf-8",
        )
    else:
        KIDS_SCARY_WISHLIST.write_text("", encoding="utf-8")


def serialize_wishlist_entries(entries):
    lines = []
    for entry in entries:
        title = entry.title.strip()
        if not title:
            continue
        lines.append(f"{title} | {entry.year}" if entry.year else title)
    return "\n".join(lines) + ("\n" if lines else "")


def _wishlist_slug(value):
    slug = re.sub(r"[^a-z0-9]+", "-", str(value or "").strip().casefold()).strip("-")
    return slug or uuid.uuid4().hex[:12]


def _normalize_wishlist_entries(entries):
    normalized = []
    seen = set()
    for raw in entries or []:
        if hasattr(raw, "model_dump"):
            raw = raw.model_dump()
        title = str((raw or {}).get("title") or "").strip()
        if not title:
            continue
        year = (raw or {}).get("year")
        key = (title.casefold(), year)
        if key in seen:
            continue
        seen.add(key)
        normalized.append({"title": title, "year": year})
    return normalized


def _normalize_keywords(values):
    result = []
    seen = set()
    for raw in values or []:
        value = str(raw or "").strip()
        key = value.casefold()
        if not value or key in seen:
            continue
        seen.add(key)
        result.append(value)
    return result


def _default_kids_scary_wishlist():
    ensure_kids_scary_wishlist_file()
    entries = [
        {"title": title, "year": year}
        for title, year in core.parse_wishlist(KIDS_SCARY_WISHLIST)
    ]
    return {
        "id": "kids-scary",
        "name": "Kids Scary",
        "description": "Migrated from the original Kids Scary Wishlist.",
        "library": "Movies",
        "keywords": ["kids", "scary", "halloween"],
        "entries": _normalize_wishlist_entries(entries),
    }


def load_wishlists():
    core.CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    with _wishlists_lock:
        if not WISHLISTS_FILE.exists():
            data = {"version": 1, "wishlists": [_default_kids_scary_wishlist()]}
            save_wishlists(data)
            return data

    try:
        data = json.loads(WISHLISTS_FILE.read_text(encoding="utf-8"))
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Could not read wishlists: {exc}") from exc

    if not isinstance(data, dict) or not isinstance(data.get("wishlists"), list):
        raise HTTPException(status_code=500, detail="Wishlist configuration is malformed.")
    return data


def save_wishlists(data):
    core.CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    tmp = WISHLISTS_FILE.with_suffix(".tmp")
    try:
        tmp.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        tmp.replace(WISHLISTS_FILE)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Could not save wishlists: {exc}") from exc


def wishlist_or_404(wishlist_id):
    data = load_wishlists()
    for wishlist in data["wishlists"]:
        if wishlist.get("id") == wishlist_id:
            return data, wishlist
    raise HTTPException(status_code=404, detail=f'Unknown wishlist "{wishlist_id}".')


def _wishlist_definition_values(request):
    name = request.name.strip()
    library = request.library.strip()
    if not name:
        raise HTTPException(status_code=422, detail="Wishlist name cannot be blank.")
    if not library:
        raise HTTPException(status_code=422, detail="Wishlist library cannot be blank.")
    return {
        "name": name,
        "description": request.description.strip(),
        "library": library,
        "keywords": _normalize_keywords(request.keywords),
        "entries": _normalize_wishlist_entries(request.entries),
    }


def wishlist_summary(wishlist):
    return {
        "id": wishlist["id"],
        "name": wishlist.get("name", wishlist["id"]),
        "description": wishlist.get("description", ""),
        "library": wishlist.get("library", "Movies"),
        "keywords": wishlist.get("keywords", []),
        "entry_count": len(wishlist.get("entries", [])),
    }


def resolved_wishlist(wishlist):
    plex = core.connect()
    try:
        section = core.get_section(plex, wishlist.get("library", "Movies"))
    except SystemExit as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc

    entries = []
    found_count = 0
    missing_count = 0
    for raw in wishlist.get("entries", []):
        title = raw.get("title", "")
        year = raw.get("year")
        item = resolve_title_with_aliases(section, title, year)
        if item:
            found_count += 1
            entries.append({
                "requested_title": title,
                "requested_year": year,
                "found": True,
                "matched_title": getattr(item, "title", None),
                "item": serialize_item(item),
            })
        else:
            missing_count += 1
            entries.append({
                "requested_title": title,
                "requested_year": year,
                "found": False,
                "matched_title": None,
                "item": None,
            })

    return {
        **wishlist_summary(wishlist),
        "found_count": found_count,
        "missing_count": missing_count,
        "total_count": len(entries),
        "entries": entries,
    }


def matching_plex_playlists(wishlist, playlists=None):
    keywords = _normalize_keywords(wishlist.get("keywords", []))
    if not keywords:
        return []
    if playlists is None:
        playlists = list(core.connect().playlists())

    matches = []
    for playlist in playlists:
        title = str(getattr(playlist, "title", "") or "")
        folded = title.casefold()
        matched_keywords = [
            keyword
            for keyword in keywords
            if keyword.casefold() in folded
        ]
        if not matched_keywords:
            continue
        matches.append({
            "title": title,
            "item_count": getattr(playlist, "leafCount", None),
            "rating_key": str(getattr(playlist, "ratingKey", "") or ""),
            "matched_keywords": matched_keywords,
        })
    return sorted(matches, key=lambda item: item["title"].casefold())


def _wishlist_request_payload(request):
    name = request.name.strip()
    library = request.library.strip()
    if not name:
        raise HTTPException(status_code=422, detail="Wishlist name cannot be blank.")
    if not library:
        raise HTTPException(status_code=422, detail="Plex library cannot be blank.")
    return {
        "name": name,
        "description": request.description.strip(),
        "library": library,
        "keywords": _normalize_keywords(request.keywords),
        "entries": _normalize_wishlist_entries(request.entries),
    }


@app.get("/api/v1/wishlists")
def wishlists():
    data = load_wishlists()
    return {
        "wishlists": [
            wishlist_summary(item)
            for item in sorted(data["wishlists"], key=lambda item: item.get("name", "").casefold())
        ]
    }


@app.post("/api/v1/wishlists")
def create_wishlist(
    request: WishlistDefinitionRequest,
    _authorized: bool = Depends(require_api_key),
):
    payload = _wishlist_request_payload(request)
    with _wishlists_lock:
        data = load_wishlists()
        base = _wishlist_slug(payload["name"])
        wishlist_id = base
        suffix = 2
        existing = {item.get("id") for item in data["wishlists"]}
        while wishlist_id in existing:
            wishlist_id = f"{base}-{suffix}"
            suffix += 1

        wishlist = {"id": wishlist_id, **payload}
        data["wishlists"].append(wishlist)
        save_wishlists(data)
        return {"ok": True, "wishlist": wishlist_summary(wishlist)}


@app.get("/api/v1/wishlists/{wishlist_id}")
def get_wishlist(wishlist_id: str):
    _data, wishlist = wishlist_or_404(wishlist_id)
    return resolved_wishlist(wishlist)


@app.put("/api/v1/wishlists/{wishlist_id}")
def update_wishlist(
    wishlist_id: str,
    request: WishlistDefinitionRequest,
    _authorized: bool = Depends(require_api_key),
):
    payload = _wishlist_request_payload(request)
    with _wishlists_lock:
        data, wishlist = wishlist_or_404(wishlist_id)
        wishlist.update(payload)
        save_wishlists(data)
        return {"ok": True, "wishlist": wishlist_summary(wishlist)}


@app.delete("/api/v1/wishlists/{wishlist_id}")
def delete_wishlist(
    wishlist_id: str,
    _authorized: bool = Depends(require_api_key),
):
    with _wishlists_lock:
        data, _wishlist = wishlist_or_404(wishlist_id)
        data["wishlists"] = [item for item in data["wishlists"] if item.get("id") != wishlist_id]
        save_wishlists(data)
        return {"ok": True}


@app.get("/api/v1/wishlists/{wishlist_id}/playlist-matches")
def wishlist_playlist_matches(wishlist_id: str):
    _data, wishlist = wishlist_or_404(wishlist_id)
    matches = matching_plex_playlists(wishlist)
    return {"count": len(matches), "playlists": matches}


@app.post("/api/v1/wishlists/{wishlist_id}/import-playlists")
def import_wishlist_playlists(
    wishlist_id: str,
    request: WishlistImportRequest,
    _authorized: bool = Depends(require_api_key),
):
    _data, wishlist = wishlist_or_404(wishlist_id)
    plex = core.connect()
    playlists = list(plex.playlists())
    matches = matching_plex_playlists(wishlist, playlists=playlists)
    allowed = {item["title"] for item in matches}
    requested = set(request.playlist_names) if request.playlist_names else allowed
    selected = allowed & requested

    imported = []
    source_playlists = []
    existing = _normalize_wishlist_entries(wishlist.get("entries", []))
    seen = {(item["title"].casefold(), item.get("year")) for item in existing}

    for playlist in playlists:
        title = str(getattr(playlist, "title", "") or "")
        if title not in selected:
            continue
        source_playlists.append(title)
        try:
            items = list(playlist.items())
        except Exception:
            continue
        for item in items:
            item_title = str(getattr(item, "title", "") or "").strip()
            if not item_title:
                continue
            year = getattr(item, "year", None)
            key = (item_title.casefold(), year)
            if key in seen:
                continue
            seen.add(key)
            entry = {"title": item_title, "year": year}
            existing.append(entry)
            imported.append(entry)

    with _wishlists_lock:
        data, current = wishlist_or_404(wishlist_id)
        merged = _normalize_wishlist_entries(current.get("entries", []))
        merged_seen = {(item["title"].casefold(), item.get("year")) for item in merged}
        actually_imported = []
        for entry in imported:
            key = (entry["title"].casefold(), entry.get("year"))
            if key in merged_seen:
                continue
            merged_seen.add(key)
            merged.append(entry)
            actually_imported.append(entry)
        current["entries"] = merged
        save_wishlists(data)

    return {
        "ok": True,
        "imported_count": len(actually_imported),
        "playlist_count": len(source_playlists),
        "playlists": sorted(source_playlists, key=str.casefold),
        "entry_count": len(merged),
    }


# Legacy compatibility endpoints.
@app.get("/api/v1/wishlist/kids-scary")
def kids_scary_wishlist():
    _data, wishlist = wishlist_or_404("kids-scary")
    return resolved_wishlist(wishlist)


@app.put("/api/v1/wishlist/kids-scary")
def update_kids_scary_wishlist(
    request: WishlistUpdateRequest,
    _authorized: bool = Depends(require_api_key),
):
    with _wishlists_lock:
        data, wishlist = wishlist_or_404("kids-scary")
        wishlist["entries"] = _normalize_wishlist_entries(request.entries)
        save_wishlists(data)
        return {"ok": True, "count": len(wishlist["entries"])}


@app.get("/api/v1/playlists")
def playlists():
    plex = core.connect()
    result = []
    for playlist in sorted(plex.playlists(), key=lambda x: x.title.casefold()):
        result.append({
            "title": playlist.title,
            "item_count": getattr(playlist, "leafCount", None),
            "rating_key": str(getattr(playlist, "ratingKey", "") or ""),
            "playlist_type": getattr(playlist, "playlistType", None),
            "smart": bool(getattr(playlist, "smart", False)),
            "updated_at": (
                getattr(playlist, "updatedAt", None).isoformat()
                if getattr(playlist, "updatedAt", None)
                else None
            ),
        })
    return {"playlists": result}

def playlist_summary(playlist):
    updated = getattr(playlist, "updatedAt", None)
    return {
        "title": playlist.title,
        "item_count": getattr(playlist, "leafCount", None),
        "rating_key": str(getattr(playlist, "ratingKey", "") or ""),
        "playlist_type": getattr(playlist, "playlistType", None),
        "smart": bool(getattr(playlist, "smart", False)),
        "updated_at": updated.isoformat() if updated else None,
    }


def playlist_media_family(item):
    return {"movie": "video", "episode": "video", "clip": "video",
            "track": "audio", "photo": "photo"}.get(getattr(item, "type", None))


def resolve_playlist_media(plex, keys, expected=None):
    items = []
    family = expected
    for key in dict.fromkeys(keys):
        if key <= 0:
            raise HTTPException(status_code=422, detail="Invalid media key.")
        try:
            item = plex.fetchItem(key)
        except Exception as exc:
            raise HTTPException(status_code=422, detail=f"Media {key} could not be loaded.") from exc
        kind = playlist_media_family(item)
        if not kind or (family and family != kind):
            raise HTTPException(status_code=422, detail="Choose compatible media of one playlist type.")
        family = kind
        items.append(item)
    return items


@app.get("/api/v1/playlist/media-search")
def playlist_media_search(q: str = Query(min_length=1, max_length=120)):
    query = q.strip()
    if not query:
        raise HTTPException(status_code=422, detail="Enter a search term.")
    plex = core.connect()
    items = plex.search(query, limit=100)
    return {"items": [serialize_item(item) for item in items if playlist_media_family(item)]}


@app.post("/api/v1/playlist")
def playlist_create(request: PlaylistCreateRequest, _authorized: bool = Depends(require_api_key)):
    name = request.name.strip()
    if not name:
        raise HTTPException(status_code=422, detail="Enter a playlist name.")
    plex = core.connect()
    if core.find_playlist(plex, name):
        raise HTTPException(status_code=409, detail="A playlist with that name already exists.")
    items = resolve_playlist_media(plex, request.rating_keys)
    created = plex.createPlaylist(name, items=items)
    return {"ok": True, "playlist": playlist_summary(created)}


@app.post("/api/v1/playlist/add-items")
def playlist_add_items(request: PlaylistAddRequest, name: str = Query(min_length=1),
                       _authorized: bool = Depends(require_api_key)):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if getattr(playlist, "smart", False):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be edited manually.")
    items = resolve_playlist_media(plex, request.rating_keys, getattr(playlist, "playlistType", None))
    playlist.addItems(items)
    return {"ok": True, "title": playlist.title}


@app.put("/api/v1/playlist")
def playlist_rename(
    request: PlaylistRenameRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, request.current_name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if bool(getattr(playlist, "smart", False)):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be renamed safely by Plex Curator yet.")
    new_name = request.new_name.strip()
    if core.find_playlist(plex, new_name):
        raise HTTPException(status_code=409, detail=f'Playlist "{new_name}" already exists.')
    if not new_name:
        raise HTTPException(status_code=422, detail="Enter a playlist name.")
    try:
        playlist.editTitle(new_name)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    return {"ok": True, "playlist": playlist_summary(playlist)}

@app.delete("/api/v1/playlist")
def playlist_delete(
    name: str = Query(min_length=1),
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    try:
        playlist.delete()
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    return {"ok": True, "title": name}

@app.post("/api/v1/playlist/copy-selection")
def playlist_copy_selection(
    request: PlaylistSelectionCopyRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, request.current_name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    new_name = request.new_name.strip()
    if core.find_playlist(plex, new_name):
        raise HTTPException(status_code=409, detail=f'Playlist "{new_name}" already exists.')

    requested = set(request.playlist_item_ids)
    selected = [
        item for item in playlist.items()
        if getattr(item, "playlistItemID", None) in requested
    ]
    if not selected:
        raise HTTPException(status_code=422, detail="No selected playlist items were found.")

    missing = requested - {
        int(item.playlistItemID)
        for item in selected
        if getattr(item, "playlistItemID", None) is not None
    }
    if missing:
        raise HTTPException(
            status_code=404,
            detail=f"Playlist item IDs not found: {', '.join(map(str, sorted(missing)[:10]))}",
        )

    try:
        created = plex.createPlaylist(new_name, items=selected)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc

    return {
        "ok": True,
        "playlist": {
            "title": created.title,
            "item_count": len(selected),
            "rating_key": str(getattr(created, "ratingKey", "") or ""),
            "playlist_type": getattr(created, "playlistType", None),
            "smart": bool(getattr(created, "smart", False)),
            "updated_at": (
                getattr(created, "updatedAt", None).isoformat()
                if getattr(created, "updatedAt", None) else None
            ),
        },
    }


@app.post("/api/v1/playlist/copy")
def playlist_copy(
    request: PlaylistCopyRequest,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, request.current_name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    new_name = request.new_name.strip()
    if core.find_playlist(plex, new_name):
        raise HTTPException(status_code=409, detail=f'Playlist "{new_name}" already exists.')
    items = list(playlist.items())
    if not items:
        raise HTTPException(status_code=422, detail="Plex cannot create an empty copied playlist.")
    try:
        created = plex.createPlaylist(new_name, items=items)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    return {
        "ok": True,
        "playlist": {
            "title": created.title,
            "item_count": len(items),
            "rating_key": str(getattr(created, "ratingKey", "") or ""),
            "playlist_type": getattr(created, "playlistType", None),
            "smart": bool(getattr(created, "smart", False)),
            "updated_at": (
                getattr(created, "updatedAt", None).isoformat()
                if getattr(created, "updatedAt", None) else None
            ),
        },
    }


@app.delete("/api/v1/playlist/item")
def playlist_remove_item(
    name: str = Query(min_length=1),
    playlist_item_id: int = Query(gt=0),
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if bool(getattr(playlist, "smart", False)):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be edited item-by-item.")
    items = list(playlist.items())
    item = next(
        (value for value in items if getattr(value, "playlistItemID", None) == playlist_item_id),
        None,
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Playlist item not found.")
    try:
        key = f"{playlist.key}/items/{playlist_item_id}"
        playlist._server.query(key, method=playlist._server._session.delete)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    return {
        "ok": True,
        "title": playlist.title,
        "removed_count": 1,
        "item_count": max(0, len(items) - 1),
    }


def delete_playlist_entries(playlist, item_ids):
    for removed_count, item_id in enumerate(item_ids):
        try:
            key = f"{playlist.key}/items/{item_id}"
            playlist._server.query(key, method=playlist._server._session.delete)
        except Exception as exc:
            raise HTTPException(
                status_code=502,
                detail=(
                    f"Plex confirmed removal of {removed_count} of {len(item_ids)} entries "
                    f"before deletion of entry {item_id} failed. Reload the playlist before retrying."
                ),
            ) from exc


@app.delete("/api/v1/playlist/items")
def playlist_remove_items(
    name: str = Query(min_length=1),
    request: PlaylistItemsMutationRequest = ...,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if bool(getattr(playlist, "smart", False)):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be edited item-by-item.")

    items = list(playlist.items())
    available = {
        int(item.playlistItemID)
        for item in items
        if getattr(item, "playlistItemID", None) is not None
    }
    requested = list(dict.fromkeys(request.playlist_item_ids))
    missing = [value for value in requested if value not in available]
    if missing:
        raise HTTPException(
            status_code=404,
            detail=f"Playlist item IDs not found: {', '.join(map(str, missing[:10]))}",
        )

    delete_playlist_entries(playlist, requested)

    return {
        "ok": True,
        "title": playlist.title,
        "removed_count": len(requested),
        "item_count": max(0, len(items) - len(requested)),
    }


@app.post("/api/v1/playlist/item/move")
def playlist_move_item(
    name: str = Query(min_length=1),
    request: PlaylistItemMoveRequest = ...,
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if bool(getattr(playlist, "smart", False)):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be reordered.")

    items = list(playlist.items())
    index = next(
        (
            idx for idx, value in enumerate(items)
            if getattr(value, "playlistItemID", None) == request.playlist_item_id
        ),
        None,
    )
    if index is None:
        raise HTTPException(status_code=404, detail="Playlist item not found.")

    if request.direction == "up":
        if index == 0:
            return {"ok": True, "title": playlist.title, "moved": False}
        after = items[index - 2] if index >= 2 else None
    else:
        if index >= len(items) - 1:
            return {"ok": True, "title": playlist.title, "moved": False}
        after = items[index + 1]

    try:
        playlist.moveItem(items[index], after=after)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc

    return {"ok": True, "title": playlist.title, "moved": True}


@app.post("/api/v1/playlist/deduplicate")
def playlist_deduplicate(
    name: str = Query(min_length=1),
    _authorized: bool = Depends(require_api_key),
):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    if bool(getattr(playlist, "smart", False)):
        raise HTTPException(status_code=422, detail="Smart playlists cannot be deduplicated.")

    items = list(playlist.items())
    seen = set()
    duplicate_item_ids = []
    for item in items:
        rating_key = str(getattr(item, "ratingKey", "") or "")
        playlist_item_id = getattr(item, "playlistItemID", None)
        if not rating_key:
            continue
        if rating_key in seen:
            if playlist_item_id is None:
                raise HTTPException(
                    status_code=500,
                    detail=f'Playlist item ID missing for duplicate "{getattr(item, "title", rating_key)}".',
                )
            duplicate_item_ids.append(playlist_item_id)
        else:
            seen.add(rating_key)

    delete_playlist_entries(playlist, duplicate_item_ids)

    return {
        "ok": True,
        "title": playlist.title,
        "removed_count": len(duplicate_item_ids),
        "item_count": len(items) - len(duplicate_item_ids),
    }


@app.get("/api/v1/playlist")
def playlist_detail_query(name: str = Query(min_length=1)):
    plex = core.connect()
    playlist = core.find_playlist(plex, name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    items = list(playlist.items())
    return {
        "title": playlist.title,
        "rating_key": str(getattr(playlist, "ratingKey", "") or ""),
        "playlist_type": getattr(playlist, "playlistType", None),
        "smart": bool(getattr(playlist, "smart", False)),
        "item_count": len(items),
        "items": [serialize_item(item, i) for i, item in enumerate(items, 1)],
    }

@app.get("/api/v1/playlists/{playlist_name}")
def playlist_detail(playlist_name: str):
    plex = core.connect()
    playlist = core.find_playlist(plex, playlist_name)
    if not playlist:
        raise HTTPException(status_code=404, detail="Playlist not found.")
    items = list(playlist.items())
    return {
        "title": playlist.title,
        "item_count": len(items),
        "items": [
            serialize_item(item, i)
            for i, item in enumerate(items, 1)
        ],
    }

@app.get("/api/v1/history")
def history(
    station_id: Optional[str] = None,
    limit: int = Query(default=50, ge=1, le=1000),
):
    core.ensure_config()
    con = sqlite3.connect(core.STATE_DB)
    cur = con.cursor()
    if station_id:
        channel = f"station:{station_id}"
        cur.execute(
            """
            SELECT selected_at, show_title, season_number, episode_number,
                   episode_title, channel_name
            FROM episode_play_history
            WHERE channel_name = ?
            ORDER BY id DESC LIMIT ?
            """,
            (channel, limit),
        )
    else:
        cur.execute(
            """
            SELECT selected_at, show_title, season_number, episode_number,
                   episode_title, channel_name
            FROM episode_play_history
            ORDER BY id DESC LIMIT ?
            """,
            (limit,),
        )
    rows = cur.fetchall()
    con.close()
    return {
        "history": [
            {
                "selected_at": row[0],
                "show_title": row[1],
                "season_number": row[2],
                "episode_number": row[3],
                "episode_title": row[4],
                "channel_name": row[5],
            }
            for row in rows
        ]
    }

@app.get("/api/v1/build-history")
def build_history(limit: int = Query(default=20, ge=1, le=1000)):
    core.ensure_config()
    con = sqlite3.connect(core.STATE_DB)
    cur = con.cursor()
    cur.execute(
        """
        SELECT built_at, channel_name, playlist_name, item_count
        FROM build_history ORDER BY id DESC LIMIT ?
        """,
        (limit,),
    )
    rows = cur.fetchall()
    con.close()
    return {
        "builds": [
            {
                "built_at": row[0],
                "channel_name": row[1],
                "playlist_name": row[2],
                "item_count": row[3],
            }
            for row in rows
        ]
    }

@app.get("/api/v1/backups")
def backups(limit: int = Query(default=20, ge=1, le=200)):
    core.ensure_config()
    entries = []
    if core.BACKUP_DIR.exists():
        for path in sorted(
            [p for p in core.BACKUP_DIR.iterdir() if p.is_dir()],
            key=lambda p: p.name,
            reverse=True,
        )[:limit]:
            manifest = {}
            manifest_path = path / "manifest.json"
            if manifest_path.exists():
                try:
                    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
                except Exception:
                    pass
            entries.append({
                "name": path.name,
                "path": str(path),
                "manifest": manifest,
            })
    return {"backups": entries}

@app.post("/api/v1/backups")
def create_backup(
    request: BackupRequest,
    _authorized: bool = Depends(require_api_key),
):
    try:
        path = core.create_backup(request.reason)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc))
    return {
        "ok": True,
        "path": str(path),
        "name": path.name,
    }

@app.post("/api/v1/backups/{backup_name}/restore")
def restore_backup(
    backup_name: str,
    _authorized: bool = Depends(require_api_key),
):
    try:
        result = core.restore_backup(backup_name)
    except FileNotFoundError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    except (ValueError, RuntimeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    return {
        "ok": True,
        **result,
    }


@app.get("/api/v1/logs/{job}")
def logs(
    job: str,
    errors: bool = False,
    lines: int = Query(default=100, ge=1, le=5000),
):
    suffix = "err.log" if errors else "out.log"
    path = core.LOG_DIR / f"{job}.{suffix}"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Log file not found.")
    content = core.tail_lines(path, lines)
    return {
        "job": job,
        "errors": errors,
        "path": str(path),
        "lines": [line.rstrip("\n") for line in content],
    }

@app.get("/api/v1/security")
def security():
    ensure_api_key()
    return {
        "bind_address": "127.0.0.1",
        "network_exposure": False,
        "cors_enabled": False,
        "mutation_auth": "X-Plex-Curator-Key",
        "api_key_file": str(API_KEY_FILE),
    }


# Watch Party host controls are deliberately kept on the existing localhost API.
# The participant gateway must not be mounted here or receive the admin API key.
_watch_party_rooms = RoomRegistry()


def _resolve_watch_party_media(rating_key: int) -> WatchPartyMedia:
    try:
        plex = core.connect()
    except (Exception, SystemExit) as exc:
        raise HTTPException(status_code=503, detail="Plex connection unavailable.") from exc
    try:
        item = plex.fetchItem(rating_key)
    except Exception as exc:
        raise HTTPException(status_code=404, detail="Plex media could not be loaded.") from exc
    if getattr(item, "type", "") not in {"movie", "episode"}:
        raise HTTPException(status_code=422, detail="Select a Plex movie or episode.")
    try:
        return WatchPartyMedia(
            server_id=str(plex.machineIdentifier or ""),
            rating_key=int(item.ratingKey),
            title=str(item.title or ""),
            duration_ms=int(item.duration or 0),
        )
    except (AttributeError, TypeError, ValueError) as exc:
        raise HTTPException(status_code=422, detail="Media has no usable playback identity or duration.") from exc


def _watch_party_configuration_stamp():
    stat_result = core.CONFIG_FILE.stat()
    return (stat_result.st_dev, stat_result.st_ino, stat_result.st_size, stat_result.st_mtime_ns)


_watch_party_playback = PlaybackCoordinator(
    _watch_party_rooms,
    PlexCompanionDiscovery(lambda: core.connect(), _watch_party_configuration_stamp),
)
app.include_router(host_router(_watch_party_rooms, require_api_key, _resolve_watch_party_media, native_playback=True))
app.include_router(playback_router(_watch_party_playback, require_api_key))
app.router.add_event_handler("shutdown", _watch_party_playback.close)
