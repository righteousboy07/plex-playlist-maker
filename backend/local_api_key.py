"""Safely create and read the localhost administration secret on macOS/Linux."""
from __future__ import annotations

import os
import secrets
import stat
import tempfile
from pathlib import Path


def _read_key(path: Path) -> str:
    flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
    with os.fdopen(os.open(path, flags), "rb") as record:
        info = os.fstat(record.fileno())
        if not stat.S_ISREG(info.st_mode):
            raise OSError("API key is not a regular file.")
        if stat.S_IMODE(info.st_mode) != 0o600:
            os.fchmod(record.fileno(), 0o600)
        value = record.read(1025)
    if len(value) > 1024:
        raise ValueError("Invalid API key file.")
    key = value.decode("ascii").strip()
    if not key or any(c.isspace() for c in key):
        raise ValueError("Invalid API key file.")
    return key


def read_or_create_api_key(path: Path) -> str:
    try:
        return _read_key(path)
    except FileNotFoundError:
        # Write privately, then publish atomically without replacing an
        # existing key. Concurrent API processes therefore agree on one key.
        fd, tmp = tempfile.mkstemp(prefix=".api-key-", dir=path.parent)
        try:
            with os.fdopen(fd, "w", encoding="ascii") as record:
                record.write(secrets.token_urlsafe(32) + "\n")
                record.flush()
                os.fsync(record.fileno())
            try:
                os.link(tmp, path, follow_symlinks=False)
            except FileExistsError:
                pass
        finally:
            os.unlink(tmp)
        return _read_key(path)


def key_matches(provided: str | None, expected: str) -> bool:
    # Comparing encoded bytes makes non-ASCII request headers a clean
    # authorization failure rather than a TypeError/500 response.
    if not provided or not expected or len(provided) > 1024:
        return False
    return secrets.compare_digest(provided.encode("utf-8"), expected.encode("utf-8"))
