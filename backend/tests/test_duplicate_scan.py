from duplicate_scan import scan, identity
from pathlib import Path

def test_exact_duplicates(tmp_path):
    (tmp_path / "Movie (2020).mkv").write_bytes(b"same content")
    (tmp_path / "copy.mp4").write_bytes(b"same content")
    (tmp_path / "other.mkv").write_bytes(b"other bytes!")
    result = scan(tmp_path)
    groups = [g for g in result["groups"] if g["kind"] == "exact"]
    assert len(groups) == 1
    assert groups[0]["potential_bytes"] == len(b"same content")

def test_versions_without_probe_are_review_only(tmp_path):
    (tmp_path / "Movie 2020 720p.mkv").write_bytes(b"one")
    (tmp_path / "Movie 2020 1080p.mkv").write_bytes(b"two!")
    result = scan(tmp_path)
    group = next(g for g in result["groups"] if g["kind"] == "possible_version")
    assert group["suggested_keep"] is None

def test_alternate_edition_protected():
    assert identity(Path("Movie 2020 Extended.mkv")) is None
    assert identity(Path("Show.S01E02.1080p.mkv")) != identity(Path("Show.S01E03.1080p.mkv"))

def test_nonrecursive_and_symlink(tmp_path):
    (tmp_path / "one.mkv").write_bytes(b"one")
    (tmp_path / "link.mkv").symlink_to(tmp_path / "one.mkv")
    sub = tmp_path / "sub"
    sub.mkdir()
    (sub / "copy.mkv").write_bytes(b"one")
    assert scan(tmp_path, recursive=False)["scanned"] == 1
    assert scan(tmp_path)["scanned"] == 2


def test_scan_reports_discovery_hashing_and_comparison(tmp_path):
    (tmp_path / "Film 2020 720p.mkv").write_bytes(b"content")
    (tmp_path / "Film 2020 1080p.mkv").write_bytes(b"content")
    updates = []
    result = scan(tmp_path, progress=lambda *args: updates.append(args))
    assert result["scanned"] == 2
    assert ("discovering", 2, None) in updates
    assert ("hashing", 2, 2) in updates
    assert ("comparing", 2, 2) in updates
    assert len(result["groups"]) == 2


def test_cancel_during_hashing(tmp_path):
    import pytest
    from duplicate_scan import ScanCancelled

    (tmp_path / "a.mkv").write_bytes(b"duplicate")
    (tmp_path / "b.mkv").write_bytes(b"duplicate")
    cancelled = False

    def progress(phase, current, total):
        nonlocal cancelled
        if phase == "hashing":
            cancelled = True

    with pytest.raises(ScanCancelled):
        scan(tmp_path, progress=progress, cancel_check=lambda: cancelled)
    assert (tmp_path / "a.mkv").read_bytes() == b"duplicate"
    assert (tmp_path / "b.mkv").read_bytes() == b"duplicate"


def test_invalid_probe_duration(monkeypatch, tmp_path):
    from types import SimpleNamespace
    import json
    import duplicate_scan

    output = json.dumps({"streams": [{"codec_type": "video", "width": 1920, "height": 1080}],
                         "format": {"duration": "NaN"}})
    monkeypatch.setattr(duplicate_scan.subprocess, "run", lambda *a, **kw: SimpleNamespace(stdout=output))
    assert duplicate_scan.probe(tmp_path / "movie.mkv", "ffprobe") is None
