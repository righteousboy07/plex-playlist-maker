"""Read-only duplicate and version candidate discovery."""
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
from collections import defaultdict

EXTENSIONS = {".mkv", ".mp4", ".m4v", ".avi", ".mov", ".ts", ".wmv", ".mpg", ".mpeg", ".webm", ".vob", ".m2ts"}
YEAR = re.compile(r"\b(?:19|20)\d{2}\b")
EPISODE = re.compile(r"\bs\d{1,2}e\d{1,3}(?:e\d{1,3})*\b", re.I)
EDITION = re.compile(r"\b(?:extended|theatrical|director.?s.cut|unrated|remastered|special.edition|criterion|imax|3d|uncut|alternate|dubbed)\b", re.I)
RELEASE = re.compile(r"\b(?:2160p|1080p|720p|480p|576p|4k|uhd|bluray|blu.ray|web.dl|webrip|hdtv|dvdrip|x264|x265|h264|h265|hevc|av1)\b", re.I)


def signature(path):
    stat = os.lstat(path)
    return (stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns)


def identity(path):
    name = re.sub(r"[._]+", " ", path.stem).casefold()
    if EDITION.search(name):
        return None
    episode = EPISODE.search(name)
    if episode:
        title = name[:episode.start()].strip(" -")
        return ("episode", title, episode.group()) if title else None
    year = YEAR.search(name)
    if year:
        title = name[:year.start()].strip(" -")
        return ("movie", title, year.group()) if title else None
    return None


class ScanCancelled(Exception):
    pass


def check_cancel(cancel_check):
    if cancel_check and cancel_check():
        raise ScanCancelled()


def digest(path, expected, cancel_check=None):
    h = hashlib.sha256()
    # O_NOFOLLOW prevents following a replacement symlink at open time.
    fd = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0))
    with os.fdopen(fd, "rb") as handle:
        st = os.fstat(handle.fileno())
        if (st.st_dev, st.st_ino, st.st_size, st.st_mtime_ns, st.st_ctime_ns) != expected:
            raise OSError("File changed before hashing")
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            check_cancel(cancel_check)
            h.update(block)
    if signature(path) != expected:
        raise OSError("File changed during hashing")
    return h.hexdigest()


def probe(path, ffprobe):
    if not ffprobe:
        return None
    try:
        run = subprocess.run([ffprobe, "-v", "error", "-show_streams", "-show_format", "-of", "json", str(path)],
                             capture_output=True, text=True, timeout=20, check=True)
        data = json.loads(run.stdout)
        video = next(s for s in data["streams"] if s.get("codec_type") == "video" and not s.get("disposition", {}).get("attached_pic"))
        audio = [s for s in data["streams"] if s.get("codec_type") == "audio"]
        duration = float(data["format"]["duration"])
        if not math.isfinite(duration) or duration <= 0:
            return None
        return {"width": int(video["width"]), "height": int(video["height"]),
                "codec": video.get("codec_name"), "hdr": video.get("color_transfer") in {"smpte2084", "arib-std-b67"},
                "audio_channels": max((int(s.get("channels", 0)) for s in audio), default=0),
                "audio_languages": sorted({s.get("tags", {}).get("language", "unknown") for s in audio}),
                "duration": duration}
    except (OSError, ValueError, TypeError, KeyError, StopIteration, subprocess.SubprocessError):
        return None


def scan(folder, recursive=True, ffprobe=None, progress=None, cancel_check=None):
    def report(phase, current, total=None):
        check_cancel(cancel_check)
        if progress:
            progress(phase, current, total)

    report("discovering", 0)
    root = Path(folder).expanduser().resolve(strict=True)
    if not root.is_dir():
        raise ValueError("Select a directory")
    entries, errors = [], []
    def walk_error(exc):
        errors.append({"path": str(exc.filename or root), "error": str(exc)})

    for directory, dirs, names in os.walk(root, followlinks=False, onerror=walk_error):
        dirs[:] = sorted(d for d in dirs if not d.startswith(".") and not (Path(directory) / d).is_symlink()) if recursive else []
        check_cancel(cancel_check)
        for name in sorted(names):
            check_cancel(cancel_check)
            path = Path(directory) / name
            if name.startswith(".") or path.suffix.casefold() not in EXTENSIONS or path.is_symlink() or not path.is_file():
                continue
            try:
                sig = signature(path)
                entries.append({"path": str(path), "bytes": sig[2], "signature": list(sig)})
                report("discovering", len(entries))
            except OSError as exc:
                errors.append({"path": str(path), "error": str(exc)})
    sizes, titles = defaultdict(list), defaultdict(list)
    for item in entries:
        check_cancel(cancel_check)
        sizes[item["bytes"]].append(item)
        key = identity(Path(item["path"]))
        if key:
            titles[key].append(item)
    groups = []
    hash_total = sum(len(v) for k, v in sizes.items() if k and len(v) > 1)
    hashed = 0
    report("hashing", 0, hash_total)
    for size, items in sizes.items():
        if len(items) < 2 or not size:
            continue
        hashes = defaultdict(list)
        for item in items:
            try:
                hashes[digest(Path(item["path"]), tuple(item["signature"]), cancel_check)].append(item)
            except OSError as exc:
                errors.append({"path": item["path"], "error": str(exc)})
            hashed += 1
            report("hashing", hashed, hash_total)
        for sha, matches in hashes.items():
            if len(matches) > 1:
                # Hard links occupy the same underlying storage, not extra copies.
                unique = {(x["signature"][0], x["signature"][1]) for x in matches}
                groups.append({"kind": "exact", "sha256": sha, "files": matches,
                               "potential_bytes": size * (len(unique) - 1)})
    probe_total = sum(len(v) for v in titles.values() if len(v) > 1)
    probed = 0
    report("comparing", 0, probe_total)
    for key, items in titles.items():
        if len(items) < 2:
            continue
        for item in items:
            check_cancel(cancel_check)
            item["quality"] = probe(Path(item["path"]), ffprobe)
            probed += 1
            report("comparing", probed, probe_total)
        # A recommendation is deliberately withheld for missing metadata,
        # differing durations, HDR or audio language sets.
        ranked = sorted(items, key=lambda x: ((x.get("quality") or {}).get("height", 0), (x.get("quality") or {}).get("width", 0)), reverse=True)
        qualities = [x.get("quality") for x in ranked]
        preferred = None
        if all(qualities):
            best = qualities[0]
            if all(abs(q["duration"] - best["duration"]) <= 3 and q["hdr"] == best["hdr"]
                   and q["audio_languages"] == best["audio_languages"] and q["audio_channels"] <= best["audio_channels"]
                   for q in qualities) and best["height"] > min(q["height"] for q in qualities):
                preferred = ranked[0]["path"]
        groups.append({"kind": "possible_version", "identity": list(key), "files": ranked,
                       "suggested_keep": preferred, "reason": "Resolution comparison only; verify editions, audio and subtitles before removal."})
    check_cancel(cancel_check)
    return {"root": str(root), "scanned": len(entries), "ffprobe_available": bool(ffprobe),
            "groups": groups, "errors": errors}
