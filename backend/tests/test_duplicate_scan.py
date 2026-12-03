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
