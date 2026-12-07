from types import SimpleNamespace

import pytest

import plex_curator as core
import plex_curator_api as api


class FakeSession:
    delete = object()


class FakeServer:
    def __init__(self):
        self._session = FakeSession()
        self.deleted_keys = []

    def query(self, key, method=None):
        self.deleted_keys.append((key, method))


class FakePlaylist:
    def __init__(self, title="Test Playlist", items=None, smart=False):
        self.title = title
        self.key = "/playlists/99"
        self.smart = smart
        self.playlistType = "video"
        self.ratingKey = "99"
        self.updatedAt = None
        self._server = FakeServer()
        self._items = list(items or [])
        self.moves = []

    def items(self):
        return list(self._items)

    def moveItem(self, item, after=None):
        self.moves.append((item.playlistItemID, getattr(after, "playlistItemID", None)))
        return self


class FakePlex:
    def __init__(self):
        self.created = []

    def createPlaylist(self, name, items):
        created = FakePlaylist(title=name, items=items)
        created.ratingKey = "100"
        self.created.append((name, list(items)))
        return created


def media(rating_key, playlist_item_id, title):
    return SimpleNamespace(
        ratingKey=str(rating_key),
        playlistItemID=playlist_item_id,
        title=title,
    )


def test_playlist_remove_item_targets_exact_playlist_occurrence(monkeypatch):
    first = media(1, 11, "Episode")
    duplicate = media(1, 12, "Episode")
    playlist = FakePlaylist(items=[first, duplicate])
    plex = FakePlex()

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)

    result = api.playlist_remove_item(
        name="Test Playlist",
        playlist_item_id=12,
        _authorized=True,
    )

    assert result["ok"] is True
    assert result["removed_count"] == 1
    assert result["item_count"] == 1
    assert playlist._server.deleted_keys[0][0] == "/playlists/99/items/12"


def test_playlist_move_up_uses_previous_previous_item_as_anchor(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B"), media(3, 13, "C")]
    playlist = FakePlaylist(items=items)
    plex = FakePlex()

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)

    result = api.playlist_move_item(
        name="Test Playlist",
        request=api.PlaylistItemMoveRequest(playlist_item_id=13, direction="up"),
        _authorized=True,
    )

    assert result["moved"] is True
    assert playlist.moves == [(13, 11)]


def test_playlist_move_first_item_up_is_noop(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B")]
    playlist = FakePlaylist(items=items)
    plex = FakePlex()

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)

    result = api.playlist_move_item(
        name="Test Playlist",
        request=api.PlaylistItemMoveRequest(playlist_item_id=11, direction="up"),
        _authorized=True,
    )

    assert result["moved"] is False
    assert playlist.moves == []


def test_playlist_move_down_anchors_after_next_item(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B"), media(3, 13, "C")]
    playlist = FakePlaylist(items=items)
    plex = FakePlex()

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)

    result = api.playlist_move_item(
        name="Test Playlist",
        request=api.PlaylistItemMoveRequest(playlist_item_id=12, direction="down"),
        _authorized=True,
    )

    assert result["moved"] is True
    assert playlist.moves == [(12, 13)]


def test_playlist_copy_preserves_item_order(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B"), media(3, 13, "C")]
    source = FakePlaylist(items=items)
    plex = FakePlex()

    def find_playlist(_plex, name):
        if name == "Test Playlist":
            return source
        return None

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", find_playlist)

    result = api.playlist_copy(
        api.PlaylistCopyRequest(
            current_name="Test Playlist",
            new_name="Test Playlist Copy",
        ),
        _authorized=True,
    )

    assert result["ok"] is True
    assert result["playlist"]["title"] == "Test Playlist Copy"
    assert [item.playlistItemID for item in plex.created[0][1]] == [11, 12, 13]


def test_playlist_bulk_remove_targets_exact_ids(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B"), media(3, 13, "C")]
    playlist = FakePlaylist(items=items)
    plex = FakePlex()

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)

    result = api.playlist_remove_items(
        name="Test Playlist",
        request=api.PlaylistItemsMutationRequest(playlist_item_ids=[11, 13]),
        _authorized=True,
    )

    assert result["removed_count"] == 2
    assert result["item_count"] == 1
    assert [entry[0] for entry in playlist._server.deleted_keys] == [
        "/playlists/99/items/11",
        "/playlists/99/items/13",
    ]


@pytest.mark.parametrize("deduplicate", [False, True])
def test_playlist_reports_partial_removal(monkeypatch, deduplicate):
    playlist = FakePlaylist(items=[media(1, entry_id, "A") for entry_id in range(10, 14)])
    monkeypatch.setattr(core, "connect", FakePlex)
    monkeypatch.setattr(core, "find_playlist", lambda _plex, _name: playlist)
    attempted = []

    def delete(key, method):
        attempted.append(key)
        if key.endswith("/12"):
            raise OSError("Plex stopped responding")

    monkeypatch.setattr(playlist._server, "query", delete)
    with pytest.raises(api.HTTPException) as failure:
        if deduplicate:
            api.playlist_deduplicate(name=playlist.title, _authorized=True)
        else:
            api.playlist_remove_items(
                name=playlist.title,
                request=api.PlaylistItemsMutationRequest(playlist_item_ids=[11, 12, 13]),
                _authorized=True,
            )

    assert failure.value.status_code == 502
    assert "1 of 3" in failure.value.detail
    assert "entry 12" in failure.value.detail
    assert attempted == ["/playlists/99/items/11", "/playlists/99/items/12"]


def test_playlist_copy_selection_preserves_source_order(monkeypatch):
    items = [media(1, 11, "A"), media(2, 12, "B"), media(3, 13, "C")]
    source = FakePlaylist(items=items)
    plex = FakePlex()

    def find_playlist(_plex, name):
        if name == "Test Playlist":
            return source
        return None

    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", find_playlist)

    result = api.playlist_copy_selection(
        api.PlaylistSelectionCopyRequest(
            current_name="Test Playlist",
            new_name="Picked",
            playlist_item_ids=[13, 11],
        ),
        _authorized=True,
    )

    assert result["ok"] is True
    assert result["playlist"]["item_count"] == 2
    assert [item.playlistItemID for item in plex.created[0][1]] == [11, 13]


def test_create_playlist_preserves_selection_order(monkeypatch):
    plex = FakePlex()
    plex.fetchItem = lambda key: SimpleNamespace(ratingKey=key, type="movie")
    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda *_: None)
    result = api.playlist_create(api.PlaylistCreateRequest(name=" Movie Night ", rating_keys=[3, 1, 3]), True)
    assert result["ok"]
    assert plex.created[0][0] == "Movie Night"
    assert [item.ratingKey for item in plex.created[0][1]] == [3, 1]


def test_create_playlist_rejects_mixed_media(monkeypatch):
    import pytest
    from fastapi import HTTPException
    plex = FakePlex()
    plex.fetchItem = lambda key: SimpleNamespace(type="movie" if key == 1 else "track")
    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda *_: None)
    with pytest.raises(HTTPException) as exc:
        api.playlist_create(api.PlaylistCreateRequest(name="Mixed", rating_keys=[1, 2]), True)
    assert exc.value.status_code == 422
    assert not plex.created


def test_add_playlist_items_rejects_smart_playlist(monkeypatch):
    import pytest
    from fastapi import HTTPException
    monkeypatch.setattr(core, "connect", lambda: FakePlex())
    monkeypatch.setattr(core, "find_playlist", lambda *_: FakePlaylist(smart=True))
    with pytest.raises(HTTPException) as exc:
        api.playlist_add_items(api.PlaylistAddRequest(rating_keys=[1]), "Smart", True)
    assert exc.value.status_code == 422


def test_rename_preserves_existing_playlist_identity(monkeypatch):
    playlist = FakePlaylist()
    playlist.editTitle = lambda title: setattr(playlist, "title", title)
    plex = FakePlex()
    monkeypatch.setattr(core, "connect", lambda: plex)
    monkeypatch.setattr(core, "find_playlist", lambda _, name: playlist if name == "Test Playlist" else None)
    result = api.playlist_rename(api.PlaylistRenameRequest(current_name="Test Playlist", new_name="Renamed"), True)
    assert result["playlist"]["rating_key"] == "99"
    assert result["playlist"]["title"] == "Renamed"
    assert not plex.created
