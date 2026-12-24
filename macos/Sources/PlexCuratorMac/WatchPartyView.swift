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

/// Local host controls for the room-clock prototype, not a media player.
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
                        Text("Manage local watch rooms and their shared playback clock.")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Refresh") { Task { await refresh() } }
                        .disabled(busy)
                }

                Label("Prototype: controls update the room clock only. Remote joining and Apple TV playback are not enabled.", systemImage: "info.circle")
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
                                selectedRoomID = room.id
                                seekSeconds = ""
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
                    GroupBox("Room clock") {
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
                                    Button("Play clock") { Task { await send(room, action: "play") } }
                                        .disabled(room.state == "playing")
                                    Button("Pause clock") { Task { await send(room, action: "pause") } }
                                        .disabled(room.state == "paused" || room.state == "lobby")
                                    Button("End room", role: .destructive) { Task { await send(room, action: "end") } }
                                }
                                HStack {
                                    TextField("Seek to seconds", text: $seekSeconds)
                                    Button("Seek clock") {
                                        if let seconds = Int(seekSeconds), seconds >= 0, seconds <= Int.max / 1000 {
                                            Task { await send(room, action: "seek", position: seconds * 1000) }
                                        }
                                    }
                                    .disabled(Int(seekSeconds).map { $0 >= 0 && $0 <= Int.max / 1000 && $0 * 1000 < room.media.durationMs } != true)
                                }
                            }
                            Text("Refresh to sample the latest authoritative position.")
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
        .task { await refresh() }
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
            selectedRoomID = rooms.first?.id
        }
    }

    @MainActor
    private func refresh() async {
        await perform { try await reloadRooms() }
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
            selectedRoomID = room.id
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
        }
    }
}
