import SwiftUI
import Foundation

struct WatchPartyMedia: Decodable {
    let ratingKey: Int
    let title: String
    let durationMs: Int
}

struct WatchPartyRoom: Decodable, Identifiable {
    let id: String
    let name: String
    let state: String
    let revision: Int
    let positionMs: Int
    let media: WatchPartyMedia
}

struct WatchPartyRoomsResponse: Decodable {
    let rooms: [WatchPartyRoom]
}

struct WatchPartyCreateRequest: Encodable {
    let name: String
    let ratingKey: Int
}

struct WatchPartyCommandRequest: Encodable {
    let action: String
    let expectedRevision: Int
    let positionMs: Int?
}

struct WatchPartyRemoveResponse: Decodable {
    let ok: Bool
}

struct WatchPartyAvailablePlayer: Decodable, Identifiable {
    let id: String
    let name: String
    let platform: String
}

struct WatchPartyLinkedPlayer: Decodable, Identifiable {
    let id: String
    let name: String
    let platform: String
    let status: String
    let positionMs: Int?
    let driftMs: Int?
    let failureCount: Int
    let active: Bool
}

struct WatchPartyAvailablePlayersResponse: Decodable {
    let players: [WatchPartyAvailablePlayer]
}

struct WatchPartyLinkedPlayersResponse: Decodable {
    let players: [WatchPartyLinkedPlayer]
}

struct WatchPartyLinkRequest: Encodable {
    let playerId: String
    let consentConfirmed: Bool
}

/// Local host controls for opted-in, compatible Plex Companion players.
struct WatchPartyView: View {
    private let api = APIClient()
    @State private var rooms: [WatchPartyRoom] = []
    @State private var selectedRoomID: String?
    @State private var roomName = ""
    @State private var query = ""
    @State private var results: [MediaItem] = []
    @State private var selectedMediaKey: Int?
    @State private var seekSeconds = ""
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var loaded = false
    @State private var availablePlayers: [WatchPartyAvailablePlayer] = []
    @State private var linkedPlayers: [WatchPartyLinkedPlayer] = []
    @State private var viewerConsent = false
    @State private var discovered = false
    @State private var playerStatusError: String?

    private var activePlayerCount: Int {
        linkedPlayers.filter { $0.active }.count
    }

    private var selectedRoom: WatchPartyRoom? {
        rooms.first { $0.id == selectedRoomID }
    }

    private var selectedMedia: MediaItem? {
        results.first { Int($0.ratingKey) == selectedMediaKey }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Watch Party").font(.title2.bold())
                        Text("Synchronize opted-in Plex players from a shared room timeline.")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Refresh") { Task { await refresh() } }
                        .disabled(busy)
                }

                Label("Local playback beta. Each viewer must first open the same title in their Plex app. Remote rooms and Apple TV compatibility are not yet verified.", systemImage: "info.circle")
                    .font(.callout)
                    .foregroundColor(.secondary)

                if let errorMessage {
                    Text(errorMessage).font(.callout).foregroundColor(.red)
                        .textSelection(.enabled)
                }

                GroupBox("Create room") {
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Room name", text: $roomName)
                        HStack {
                            TextField("Find a movie or episode", text: $query)
                                .onSubmit { Task { await search() } }
                            Button("Search") { Task { await search() } }
                                .disabled(busy || query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }

                        ForEach(results.prefix(20)) { item in
                            Button {
                                selectedMediaKey = Int(item.ratingKey)
                            } label: {
                                HStack {
                                    Image(systemName: selectedMediaKey == Int(item.ratingKey) ? "checkmark.circle.fill" : "circle")
                                    Text(item.displayTitle).lineLimit(1)
                                    Spacer()
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(busy)
                        }
                        if let selectedMedia {
                            Text("Selected: \(selectedMedia.displayTitle)")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Button("Create Watch Room") { Task { await createRoom() } }
                            .disabled(busy || selectedMediaKey == nil || roomName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(6)
                }
                .disabled(!loaded)

                GroupBox("Rooms") {
                    VStack(alignment: .leading, spacing: 10) {
                        if !loaded {
                            Text("Connect to the updated local API to manage rooms.").foregroundColor(.secondary)
                        } else if rooms.isEmpty {
                            Text("No active watch rooms.").foregroundColor(.secondary)
                        }
                        ForEach(rooms) { room in
                            Button {
                                selectRoom(room.id)
                            } label: {
                                HStack {
                                    Image(systemName: selectedRoomID == room.id ? "checkmark.circle.fill" : "circle")
                                    VStack(alignment: .leading) {
                                        Text(room.name).fontWeight(.medium)
                                        Text(room.media.title).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(room.state.capitalized).font(.caption)
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(busy)
                        }
                    }
                    .padding(6)
                }

                if let room = selectedRoom {
                    playerControls(room)
                    GroupBox("Synchronized playback") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(room.name).font(.headline)
                            Text(room.media.title).foregroundColor(.secondary)
                            ProgressView(value: Double(room.positionMs), total: Double(max(1, room.media.durationMs)))
                            Text("\(formatTime(room.positionMs)) / \(formatTime(room.media.durationMs)) · \(room.state.capitalized)")
                                .font(.system(.caption, design: .monospaced))
                            if room.state == "ended" {
                                Button("Remove ended room", role: .destructive) {
                                    Task { await removeRoom(room) }
                                }
                            } else {
                                HStack {
                                    Button("Play together") { Task { await send(room, action: "play") } }
                                        .disabled(room.state == "playing" || activePlayerCount == 0)
                                    Button("Pause together") { Task { await send(room, action: "pause") } }
                                        .disabled(room.state == "paused" || room.state == "lobby")
                                    Button("End room", role: .destructive) { Task { await send(room, action: "end") } }
                                }
                                HStack {
                                    TextField("Seek to seconds", text: $seekSeconds)
                                    Button("Seek together") {
                                        if let seconds = Int(seekSeconds), seconds >= 0, seconds <= Int.max / 1000 {
                                            Task { await send(room, action: "seek", position: seconds * 1000) }
                                        }
                                    }
                                    .disabled(Int(seekSeconds).map { $0 >= 0 && $0 <= Int.max / 1000 && $0 * 1000 < room.media.durationMs } != true)
                                }
                            }
                            Text("Commands apply to linked players only. Status is confirmed by subsequent player timeline reports. End room releases control without stopping the players.")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(6)
                        .disabled(busy)
                    }
                }
                if busy { ProgressView() }
            }
            .padding(24)
        }
        .task {
            await refresh()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 2_000_000_000) }
                catch { break }
                if !Task.isCancelled { await pollRoomStatus() }
            }
        }
    }

    private func playerControls(_ room: WatchPartyRoom) -> some View {
        GroupBox("Plex players") {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(activePlayerCount) linked")
                    .font(.headline)
                Text("Open this exact movie or episode on each device, start or pause it, then find players. Link only devices whose viewers have agreed to Curator controlling playback.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let playerStatusError {
                    Text(playerStatusError).font(.caption).foregroundColor(.red)
                }
                if room.state != "ended" {
                    Button("Find compatible players") { Task { await discover(room) } }
                        .disabled(busy)
                    if discovered && availablePlayers.isEmpty {
                        Text("No compatible players discovered. Open Plex on the device and try again.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    if !availablePlayers.isEmpty {
                        Toggle("Viewer has agreed to link this player", isOn: $viewerConsent)
                            .disabled(busy)
                        ForEach(availablePlayers) { player in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(player.name)
                                    Text(player.platform).font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Link") { Task { await link(room, player: player) } }
                                    .disabled(busy || !viewerConsent || linkedPlayers.contains { $0.id == player.id && $0.active })
                            }
                        }
                    }
                }
                ForEach(linkedPlayers) { player in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(player.name).fontWeight(.medium)
                            Text("\(player.platform) · \(statusLabel(player.status))")
                                .font(.caption)
                                .foregroundColor(player.status == "in_sync" ? .green : .secondary)
                            if let drift = player.driftMs {
                                Text("Drift: \(Double(drift) / 1000, specifier: "%+.1f") s")
                                    .font(.caption)
                            }
                            if let position = player.positionMs {
                                Text("Player: \(formatTime(position))")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        Button("Unlink") { Task { await unlink(room, player: player) } }
                            .disabled(busy)
                    }
                }
            }
            .padding(6)
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "in_sync": return "In sync"
        case "correcting": return "Synchronizing"
        case "linked": return "Linked; waiting for timeline"
        case "buffering": return "Buffering"
        case "unreachable": return "Temporarily unreachable"
        case "disconnected": return "Disconnected; link again"
        case "media_changed_or_unavailable": return "Media changed or unavailable; link again"
        case "configuration_changed": return "Plex settings changed; link again"
        case "room_ended": return "Room ended"
        case "room_expired": return "Room expired"
        default: return status.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func selectRoom(_ id: String?) {
        if selectedRoomID != id {
            selectedRoomID = id
            availablePlayers = []
            linkedPlayers = []
            playerStatusError = nil
            viewerConsent = false
            discovered = false
            seekSeconds = ""
        }
    }

    @MainActor
    private func reloadPlayers() async throws {
        guard let id = selectedRoomID else { return }
        let response = try await api.watchPartyLinkedPlayers(roomID: id)
        if selectedRoomID == id {
            linkedPlayers = response.players
            playerStatusError = nil
        }
    }

    @MainActor
    private func pollRoomStatus() async {
        guard !busy else { return }
        // Preserve actionable errors from manual actions; background status
        // failures have a separate message and never claim devices are synced.
        busy = true
        defer { busy = false }
        do {
            try await reloadRooms()
            try await reloadPlayers()
        } catch {
            linkedPlayers = []
            playerStatusError = "Live player status unavailable. Refresh or check the local API."
        }
    }

    @MainActor
    private func discover(_ room: WatchPartyRoom) async {
        await perform {
            guard selectedRoomID == room.id else { return }
            viewerConsent = false
            availablePlayers = []
            discovered = false
            availablePlayers = try await api.watchPartyAvailablePlayers(roomID: room.id).players
            discovered = true
            try await reloadPlayers()
        }
    }

    @MainActor
    private func link(_ room: WatchPartyRoom, player: WatchPartyAvailablePlayer) async {
        guard selectedRoomID == room.id, viewerConsent else { return }
        await perform {
            defer { viewerConsent = false }
            _ = try await api.linkWatchPartyPlayer(roomID: room.id, playerID: player.id)
            try await reloadPlayers()
        }
    }

    @MainActor
    private func unlink(_ room: WatchPartyRoom, player: WatchPartyLinkedPlayer) async {
        await perform {
            _ = try await api.unlinkWatchPartyPlayer(roomID: room.id, playerID: player.id)
            try await reloadPlayers()
        }
    }

    private func formatTime(_ milliseconds: Int) -> String {
        let seconds = max(0, milliseconds / 1000)
        return String(format: "%d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60)
    }

    @MainActor
    private func perform(_ operation: () async throws -> Void) async {
        guard !busy else { return }
        busy = true
        errorMessage = nil
        defer { busy = false }
        do {
            try await operation()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func reloadRooms() async throws {
        rooms = try await api.watchPartyRooms().rooms
        loaded = true
        if !rooms.contains(where: { $0.id == selectedRoomID }) {
            selectRoom(rooms.first?.id)
        }
    }

    @MainActor
    private func refresh() async {
        await perform {
            try await reloadRooms()
            try await reloadPlayers()
        }
    }

    @MainActor
    private func search() async {
        await perform {
            selectedMediaKey = nil
            results = []
            let items = try await api.searchPlaylistMedia(query)
            results = items.filter {
                ($0.type == "movie" || $0.type == "episode") && Int($0.ratingKey) != nil
            }
        }
    }

    @MainActor
    private func createRoom() async {
        guard let key = selectedMediaKey else { return }
        await perform {
            let room = try await api.createWatchPartyRoom(name: roomName, ratingKey: key)
            rooms.append(room)
            selectRoom(room.id)
            roomName = ""
            selectedMediaKey = nil
            results = []
        }
    }

    @MainActor
    private func send(_ room: WatchPartyRoom, action: String, position: Int? = nil) async {
        await perform {
            do {
                let updated = try await api.commandWatchParty(room: room, action: action, position: position)
                if let index = rooms.firstIndex(where: { $0.id == updated.id }) {
                    rooms[index] = updated
                }
                try await reloadPlayers()
            } catch {
                try? await reloadRooms()
                throw error
            }
        }
    }

    @MainActor
    private func removeRoom(_ room: WatchPartyRoom) async {
        await perform {
            _ = try await api.removeWatchPartyRoom(id: room.id)
            try await reloadRooms()
            try await reloadPlayers()
        }
    }
}
