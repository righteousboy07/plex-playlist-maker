# Watch Party — phase 2: local synced playback beta

## What works in the implementation

The Mac host can create a room from a real Plex movie or episode, discover
compatible Plex Companion players, and link opted-in devices that are already
playing or paused on the exact selected media. The coordinator uses Plex Server
proxied timeline/playback commands to start/resume, pause and seek those
players, automatically correct drift and bring late joiners up to the room
position. The interface reports actual player timeline samples and sync
status. **Physical device compatibility is unverified.** Tests use a simulated
Plex endpoint, not live Plex devices.

### How to test with real players

1. Install the matching experimental Mac app and backend after CI builds pass.
2. Create a Watch Party room by selecting a Plex movie or episode.
3. On each participant's device, sign in to Plex as that user, open the same
   movie/episode from this server and start or pause it. Do not share the
   administrator's Plex token.
4. In the host's room, choose **Find compatible players**. Confirm each
   viewer's agreement, then **Link** the player. The player must advertise
   timeline and playback capabilities and return a video timeline matching
   both the Plex server identity and rating key.
5. Choose **Play together**, **Pause together**, or **Seek together**.
   The room clock drives real commands on linked clients. Inspect device
   status and drift; "Synchronizing" means a command was sent, not verified.
6. Unlink any device to return control to its viewer. Ending a room releases
   control without stopping the movie. An in-flight command can still finish
   during unlinking; the coordinator waits for its bounded worker where
   possible and does not reassign a player while that worker is alive.

If the Apple TV or other Plex player does not appear, or cannot report the
matching timeline via its server, the current adapter cannot control it.
Do not expose the admin API to work around this limitation. Keep that viewer
on the native Plex experience pending an approved adapter or dedicated client.

## Synchronization strategy

- Monotonic authoritative room clock; optimistic revision checks reject stale
  host commands. Each linked player has one bounded synchronization worker.
- Poll fresh client timeline through Plex server every 2 seconds after the
  previous request finishes; a single request has a 4-second timeout. Use
  position from the actual player and approximately half of measured request
  round-trip time to estimate its current position while playing.
- Send at most one correction per cycle: pause a playing device if the room is
  paused/lobby, otherwise seek when the reported absolute drift exceeds 1.5s,
  then resume a paused device once sufficiently aligned. Five-second seek
  cooldown prevents a runaway correction loop; a new host revision can bypass
  the cooldown. This is an initial target, not a measured accuracy guarantee.
- Buffering does not trigger seek/play commands until a usable playing/paused
  timeline is returned. The group clock continues; a recovering player catches
  up. Failed requests retry up to three times then require relinking.
- Fresh timeline must match room server and media key. If a queue ID was
  reported at admission, it must still match; wrong/missing/ambiguous active
  media releases the device without a playback command. No automatic launch,
  remote stop, or changes to unrelated sessions.
- A room can contain separate device sessions for the same authorized Plex
  account. A physical client identifier cannot be actively controlled by two
  rooms. Initial beta caps active linked players at eight across the service.
- No playback commands are sent unless the local administrator explicitly
  links that device with viewer consent. This is not an automated proof of
  consent; read the room prompt and obtain permission before linking.
- Polling/dispatch continues even when the Mac window is closed; room end,
  expiration, unlink, or API shutdown releases control.

## Security and deployment

The existing admin API remains loopback-only (Direct or Store port). Every
Watch Party route, including reads, requires the local X-Plex-Curator-Key.
No new listener or public participant route is introduced. No delegated Plex
tokens, media streaming URLs, server admin credentials or player network
addresses are sent to viewers.

Playback control uses PlexAPI's public PlexServer.query to reach the
configured PMS proxy with a server-discovered target client identifier.
No direct requests to discovered client IPs or caller-provided URLs are made.
The implementation does not send playMedia, createPlayQueue, playback tokens
or media files; participants initiate playback using their own Plex account and
its existing media/remote playback authorization. This intentional constraint
prevents sharing an admin media token. Errors are sanitized.

The coordinator stores temporary rooms in memory (32 rooms, 12-hour lifetime),
not SQLite. Restarting the API ends rooms. Persistent events, multi-worker
support, guest invitation/authentication and remote playback coordination are
deferred. The admin room registry also contains internal verified-principal
admission/readiness methods, not exposed as participant HTTP endpoints.

## Local host API

Room routes retained:

- GET /api/v1/watch-party/capabilities — implemented capability flags,
  including playback mode and manual media-start requirement
- GET /api/v1/watch-party/rooms — list room snapshots
- POST /api/v1/watch-party/rooms — create with name and rating_key
- GET /api/v1/watch-party/rooms/{id} — snapshot
- POST /api/v1/watch-party/rooms/{id}/commands — action, expected_revision,
  position_ms for seek only; play, pause, seek, end
- DELETE /api/v1/watch-party/rooms/{id} — remove an ended room

Playback routes:

- GET /api/v1/watch-party/rooms/{id}/available-players — server-discovered
  compatible candidate identifiers and display names (not IPs or tokens)
- GET /api/v1/watch-party/rooms/{id}/players — linked player snapshots
- POST /api/v1/watch-party/rooms/{id}/players — player_id and explicit
  consent_confirmed; requires an already-active matching timeline
- DELETE /api/v1/watch-party/rooms/{id}/players/{player_id} — unlink

Snapshot positions and drift are milliseconds. Device state is reported as
linked, correcting, in_sync, buffering, unreachable, disconnected,
media_changed_or_unavailable, configuration_changed, room_ended, room_expired or unlinked.
A successful HTTP host command changes the room target, not a guarantee
that every client executed it. Status is determined by observations.

## Apple TV is a release requirement

Test both paths on a physical Apple TV (LAN and remote) before claiming support.

1. **Native Plex app**: Plex announced native Watch Together restoration for
   Apple TV beginning at app version 2026.24.0 on Dec 15, 2026. The current
   adapter will discover tvOS clients only if advertised as Plex Companion
   playback/timeline capable. Native Watch Together session orchestration
   requires a separate verified API; no assumption that it is available.
2. **Dedicated tvOS participant app**: If Companion cannot meet remote/device
   requirements, use a SwiftUI tvOS target with AVKit / AVPlayerViewController
   and an authenticated platform-neutral room transport over TLS. First
   validate Plex sign-in/device authorization, direct-play/transcode delivery,
   codecs, HDR, subtitles, audio tracks and entitlement enforcement. No
   administrator playback tokens or API keys may be shared.

Acceptance gates:

- An authorized shared Plex user and managed profile can join from tvOS.
- Multiple devices signed into the same account can participate separately.
- Host starts/pauses/seeks, all supported players converge; measure timing
  variance on physical devices before tightening the initial 1.5-second drift
  correction threshold to a one-second stabilization target.
- Late join, buffering, network disconnect, sleep/reconnect, and stale
  revisions are tested on physical clients.
- Apple TV remote focus/navigation, audio/subtitle selection and exit work.
- Unauthorized accounts cannot discover or play restricted titles.
- Respect Plex remote playback entitlements, library permissions, ratings,
  transcode and bandwidth limits, and individual viewer consent.
- Test Mac, iOS/iPadOS, web and tvOS together; verify actual playback.
- Remote access uses a separate authenticated TLS participant gateway with
  per-device scoped sessions, expiring invitations, authorization/revocation,
  rate limits and real-time updates; the local admin API is never exposed.

Reference: [PlexAPI client documentation](https://python-plexapi.readthedocs.io/en/latest/modules/client.html),
[Plex's Watch Together announcement](https://forums.plex.tv/t/watch-together-is-back-what-else-did-we-ship-in-2026/947326),
[Apple AVPlayerViewController](https://developer.apple.com/documentation/avkit/avplayerviewcontroller),
[Plex remote playback requirements](https://support.plex.tv/articles/requirements-for-remote-playback-of-personal-media/).

### Security review

The local admin API accepts loopback Host headers only and creates its key
atomically with owner-only permissions. Playback commands use discovered
player identifiers, explicit boolean consent, matching active media, no HTTP
redirects, and a configuration generation check before control requests.
Configuration changes revoke existing player links; relink after changing the
Plex server or credentials. Timing reports outside the media duration are
rejected instead of triggering corrections. Physical player and remote
participant authorization tests remain required before release.
