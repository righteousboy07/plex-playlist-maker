# Watch Party — phase 1

## Status

Experimental local host room clock. The Mac app can create a room from a real
Plex movie or episode, inspect its authoritative clock, seek/pause/resume/end
the clock, and remove ended rooms. **No media playback, remote guest joining,
or TV client integration is enabled by this phase.** The room clock is not a
claim that any device has played the media.

The existing admin API remains loopback-only. Every Watch Party route,
including GETs, requires the existing local X-Plex-Curator-Key. No new network
ports, Plex tokens, account credentials or guest secrets are exposed.

The coordinator stores bounded, temporary rooms in memory (32 rooms, 16
participants per room, 12-hour lifetimes). Restarting the API ends those
sessions. Scheduled parties, persistent room history and multi-worker support
are deferred. Current host-only room screens intentionally label clock controls
as such. No new subscriptions or hosted infrastructure are required by this phase.

## Host API (localhost)

Use the configured Direct or Store API port; do not forward it to the internet.

- GET /api/v1/watch-party/capabilities — truthful implemented capability flags
- GET /api/v1/watch-party/rooms — list room snapshots
- POST /api/v1/watch-party/rooms — create with name and numeric rating_key
- GET /api/v1/watch-party/rooms/{id} — snapshot
- POST /api/v1/watch-party/rooms/{id}/commands — action, expected_revision and
  position_ms for seek only; actions play, pause, seek, end
- DELETE /api/v1/watch-party/rooms/{id} — remove an ended room

A stale expected_revision returns 409. The room snapshot includes media identity
(server ID + rating key), a state, position_ms, server_time_ms, and revision.
Milliseconds are used throughout. The authoritative coordinator uses a monotonic
clock; clients should estimate latency using their own monotonic clock and the
snapshot timestamp, not assume wall clocks match. Never extrapolate a paused or
ended room.

The internal registry can admit a **verified** principal/device pair, track
readiness, and support late joins/reconnects. These operations intentionally have
no participant HTTP endpoints yet: a gateway must first authenticate the
participant's Plex account, verify that exact media is accessible with that
identity, and bind devices to their authenticated sessions. A room identifier,
device ID or invitation alone is not authorization. Account/profile sharing
does not confer admin privileges.

## Apple TV is a release requirement

Two paths must be tested on a real Apple TV (local and remote).

1. **Existing Plex app**: Plex announced its native Watch Together restoration
   for Apple TV beginning at app version 2026.24.0 on Dec 15, 2026.
   Investigate supported APIs for creating/joining a native session from
   Curator. Do not assume availability of cross-device Plex Companion control,
   native group session API or an arbitrary app deep link. If unsupported,
   offer explicit native handoff only where verified; label the limitations.
2. **Dedicated tvOS participant app**: If native integration cannot implement
   the desired synchronization, use a SwiftUI tvOS target with native AVKit /
   AVPlayerViewController and a platform-neutral room transport over TLS.
   Confirm Plex authorized direct play and transcode delivery, codecs, HDR,
   subtitles, audio tracks, and remote playback entitlements first. The Apple
   TV target should join without installing the Mac admin app. Use Plex
   sign-in/device flow and TV-friendly pairing; pairing must not expose the
   server owner's token or API key. A production client should use verified
   per-user playback authorization and short-lived device sessions.

Acceptance gates:

- An authorized shared Plex user and a managed profile can join from tvOS.
- Two devices signed in to the same authorized identity can join separately.
- Room host starts/pauses/seeks; all supported players converge within an
  initial engineering target of 1 second after stabilization.
- A late joiner catches up; buffering, network loss, sleep, and reconnect are
  tested. Stale revisions never rewind the room.
- Apple TV remote navigation, focus, subtitle/audio selection and exit work.
- An unauthorized user/profile cannot discover media, join, watch or control.
- Remote rooms respect Plex subscriptions, library permissions, content ratings
  and bandwidth/transcode limits. No entitlement bypass.
- Test Mac, iOS/iPadOS, web and tvOS together; verify actual playback, not just
  room-state changes. No claim of Apple TV support before physical-device tests.

## Next implementation gates

- Separate TLS-protected participant service with Plex identity/access checks,
  per-device scoped sessions, expiring invitations, revocation, rate limits,
  and real-time state transport. Never expose the existing localhost admin API.
- Validate native Plex integration; if unavailable, prototype player adapters
  and a dedicated tvOS target.
- Add session synchronization (drift, buffering, clock offset, reconnect),
  user-facing lobby and ready gating, scheduling, and capacity monitoring.
- Test CI on both Mac distributions and packaging; validate physical Apple TV.
  Do not publish a production release until the authentication and playback
  tests pass.

Reference: [Plex's Watch Together announcement](https://forums.plex.tv/t/watch-together-is-back-what-else-did-we-ship-in-2026/947326),
[Apple AVPlayerViewController](https://developer.apple.com/documentation/avkit/avplayerviewcontroller),
[Apple URLSessionWebSocketTask](https://developer.apple.com/documentation/foundation/urlsessionwebsockettask),
[Plex remote playback requirements](https://support.plex.tv/articles/requirements-for-remote-playback-of-personal-media/).
