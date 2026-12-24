import SwiftUI
import AppKit
import Foundation
import UserNotifications
import Vision

// MARK: - API Models

struct LibraryInfo: Codable, Identifiable {
    var id: String { "\(name)-\(type)" }
    let name: String
    let type: String
}

struct PlexStatus: Codable {
    let connected: Bool
    let serverName: String?
    let serverVersion: String?
    let libraries: [LibraryInfo]
    let error: String?
}

struct PingResponse: Codable {
    let ok: Bool
    let apiVersion: String
    let curatorVersion: String
    let time: String
}

struct StatusResponse: Codable {
    let apiVersion: String
    let curatorVersion: String
    let plex: PlexStatus
    let stationCount: Int
    let enabledStationCount: Int
}

struct PlexConfigStatus: Codable {
    let url: String
    let tokenPresent: Bool
    let configFile: String
    let connected: Bool?
    let serverName: String?
    let serverVersion: String?
    let error: String?
}

struct PlexConfigRequest: Encodable {
    let url: String
    let token: String?
}

struct InterstitialPool: Codable, Hashable, Identifiable {
    var id: String { playlist }
    let playlist: String
    let type: String
    let weight: Int
}

struct InterstitialBreakRule: Codable, Hashable {
    let after: Int
    let sequence: [String]
}

struct Station: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String?
    let enabled: Bool
    let playlist: String
    let preset: String
    let yearMin: Int?
    let yearMax: Int?
    let kidsOnly: Bool
    let adult: Bool
    let perShow: Int
    let total: Int
    let avoidRecent: Int
    let minShowGap: Int
    let seasonal: String
    let specialEvery: Int
    let interstitialPlaylists: [String]
    let interstitialPools: [InterstitialPool]
    let interstitialSequence: [String]?
    let interstitialBreakPattern: [InterstitialBreakRule]?
    let interstitialEvery: Int
    let interstitialCount: Int
    let runtimeBlockMinutes: Int
    let runtimeBlockCount: Int
    let unwatched: Bool
    let syncWatchProgress: Bool
    let includeShows: [String]
    let excludeShows: [String]
}

struct StationsResponse: Codable { let stations: [Station] }

struct StationCreateRequest: Encodable {
    let stationId: String
    let name: String?
    let description: String?
    let playlist: String?
    let preset: String
    let enabled: Bool
    let adult: Bool
}

struct StationCloneRequest: Encodable {
    let newStationId: String
    let name: String?
    let playlist: String?
    let enabled: Bool
}

struct StationMutationResponse: Codable {
    let ok: Bool
    let station: Station
}

struct StationDeleteResponse: Codable {
    let ok: Bool
    let stationId: String
    let backup: String?
    let plexPlaylistPreserved: Bool?
    let historyPreserved: Bool?
}

struct PlaylistSummary: Codable, Identifiable, Hashable {
    var id: String { ratingKey.isEmpty ? title : ratingKey }
    let title: String
    let itemCount: Int?
    let ratingKey: String
    let playlistType: String?
    let smart: Bool
    let updatedAt: String?
}

struct PlaylistsResponse: Codable {
    let playlists: [PlaylistSummary]
}

struct PlaylistDetailResponse: Codable {
    let title: String
    let ratingKey: String
    let playlistType: String?
    let smart: Bool
    let itemCount: Int
    let items: [MediaItem]
}

struct PlaylistMediaSearchResponse: Decodable {
    let items: [MediaItem]
}

struct PlaylistCreateRequest: Encodable {
    let name: String
    let ratingKeys: [Int]
}

struct PlaylistAddRequest: Encodable {
    let ratingKeys: [Int]
}

struct PlaylistRenameRequest: Encodable {
    let currentName: String
    let newName: String
}

struct PlaylistMutationResponse: Decodable {
    let ok: Bool
    let playlist: PlaylistSummary?
    let title: String?
}

struct PlaylistDeduplicateResponse: Decodable {
    let ok: Bool
    let title: String
    let removedCount: Int
    let itemCount: Int
}

struct PlaylistItemMoveRequest: Encodable {
    let playlistItemId: Int
    let direction: String
}

struct PlaylistMoveResponse: Decodable {
    let ok: Bool
    let title: String
    let moved: Bool
}

struct MovieFilterRequest: Encodable {
    let library: String
    let genre: String?
    let yearMin: Int?
    let yearMax: Int?
    let maxRuntime: Int?
    let contentRatings: [String]
    let minAudience: Double?
    let minCritic: Double?
    let watched: Bool
    let unwatched: Bool
    let random: Bool
    let limit: Int?
}

struct MoviePlaylistRequest: Encodable {
    let library: String
    let genre: String?
    let yearMin: Int?
    let yearMax: Int?
    let maxRuntime: Int?
    let contentRatings: [String]
    let minAudience: Double?
    let minCritic: Double?
    let watched: Bool
    let unwatched: Bool
    let random: Bool
    let limit: Int?
    let playlist: String
    let replace: Bool
}

struct MoviePreviewResponse: Codable {
    let count: Int
    let items: [MediaItem]
    let readOnly: Bool
}

struct MoviePlaylistResponse: Codable {
    let ok: Bool
    let playlist: String
    let itemCount: Int
}

struct WishlistEntry: Codable, Identifiable {
    var id: String { "\(requestedTitle)-\(requestedYear ?? 0)" }
    let requestedTitle: String
    let requestedYear: Int?
    let found: Bool
    let matchedTitle: String?
    let item: MediaItem?
}

struct WishlistSummary: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let library: String
    let keywords: [String]
    let entryCount: Int
}

struct WishlistsResponse: Codable {
    let wishlists: [WishlistSummary]
}

struct WishlistResponse: Codable {
    let id: String
    let name: String
    let description: String
    let library: String
    let keywords: [String]
    let entryCount: Int
    let foundCount: Int
    let missingCount: Int
    let totalCount: Int
    let entries: [WishlistEntry]
}

struct WishlistItemRequest: Codable, Hashable {
    let title: String
    let year: Int?
}

struct WishlistUpdateRequest: Encodable {
    let entries: [WishlistItemRequest]
}

struct WishlistDefinitionRequest: Encodable {
    let name: String
    let description: String
    let library: String
    let keywords: [String]
    let entries: [WishlistItemRequest]
}

struct WishlistMutationResponse: Decodable {
    let ok: Bool
    let wishlist: WishlistSummary?
}

struct WishlistUpdateResponse: Decodable {
    let ok: Bool
    let count: Int
}

struct WishlistPlaylistMatch: Codable, Identifiable, Hashable {
    var id: String { ratingKey.isEmpty ? title : ratingKey }
    let title: String
    let itemCount: Int?
    let ratingKey: String
    let matchedKeywords: [String]
}

struct WishlistPlaylistMatchesResponse: Codable {
    let count: Int
    let playlists: [WishlistPlaylistMatch]
}

struct WishlistImportRequest: Encodable {
    let playlistNames: [String]
}

struct WishlistImportResponse: Decodable {
    let ok: Bool
    let importedCount: Int
    let playlistCount: Int
    let playlists: [String]
    let entryCount: Int
}

struct ScheduleBlockDefinition: Codable, Identifiable, Hashable {
    var id: Int { index }
    let index: Int
    let name: String
    let type: String?
    let preset: String?
    let minutes: Int
    let seasonal: String?
}

struct ScheduleSummary: Codable, Identifiable, Hashable {
    let id: String
    let description: String
    let playlist: String
    let totalMinutes: Int
    let blocks: [ScheduleBlockDefinition]
}

struct SchedulesResponse: Codable {
    let schedules: [ScheduleSummary]
}

struct ScheduleOptionsRequest: Encodable {
    let playlist: String?
    let avoidRecent: Int
    let minShowGap: Int
    let seasonal: String
    let specialEvery: Int
    let unwatched: Bool
    let ignoreWatchProgress: Bool
}

struct ScheduleBuildRequest: Encodable {
    let playlist: String?
    let avoidRecent: Int
    let minShowGap: Int
    let seasonal: String
    let specialEvery: Int
    let unwatched: Bool
    let ignoreWatchProgress: Bool
    let replace: Bool
}

struct ScheduleBlockUpdateRequest: Encodable {
    let name: String
    let type: String
    let preset: String?
    let minutes: Int
    let seasonal: String?
}

struct ScheduleUpdateRequest: Encodable {
    let description: String
    let playlist: String
    let blocks: [ScheduleBlockUpdateRequest]
}

struct ScheduleUpdateResponse: Decodable {
    let ok: Bool
    let schedule: ScheduleSummary
}

struct ScheduleBlockPreview: Codable, Identifiable {
    var id: Int { index }
    let index: Int
    let name: String
    let type: String?
    let preset: String?
    let minutes: Int
    let seasonalMode: String?
    let itemCount: Int
    let items: [MediaItem]
}

struct SchedulePreviewResponse: Codable {
    let schedule: ScheduleSummary
    let playlist: String
    let itemCount: Int
    let blocks: [ScheduleBlockPreview]
    let items: [MediaItem]
    let readOnly: Bool
}

struct ScheduleBuildResponse: Codable {
    let ok: Bool
    let schedule: ScheduleSummary
    let playlist: String
    let itemCount: Int
    let blocks: [ScheduleBlockPreview]
}

struct MediaItem: Codable, Identifiable {
    var id: String {
        if let playlistItemId { return "playlist-\(playlistItemId)" }
        return ratingKey.isEmpty ? "\(position ?? 0)-\(title ?? "")" : ratingKey
    }
    let ratingKey: String
    let playlistItemId: Int?
    let type: String?
    let title: String?
    let year: Int?
    let contentRating: String?
    let viewCount: Int?
    let watched: Bool
    let position: Int?
    let showTitle: String?
    let seasonNumber: Int?
    let episodeNumber: Int?
    let summary: String?
    let durationMinutes: Int?
    let thumbAvailable: Bool?
    let artworkUrl: String?

    var displayTitle: String {
        if type == "episode" {
            return "\(showTitle ?? "Unknown") — S\(String(format: "%02d", seasonNumber ?? 0))E\(String(format: "%02d", episodeNumber ?? 0)) — \(title ?? "")"
        }
        return year.map { "\(title ?? "Untitled") (\($0))" } ?? (title ?? "Untitled")
    }
}

struct RuntimeBlockSummary: Codable, Identifiable {
    var id: Int { index }
    let index: Int
    let targetMinutes: Int
    let durationMinutes: Double
    let deltaMinutes: Double
    let itemCount: Int
    let startPosition: Int
    let endPosition: Int
    let complete: Bool
    let unknownDurationCount: Int
}

struct PreviewResponse: Codable {
    let station: Station
    let showCount: Int
    let seasonalMode: String
    let itemCount: Int
    let runtimeBlocks: [RuntimeBlockSummary]?
    let items: [MediaItem]
}

struct StationDiff: Codable {
    let currentCount: Int
    let proposedCount: Int
    let keepCount: Int
    let addCount: Int
    let removeCount: Int
    let movedCount: Int
    let added: [String]
    let removed: [String]
}

struct DiffResponse: Codable {
    let station: Station
    let diff: StationDiff
}

struct DoctorCheck: Codable, Identifiable {
    var id: String { "\(status)-\(label)-\(detail)" }
    let status: String
    let label: String
    let detail: String
}

struct DoctorResponse: Codable {
    let result: String
    let failures: Int
    let warnings: Int
    let checks: [DoctorCheck]
}

struct HistoryItem: Codable, Identifiable {
    var id: String { "\(selectedAt)-\(channelName)-\(showTitle)-\(seasonNumber)-\(episodeNumber)" }
    let selectedAt: String
    let showTitle: String
    let seasonNumber: Int
    let episodeNumber: Int
    let episodeTitle: String
    let channelName: String

    var displayDate: String {
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]

        guard let date = isoFractional.date(from: selectedAt) ?? isoBasic.date(from: selectedAt) else {
            return selectedAt.replacingOccurrences(of: "T", with: " ")
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct HistoryResponse: Codable { let history: [HistoryItem] }

struct BuildHistoryItem: Codable, Identifiable {
    var id: String { "\(builtAt)-\(channelName)-\(playlistName)" }
    let builtAt: String
    let channelName: String
    let playlistName: String
    let itemCount: Int

    var displayDate: String {
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]

        guard let date = isoFractional.date(from: builtAt) ?? isoBasic.date(from: builtAt) else {
            return builtAt.replacingOccurrences(of: "T", with: " ")
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var displayChannel: String {
        if channelName.hasPrefix("station:") {
            return String(channelName.dropFirst("station:".count))
                .replacingOccurrences(of: "-", with: " ")
                .capitalized
        }
        if channelName.hasPrefix("schedule:") {
            return String(channelName.dropFirst("schedule:".count))
                .replacingOccurrences(of: ":", with: " • ")
                .replacingOccurrences(of: "-", with: " ")
                .capitalized
        }
        return channelName
    }
}

struct BuildHistoryResponse: Codable {
    let builds: [BuildHistoryItem]
}

struct RefreshAllRequest: Encodable {
    let dryRun: Bool
    let includeDisabled: Bool
}

struct RefreshAllResult: Codable, Identifiable {
    var id: String { stationId }
    let stationId: String
    let ok: Bool
    let dryRun: Bool?
    let itemCount: Int?
    let playlist: String?
    let error: String?
    let diff: StationDiff?
    let runtimeBlocks: [RuntimeBlockSummary]?
}

struct RefreshAllResponse: Codable {
    let ok: Bool
    let dryRun: Bool
    let results: [RefreshAllResult]
}

struct LogResponse: Codable {
    let job: String
    let errors: Bool
    let path: String
    let lines: [String]
}

struct AutomationJob: Codable, Identifiable, Hashable {
    var id: String { name }
    let name: String
    let label: String
    let description: String
    let loaded: Bool
    let plistExists: Bool
    let state: String?
    let lastExitCode: Int?
    let runs: Int?
    let keepAlive: Bool
    let protected: Bool

    enum CodingKeys: String, CodingKey {
        case name, label, description, loaded, plistExists, state
        case lastExitCode, runs, keepAlive, protected
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        label = try c.decode(String.self, forKey: .label)
        description = try c.decode(String.self, forKey: .description)
        loaded = try c.decode(Bool.self, forKey: .loaded)
        plistExists = try c.decode(Bool.self, forKey: .plistExists)
        state = try c.decodeIfPresent(String.self, forKey: .state)
        keepAlive = try c.decode(Bool.self, forKey: .keepAlive)
        protected = try c.decode(Bool.self, forKey: .protected)
        runs = try c.decodeIfPresent(Int.self, forKey: .runs)

        if let value = try? c.decode(Int.self, forKey: .lastExitCode) {
            lastExitCode = value
        } else if let stringValue = try? c.decode(String.self, forKey: .lastExitCode),
                  let parsed = Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) {
            lastExitCode = parsed
        } else {
            lastExitCode = nil
        }
    }
}

struct AutomationJobsResponse: Codable {
    let jobs: [AutomationJob]
}

struct AutomationActionResponse: Codable {
    let ok: Bool
    let job: AutomationJob
}

struct StoreAutomationCalendar: Codable, Hashable {
    let month: Int?
    let weekday: Int?
    let hour: Int
    let minute: Int
}

struct StoreAutomationJob: Codable, Identifiable, Hashable {
    var id: String { name }
    let name: String
    let description: String
    let calendar: StoreAutomationCalendar
}

struct StoreAutomationJobsResponse: Codable {
    let jobs: [StoreAutomationJob]
}

struct StoreAutomationRunResponse: Codable {
    let ok: Bool
    let jobName: String
    let output: String
}

struct MediaOrganizerPreset: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let excludePatterns: [String]
}

struct MediaOrganizerPresetsResponse: Codable {
    let presets: [MediaOrganizerPreset]
}

struct MediaOrganizerPresetRequest: Encodable {
    let name: String
    let description: String
    let excludePatterns: [String]
}

struct MediaOrganizerPresetMutationResponse: Codable {
    let ok: Bool
    let preset: MediaOrganizerPreset
}

struct MediaOrganizerScanJob: Codable, Identifiable {
    let id: String
    let status: String
    let phase: String
    let current: Int
    let total: Int?
    let discoveredCount: Int
    let processedCount: Int
    let totalCount: Int?
    let excludedCount: Int
    let detail: String?
    let cancelRequested: Bool
    let createdAt: String
    let startedAt: String?
    let updatedAt: String
    let elapsedSeconds: Double
    let result: MediaOrganizerResponse?
    let error: String?

    var isActive: Bool {
        ["queued", "running", "cancelling"].contains(status)
    }
}

struct MediaOrganizerRequest: Encodable {
    let path: String
    let destination: String?
    let recursive: Bool
    let excludePatterns: [String]
    let folderMode: String
}

struct MediaOrganizerAnalyzeRequest: Encodable {
    let source: String
    let destination: String?
    let folderMode: String
}

struct MediaOrganizerOverrideRequest: Encodable {
    let source: String
    let title: String
    let type: String
}

struct MediaOrganizerApplyRequest: Encodable {
    let path: String
    let destination: String?
    let recursive: Bool
    let excludePatterns: [String]
    let folderMode: String
    let includeLowConfidence: Bool
    let deleteExcluded: Bool
    let rescanPlex: Bool
    let overrides: [MediaOrganizerOverrideRequest]
}

struct MediaOrganizerReviewFrame: Codable, Hashable, Identifiable {
    var id: String { frameId }
    let frameId: String
    let position: Double
    let timestampSeconds: Double

    enum CodingKeys: String, CodingKey {
        case frameId = "id"
        case position
        case timestampSeconds
    }
}

struct MediaOrganizerItem: Codable, Identifiable, Hashable {
    var id: String { source }
    let source: String
    let target: String
    let originalName: String
    let proposedName: String
    let title: String
    let type: String
    let folder: String
    let confidence: String
    let titleSource: String
    let metadataTitle: String?
    let reviewed: Bool?
    let reviewFrameStatus: String?
    let reviewFrames: [MediaOrganizerReviewFrame]?
    let action: String
}

struct MediaOrganizerExcludedItem: Codable, Identifiable, Hashable {
    var id: String { source }
    let source: String
    let originalName: String
    let relativePath: String
    let matchedPattern: String
}

struct MediaOrganizerResponse: Codable {
    let root: String
    let destination: String
    let recursive: Bool
    let folderMode: String?
    let totalFound: Int?
    let count: Int
    let excludedCount: Int?
    let reviewCount: Int
    let excludePatterns: [String]?
    let excludedItems: [MediaOrganizerExcludedItem]?
    let items: [MediaOrganizerItem]
    let appliedCount: Int?
    let skippedCount: Int?
    let deletedExcludedCount: Int?
    let errorCount: Int?
    let manifest: String?
    let plexRescanRequested: Bool?
    let plexLibrariesRefreshed: [String]?
    let plexRescanErrors: [String]?
    let plexRescanScope: String?
}


struct DuplicateScanRequest: Encodable {
    let path: String
    let recursive: Bool
}

struct DuplicateQuality: Decodable {
    let width: Int
    let height: Int
    let codec: String?
    let hdr: Bool
    let audioChannels: Int
    let audioLanguages: [String]
    let duration: Double
}

struct DuplicateFile: Decodable, Identifiable {
    var id: String { path }
    let path: String
    let bytes: Int64
    let quality: DuplicateQuality?
}

struct DuplicateGroup: Decodable {
    let kind: String
    let files: [DuplicateFile]
    let potentialBytes: Int64?
    let suggestedKeep: String?
    let reason: String?
}

struct DuplicateScanIssue: Decodable {
    let path: String
    let error: String
}

struct DuplicateScanResult: Decodable {
    let root: String
    let scanned: Int
    let ffprobeAvailable: Bool
    let groups: [DuplicateGroup]
    let errors: [DuplicateScanIssue]
}

struct DuplicateScanJob: Decodable {
    let id: String
    let status: String
    let phase: String
    let current: Int
    let total: Int?
    let result: DuplicateScanResult?
    let error: String?
    var active: Bool { ["queued", "running", "cancelling"].contains(status) }
}

struct ArchiveImportStatus: Codable {
    let available: Bool
    let extractor: String?
    let path: String?
}

struct ArchiveImportRequest: Encodable {
    let source: String
    let destination: String
    let recursive: Bool
    let mediaOnly: Bool
}

struct ArchiveImportItem: Codable, Identifiable, Hashable {
    var id: String { archive }
    let archive: String
    let relativeParent: String
    let destinationParent: String
    let fileCount: Int
    let files: [String]
    let unsafeMembers: [String]
    let status: String
}

struct ArchiveImportCopiedItem: Codable, Identifiable, Hashable {
    var id: String { target }
    let archive: String
    let sourceMember: String
    let target: String
}

struct ArchiveImportErrorItem: Codable, Identifiable, Hashable {
    var id: String { archive + error }
    let archive: String
    let error: String
}

struct ArchiveImportResponse: Codable {
    let source: String
    let destination: String
    let recursive: Bool
    let mediaOnly: Bool
    let extractor: String
    let archiveCount: Int
    let readyCount: Int
    let blockedCount: Int
    let items: [ArchiveImportItem]
    let copiedCount: Int?
    let errorCount: Int?
    let copied: [ArchiveImportCopiedItem]?
    let errors: [ArchiveImportErrorItem]?
}

struct APIErrorResponse: Codable { let detail: String }
struct PreviewRequest: Codable { let total: Int? }
struct RefreshRequest: Codable { let total: Int?; let dryRun: Bool; let force: Bool }

struct StationUpdateRequest: Encodable {
    let name: String
    let description: String
    let enabled: Bool
    let playlist: String
    let preset: String
    let yearMin: Int?
    let yearMax: Int?
    let kidsOnly: Bool
    let adult: Bool
    let perShow: Int
    let total: Int
    let avoidRecent: Int
    let minShowGap: Int
    let seasonal: String
    let specialEvery: Int
    let interstitialPlaylists: [String]
    let interstitialPools: [InterstitialPool]
    let interstitialSequence: [String]
    let interstitialBreakPattern: [InterstitialBreakRule]
    let interstitialEvery: Int
    let interstitialCount: Int
    let runtimeBlockMinutes: Int
    let runtimeBlockCount: Int
    let unwatched: Bool
    let syncWatchProgress: Bool
    let includeShows: [String]
    let excludeShows: [String]

    enum CodingKeys: String, CodingKey {
        case name, description, enabled, playlist, preset
        case yearMin, yearMax, kidsOnly, adult, perShow, total
        case avoidRecent, minShowGap, seasonal, specialEvery
        case interstitialPlaylists, interstitialPools, interstitialSequence, interstitialBreakPattern, interstitialEvery, interstitialCount
        case runtimeBlockMinutes, runtimeBlockCount
        case unwatched, syncWatchProgress, includeShows, excludeShows
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(description, forKey: .description)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(playlist, forKey: .playlist)
        try c.encode(preset, forKey: .preset)
        if let yearMin { try c.encode(yearMin, forKey: .yearMin) } else { try c.encodeNil(forKey: .yearMin) }
        if let yearMax { try c.encode(yearMax, forKey: .yearMax) } else { try c.encodeNil(forKey: .yearMax) }
        try c.encode(kidsOnly, forKey: .kidsOnly)
        try c.encode(adult, forKey: .adult)
        try c.encode(perShow, forKey: .perShow)
        try c.encode(total, forKey: .total)
        try c.encode(avoidRecent, forKey: .avoidRecent)
        try c.encode(minShowGap, forKey: .minShowGap)
        try c.encode(seasonal, forKey: .seasonal)
        try c.encode(specialEvery, forKey: .specialEvery)
        try c.encode(interstitialPlaylists, forKey: .interstitialPlaylists)
        try c.encode(interstitialPools, forKey: .interstitialPools)
        try c.encode(interstitialSequence, forKey: .interstitialSequence)
        try c.encode(interstitialBreakPattern, forKey: .interstitialBreakPattern)
        try c.encode(interstitialEvery, forKey: .interstitialEvery)
        try c.encode(interstitialCount, forKey: .interstitialCount)
        try c.encode(runtimeBlockMinutes, forKey: .runtimeBlockMinutes)
        try c.encode(runtimeBlockCount, forKey: .runtimeBlockCount)
        try c.encode(unwatched, forKey: .unwatched)
        try c.encode(syncWatchProgress, forKey: .syncWatchProgress)
        try c.encode(includeShows, forKey: .includeShows)
        try c.encode(excludeShows, forKey: .excludeShows)
    }
}

struct StationUpdateResponse: Codable {
    let ok: Bool
    let station: Station
}

struct RefreshResponse: Codable {
    let ok: Bool
    let dryRun: Bool
    let stationId: String?
    let playlist: String?
    let itemCount: Int?
}

// MARK: - API Client

enum APIClientError: LocalizedError {
    case missingKey(String)
    case server(Int, String)
    case invalidResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .missingKey(let path):
            return "API key missing at \(path). The local Plex Curator API may still be starting."
        case .server(let code, let message): return "API \(code): \(message)"
        case .invalidResponse: return "Invalid API response."
        case .transport(let message): return message
        }
    }
}

final class APIClient {
    let baseURL = URL(string: BuildFlavor.current.apiAddress)!

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }

    var apiKeyPath: String {
        PlexCuratorRuntimePaths.apiKeyURL.path
    }

    private func apiKey() throws -> String {
        guard let key = try? String(contentsOfFile: apiKeyPath, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else {
            throw APIClientError.missingKey(apiKeyPath)
        }
        return key
    }

    private func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Data? = nil,
        authenticated: Bool = false,
        timeout: TimeInterval = 30
    ) async throws -> T {
        guard let url = URL(string: path, relativeTo: baseURL) else {
            throw APIClientError.invalidResponse
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if authenticated {
            req.setValue(try apiKey(), forHTTPHeaderField: "X-Plex-Curator-Key")
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else { throw APIClientError.invalidResponse }
            guard (200..<300).contains(http.statusCode) else {
                let detail = (try? decoder.decode(APIErrorResponse.self, from: data).detail)
                    ?? String(data: data, encoding: .utf8) ?? "Unknown error"
                throw APIClientError.server(http.statusCode, detail)
            }
            return try decoder.decode(T.self, from: data)
        } catch let e as APIClientError {
            throw e
        } catch let decoding as DecodingError {
            let detail: String
            switch decoding {
            case .keyNotFound(let key, let context):
                let path = context.codingPath.map(\.stringValue).joined(separator: ".")
                let location = path.isEmpty ? "response root" : path
                detail = "missing key \(key.stringValue) at \(location): \(context.debugDescription)"
            case .typeMismatch(let type, let context):
                let path = context.codingPath.map(\.stringValue).joined(separator: ".")
                let location = path.isEmpty ? "response root" : path
                detail = "expected \(type) at \(location): \(context.debugDescription)"
            case .valueNotFound(let type, let context):
                let path = context.codingPath.map(\.stringValue).joined(separator: ".")
                let location = path.isEmpty ? "response root" : path
                detail = "missing \(type) value at \(location): \(context.debugDescription)"
            case .dataCorrupted(let context):
                let path = context.codingPath.map(\.stringValue).joined(separator: ".")
                let location = path.isEmpty ? "response root" : path
                detail = "invalid data at \(location): \(context.debugDescription)"
            @unknown default:
                detail = decoding.localizedDescription
            }
            throw APIClientError.transport("Could not read API response: \(detail)")
        } catch {
            throw APIClientError.transport(error.localizedDescription)
        }
    }

    // Watch Party local room prototype. All requests (including reads) use the admin key.
    func watchPartyRooms() async throws -> WatchPartyRoomsResponse {
        try await request("/api/v1/watch-party/rooms", authenticated: true)
    }

    func createWatchPartyRoom(name: String, ratingKey: Int) async throws -> WatchPartyRoom {
        let body = try encoder.encode(WatchPartyCreateRequest(name: name, ratingKey: ratingKey))
        return try await request("/api/v1/watch-party/rooms", method: "POST", body: body, authenticated: true)
    }

    func commandWatchParty(room: WatchPartyRoom, action: String, position: Int?) async throws -> WatchPartyRoom {
        let body = try encoder.encode(WatchPartyCommandRequest(action: action, expectedRevision: room.revision, positionMs: position))
        return try await request("/api/v1/watch-party/rooms/\(room.id)/commands", method: "POST", body: body, authenticated: true)
    }

    func removeWatchPartyRoom(id: String) async throws -> WatchPartyRemoveResponse {
        try await request("/api/v1/watch-party/rooms/\(id)", method: "DELETE", authenticated: true)
    }

    func watchPartyAvailablePlayers(roomID: String) async throws -> WatchPartyAvailablePlayersResponse {
        try await request("/api/v1/watch-party/rooms/\(roomID)/available-players", authenticated: true)
    }

    func watchPartyLinkedPlayers(roomID: String) async throws -> WatchPartyLinkedPlayersResponse {
        try await request("/api/v1/watch-party/rooms/\(roomID)/players", authenticated: true)
    }

    func linkWatchPartyPlayer(roomID: String, playerID: String) async throws -> WatchPartyLinkedPlayer {
        let body = try encoder.encode(WatchPartyLinkRequest(playerId: playerID, consentConfirmed: true))
        return try await request("/api/v1/watch-party/rooms/\(roomID)/players", method: "POST", body: body, authenticated: true, timeout: 45)
    }

    func unlinkWatchPartyPlayer(roomID: String, playerID: String) async throws -> WatchPartyRemoveResponse {
        try await request("/api/v1/watch-party/rooms/\(roomID)/players/\(playerID)", method: "DELETE", authenticated: true)
    }

    func ping() async throws -> PingResponse {
        try await request("/api/v1/ping")
    }

    func status() async throws -> StatusResponse {
        try await request("/api/v1/status")
    }

    func plexConfig() async throws -> PlexConfigStatus {
        try await request("/api/v1/config/plex")
    }

    func savePlexConfig(url: String, token: String?) async throws -> PlexConfigStatus {
        let body = try encoder.encode(PlexConfigRequest(url: url, token: token))
        return try await request(
            "/api/v1/config/plex",
            method: "PUT",
            body: body,
            authenticated: true
        )
    }

    func setupPlexConfig(url: String, token: String?) async throws -> PlexConfigStatus {
        let body = try encoder.encode(PlexConfigRequest(url: url, token: token))
        do {
            return try await request(
                "/api/v1/setup/plex",
                method: "PUT",
                body: body,
                authenticated: false
            )
        } catch APIClientError.server(let code, _) where code == 404 {
            let backend = try? await ping()
            let version = backend?.curatorVersion ?? "unknown"
            throw APIClientError.transport(
                "The app is connected to an older Plex Curator backend (version \(version)) that does not support this setup flow. Reinstall the current API Backend & Automation component, then reopen Plex Curator."
            )
        }
    }

    func stations() async throws -> [Station] {
        let r: StationsResponse = try await request("/api/v1/stations")
        return r.stations
    }

    func doctor() async throws -> DoctorResponse {
        try await request("/api/v1/doctor")
    }

    func preview(_ id: String) async throws -> PreviewResponse {
        let body = try encoder.encode(PreviewRequest(total: nil))
        return try await request("/api/v1/stations/\(id)/preview", method: "POST", body: body)
    }

    func diff(_ id: String) async throws -> DiffResponse {
        try await request("/api/v1/stations/\(id)/diff")
    }

    func refresh(_ id: String, dryRun: Bool) async throws -> RefreshResponse {
        let body = try encoder.encode(RefreshRequest(total: nil, dryRun: dryRun, force: false))
        return try await request(
            "/api/v1/stations/\(id)/refresh",
            method: "POST",
            body: body,
            authenticated: true
        )
    }

    func createStation(_ value: StationCreateRequest) async throws -> Station {
        let body = try encoder.encode(value)
        let response: StationMutationResponse = try await request(
            "/api/v1/stations",
            method: "POST",
            body: body,
            authenticated: true
        )
        return response.station
    }

    func updateStation(_ id: String, request update: StationUpdateRequest) async throws -> Station {
        let body = try encoder.encode(update)
        let response: StationUpdateResponse = try await request(
            "/api/v1/stations/\(id)",
            method: "PUT",
            body: body,
            authenticated: true
        )
        return response.station
    }

    func cloneStation(_ id: String, request value: StationCloneRequest) async throws -> Station {
        let body = try encoder.encode(value)
        let response: StationMutationResponse = try await request(
            "/api/v1/stations/\(id)/clone",
            method: "POST",
            body: body,
            authenticated: true
        )
        return response.station
    }

    func deleteStation(_ id: String) async throws -> StationDeleteResponse {
        try await request(
            "/api/v1/stations/\(id)",
            method: "DELETE",
            authenticated: true
        )
    }

    func playlists() async throws -> [PlaylistSummary] {
        let response: PlaylistsResponse = try await request("/api/v1/playlists")
        return response.playlists
    }

    func searchPlaylistMedia(_ query: String) async throws -> [MediaItem] {
        var components = URLComponents()
        components.path = "/api/v1/playlist/media-search"
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        let response: PlaylistMediaSearchResponse = try await request(components.string ?? components.path)
        return response.items
    }

    func createPlaylist(name: String, ratingKeys: [Int]) async throws {
        let body = try encoder.encode(PlaylistCreateRequest(name: name, ratingKeys: ratingKeys))
        let _: PlaylistMutationResponse = try await request("/api/v1/playlist", method: "POST", body: body, authenticated: true)
    }

    func addPlaylistItems(name: String, ratingKeys: [Int]) async throws {
        var components = URLComponents()
        components.path = "/api/v1/playlist/add-items"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        let body = try encoder.encode(PlaylistAddRequest(ratingKeys: ratingKeys))
        let _: PlaylistMutationResponse = try await request(components.string ?? components.path, method: "POST", body: body, authenticated: true)
    }

    func renamePlaylist(currentName: String, newName: String) async throws -> PlaylistSummary {
        let body = try encoder.encode(PlaylistRenameRequest(currentName: currentName, newName: newName))
        let response: PlaylistMutationResponse = try await request(
            "/api/v1/playlist", method: "PUT", body: body, authenticated: true
        )
        guard let playlist = response.playlist else { throw APIClientError.invalidResponse }
        return playlist
    }

    func deletePlaylist(name: String) async throws {
        var components = URLComponents()
        components.path = "/api/v1/playlist"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        let _: PlaylistMutationResponse = try await request(
            components.string ?? "/api/v1/playlist", method: "DELETE", authenticated: true
        )
    }

    func playlistDetail(name: String) async throws -> PlaylistDetailResponse {
        var components = URLComponents()
        components.path = "/api/v1/playlist"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        return try await request(components.string ?? "/api/v1/playlist")
    }

    func deduplicatePlaylist(name: String) async throws -> PlaylistDeduplicateResponse {
        var components = URLComponents()
        components.path = "/api/v1/playlist/deduplicate"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        return try await request(
            components.string ?? "/api/v1/playlist/deduplicate",
            method: "POST",
            authenticated: true
        )
    }

    func copyPlaylist(currentName: String, newName: String) async throws -> PlaylistSummary {
        let body = try encoder.encode(PlaylistRenameRequest(currentName: currentName, newName: newName))
        let response: PlaylistMutationResponse = try await request(
            "/api/v1/playlist/copy",
            method: "POST",
            body: body,
            authenticated: true
        )
        guard let playlist = response.playlist else { throw APIClientError.invalidResponse }
        return playlist
    }

    func removePlaylistItem(name: String, playlistItemId: Int) async throws -> PlaylistDeduplicateResponse {
        var components = URLComponents()
        components.path = "/api/v1/playlist/item"
        components.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "playlist_item_id", value: String(playlistItemId))
        ]
        return try await request(
            components.string ?? "/api/v1/playlist/item",
            method: "DELETE",
            authenticated: true
        )
    }

    func movePlaylistItem(name: String, playlistItemId: Int, direction: String) async throws -> PlaylistMoveResponse {
        var components = URLComponents()
        components.path = "/api/v1/playlist/item/move"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        let body = try encoder.encode(
            PlaylistItemMoveRequest(playlistItemId: playlistItemId, direction: direction)
        )
        return try await request(
            components.string ?? "/api/v1/playlist/item/move",
            method: "POST",
            body: body,
            authenticated: true
        )
    }

    func artworkURL(ratingKey: String, width: Int = 240, height: Int = 360) -> URL? {
        guard !ratingKey.isEmpty else { return nil }
        var components = URLComponents(
            url: baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("v1")
                .appendingPathComponent("artwork")
                .appendingPathComponent(ratingKey),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "width", value: String(width)),
            URLQueryItem(name: "height", value: String(height))
        ]
        return components?.url
    }

    func schedules() async throws -> [ScheduleSummary] {
        let response: SchedulesResponse = try await request("/api/v1/schedules")
        return response.schedules
    }

    func updateSchedule(id: String, request value: ScheduleUpdateRequest) async throws -> ScheduleSummary {
        let body = try encoder.encode(value)
        let response: ScheduleUpdateResponse = try await request(
            "/api/v1/schedules/\(id)", method: "PUT", body: body, authenticated: true
        )
        return response.schedule
    }

    func schedulePreview(
        id: String,
        request value: ScheduleOptionsRequest
    ) async throws -> SchedulePreviewResponse {
        let body = try encoder.encode(value)
        return try await request(
            "/api/v1/schedules/\(id)/preview",
            method: "POST",
            body: body
        )
    }

    func buildSchedule(
        id: String,
        request value: ScheduleBuildRequest
    ) async throws -> ScheduleBuildResponse {
        let body = try encoder.encode(value)
        return try await request(
            "/api/v1/schedules/\(id)/build",
            method: "POST",
            body: body,
            authenticated: true
        )
    }

    func moviePreview(_ filter: MovieFilterRequest) async throws -> MoviePreviewResponse {
        let body = try encoder.encode(filter)
        return try await request(
            "/api/v1/movies/preview",
            method: "POST",
            body: body
        )
    }

    func createMoviePlaylist(_ requestValue: MoviePlaylistRequest) async throws -> MoviePlaylistResponse {
        let body = try encoder.encode(requestValue)
        return try await request(
            "/api/v1/movies/playlist",
            method: "POST",
            body: body,
            authenticated: true
        )
    }

    func mediaOrganizerFrameURL(_ frameId: String) -> URL? {
        let parts = frameId.split(separator: "/", omittingEmptySubsequences: true)
        guard parts.count == 2 else { return nil }
        return baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("v1")
            .appendingPathComponent("media-organizer")
            .appendingPathComponent("frame")
            .appendingPathComponent(String(parts[0]))
            .appendingPathComponent(String(parts[1]))
    }

    func wishlists() async throws -> [WishlistSummary] {
        let response: WishlistsResponse = try await request("/api/v1/wishlists")
        return response.wishlists
    }

    func wishlist(id: String) async throws -> WishlistResponse {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await request("/api/v1/wishlists/\(escaped)")
    }

    func createWishlist(
        name: String,
        description: String,
        library: String,
        keywords: [String],
        entries: [WishlistItemRequest] = []
    ) async throws -> WishlistSummary {
        let body = try encoder.encode(
            WishlistDefinitionRequest(
                name: name,
                description: description,
                library: library,
                keywords: keywords,
                entries: entries
            )
        )
        let response: WishlistMutationResponse = try await request(
            "/api/v1/wishlists",
            method: "POST",
            body: body,
            authenticated: true
        )
        guard let wishlist = response.wishlist else { throw APIClientError.invalidResponse }
        return wishlist
    }

    func updateWishlist(
        id: String,
        name: String,
        description: String,
        library: String,
        keywords: [String],
        entries: [WishlistItemRequest]
    ) async throws -> WishlistSummary {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let body = try encoder.encode(
            WishlistDefinitionRequest(
                name: name,
                description: description,
                library: library,
                keywords: keywords,
                entries: entries
            )
        )
        let response: WishlistMutationResponse = try await request(
            "/api/v1/wishlists/\(escaped)",
            method: "PUT",
            body: body,
            authenticated: true
        )
        guard let wishlist = response.wishlist else { throw APIClientError.invalidResponse }
        return wishlist
    }

    func deleteWishlist(id: String) async throws {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let _: WishlistMutationResponse = try await request(
            "/api/v1/wishlists/\(escaped)",
            method: "DELETE",
            authenticated: true
        )
    }

    func wishlistPlaylistMatches(id: String) async throws -> WishlistPlaylistMatchesResponse {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await request("/api/v1/wishlists/\(escaped)/playlist-matches")
    }

    func importWishlistPlaylists(
        id: String,
        playlistNames: [String] = []
    ) async throws -> WishlistImportResponse {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let body = try encoder.encode(WishlistImportRequest(playlistNames: playlistNames))
        return try await request(
            "/api/v1/wishlists/\(escaped)/import-playlists",
            method: "POST",
            body: body,
            authenticated: true
        )
    }

    func mediaOrganizerPresets() async throws -> [MediaOrganizerPreset] {
        let response: MediaOrganizerPresetsResponse = try await request(
            "/api/v1/media-organizer/presets"
        )
        return response.presets.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    func createMediaOrganizerPreset(
        name: String,
        description: String,
        excludePatterns: [String]
    ) async throws -> MediaOrganizerPreset {
        let body = try encoder.encode(
            MediaOrganizerPresetRequest(
                name: name,
                description: description,
                excludePatterns: excludePatterns
            )
        )
        let response: MediaOrganizerPresetMutationResponse = try await request(
            "/api/v1/media-organizer/presets",
            method: "POST",
            body: body,
            authenticated: true
        )
        return response.preset
    }

    func updateMediaOrganizerPreset(
        id: String,
        name: String,
        description: String,
        excludePatterns: [String]
    ) async throws -> MediaOrganizerPreset {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let body = try encoder.encode(
            MediaOrganizerPresetRequest(
                name: name,
                description: description,
                excludePatterns: excludePatterns
            )
        )
        let response: MediaOrganizerPresetMutationResponse = try await request(
            "/api/v1/media-organizer/presets/\(escaped)",
            method: "PUT",
            body: body,
            authenticated: true
        )
        return response.preset
    }

    func deleteMediaOrganizerPreset(id: String) async throws {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let _: MediaOrganizerPresetMutationResponse = try await request(
            "/api/v1/media-organizer/presets/\(escaped)",
            method: "DELETE",
            authenticated: true
        )
    }

    func startMediaOrganizerScanJob(
        path: String,
        destination: String?,
        recursive: Bool,
        excludePatterns: [String],
        folderMode: String
    ) async throws -> MediaOrganizerScanJob {
        let body = try encoder.encode(
            MediaOrganizerRequest(
                path: path,
                destination: destination,
                recursive: recursive,
                excludePatterns: excludePatterns,
                folderMode: folderMode
            )
        )
        return try await request(
            "/api/v1/media-organizer/scan-jobs",
            method: "POST",
            body: body
        )
    }

    func startDuplicateScan(path: String, recursive: Bool) async throws -> DuplicateScanJob {
        let body = try encoder.encode(DuplicateScanRequest(path: path, recursive: recursive))
        return try await request("/api/v1/media-organizer/duplicate-jobs", method: "POST", body: body, authenticated: true)
    }

    func duplicateScanStatus(id: String) async throws -> DuplicateScanJob {
        try await request("/api/v1/media-organizer/duplicate-jobs/\(id)", authenticated: true)
    }

    func cancelDuplicateScan(id: String) async throws -> DuplicateScanJob {
        try await request("/api/v1/media-organizer/duplicate-jobs/\(id)/cancel", method: "POST", authenticated: true)
    }

    func archiveImportStatus() async throws -> ArchiveImportStatus {
        try await request("/api/v1/media-organizer/archive-import/status")
    }

    func previewArchiveImport(
        source: String,
        destination: String,
        recursive: Bool,
        mediaOnly: Bool
    ) async throws -> ArchiveImportResponse {
        let body = try encoder.encode(
            ArchiveImportRequest(
                source: source,
                destination: destination,
                recursive: recursive,
                mediaOnly: mediaOnly
            )
        )
        return try await request(
            "/api/v1/media-organizer/archive-import/preview",
            method: "POST",
            body: body,
            timeout: 300
        )
    }

    func applyArchiveImport(
        source: String,
        destination: String,
        recursive: Bool,
        mediaOnly: Bool
    ) async throws -> ArchiveImportResponse {
        let body = try encoder.encode(
            ArchiveImportRequest(
                source: source,
                destination: destination,
                recursive: recursive,
                mediaOnly: mediaOnly
            )
        )
        return try await request(
            "/api/v1/media-organizer/archive-import/apply",
            method: "POST",
            body: body,
            authenticated: true,
            timeout: 1800
        )
    }

    func mediaOrganizerScanJob(id: String) async throws -> MediaOrganizerScanJob {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await request(
            "/api/v1/media-organizer/scan-jobs/\(escaped)"
        )
    }

    func cancelMediaOrganizerScanJob(id: String) async throws -> MediaOrganizerScanJob {
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return try await request(
            "/api/v1/media-organizer/scan-jobs/\(escaped)/cancel",
            method: "POST",
            authenticated: true
        )
    }

    func scanMediaOrganizer(
        path: String,
        destination: String?,
        recursive: Bool,
        excludePatterns: [String],
        folderMode: String
    ) async throws -> MediaOrganizerResponse {
        let body = try encoder.encode(
            MediaOrganizerRequest(
                path: path,
                destination: destination,
                recursive: recursive,
                excludePatterns: excludePatterns,
                folderMode: folderMode
            )
        )
        return try await request(
            "/api/v1/media-organizer/scan",
            method: "POST",
            body: body,
            timeout: 300
        )
    }

    func analyzeMediaOrganizerItem(
        source: String,
        destination: String?,
        folderMode: String
    ) async throws -> MediaOrganizerItem {
        let body = try encoder.encode(
            MediaOrganizerAnalyzeRequest(
                source: source,
                destination: destination,
                folderMode: folderMode
            )
        )
        return try await request(
            "/api/v1/media-organizer/analyze",
            method: "POST",
            body: body,
            timeout: 90
        )
    }

    func applyMediaOrganizer(
        path: String,
        destination: String?,
        recursive: Bool,
        folderMode: String,
        includeLowConfidence: Bool,
        deleteExcluded: Bool,
        rescanPlex: Bool,
        excludePatterns: [String],
        overrides: [MediaOrganizerOverrideRequest]
    ) async throws -> MediaOrganizerResponse {
        let body = try encoder.encode(
            MediaOrganizerApplyRequest(
                path: path,
                destination: destination,
                recursive: recursive,
                excludePatterns: excludePatterns,
                folderMode: folderMode,
                includeLowConfidence: includeLowConfidence,
                deleteExcluded: deleteExcluded,
                rescanPlex: rescanPlex,
                overrides: overrides
            )
        )
        return try await request(
            "/api/v1/media-organizer/apply",
            method: "POST",
            body: body,
            authenticated: true,
            timeout: 300
        )
    }

    func history(stationID: String? = nil, limit: Int = 150) async throws -> [HistoryItem] {
        let safeLimit = max(1, min(limit, 1000))
        var path = "/api/v1/history?limit=\(safeLimit)"
        if let stationID, !stationID.isEmpty {
            let escaped = stationID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
                ?? stationID
            path += "&station_id=\(escaped)"
        }
        let r: HistoryResponse = try await request(path)
        return r.history
    }

    func buildHistory(limit: Int = 8) async throws -> [BuildHistoryItem] {
        let safeLimit = max(1, min(limit, 1000))
        let response: BuildHistoryResponse = try await request(
            "/api/v1/build-history?limit=\(safeLimit)"
        )
        return response.builds
    }

    func refreshAllStations(dryRun: Bool) async throws -> RefreshAllResponse {
        let body = try encoder.encode(
            RefreshAllRequest(
                dryRun: dryRun,
                includeDisabled: false
            )
        )
        return try await request(
            "/api/v1/stations/refresh-all",
            method: "POST",
            body: body,
            authenticated: true,
            timeout: 300
        )
    }

    func logs(job: String, errors: Bool, lines: Int = 250) async throws -> LogResponse {
        let escaped = job.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? job
        let safeLines = max(1, min(lines, 5000))
        return try await request(
            "/api/v1/logs/\(escaped)?errors=\(errors ? "true" : "false")&lines=\(safeLines)"
        )
    }

    func automationJobs() async throws -> [AutomationJob] {
        let response: AutomationJobsResponse = try await request("/api/v1/automation")
        return response.jobs
    }

    func storeAutomationJobs() async throws -> [StoreAutomationJob] {
        let response: StoreAutomationJobsResponse = try await request("/api/v1/store-automation")
        return response.jobs
    }

    func runStoreAutomationJob(_ job: String) async throws -> StoreAutomationRunResponse {
        let escaped = job.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? job
        return try await request(
            "/api/v1/store-automation/\(escaped)/run",
            method: "POST",
            authenticated: true,
            timeout: 600
        )
    }

    func automationAction(job: String, action: String) async throws -> AutomationJob {
        let escaped = job.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? job
        let response: AutomationActionResponse = try await request(
            "/api/v1/automation/\(escaped)/\(action)",
            method: "POST",
            authenticated: true
        )
        return response.job
    }
}

struct MediaVisualSuggestion {
    let title: String?
    let type: String?
    let recognizedText: [String]

    var summary: String {
        recognizedText.joined(separator: " • ")
    }
}

enum MediaVisualAnalyzer {
    private static let networkNames: [(needle: String, display: String)] = [
        ("nickelodeon", "Nickelodeon"),
        ("nick at nite", "Nick at Nite"),
        ("cartoon network", "Cartoon Network"),
        ("toon disney", "Toon Disney"),
        ("disney channel", "Disney Channel"),
        ("fox kids", "Fox Kids"),
        ("kids wb", "Kids WB"),
        ("kids' wb", "Kids WB"),
        ("boomerang", "Boomerang"),
        ("adult swim", "Adult Swim"),
        ("comedy central", "Comedy Central"),
        ("pbs kids", "PBS Kids"),
        ("mtv", "MTV"),
        ("vh1", "VH1")
    ]

    static func analyze(frameURLs: [URL]) async -> MediaVisualSuggestion {
        guard !frameURLs.isEmpty else {
            return MediaVisualSuggestion(title: nil, type: nil, recognizedText: [])
        }

        var allText: [String] = []
        for url in frameURLs {
            if let text = await recognizeText(in: url) {
                allText.append(contentsOf: text)
            }
        }

        var seen = Set<String>()
        let unique = allText
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .filter { value in
                let key = value.lowercased()
                guard !seen.contains(key) else { return false }
                seen.insert(key)
                return true
            }

        let joined = unique.joined(separator: " ").lowercased()
        let detectedNetwork = networkNames.first { joined.contains($0.needle) }?.display
        let detectedType = inferType(from: joined)
        let phrase = bestPhrase(from: unique, joined: joined)
        let year = extractYear(from: joined)

        var titleParts: [String] = []
        if let detectedNetwork {
            titleParts.append(detectedNetwork)
        }
        if let phrase, !titleParts.contains(where: { $0.caseInsensitiveCompare(phrase) == .orderedSame }) {
            titleParts.append(phrase)
        }
        if let year {
            titleParts.append(year)
        }

        let title = titleParts.isEmpty ? nil : titleParts.joined(separator: " - ")
        return MediaVisualSuggestion(
            title: title,
            type: detectedType,
            recognizedText: Array(unique.prefix(12))
        )
    }

    private static func recognizeText(in url: URL) async -> [String]? {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let image = NSImage(data: data),
                  let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
            else {
                return nil
            }

            return try await Task.detached(priority: .userInitiated) {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.minimumTextHeight = 0.02

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                try handler.perform([request])

                return (request.results ?? []).compactMap {
                    $0.topCandidates(1).first?.string
                }
            }.value
        } catch {
            return nil
        }
    }

    private static func inferType(from text: String) -> String? {
        let bumperPhrases = [
            "we'll be right back", "well be right back", "be right back",
            "up next", "coming up", "back to"
        ]
        if bumperPhrases.contains(where: { text.contains($0) }) {
            return "bumper"
        }

        let commercialPhrases = [
            "call now", "order now", "limited time", "available now",
            "available at", "save $", "only $", "special offer", "visit www",
            "www.", "while supplies last"
        ]
        if commercialPhrases.contains(where: { text.contains($0) }) {
            return "commercial"
        }

        let promoPhrases = [
            "premieres", "premiere", "tonight", "this saturday", "this sunday",
            "new episode", "all new", "coming this"
        ]
        if promoPhrases.contains(where: { text.contains($0) }) {
            return "promo"
        }

        if networkNames.contains(where: { text.contains($0.needle) }) {
            return "station-id"
        }
        return nil
    }

    private static func bestPhrase(from lines: [String], joined: String) -> String? {
        let canonical: [(needle: String, title: String)] = [
            ("we'll be right back", "We'll Be Right Back"),
            ("well be right back", "We'll Be Right Back"),
            ("up next", "Up Next"),
            ("coming up", "Coming Up"),
            ("back to", "Back To Programming"),
            ("premieres", "Promo"),
            ("premiere", "Promo"),
            ("tonight", "Tonight Promo"),
            ("new episode", "New Episode Promo")
        ]
        if let phrase = canonical.first(where: { joined.contains($0.needle) }) {
            return phrase.title
        }

        let candidates = lines.filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.count >= 4 &&
                trimmed.count <= 60 &&
                trimmed.rangeOfCharacter(from: .letters) != nil
        }
        return candidates.first
    }

    private static func extractYear(from text: String) -> String? {
        let pattern = #"\b(19\d{2}|20\d{2})\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let swiftRange = Range(match.range(at: 1), in: text)
        else {
            return nil
        }
        return String(text[swiftRange])
    }
}

final class NotificationManager {
    static let shared = NotificationManager()

    private init() {}

    func send(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                self.schedule(center: center, title: title, body: body)
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    if granted {
                        self.schedule(center: center, title: title, body: body)
                    }
                }
            default:
                break
            }
        }
    }

    private func schedule(center: UNUserNotificationCenter, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        center.add(request)
    }
}

// MARK: - App Model

private enum DirectPlexSetupError: LocalizedError {
    case invalidURL
    case missingToken
    case rejectedToken
    case server(Int)
    case invalidResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid Plex server address, such as 192.168.1.50 or http://192.168.1.50:32400."
        case .missingToken:
            return "Paste your Plex X-Plex-Token value."
        case .rejectedToken:
            return "Plex rejected the token. Verify the X-Plex-Token value and make sure it belongs to an account that can access this server."
        case .server(let code):
            return "Plex returned HTTP \(code). Verify the server address, port 32400, and token."
        case .invalidResponse:
            return "Plex responded, but the response could not be recognized."
        case .transport(let message):
            return "Could not reach Plex: \(message)"
        }
    }
}

private struct DirectPlexSetup {
    static func normalizeURL(_ raw: String) throws -> URL {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw DirectPlexSetupError.invalidURL }

        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "http://" + text
        }

        guard var components = URLComponents(string: text),
              components.host != nil else {
            throw DirectPlexSetupError.invalidURL
        }

        if components.port == nil {
            components.port = 32400
        }

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.caseInsensitiveCompare("web") == .orderedSame {
            components.path = ""
        } else if !path.isEmpty {
            throw DirectPlexSetupError.invalidURL
        }

        components.query = nil
        components.fragment = nil

        guard let url = components.url else {
            throw DirectPlexSetupError.invalidURL
        }
        return url
    }

    static func normalizeToken(_ raw: String) throws -> String {
        var token = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        guard !token.isEmpty else { throw DirectPlexSetupError.missingToken }

        if let range = token.range(of: "X-Plex-Token=", options: .caseInsensitive) {
            var remainder = String(token[range.upperBound...])
            if let end = remainder.firstIndex(where: { $0 == "&" || $0 == "#" || $0.isWhitespace }) {
                remainder = String(remainder[..<end])
            }
            token = remainder.removingPercentEncoding ?? remainder
        }

        token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { throw DirectPlexSetupError.missingToken }
        return token
    }

    static func save(url: URL, token: String) throws {
        let configDirectory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/plex-curator", isDirectory: true)
        let configURL = configDirectory.appendingPathComponent(".env")

        try FileManager.default.createDirectory(
            at: configDirectory,
            withIntermediateDirectories: true
        )

        let existing = (try? String(contentsOf: configURL, encoding: .utf8)) ?? ""
        var lines = existing.components(separatedBy: .newlines)
        if lines.last == "" { lines.removeLast() }

        var sawURL = false
        var sawToken = false
        for index in lines.indices {
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("PLEX_URL=") {
                lines[index] = "PLEX_URL=\(url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")))"
                sawURL = true
            } else if trimmed.hasPrefix("PLEX_TOKEN=") {
                lines[index] = "PLEX_TOKEN=\(token)"
                sawToken = true
            }
        }
        if !sawURL {
            lines.append("PLEX_URL=\(url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")))")
        }
        if !sawToken {
            lines.append("PLEX_TOKEN=\(token)")
        }

        let output = lines.joined(separator: "\n") + "\n"
        try output.write(to: configURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: configURL.path
        )
    }

    static func verify(url: URL, token: String) async throws -> PlexConfigStatus {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "X-Plex-Token", value: token)]
        guard let requestURL = components?.url else {
            throw DirectPlexSetupError.invalidURL
        }

        var request = URLRequest(url: requestURL)
        request.timeoutInterval = 15
        request.setValue("application/xml", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw DirectPlexSetupError.invalidResponse
            }
            if http.statusCode == 401 {
                throw DirectPlexSetupError.rejectedToken
            }
            guard (200..<300).contains(http.statusCode) else {
                throw DirectPlexSetupError.server(http.statusCode)
            }

            let body = String(data: data, encoding: .utf8) ?? ""
            let name = attribute("friendlyName", in: body)
            let version = attribute("version", in: body)

            try save(url: url, token: token)

            let configURL = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".config/plex-curator/.env")
            return PlexConfigStatus(
                url: url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
                tokenPresent: true,
                configFile: configURL.path,
                connected: true,
                serverName: name,
                serverVersion: version,
                error: nil
            )
        } catch let error as DirectPlexSetupError {
            throw error
        } catch {
            throw DirectPlexSetupError.transport(error.localizedDescription)
        }
    }

    private static func attribute(_ name: String, in xml: String) -> String? {
        let pattern = "\\b\(NSRegularExpression.escapedPattern(for: name))=\"([^\"]+)\""
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: xml,
                range: NSRange(xml.startIndex..<xml.endIndex, in: xml)
              ),
              let range = Range(match.range(at: 1), in: xml) else {
            return nil
        }
        return String(xml[range])
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var status: StatusResponse?
    @Published var plexConfig: PlexConfigStatus?
    @Published var stations: [Station] = []
    @Published var doctor: DoctorResponse?
    @Published var history: [HistoryItem] = []
    @Published var buildHistory: [BuildHistoryItem] = []
    @Published var preview: PreviewResponse?
    @Published var diff: DiffResponse?
    @Published var log: LogResponse?
    @Published var automationJobs: [AutomationJob] = []
    @Published var playlists: [PlaylistSummary] = []
    @Published var playlistLoading = false
    @Published var playlistLoadError: String?
    @Published var schedules: [ScheduleSummary] = []
    @Published var mediaOrganizer: MediaOrganizerResponse?
    @Published var mediaOrganizerScanJob: MediaOrganizerScanJob?
    @Published var mediaOrganizerScanning = false
    @Published var mediaOrganizerPresets: [MediaOrganizerPreset] = []
    @Published var analyzedMediaItems: [String: MediaOrganizerItem] = [:]
    @Published var error: String?
    @Published var message: String?
    @Published var loading = false
    @Published private(set) var dashboardLoadErrors: [String] = []

    let api = APIClient()

    func bootstrap() async { await refreshDashboard() }

    func refreshDashboard() async {
        loading = true
        defer { loading = false }

        async let currentStatus = api.status()
        async let currentStations = api.stations()
        async let currentDoctor = api.doctor()

        var failures: [String] = []
        do {
            status = try await currentStatus
        } catch {
            status = nil
            failures.append("API status: " + error.localizedDescription)
        }
        do {
            stations = try await currentStations
        } catch {
            failures.append("Stations: " + error.localizedDescription)
        }
        do {
            doctor = try await currentDoctor
        } catch {
            failures.append("Diagnostics: " + error.localizedDescription)
        }
        dashboardLoadErrors = failures

        if let recentBuilds = try? await api.buildHistory(limit: 8) {
            buildHistory = recentBuilds
        }
        if BuildFlavor.current.supportsLaunchAgentManagement,
           let jobs = try? await api.automationJobs() {
            automationJobs = jobs
        }
    }

    func loadPlexConfig() async {
        do {
            plexConfig = try await api.plexConfig()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func savePlexConfig(url: String, token: String?) async -> Bool {
        await savePlexConfig(url: url, token: token, firstRun: false)
    }

    func savePlexConfig(url: String, token: String?, firstRun: Bool) async -> Bool {
        do {
            let result: PlexConfigStatus
            if firstRun && !BuildFlavor.current.isAppStore {
                let normalizedURL = try DirectPlexSetup.normalizeURL(url)
                let normalizedToken = try DirectPlexSetup.normalizeToken(token ?? "")
                result = try await DirectPlexSetup.verify(
                    url: normalizedURL,
                    token: normalizedToken
                )
            } else if firstRun {
                result = try await api.setupPlexConfig(url: url, token: token)
            } else {
                result = try await api.savePlexConfig(url: url, token: token)
            }
            plexConfig = result
            message = result.connected == true
                ? "Plex connection saved and verified."
                : "Plex settings saved. Connection still needs attention."
            error = result.error
            await refreshHealth()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func refreshHealth() async {
        // Fetch status first: a failed diagnostics endpoint should not hide a
        // healthy API/Plex connection, and an unreachable API must not leave
        // stale green status indicators on screen.
        do {
            status = try await api.status()
        } catch {
            status = nil
            doctor = nil
            self.error = "Local API unavailable: " + error.localizedDescription
            return
        }

        do {
            doctor = try await api.doctor()
            error = nil
            message = "Diagnostics refreshed."
        } catch {
            doctor = nil
            self.error = "The API is responding, but diagnostics failed: " + error.localizedDescription
        }
    }

    func refreshAllStations(dryRun: Bool) async -> RefreshAllResponse? {
        loading = true
        defer { loading = false }
        do {
            let response = try await api.refreshAllStations(dryRun: dryRun)
            let succeeded = response.results.filter(\.ok).count
            let failed = response.results.count - succeeded

            if dryRun {
                message = failed == 0
                    ? "Dry run checked \(succeeded) enabled station\(succeeded == 1 ? "" : "s"). No Plex changes were made."
                    : "Dry run checked \(succeeded) station\(succeeded == 1 ? "" : "s"); \(failed) need attention."
            } else {
                message = failed == 0
                    ? "Refreshed \(succeeded) enabled station\(succeeded == 1 ? "" : "s")."
                    : "Refreshed \(succeeded) station\(succeeded == 1 ? "" : "s"); \(failed) failed."
                NotificationManager.shared.send(
                    title: "Plex Curator",
                    body: message ?? "Station refresh completed."
                )
            }

            if let recentBuilds = try? await api.buildHistory(limit: 8) {
                buildHistory = recentBuilds
            }
            if failed > 0 {
                let names = response.results
                    .filter { !$0.ok }
                    .map(\.stationId)
                    .joined(separator: ", ")
                error = "Station action failed for: \(names)"
            } else {
                error = nil
            }
            return response
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func loadPreview(_ station: Station) async {
        do { preview = try await api.preview(station.id); error = nil }
        catch { self.error = error.localizedDescription }
    }

    func loadDiff(_ station: Station) async {
        do { diff = try await api.diff(station.id); error = nil }
        catch { self.error = error.localizedDescription }
    }

    func dryRun(_ station: Station) async {
        do {
            _ = try await api.refresh(station.id, dryRun: true)
            message = "Dry run completed. No Plex changes were made."
            diff = try await api.diff(station.id)
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    func refresh(_ station: Station) async {
        do {
            let r = try await api.refresh(station.id, dryRun: false)
            message = "Refreshed \(r.playlist ?? station.name) with \(r.itemCount ?? 0) items."
            NotificationManager.shared.send(
                title: "Plex Curator",
                body: "Refreshed \(r.playlist ?? station.name) with \(r.itemCount ?? 0) items."
            )
            preview = nil
            diff = nil
            await refreshDashboard()
        } catch { self.error = error.localizedDescription }
    }

    func createStation(_ request: StationCreateRequest) async -> Station? {
        do {
            let created = try await api.createStation(request)
            stations.append(created)
            stations.sort {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            message = "Created \(created.name)."
            error = nil
            return created
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func updateStation(_ station: Station, request: StationUpdateRequest) async -> Station? {
        do {
            let updated = try await api.updateStation(station.id, request: request)
            if let index = stations.firstIndex(where: { $0.id == updated.id }) {
                stations[index] = updated
            }
            message = "Saved \(updated.name)."
            error = nil
            return updated
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func setStationEnabled(_ station: Station, enabled: Bool) async -> Station? {
        let request = StationUpdateRequest(
            name: station.name,
            description: station.description ?? "",
            enabled: enabled,
            playlist: station.playlist,
            preset: station.preset,
            yearMin: station.yearMin,
            yearMax: station.yearMax,
            kidsOnly: station.kidsOnly,
            adult: station.adult,
            perShow: station.perShow,
            total: station.total,
            avoidRecent: station.avoidRecent,
            minShowGap: station.minShowGap,
            seasonal: station.seasonal,
            specialEvery: station.specialEvery,
            interstitialPlaylists: station.interstitialPlaylists,
            interstitialPools: station.interstitialPools,
            interstitialSequence: station.interstitialSequence ?? [],
            interstitialBreakPattern: station.interstitialBreakPattern ?? [],
            interstitialEvery: station.interstitialEvery,
            interstitialCount: station.interstitialCount,
            runtimeBlockMinutes: station.runtimeBlockMinutes,
            runtimeBlockCount: station.runtimeBlockCount,
            unwatched: station.unwatched,
            syncWatchProgress: station.syncWatchProgress,
            includeShows: station.includeShows,
            excludeShows: station.excludeShows
        )
        guard let updated = await updateStation(station, request: request) else { return nil }
        message = "\\(updated.name) is now \\(updated.enabled ? \"enabled\" : \"disabled\")."
        return updated
    }

    func cloneStation(_ station: Station, request: StationCloneRequest) async -> Station? {
        do {
            let created = try await api.cloneStation(station.id, request: request)
            stations.append(created)
            stations.sort {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            message = "Duplicated \(station.name) as \(created.name)."
            error = nil
            return created
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func deleteStation(_ station: Station) async -> Bool {
        do {
            let result = try await api.deleteStation(station.id)
            stations.removeAll { $0.id == station.id }
            preview = nil
            diff = nil
            message = result.backup.map {
                "Deleted \(station.name). Safety backup: \($0)"
            } ?? "Deleted \(station.name). Plex playlist and history were preserved."
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func loadStations() async {
        do {
            stations = try await api.stations()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func updateSchedule(_ schedule: ScheduleSummary, request: ScheduleUpdateRequest) async -> ScheduleSummary? {
        do {
            let updated = try await api.updateSchedule(id: schedule.id, request: request)
            if let index = schedules.firstIndex(where: { $0.id == updated.id }) { schedules[index] = updated }
            message = "Saved \(updated.id.replacingOccurrences(of: "-", with: " ").capitalized)."
            error = nil
            return updated
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func loadSchedules() async {
        do {
            schedules = try await api.schedules()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func renamePlaylist(_ playlist: PlaylistSummary, to newName: String) async -> PlaylistSummary? {
        do {
            let updated = try await api.renamePlaylist(currentName: playlist.title, newName: newName)
            if let index = playlists.firstIndex(where: { $0.id == playlist.id }) { playlists[index] = updated }
            playlists.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            message = "Renamed \(playlist.title) to \(updated.title)."
            error = nil
            return updated
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func deletePlaylist(_ playlist: PlaylistSummary) async -> Bool {
        do {
            try await api.deletePlaylist(name: playlist.title)
            playlists.removeAll { $0.id == playlist.id }
            message = "Deleted playlist \(playlist.title)."
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func deduplicatePlaylist(_ playlist: PlaylistSummary) async -> Int? {
        do {
            let result = try await api.deduplicatePlaylist(name: playlist.title)
            if let index = playlists.firstIndex(where: { $0.id == playlist.id }) {
                let current = playlists[index]
                playlists[index] = PlaylistSummary(
                    title: current.title,
                    itemCount: result.itemCount,
                    ratingKey: current.ratingKey,
                    playlistType: current.playlistType,
                    smart: current.smart,
                    updatedAt: current.updatedAt
                )
            }
            message = result.removedCount == 0
                ? "No duplicate entries found in \(playlist.title)."
                : "Removed \(result.removedCount) duplicate entr\(result.removedCount == 1 ? "y" : "ies") from \(playlist.title)."
            error = nil
            return result.removedCount
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func copyPlaylist(_ playlist: PlaylistSummary, to newName: String) async -> PlaylistSummary? {
        do {
            let created = try await api.copyPlaylist(currentName: playlist.title, newName: newName)
            playlists.append(created)
            playlists.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            message = "Created \(created.title) from \(playlist.title)."
            error = nil
            return created
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func removePlaylistItem(_ item: MediaItem, from playlist: PlaylistSummary) async -> Bool {
        guard let playlistItemId = item.playlistItemId else {
            error = "This playlist item does not include a Plex playlist item identifier."
            return false
        }
        do {
            _ = try await api.removePlaylistItem(name: playlist.title, playlistItemId: playlistItemId)
            message = "Removed \(item.displayTitle) from \(playlist.title)."
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func movePlaylistItem(_ item: MediaItem, in playlist: PlaylistSummary, direction: String) async -> Bool {
        guard let playlistItemId = item.playlistItemId else {
            error = "This playlist item does not include a Plex playlist item identifier."
            return false
        }
        do {
            let result = try await api.movePlaylistItem(
                name: playlist.title,
                playlistItemId: playlistItemId,
                direction: direction
            )
            if result.moved {
                message = "Moved \(item.displayTitle) \(direction)."
            }
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func loadPlaylists() async {
        guard !playlistLoading else { return }
        playlistLoading = true
        defer { playlistLoading = false }
        do {
            playlists = try await api.playlists()
            playlistLoadError = nil
        } catch {
            playlistLoadError = error.localizedDescription
        }
    }

    func loadMediaOrganizerPresets() async {
        do {
            mediaOrganizerPresets = try await api.mediaOrganizerPresets()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func saveMediaOrganizerPreset(
        id: String?,
        name: String,
        description: String,
        excludePatterns: [String],
        createNew: Bool = false
    ) async -> MediaOrganizerPreset? {
        do {
            let preset: MediaOrganizerPreset
            if let id, !id.isEmpty, !createNew {
                preset = try await api.updateMediaOrganizerPreset(
                    id: id,
                    name: name,
                    description: description,
                    excludePatterns: excludePatterns
                )
            } else {
                preset = try await api.createMediaOrganizerPreset(
                    name: name,
                    description: description,
                    excludePatterns: excludePatterns
                )
            }
            await loadMediaOrganizerPresets()
            message = "Saved Media Organizer preset \(preset.name)."
            error = nil
            return preset
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func deleteMediaOrganizerPreset(id: String) async -> Bool {
        do {
            try await api.deleteMediaOrganizerPreset(id: id)
            await loadMediaOrganizerPresets()
            message = "Deleted Media Organizer preset."
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func scanMediaOrganizer(
        path: String,
        destination: String?,
        recursive: Bool,
        excludePatterns: [String],
        folderMode: String
    ) async {
        analyzedMediaItems.removeAll()
        mediaOrganizer = nil
        mediaOrganizerScanJob = nil
        mediaOrganizerScanning = true
        defer { mediaOrganizerScanning = false }

        do {
            var job = try await api.startMediaOrganizerScanJob(
                path: path,
                destination: destination,
                recursive: recursive,
                excludePatterns: excludePatterns,
                folderMode: folderMode
            )
            mediaOrganizerScanJob = job
            error = nil

            while job.isActive {
                try await Task.sleep(nanoseconds: 500_000_000)
                job = try await api.mediaOrganizerScanJob(id: job.id)
                mediaOrganizerScanJob = job
            }

            switch job.status {
            case "completed":
                if let result = job.result {
                    mediaOrganizer = result
                    message = "Media scan completed: \(result.totalFound ?? result.count) videos found, \(result.excludedCount ?? 0) excluded."
                    error = nil
                } else {
                    self.error = "Media scan completed without a result."
                }
            case "cancelled":
                message = "Media scan cancelled."
                error = nil
            case "failed":
                self.error = job.error ?? "Media scan failed."
            default:
                break
            }
        } catch is CancellationError {
            message = "Media scan polling stopped."
        } catch {
            self.error = error.localizedDescription
        }
    }

    func cancelMediaOrganizerScan() async {
        guard let job = mediaOrganizerScanJob, job.isActive else { return }
        do {
            mediaOrganizerScanJob = try await api.cancelMediaOrganizerScanJob(id: job.id)
            message = "Media scan cancellation requested."
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func analyzeMediaOrganizerItem(
        source: String,
        destination: String?,
        folderMode: String
    ) async -> MediaOrganizerItem? {
        do {
            let item = try await api.analyzeMediaOrganizerItem(
                source: source,
                destination: destination,
                folderMode: folderMode
            )
            analyzedMediaItems[source] = item
            error = nil
            return item
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    func applyMediaOrganizer(
        path: String,
        destination: String?,
        recursive: Bool,
        folderMode: String,
        includeLowConfidence: Bool,
        deleteExcluded: Bool,
        rescanPlex: Bool,
        excludePatterns: [String],
        overrides: [MediaOrganizerOverrideRequest]
    ) async -> Bool {
        loading = true
        defer { loading = false }
        do {
            let result = try await api.applyMediaOrganizer(
                path: path,
                destination: destination,
                recursive: recursive,
                folderMode: folderMode,
                includeLowConfidence: includeLowConfidence,
                deleteExcluded: deleteExcluded,
                rescanPlex: rescanPlex,
                excludePatterns: excludePatterns,
                overrides: overrides
            )
            mediaOrganizer = result
            let moved = result.appliedCount ?? 0
            let skipped = result.skippedCount ?? 0
            let deleted = result.deletedExcludedCount ?? 0
            let rescanText: String
            if result.plexRescanRequested == true {
                let libraries = result.plexLibrariesRefreshed ?? []
                let rescanErrors = result.plexRescanErrors?.count ?? 0
                if result.plexRescanScope == "none" {
                    rescanText = " No Plex library refresh was needed."
                } else if libraries.isEmpty {
                    rescanText = " Plex refresh completed with no matching library updates."
                } else {
                    let names = libraries.joined(separator: ", ")
                    let fallback = result.plexRescanScope == "all-fallback"
                        ? " (safe full-library fallback)"
                        : ""
                    rescanText = " Refreshed Plex: \(names)\(fallback)\(rescanErrors > 0 ? " with \(rescanErrors) error(s)" : "")."
                }
            } else {
                rescanText = ""
            }
            message = "Media Organizer changed \(moved) file\(moved == 1 ? "" : "s"); skipped \(skipped); deleted \(deleted) excluded." + rescanText
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func loadHistory(stationID: String? = nil, limit: Int = 150) async {
        do {
            history = try await api.history(stationID: stationID, limit: limit)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func loadLogs(job: String, errors: Bool, lines: Int = 250) async {
        do {
            log = try await api.logs(job: job, errors: errors, lines: lines)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func loadAutomation() async {
        do {
            automationJobs = try await api.automationJobs()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func automationAction(_ job: AutomationJob, action: String) async {
        do {
            let updated = try await api.automationAction(job: job.name, action: action)
            if let index = automationJobs.firstIndex(where: { $0.name == updated.name }) {
                automationJobs[index] = updated
            } else {
                automationJobs.append(updated)
            }
            message = "\(job.name): \(action) completed."
            NotificationManager.shared.send(
                title: "Plex Curator Automation",
                body: "\(job.name): \(action) completed."
            )
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

enum PlexAppearance: String, CaseIterable, Identifiable {
    case midnightAmber
    case slateIvory
    case system

    static let preferenceKey = "plexCurator.appearance"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .midnightAmber: return "Midnight Amber"
        case .slateIvory: return "Slate & Ivory"
        case .system: return "System Appearance"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .midnightAmber: return .dark
        case .slateIvory: return .light
        case .system: return nil
        }
    }
}

struct PlexTheme {
    let appearance: PlexAppearance

    // Dynamic AppKit colors follow the window's native appearance, including sheets.
    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1
            )
        }))
    }

    var accent: Color {
        appearance == .system ? .accentColor : Self.adaptive(light: 0x925A0B, dark: 0xF5B942)
    }

    var sidebar: Color {
        appearance == .system ? .clear : Self.adaptive(light: 0xE7E3DB, dark: 0x101827)
    }

    var pageBackground: Color {
        appearance == .system ? Color(nsColor: .windowBackgroundColor) : Self.adaptive(light: 0xF3F0E9, dark: 0x151F30)
    }

    var surface: Color {
        appearance == .system ? Color(nsColor: .controlBackgroundColor) : Self.adaptive(light: 0xFFFCF7, dark: 0x1E2A3D)
    }

    var cardBorder: Color {
        appearance == .system ? Color(nsColor: .separatorColor) : Self.adaptive(light: 0xC3C0B9, dark: 0x52647D)
    }

    var softFill: Color {
        appearance == .system ? Color.secondary.opacity(0.08) : Self.adaptive(light: 0xEAE6DE, dark: 0x263449)
    }
}

private struct PlexThemeKey: EnvironmentKey {
    static let defaultValue = PlexTheme(appearance: .system)
}

extension EnvironmentValues {
    var plexTheme: PlexTheme {
        get { self[PlexThemeKey.self] }
        set { self[PlexThemeKey.self] = newValue }
    }
}

// MARK: - App

@main
struct PlexCuratorMacApp: App {
    @NSApplicationDelegateAdaptor(PlexCuratorApplicationDelegate.self)
    private var applicationDelegate

    @StateObject private var model = AppModel()
    @AppStorage(PlexAppearance.preferenceKey) private var appearance = PlexAppearance.system

    var body: some Scene {
        WindowGroup("Plex Curator") {
            RootView()
                .environmentObject(model)
                .environment(\.plexTheme, PlexTheme(appearance: appearance))
                .preferredColorScheme(appearance.colorScheme)
                .frame(minWidth: 980, minHeight: 650)
                .task {
                    if BuildFlavor.current.isAppStore {
                        do {
                            try await AppStoreBackendRuntime.shared.ensureRunning()
                        } catch {
                            model.error = error.localizedDescription
                            return
                        }
                    }
                    await model.bootstrap()

                    if BuildFlavor.current.isAppStore {
                        StoreAutomationManager.shared.refresh()
                        StoreAutomationScheduler.shared.start(api: model.api)
                    }
                }
        }
    }
}

// MARK: - Views

struct RootView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @AppStorage("plexCurator.onboarding.complete") private var onboardingComplete = false
    @State private var showOnboarding = false

    var body: some View {
        NavigationView {
            List {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.accentColor.opacity(0.16))
                        Image(systemName: "play.rectangle.on.rectangle.fill")
                            .font(.system(size: 21, weight: .semibold))
                            .foregroundColor(.accentColor)
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Plex Curator")
                            .font(.headline)
                        Text("Media control center")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 6)

                Section("Library") {
                    NavigationLink(destination: DashboardView()) { Label("Dashboard", systemImage: "square.grid.2x2") }
                    NavigationLink(destination: StationsView()) { Label("Stations", systemImage: "tv") }
                    NavigationLink(destination: SchedulesView()) { Label("Schedules", systemImage: "calendar") }
                    NavigationLink(destination: WatchPartyView()) { Label("Watch Party", systemImage: "person.2") }
                    NavigationLink(destination: PlaylistsView()) { Label("Playlists", systemImage: "rectangle.stack") }
                    NavigationLink(destination: WishlistView()) { Label("Wishlist", systemImage: "checklist") }
                    NavigationLink(destination: HistoryView()) { Label("History", systemImage: "clock.arrow.circlepath") }
                }

                Section("Tools") {
                    NavigationLink(destination: MediaOrganizerView()) { Label("Media Organizer", systemImage: "folder.badge.gearshape") }
                    NavigationLink(destination: MovieCuratorView()) { Label("Movie Curator", systemImage: "film.stack") }
                }

                Section("System") {
                    NavigationLink(destination: HealthView()) { Label("Health", systemImage: "heart.text.square") }
                    if BuildFlavor.current.supportsAutomationManagement {
                        NavigationLink(destination: AutomationView()) { Label("Automation", systemImage: "clock.badge.checkmark") }
                    }
                    if BuildFlavor.current.supportsExternalLogFiles {
                        NavigationLink(destination: LogsView()) { Label("Logs", systemImage: "doc.text.magnifyingglass") }
                    }
                    NavigationLink(destination: SettingsView()) { Label("Settings", systemImage: "gearshape") }
                }

                Section {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(model.status == nil ? Color.orange : Color.green)
                                .frame(width: 8, height: 8)
                            Text(model.status == nil ? "API Offline" : "API Connected")
                                .font(.caption.weight(.semibold))
                        }
                        Text("Plex Curator v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown")")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            }
            .listStyle(SidebarListStyle())
            .frame(minWidth: 230, idealWidth: 240, maxWidth: 270)
            .background(theme.sidebar)

            DashboardView()
        }
        .overlay(alignment: .bottom) {
            if let error = model.error {
                notice(icon: "exclamationmark.triangle.fill", text: error) { model.error = nil }
            } else if let message = model.message {
                notice(icon: "checkmark.circle.fill", text: message) { model.message = nil }
            }
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView(
                isPresented: $showOnboarding,
                onboardingComplete: $onboardingComplete
            )
            .environmentObject(model)
        }
        .task {
            await checkOnboarding()
        }
        .tint(theme.accent)
        .background(theme.pageBackground)
    }

    private func checkOnboarding() async {
        await model.loadPlexConfig()
        if model.plexConfig?.tokenPresent == true {
            onboardingComplete = true
            return
        }
        if !onboardingComplete {
            showOnboarding = true
        }
    }

    private func notice(icon: String, text: String, dismiss: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.headline)
            Text(text)
                .lineLimit(2)
            Spacer(minLength: 16)
            Button("Dismiss", action: dismiss)
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: 680)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(radius: 8, y: 3)
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }
}

struct OnboardingView: View {
    @EnvironmentObject var model: AppModel
    @Binding var isPresented: Bool
    @Binding var onboardingComplete: Bool

    @State private var step = 0
    @State private var plexURL = "http://127.0.0.1:32400"
    @State private var plexToken = ""
    @State private var saving = false
    @State private var connectionMessage: String?
    @State private var backendVersion: String?
    @State private var showTokenHelp = false

    private let totalSteps = 3

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(width: 720, height: 620)
        .task {
            await model.loadPlexConfig()
            if let saved = model.plexConfig {
                plexURL = saved.url
            }
            backendVersion = (try? await model.api.ping())?.curatorVersion
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.accentColor.opacity(0.16))
                Image(systemName: "play.rectangle.on.rectangle.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.accentColor)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text("Plex Curator")
                    .font(.title2.bold())
                Text("First-time setup")
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Text("Step \(step + 1) of \(totalSteps)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ProgressView(value: Double(step + 1), total: Double(totalSteps))
                    .frame(width: 150)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0:
            welcomeStep
        case 1:
            connectionStep
        default:
            completeStep
        }
    }

    private var welcomeStep: some View {
        VStack(spacing: 20) {
            Image(systemName: "tv.and.mediabox")
                .font(.system(size: 64))
                .foregroundColor(.accentColor)

            Text("Welcome to Plex Curator")
                .font(.largeTitle.bold())

            Text(BuildFlavor.current.onboardingDescription)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .frame(maxWidth: 500)

            VStack(alignment: .leading, spacing: 11) {
                Label("No Terminal setup required", systemImage: "checkmark.circle.fill")
                Label("Your Plex token stays on this Mac", systemImage: "lock.fill")
                Label("Existing stations and state are preserved on upgrades", systemImage: "externaldrive.fill.badge.checkmark")
            }
            .frame(maxWidth: 500, alignment: .leading)
            .padding(16)
            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(32)
    }

    private var connectionStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Connect to Plex")
                .font(.title.bold())

            Text("Enter the address of your Plex Media Server and your Plex token. If Plex runs on this Mac, the default address below is usually correct.")
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Plex server URL")
                    .font(.headline)
                TextField("http://127.0.0.1:32400", text: $plexURL)
                    .foregroundColor(.primary)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Plex token")
                        .font(.headline)

                    Spacer()

                    Button(showTokenHelp ? "Hide token help" : "How do I get my token?") {
                        withAnimation {
                            showTokenHelp.toggle()
                        }
                    }
                    .buttonStyle(.link)
                }

                SecureField("Paste your Plex token or X-Plex-Token value", text: $plexToken)
                    .foregroundColor(.primary)
                    .textFieldStyle(RoundedBorderTextFieldStyle())

                if showTokenHelp {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("1. Sign in to Plex Web and open a movie or TV episode.")
                        Text("2. Open the item’s menu and choose Get Info.")
                        Text("3. Choose View XML.")
                        Text("4. In the XML page URL, copy only the value after X-Plex-Token=.")
                        Text("You can also paste the full X-Plex-Token=… text here; Plex Curator will extract the token automatically.")

                        Link(
                            "Open Plex’s official token instructions",
                            destination: URL(string: "https://support.plex.tv/articles/204059436-finding-an-authentication-token-x-plex-token/")!
                        )
                        .padding(.top, 2)
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(10)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            Text(BuildFlavor.current.tokenStorageDescription)
                .font(.caption)
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("App version: Plex Curator \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown")")
                Text(
                    backendVersion.map { "Connected backend: Plex Curator \($0)" }
                        ?? "Connected backend: not detected (Direct setup does not require it)"
                )
            }
            .font(.caption2)
            .foregroundColor(.secondary)

            if let connectionMessage {
                Label(
                    connectionMessage,
                    systemImage: model.plexConfig?.connected == true
                        ? "checkmark.circle.fill"
                        : "exclamationmark.triangle.fill"
                )
                .foregroundColor(model.plexConfig?.connected == true ? .green : .orange)
                .textSelection(.enabled)
            }

            Spacer()
        }
        .padding(32)
    }

    private var completeStep: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 68))
                .foregroundColor(.green)

            Text("Plex Curator is ready")
                .font(.largeTitle.bold())

            if let server = model.plexConfig?.serverName {
                Text("Connected to \(server).")
                    .font(.title3)
            }

            Text("You can now build stations, curate playlists, organize media, manage automation, and monitor Health and Logs from the app.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .frame(maxWidth: 500)

            Text("You can change Plex connection details later in Settings → Plex Connection.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(32)
    }

    private var footer: some View {
        HStack {
            if step == 0 {
                Button("Set Up Later") {
                    isPresented = false
                }
            } else if step == 1 {
                Button("Back") {
                    step = 0
                    connectionMessage = nil
                }
            }

            Spacer()

            if step == 0 {
                Button("Continue") {
                    step = 1
                }
                .keyboardShortcut(.defaultAction)
            } else if step == 1 {
                Button(saving ? "Testing…" : "Save & Test Plex") {
                    Task { await saveAndTest() }
                }
                .disabled(
                    saving
                    || plexURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || (model.plexConfig?.tokenPresent != true
                        && plexToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                )
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Open Dashboard") {
                    onboardingComplete = true
                    isPresented = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
    }

    private func saveAndTest() async {
        saving = true
        connectionMessage = nil
        defer { saving = false }

        let token = plexToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = await model.savePlexConfig(
            url: plexURL.trimmingCharacters(in: .whitespacesAndNewlines),
            token: token.isEmpty ? nil : token,
            firstRun: true
        )

        guard saved else {
            connectionMessage = model.error ?? "Could not save Plex settings."
            return
        }

        if model.plexConfig?.connected == true {
            connectionMessage = "Connection verified."
            plexToken = ""
            step = 2
        } else {
            connectionMessage = model.plexConfig?.error
                ?? "Settings were saved, but Plex could not be reached."
        }
    }
}

struct PlexCardGroupBoxStyle: GroupBoxStyle {
    @Environment(\.plexTheme) private var theme
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            configuration.label
                .font(.headline)
                .foregroundColor(.primary)
            configuration.content
                .foregroundColor(.primary)
        }
        .padding(16)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 8, y: 2)
    }
}

struct StatusBadge: View {
    let text: String
    let good: Bool
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(good ? Color.green : Color.orange).frame(width: 8, height: 8)
            Text(text).font(.caption)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            (good ? Color.green : Color.orange).opacity(0.10),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .stroke((good ? Color.green : Color.orange).opacity(0.20), lineWidth: 1)
        )
    }
}

enum DashboardDestination {
    case health
    case automation
    case mediaOrganizer
    case settings
}

struct DashboardAttentionItem: Identifiable {
    var id: String { title + detail }
    let icon: String
    let title: String
    let detail: String
    let critical: Bool
    let destination: DashboardDestination?
    let actionTitle: String?
}

struct DashboardView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var confirmRefreshAll = false
    @State private var lastBulkResult: RefreshAllResponse?
    @State private var showCreateStation = false

    private let metricColumns = [
        GridItem(.flexible(minimum: 180), spacing: 14),
        GridItem(.flexible(minimum: 180), spacing: 14)
    ]

    private var loadedAutomationCount: Int {
        model.automationJobs.filter(\.loaded).count
    }

    private var attentionItems: [DashboardAttentionItem] {
        var items: [DashboardAttentionItem] = []

        if model.status?.plex.connected != true {
            items.append(
                DashboardAttentionItem(
                    icon: "bolt.horizontal.circle.fill",
                    title: "Plex is offline",
                    detail: model.status?.plex.error ?? "The backend cannot currently reach Plex.",
                    critical: true,
                    destination: .settings,
                    actionTitle: "Open Settings"
                )
            )
        }

        if let doctor = model.doctor {
            if doctor.failures > 0 {
                items.append(
                    DashboardAttentionItem(
                        icon: "cross.circle.fill",
                        title: "\(doctor.failures) health check\(doctor.failures == 1 ? "" : "s") failing",
                        detail: doctor.checks
                            .filter { $0.status.uppercased() == "FAIL" || $0.status.uppercased() == "ERROR" }
                            .prefix(3)
                            .map(\.label)
                            .joined(separator: " • "),
                        critical: true,
                        destination: .health,
                        actionTitle: "Open Health"
                    )
                )
            }
            if doctor.warnings > 0 {
                items.append(
                    DashboardAttentionItem(
                        icon: "exclamationmark.triangle.fill",
                        title: "\(doctor.warnings) health warning\(doctor.warnings == 1 ? "" : "s")",
                        detail: doctor.checks
                            .filter { $0.status.uppercased() == "WARN" || $0.status.uppercased() == "WARNING" }
                            .prefix(3)
                            .map(\.label)
                            .joined(separator: " • "),
                        critical: false,
                        destination: .health,
                        actionTitle: "Review Health"
                    )
                )
            }
        }

        let failedJobs = model.automationJobs.filter {
            ($0.lastExitCode ?? 0) != 0
        }
        if !failedJobs.isEmpty {
            items.append(
                DashboardAttentionItem(
                    icon: "clock.badge.exclamationmark.fill",
                    title: "\(failedJobs.count) automation job\(failedJobs.count == 1 ? "" : "s") reported an error",
                    detail: failedJobs.prefix(3).map(\.name).joined(separator: " • "),
                    critical: true,
                    destination: .automation,
                    actionTitle: "Open Automation"
                )
            )
        }

        if let apiServer = model.automationJobs.first(where: { $0.protected && $0.name == "api-server" }),
           !apiServer.loaded {
            items.append(
                DashboardAttentionItem(
                    icon: "server.rack",
                    title: "API LaunchAgent is not loaded",
                    detail: "The app is connected now, but the protected API service is not registered with launchd.",
                    critical: false,
                    destination: .automation,
                    actionTitle: "Open Automation"
                )
            )
        }

        if let scan = model.mediaOrganizerScanJob, scan.isActive {
            let detail: String
            if let total = scan.totalCount, total > 0 {
                detail = "\(scan.processedCount) of \(total) files analyzed • \(Int(scan.elapsedSeconds))s elapsed"
            } else {
                detail = "\(scan.discoveredCount) files discovered • \(Int(scan.elapsedSeconds))s elapsed"
            }
            items.append(
                DashboardAttentionItem(
                    icon: "folder.badge.gearshape",
                    title: "Media Organizer scan is \(scan.status)",
                    detail: detail,
                    critical: false,
                    destination: .mediaOrganizer,
                    actionTitle: "Open Media Organizer"
                )
            )
        }

        return items
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if !model.dashboardLoadErrors.isEmpty {
                    Label(
                        model.dashboardLoadErrors.joined(separator: "\n"),
                        systemImage: "exclamationmark.triangle"
                    )
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                }

                if let status = model.status {
                    metrics(status)

                    if !attentionItems.isEmpty {
                        attentionSection
                    }

                    quickActions(status)

                    if let lastBulkResult {
                        bulkResultSection(lastBulkResult)
                    }

                    recentBuilds

                    GroupBox("Libraries") {
                        VStack(alignment: .leading, spacing: 8) {
                            if status.plex.libraries.isEmpty {
                                Text("No Plex libraries reported.")
                                    .foregroundColor(.secondary)
                            } else {
                                ForEach(status.plex.libraries) { library in
                                    HStack {
                                        Image(systemName: library.type == "movie" ? "film" : "tv")
                                            .frame(width: 20)
                                        Text(library.name)
                                        Spacer()
                                        Text(library.type.capitalized)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    GroupBox("API unavailable") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Start the local backend API:")

                            HStack(spacing: 10) {
                                Text("./plex-curator-api serve")
                                    .font(.system(.body, design: .monospaced))
                                    .textSelection(.enabled)

                                Button {
                                    copyAPIStartCommand()
                                } label: {
                                    Label("Copy Command", systemImage: "doc.on.doc")
                                }
                            }

                            Text("or install/update the API Backend & Automation component from the Plex Curator installer.")
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("Dashboard")
        .tint(theme.accent)
        .sheet(isPresented: $showCreateStation) {
            StationCreateView()
                .environmentObject(model)
                .frame(minWidth: 480, minHeight: 430)
        }
        .alert("Refresh every enabled station?", isPresented: $confirmRefreshAll) {
            Button("Refresh Enabled Stations") {
                Task {
                    lastBulkResult = await model.refreshAllStations(dryRun: false)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This rebuilds \(model.status?.enabledStationCount ?? 0) enabled Plex station playlists. Disabled stations are skipped.")
        }
    }

    private func copyAPIStartCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("./plex-curator-api serve", forType: .string)
        model.message = "Copied API start command."
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Dashboard")
                    .font(.largeTitle.bold())
                Text("Your Plex Curator system at a glance")
                    .foregroundColor(.secondary)
            }
            Spacer()
            StatusBadge(
                text: model.status?.plex.connected == true ? "Plex Connected" : "Offline",
                good: model.status?.plex.connected == true
            )
            Button {
                Task { await model.refreshDashboard() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .disabled(model.loading)
        }
        .padding(.bottom, 2)
    }

    private func metrics(_ status: StatusResponse) -> some View {
        LazyVGrid(columns: metricColumns, alignment: .leading, spacing: 14) {
            metricCard(
                title: "Stations",
                value: "\(status.enabledStationCount) / \(status.stationCount)",
                detail: "enabled / configured",
                icon: "tv"
            )
            metricCard(
                title: "Automation",
                value: "\(loadedAutomationCount) / \(model.automationJobs.count)",
                detail: "LaunchAgents loaded",
                icon: "clock.badge.checkmark"
            )
            metricCard(
                title: "Libraries",
                value: "\(status.plex.libraries.count)",
                detail: status.plex.serverName ?? "Plex server",
                icon: "rectangle.stack"
            )
            metricCard(
                title: "Health",
                value: model.doctor?.result ?? "Unknown",
                detail: "\(model.doctor?.failures ?? 0) failures • \(model.doctor?.warnings ?? 0) warnings",
                icon: "heart.text.square"
            )
        }
    }

    private func metricCard(
        title: String,
        value: String,
        detail: String,
        icon: String
    ) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: icon)
                    Text(title)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                Text(value)
                    .font(.title2.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
            .padding(.vertical, 2)
        }
        .groupBoxStyle(PlexCardGroupBoxStyle())
    }

    private var attentionSection: some View {
        GroupBox("Needs Attention") {
            VStack(spacing: 0) {
                ForEach(Array(attentionItems.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.icon)
                            .foregroundColor(item.critical ? .red : .orange)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.title)
                                .font(.headline)
                            if !item.detail.isEmpty {
                                Text(item.detail)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            if let actionTitle = item.actionTitle,
                               item.destination != nil {
                                attentionLink(item, title: actionTitle)
                                    .font(.caption)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)

                    if index < attentionItems.count - 1 {
                        Divider()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func attentionLink(_ item: DashboardAttentionItem, title: String) -> some View {
        switch item.destination {
        case .some(.health):
            NavigationLink(destination: HealthView()) {
                Label(title, systemImage: "arrow.right.circle")
            }
        case .some(.automation):
            if BuildFlavor.current.supportsAutomationManagement {
                NavigationLink(destination: AutomationView()) {
                    Label(title, systemImage: "arrow.right.circle")
                }
            }
        case .some(.mediaOrganizer):
            NavigationLink(destination: MediaOrganizerView()) {
                Label(title, systemImage: "arrow.right.circle")
            }
        case .some(.settings):
            NavigationLink(destination: SettingsView()) {
                Label(title, systemImage: "arrow.right.circle")
            }
        case .none:
            EmptyView()
        }
    }

    private func quickActions(_ status: StatusResponse) -> some View {
        GroupBox("Quick Actions") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Button {
                        Task {
                            lastBulkResult = await model.refreshAllStations(dryRun: true)
                        }
                    } label: {
                        Label("Dry Run All", systemImage: "shield.checkered")
                    }
                    .disabled(model.loading || status.enabledStationCount == 0)

                    Button {
                        confirmRefreshAll = true
                    } label: {
                        Label("Refresh Enabled Stations", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(model.loading || status.enabledStationCount == 0)
                }

                HStack(spacing: 14) {
                    Button {
                        showCreateStation = true
                    } label: {
                        Label("New Station", systemImage: "plus.circle")
                    }
                    NavigationLink(destination: StationsView()) {
                        Label("Stations", systemImage: "tv")
                    }
                    if BuildFlavor.current.supportsAutomationManagement {
                        NavigationLink(destination: AutomationView()) {
                            Label("Automation", systemImage: "clock.badge.checkmark")
                        }
                    }
                    NavigationLink(destination: HealthView()) {
                        Label("Health", systemImage: "heart.text.square")
                    }
                    NavigationLink(destination: MediaOrganizerView()) {
                        Label("Media Organizer", systemImage: "folder.badge.gearshape")
                    }
                }
                .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func bulkResultSection(_ result: RefreshAllResponse) -> some View {
        let failures = result.results.filter { !$0.ok }
        let successes = result.results.count - failures.count

        return GroupBox(result.dryRun ? "Last Dry Run" : "Last Bulk Refresh") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(
                        "\(successes) succeeded",
                        systemImage: "checkmark.circle.fill"
                    )
                    .foregroundColor(.green)

                    if !failures.isEmpty {
                        Label(
                            "\(failures.count) failed",
                            systemImage: "xmark.circle.fill"
                        )
                        .foregroundColor(.red)
                    }
                    Spacer()
                }

                if result.dryRun {
                    Text("No Plex playlists were changed.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                ForEach(failures.prefix(5)) { failure in
                    HStack(alignment: .top) {
                        Text(failure.stationId)
                            .font(.caption.bold())
                        Spacer()
                        Text(failure.error ?? "Unknown error")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var recentBuilds: some View {
        GroupBox("Recent Programming") {
            VStack(spacing: 0) {
                if model.buildHistory.isEmpty {
                    Text("No station or schedule builds recorded yet.")
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                } else {
                    ForEach(Array(model.buildHistory.prefix(8).enumerated()), id: \.element.id) { index, build in
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: build.channelName.hasPrefix("schedule:") ? "calendar" : "tv")
                                .foregroundColor(.secondary)
                                .frame(width: 20)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(build.displayChannel)
                                    .font(.headline)
                                Text(build.playlistName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(build.itemCount) items")
                                    .font(.caption.bold())
                                Text(build.displayDate)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 7)

                        if index < min(model.buildHistory.count, 8) - 1 {
                            Divider()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct StationsView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var searchText = ""
    @State private var statusFilter = 0
    @State private var showCreateStation = false

    private var filteredStations: [Station] {
        model.stations.filter { station in
            let matchesStatus: Bool
            switch statusFilter {
            case 1: matchesStatus = station.enabled
            case 2: matchesStatus = !station.enabled
            default: matchesStatus = true
            }

            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !query.isEmpty else { return matchesStatus }

            let haystack = [
                station.name,
                station.description ?? "",
                station.playlist,
                station.preset,
                station.includeShows.joined(separator: " "),
                station.excludeShows.joined(separator: " ")
            ].joined(separator: " ").lowercased()

            return matchesStatus && haystack.contains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Stations")
                        .font(.title2.bold())
                    Text("Manage programmed Plex channels and generated lineups.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                StatusBadge(
                    text: "\(model.stations.filter(\.enabled).count) Enabled",
                    good: !model.stations.filter(\.enabled).isEmpty
                )
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            Divider()

            List(filteredStations) { station in
                HStack(spacing: 10) {
                    NavigationLink(destination: StationDetailView(station: station)) {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(theme.accent.opacity(station.enabled ? 0.14 : 0.06))
                                Image(systemName: station.enabled ? "play.tv.fill" : "pause.tv")
                                    .foregroundColor(station.enabled ? theme.accent : .secondary)
                            }
                            .frame(width: 36, height: 36)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(station.name).font(.headline)
                                Text(station.description ?? station.playlist)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 3) {
                                Text("\(station.total) items")
                                Text(station.enabled ? "Enabled" : "Disabled")
                                    .font(.caption2)
                                    .foregroundColor(station.enabled ? .green : .secondary)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { _ = await model.setStationEnabled(station, enabled: !station.enabled) }
                    } label: {
                        Label(
                            station.enabled ? "Disable" : "Enable",
                            systemImage: station.enabled ? "pause.fill" : "play.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(station.enabled ? Color.orange : Color.green)
                    .help(station.enabled ? "Disable this station" : "Enable this station")

                    Menu {
                        Button {
                            Task { await model.loadPreview(station) }
                        } label: {
                            Label("Load Preview", systemImage: "eye")
                        }
                        Button {
                            Task { await model.dryRun(station) }
                        } label: {
                            Label("Dry Run", systemImage: "testtube.2")
                        }
                        Button {
                            Task { await model.loadDiff(station) }
                        } label: {
                            Label("Load Diff", systemImage: "arrow.left.arrow.right")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .help("More station actions")
                }
            }
            .listStyle(InsetListStyle())
        }
        .navigationTitle("Stations")
        .tint(theme.accent)
        .searchable(text: $searchText, prompt: "Search stations or shows")
        .toolbar {
            Picker("Status", selection: $statusFilter) {
                Text("All").tag(0)
                Text("Enabled").tag(1)
                Text("Disabled").tag(2)
            }
            .pickerStyle(SegmentedPickerStyle())
            .frame(width: 220)

            Button {
                showCreateStation = true
            } label: {
                Label("New Station", systemImage: "plus")
            }
        }
        .sheet(isPresented: $showCreateStation) {
            StationCreateView()
                .environmentObject(model)
                .frame(minWidth: 480, minHeight: 430)
        }
    }
}

struct StationDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var station: Station
    @State private var tab = 0
    @State private var confirmRefresh = false
    @State private var showEditor = false
    @State private var showClone = false
    @State private var confirmDelete = false
    @State private var changingEnabledState = false

    init(station: Station) {
        _station = State(initialValue: station)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(station.name).font(.title.bold())
                        StatusBadge(text: station.enabled ? "Enabled" : "Disabled", good: station.enabled)
                    }
                    Text(station.playlist).foregroundColor(.secondary)
                }
                Spacer()
                Button(station.enabled ? "Disable" : "Enable") {
                    changingEnabledState = true
                    Task {
                        if let updated = await model.setStationEnabled(station, enabled: !station.enabled) {
                            station = updated
                        }
                        changingEnabledState = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(station.enabled ? Color.orange : Color.green)
                .disabled(changingEnabledState)
                Button("Edit") { showEditor = true }
                Button("Duplicate") { showClone = true }
                Button("Preview") { tab = 1; Task { await model.loadPreview(station) } }
                Button("Diff") { tab = 2; Task { await model.loadDiff(station) } }
                Button("Dry Run") { Task { await model.dryRun(station) } }
                Button("Refresh") { confirmRefresh = true }.disabled(!station.enabled)
                Button("Delete", role: .destructive) { confirmDelete = true }
            }.padding()

            Picker("", selection: $tab) {
                Text("Overview").tag(0); Text("Preview").tag(1); Text("Diff").tag(2)
            }.pickerStyle(SegmentedPickerStyle()).padding(.horizontal)

            Divider().padding(.top, 10)

            if tab == 0 { overview }
            else if tab == 1 { previewList }
            else { diffView }
        }
        .navigationTitle(station.name)
        .sheet(isPresented: $showEditor) {
            StationEditorView(station: station) { updated in
                station = updated
                model.preview = nil
                model.diff = nil
            }
            .environmentObject(model)
            .frame(minWidth: 620, minHeight: 690)
        }
        .sheet(isPresented: $showClone) {
            StationCloneView(station: station)
                .environmentObject(model)
                .frame(minWidth: 480, minHeight: 360)
        }
        .confirmationDialog(
            "Delete \(station.name)?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Station", role: .destructive) {
                Task {
                    if await model.deleteStation(station) {
                        dismiss()
                    }
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This deletes only the station profile. A safety backup is created first. The Plex playlist and station history are left untouched.")
        }
        .alert(isPresented: $confirmRefresh) {
            Alert(
                title: Text("Refresh \(station.name)?"),
                message: Text("This replaces the station's current Plex playlist."),
                primaryButton: .destructive(Text("Refresh")) { Task { await model.refresh(station) } },
                secondaryButton: .cancel()
            )
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                row("Enabled", station.enabled ? "Yes" : "No")
                row("Preset", station.preset)
                row("Total", "\(station.total)")
                if station.runtimeBlockMinutes > 0 {
                    row(
                        "Broadcast blocks",
                        "\(station.runtimeBlockCount) × \(station.runtimeBlockMinutes) min"
                    )
                }
                row("Per show", "\(station.perShow)")
                row("Show gap", "\(station.minShowGap)")
                row("Avoid recent", "\(station.avoidRecent)")
                row("Seasonal", station.seasonal)
                row("Watch progress", station.syncWatchProgress ? "Follow Plex" : "Independent")
                row("Years", "\(station.yearMin.map(String.init) ?? "…")–\(station.yearMax.map(String.init) ?? "…")")
                row("Included shows", station.includeShows.isEmpty ? "All qualifying" : station.includeShows.joined(separator: ", "))
                row("Excluded shows", station.excludeShows.isEmpty ? "None" : station.excludeShows.joined(separator: ", "))
            }.padding(22)
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(name).foregroundColor(.secondary).frame(width: 130, alignment: .leading)
            Text(value)
            Spacer()
        }
    }

    private var previewList: some View {
        Group {
            if let p = model.preview, p.station.id == station.id {
                List {
                    if let blocks = p.runtimeBlocks, !blocks.isEmpty {
                        Section("Runtime Blocks") {
                            ForEach(blocks) { block in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Block \(block.index)")
                                            .font(.headline)
                                        Text(
                                            "Items \(block.startPosition)–\(block.endPosition) • "
                                            + "\(block.itemCount) items"
                                        )
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(String(format: "%.1f min", block.durationMinutes))
                                        Text(
                                            String(
                                                format: "%+.1f min vs %d",
                                                block.deltaMinutes,
                                                block.targetMinutes
                                            )
                                        )
                                        .font(.caption)
                                        .foregroundColor(block.complete ? .secondary : .orange)
                                    }
                                }
                            }
                        }
                    }

                    Section("Lineup") {
                        ForEach(p.items) { item in
                            Text(item.displayTitle)
                        }
                    }
                }
            } else {
                Button("Load Preview") { Task { await model.loadPreview(station) } }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var diffView: some View {
        Group {
            if let d = model.diff, d.station.id == station.id {
                VStack {
                    HStack(spacing: 25) {
                        metric("KEEP", d.diff.keepCount)
                        metric("ADD", d.diff.addCount)
                        metric("REMOVE", d.diff.removeCount)
                        metric("MOVED", d.diff.movedCount)
                        Spacer()
                    }.padding()

                    HSplitView {
                        List(d.diff.added, id: \.self) { Label($0, systemImage: "plus.circle") }
                        List(d.diff.removed, id: \.self) { Label($0, systemImage: "minus.circle") }
                    }
                }
            } else {
                Button("Load Diff") { Task { await model.loadDiff(station) } }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func metric(_ name: String, _ value: Int) -> some View {
        VStack { Text("\(value)").font(.title2.bold()); Text(name).font(.caption).foregroundColor(.secondary) }
    }
}

struct StationCreateView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var stationId = ""
    @State private var name = ""
    @State private var description = ""
    @State private var playlist = ""
    @State private var preset = "all-cartoons"
    @State private var enabled = true
    @State private var adult = false
    @State private var validationMessage: String?

    private var normalizedId: String {
        stationId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var validId: Bool {
        !normalizedId.isEmpty && normalizedId.allSatisfy {
            $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("New Station").font(.title2.bold())
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Create") { create() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding()

            Divider()

            Form {
                Section("Identity") {
                    TextField("Station ID", text: $stationId)
                        .foregroundColor(.primary)
                    Text("Lowercase letters, numbers, hyphens, and underscores. This ID is permanent.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField("Name (optional)", text: $name)
                        .foregroundColor(.primary)
                    TextField("Description", text: $description)
                        .foregroundColor(.primary)
                    TextField("Plex playlist (optional)", text: $playlist)
                        .foregroundColor(.primary)
                }

                Section("Programming") {
                    Picker("Preset", selection: $preset) {
                        Text("All Cartoons").tag("all-cartoons")
                        Text("80s Cartoons").tag("80s-cartoons")
                        Text("90s Cartoons").tag("90s-cartoons")
                        Text("Saturday Morning").tag("saturday-morning")
                    }
                    Toggle("Enabled", isOn: $enabled)
                    Toggle("Allow adult animation", isOn: $adult)
                    Text("After creation, open Edit Station for the full programming, interstitial, runtime-block, and show-filter controls.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage).foregroundColor(.red)
                    }
                }
            }
            .padding()
        }
    }

    private func create() {
        guard validId else {
            validationMessage = "Enter a valid station ID using lowercase letters, numbers, hyphens, or underscores."
            return
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPlaylist = playlist.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = StationCreateRequest(
            stationId: normalizedId,
            name: trimmedName.isEmpty ? nil : trimmedName,
            description: description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : description.trimmingCharacters(in: .whitespacesAndNewlines),
            playlist: trimmedPlaylist.isEmpty ? nil : trimmedPlaylist,
            preset: preset,
            enabled: enabled,
            adult: adult
        )

        Task {
            if await model.createStation(request) != nil {
                dismiss()
            }
        }
    }
}

struct StationCloneView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let station: Station

    @State private var newStationId: String
    @State private var name: String
    @State private var playlist: String
    @State private var enabled = false
    @State private var validationMessage: String?

    init(station: Station) {
        self.station = station
        _newStationId = State(initialValue: station.id + "-copy")
        _name = State(initialValue: station.name + " Copy")
        _playlist = State(initialValue: station.playlist + " Copy")
    }

    private var normalizedId: String {
        newStationId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var validId: Bool {
        !normalizedId.isEmpty && normalizedId.allSatisfy {
            $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Duplicate Station").font(.title2.bold())
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Duplicate") { duplicate() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding()

            Divider()

            Form {
                Section("Copy of \(station.name)") {
                    TextField("New station ID", text: $newStationId)
                        .foregroundColor(.primary)
                    TextField("Name", text: $name)
                        .foregroundColor(.primary)
                    TextField("Plex playlist", text: $playlist)
                        .foregroundColor(.primary)
                    Toggle("Enable immediately", isOn: $enabled)
                    Text("The duplicate copies all programming rules, filters, interstitial settings, and runtime-block settings. It starts disabled unless you enable it here.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage).foregroundColor(.red)
                    }
                }
            }
            .padding()
        }
    }

    private func duplicate() {
        guard validId else {
            validationMessage = "Enter a valid station ID using lowercase letters, numbers, hyphens, or underscores."
            return
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPlaylist = playlist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedPlaylist.isEmpty else {
            validationMessage = "Name and Plex playlist are required."
            return
        }

        let request = StationCloneRequest(
            newStationId: normalizedId,
            name: trimmedName,
            playlist: trimmedPlaylist,
            enabled: enabled
        )

        Task {
            if await model.cloneStation(station, request: request) != nil {
                dismiss()
            }
        }
    }
}

struct StationEditorView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let original: Station
    let onSaved: (Station) -> Void

    @State private var name: String
    @State private var description: String
    @State private var enabled: Bool
    @State private var playlist: String
    @State private var preset: String
    @State private var yearMin: String
    @State private var yearMax: String
    @State private var kidsOnly: Bool
    @State private var adult: Bool
    @State private var perShow: Int
    @State private var total: Int
    @State private var avoidRecent: Int
    @State private var minShowGap: Int
    @State private var seasonal: String
    @State private var specialEvery: Int
    @State private var interstitialPlaylists: Set<String>
    @State private var interstitialTypes: [String: String]
    @State private var interstitialWeights: [String: Int]
    @State private var breakStyle: String
    @State private var interstitialSequence: [String]
    @State private var interstitialBreakPattern: [InterstitialBreakRule]
    @State private var interstitialEvery: Int
    @State private var interstitialCount: Int
    @State private var runtimeBlockMinutes: Int
    @State private var runtimeBlockCount: Int
    @State private var unwatched: Bool
    @State private var syncWatchProgress: Bool
    @State private var includeShows: String
    @State private var excludeShows: String
    @State private var validationMessage: String?
    @State private var editorSection = 0

    init(station: Station, onSaved: @escaping (Station) -> Void) {
        original = station
        self.onSaved = onSaved
        _name = State(initialValue: station.name)
        _description = State(initialValue: station.description ?? "")
        _enabled = State(initialValue: station.enabled)
        _playlist = State(initialValue: station.playlist)
        _preset = State(initialValue: station.preset)
        _yearMin = State(initialValue: station.yearMin.map(String.init) ?? "")
        _yearMax = State(initialValue: station.yearMax.map(String.init) ?? "")
        _kidsOnly = State(initialValue: station.kidsOnly)
        _adult = State(initialValue: station.adult)
        _perShow = State(initialValue: station.perShow)
        _total = State(initialValue: station.total)
        _avoidRecent = State(initialValue: station.avoidRecent)
        _minShowGap = State(initialValue: station.minShowGap)
        _seasonal = State(initialValue: station.seasonal)
        _specialEvery = State(initialValue: station.specialEvery)
        let savedPools = station.interstitialPools.isEmpty
            ? station.interstitialPlaylists.map {
                InterstitialPool(playlist: $0, type: "general", weight: 1)
            }
            : station.interstitialPools
        _interstitialPlaylists = State(initialValue: Set(savedPools.map(\.playlist)))
        _interstitialTypes = State(
            initialValue: Dictionary(
                uniqueKeysWithValues: savedPools.map { ($0.playlist, $0.type) }
            )
        )
        _interstitialWeights = State(
            initialValue: Dictionary(
                uniqueKeysWithValues: savedPools.map { ($0.playlist, $0.weight) }
            )
        )
        let savedSequence = station.interstitialSequence ?? []
        let savedPattern = station.interstitialBreakPattern ?? []
        _breakStyle = State(
            initialValue: !savedPattern.isEmpty
                ? "cycle"
                : (!savedSequence.isEmpty ? "ordered" : "weighted")
        )
        _interstitialSequence = State(initialValue: savedSequence)
        _interstitialBreakPattern = State(initialValue: savedPattern)
        _interstitialEvery = State(initialValue: station.interstitialEvery)
        _interstitialCount = State(initialValue: station.interstitialCount)
        _runtimeBlockMinutes = State(initialValue: station.runtimeBlockMinutes)
        _runtimeBlockCount = State(initialValue: station.runtimeBlockCount)
        _unwatched = State(initialValue: station.unwatched)
        _syncWatchProgress = State(initialValue: station.syncWatchProgress)
        _includeShows = State(initialValue: station.includeShows.joined(separator: "\n"))
        _excludeShows = State(initialValue: station.excludeShows.joined(separator: "\n"))
    }

    private var videoPlaylists: [PlaylistSummary] {
        model.playlists
            .filter { ($0.playlistType ?? "video").lowercased() != "audio" }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    private var configuredButMissingPlaylists: [String] {
        let available = Set(videoPlaylists.map(\.title))
        return interstitialPlaylists
            .filter { !available.contains($0) }
            .sorted()
    }

    private let interstitialTypeOptions: [(String, String)] = [
        ("general", "General"),
        ("station-id", "Station ID"),
        ("bumper", "Bumper"),
        ("commercial", "Commercial"),
        ("promo", "Promo")
    ]

    private var totalInterstitialWeight: Int {
        interstitialPlaylists.reduce(0) {
            $0 + max(1, interstitialWeights[$1] ?? 1)
        }
    }

    private func interstitialTypeBinding(_ title: String) -> Binding<String> {
        Binding(
            get: { interstitialTypes[title] ?? "general" },
            set: { interstitialTypes[title] = $0 }
        )
    }

    private func interstitialWeightBinding(_ title: String) -> Binding<Int> {
        Binding(
            get: { max(1, interstitialWeights[title] ?? 1) },
            set: { interstitialWeights[title] = max(1, $0) }
        )
    }

    private func selectInterstitial(_ title: String, selected: Bool) {
        if selected {
            interstitialPlaylists.insert(title)
            if interstitialTypes[title] == nil {
                interstitialTypes[title] = "general"
            }
            if interstitialWeights[title] == nil {
                interstitialWeights[title] = 1
            }
        } else {
            interstitialPlaylists.remove(title)
        }
    }

    private func mixPercent(_ title: String) -> Int {
        guard totalInterstitialWeight > 0 else { return 0 }
        let weight = max(1, interstitialWeights[title] ?? 1)
        return Int((Double(weight) / Double(totalInterstitialWeight) * 100.0).rounded())
    }

    private func interstitialWeightLabel(_ title: String) -> String {
        let weight = max(1, interstitialWeights[title] ?? 1)
        if breakStyle != "weighted" {
            return "Weight: \(weight) (within type)"
        }
        return "Weight: \(weight) (~\(mixPercent(title))%)"
    }

    private var orderedBreaksEnabled: Bool { breakStyle == "ordered" }
    private var cyclicBreaksEnabled: Bool { breakStyle == "cycle" }

    private var breakStyleBinding: Binding<String> {
        Binding(
            get: { breakStyle },
            set: { newStyle in
                breakStyle = newStyle
                if newStyle == "ordered" && interstitialSequence.isEmpty {
                    interstitialSequence = ["station-id", "commercial", "bumper"]
                }
                if newStyle == "cycle" && interstitialBreakPattern.isEmpty {
                    interstitialBreakPattern = [
                        InterstitialBreakRule(
                            after: 1,
                            sequence: ["station-id", "bumper"]
                        ),
                        InterstitialBreakRule(
                            after: 2,
                            sequence: ["station-id", "commercial", "commercial", "bumper"]
                        ),
                    ]
                }
            }
        )
    }

    private func interstitialSequenceBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { interstitialSequence[index] },
            set: { interstitialSequence[index] = $0 }
        )
    }

    private func moveInterstitialStep(_ index: Int, by offset: Int) {
        let target = index + offset
        guard interstitialSequence.indices.contains(index),
              interstitialSequence.indices.contains(target) else { return }
        interstitialSequence.swapAt(index, target)
    }

    private func interstitialBreakAfterBinding(_ index: Int) -> Binding<Int> {
        Binding(
            get: { interstitialBreakPattern[index].after },
            set: { newValue in
                let rule = interstitialBreakPattern[index]
                interstitialBreakPattern[index] = InterstitialBreakRule(
                    after: max(1, newValue),
                    sequence: rule.sequence
                )
            }
        )
    }

    private func interstitialBreakStepBinding(_ breakIndex: Int, _ stepIndex: Int) -> Binding<String> {
        Binding(
            get: { interstitialBreakPattern[breakIndex].sequence[stepIndex] },
            set: { newValue in
                let rule = interstitialBreakPattern[breakIndex]
                var sequence = rule.sequence
                sequence[stepIndex] = newValue
                interstitialBreakPattern[breakIndex] = InterstitialBreakRule(
                    after: rule.after,
                    sequence: sequence
                )
            }
        )
    }

    private func addInterstitialBreakStep(_ breakIndex: Int) {
        let rule = interstitialBreakPattern[breakIndex]
        interstitialBreakPattern[breakIndex] = InterstitialBreakRule(
            after: rule.after,
            sequence: rule.sequence + ["commercial"]
        )
    }

    private func removeInterstitialBreakStep(_ breakIndex: Int, _ stepIndex: Int) {
        let rule = interstitialBreakPattern[breakIndex]
        guard rule.sequence.count > 1 else { return }
        var sequence = rule.sequence
        sequence.remove(at: stepIndex)
        interstitialBreakPattern[breakIndex] = InterstitialBreakRule(
            after: rule.after,
            sequence: sequence
        )
    }

    private func classicAlternatingBreakPattern() {
        interstitialBreakPattern = [
            InterstitialBreakRule(
                after: 1,
                sequence: ["station-id", "bumper"]
            ),
            InterstitialBreakRule(
                after: 2,
                sequence: ["station-id", "commercial", "commercial", "bumper"]
            ),
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Edit Station").font(.title2.bold())
                    Text(original.name).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
            }.padding()

            Divider()

            Picker("Configuration", selection: $editorSection) {
                Text("Basics").tag(0)
                Text("Programming").tag(1)
                Text("Interstitials").tag(2)
                Text("Filters").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            Form {
                if editorSection == 0 {
                Section("Identity") {
                    TextField("Name", text: $name)
                        .foregroundColor(.primary)
                    TextField("Description", text: $description)
                        .foregroundColor(.primary)
                    TextField("Plex playlist", text: $playlist)
                        .foregroundColor(.primary)
                    Toggle("Enabled", isOn: $enabled)
                }

                }
                if editorSection == 1 {
                Section("Programming") {
                    Picker("Preset", selection: $preset) {
                        Text("All Cartoons").tag("all-cartoons")
                        Text("80s Cartoons").tag("80s-cartoons")
                        Text("90s Cartoons").tag("90s-cartoons")
                        Text("Saturday Morning").tag("saturday-morning")
                    }
                    Picker("Seasonal", selection: $seasonal) {
                        Text("Automatic").tag("auto")
                        Text("None").tag("none")
                        Text("Halloween").tag("halloween")
                        Text("Christmas").tag("christmas")
                    }

                    HStack {
                        TextField("Year minimum", text: $yearMin)
                            .foregroundColor(.primary)
                        TextField("Year maximum", text: $yearMax)
                            .foregroundColor(.primary)
                    }

                    Stepper("Episodes per show: \(perShow)", value: $perShow, in: 1...100)
                    Stepper(
                        runtimeBlockMinutes > 0
                            ? "Candidate item floor: \(total)"
                            : "Station length: \(total)",
                        value: $total,
                        in: 1...1000
                    )

                    Toggle(
                        "Runtime-aware broadcast blocks",
                        isOn: Binding(
                            get: { runtimeBlockMinutes > 0 },
                            set: { enabled in
                                runtimeBlockMinutes = enabled
                                    ? max(30, runtimeBlockMinutes)
                                    : 0
                            }
                        )
                    )

                    if runtimeBlockMinutes > 0 {
                        HStack {
                            Button("30 min") { runtimeBlockMinutes = 30 }
                            Button("60 min") { runtimeBlockMinutes = 60 }
                            Button("90 min") { runtimeBlockMinutes = 90 }
                        }

                        Stepper(
                            "Target block: \(runtimeBlockMinutes) minutes",
                            value: $runtimeBlockMinutes,
                            in: 5...180,
                            step: 5
                        )
                        Stepper(
                            "Blocks to build: \(runtimeBlockCount)",
                            value: $runtimeBlockCount,
                            in: 1...96
                        )

                        Text("Curator counts both programs and interstitials, then ends each block at the nearest complete item boundary. The candidate item floor only ensures enough material is available.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Stepper("Avoid recent: \(avoidRecent)", value: $avoidRecent, in: 0...100000)
                    Stepper("Minimum show gap: \(minShowGap)", value: $minShowGap, in: 0...100)
                    Stepper("Special every: \(specialEvery)", value: $specialEvery, in: 1...1000)
                }

                }
                if editorSection == 2 {
                Section("Interstitials") {
                    Text("Choose Plex video playlists, then assign each pool a type and relative weight.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if model.playlists.isEmpty {
                        HStack {
                            ProgressView()
                            Text("Loading Plex playlists…")
                                .foregroundColor(.secondary)
                        }
                    } else if videoPlaylists.isEmpty && configuredButMissingPlaylists.isEmpty {
                        Text("No Plex video playlists found.")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(videoPlaylists) { plexPlaylist in
                            VStack(alignment: .leading, spacing: 8) {
                                Toggle(
                                    "\(plexPlaylist.title)\(plexPlaylist.itemCount.map { " (\($0))" } ?? "")",
                                    isOn: Binding(
                                        get: { interstitialPlaylists.contains(plexPlaylist.title) },
                                        set: { selectInterstitial(plexPlaylist.title, selected: $0) }
                                    )
                                )

                                if interstitialPlaylists.contains(plexPlaylist.title) {
                                    HStack {
                                        Picker("Type", selection: interstitialTypeBinding(plexPlaylist.title)) {
                                            ForEach(interstitialTypeOptions, id: \.0) { option in
                                                Text(option.1).tag(option.0)
                                            }
                                        }
                                        .frame(maxWidth: 220)

                                        Stepper(
                                            interstitialWeightLabel(plexPlaylist.title),
                                            value: interstitialWeightBinding(plexPlaylist.title),
                                            in: 1...1000
                                        )
                                    }
                                    .padding(.leading, 18)
                                }
                            }
                        }

                        ForEach(configuredButMissingPlaylists, id: \.self) { title in
                            VStack(alignment: .leading, spacing: 8) {
                                Toggle(
                                    "\(title) (not currently found in Plex)",
                                    isOn: Binding(
                                        get: { interstitialPlaylists.contains(title) },
                                        set: { selectInterstitial(title, selected: $0) }
                                    )
                                )
                                .foregroundColor(.secondary)

                                if interstitialPlaylists.contains(title) {
                                    HStack {
                                        Picker("Type", selection: interstitialTypeBinding(title)) {
                                            ForEach(interstitialTypeOptions, id: \.0) { option in
                                                Text(option.1).tag(option.0)
                                            }
                                        }
                                        .frame(maxWidth: 220)

                                        Stepper(
                                            interstitialWeightLabel(title),
                                            value: interstitialWeightBinding(title),
                                            in: 1...1000
                                        )
                                    }
                                    .padding(.leading, 18)
                                }
                            }
                        }
                    }

                    Picker("Break style", selection: breakStyleBinding) {
                        Text("Weighted mix").tag("weighted")
                        Text("Ordered sequence").tag("ordered")
                        Text("Cyclic pattern").tag("cycle")
                    }

                    if cyclicBreaksEnabled {
                        Text("Each rule controls both when the next break happens and which clip types play. The rules repeat as a cycle.")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ForEach(Array(interstitialBreakPattern.indices), id: \.self) { breakIndex in
                            GroupBox("Break \(breakIndex + 1)") {
                                VStack(alignment: .leading, spacing: 8) {
                                    Stepper(
                                        "After \(interstitialBreakPattern[breakIndex].after) program item\(interstitialBreakPattern[breakIndex].after == 1 ? "" : "s")",
                                        value: interstitialBreakAfterBinding(breakIndex),
                                        in: 1...1000
                                    )

                                    ForEach(Array(interstitialBreakPattern[breakIndex].sequence.indices), id: \.self) { stepIndex in
                                        HStack {
                                            Text("\(stepIndex + 1).")
                                                .font(.caption.monospacedDigit())
                                                .foregroundColor(.secondary)
                                                .frame(width: 24, alignment: .trailing)

                                            Picker(
                                                "Clip \(stepIndex + 1)",
                                                selection: interstitialBreakStepBinding(breakIndex, stepIndex)
                                            ) {
                                                ForEach(interstitialTypeOptions, id: \.0) { option in
                                                    Text(option.1).tag(option.0)
                                                }
                                            }
                                            .labelsHidden()

                                            Button(role: .destructive) {
                                                removeInterstitialBreakStep(breakIndex, stepIndex)
                                            } label: {
                                                Image(systemName: "trash")
                                            }
                                            .disabled(interstitialBreakPattern[breakIndex].sequence.count <= 1)
                                        }
                                    }

                                    HStack {
                                        Button("Add Clip") {
                                            addInterstitialBreakStep(breakIndex)
                                        }
                                        Spacer()
                                        Button("Remove Break", role: .destructive) {
                                            interstitialBreakPattern.remove(at: breakIndex)
                                        }
                                    }
                                }
                                .padding(4)
                            }
                        }

                        HStack {
                            Button("Add Break") {
                                interstitialBreakPattern.append(
                                    InterstitialBreakRule(
                                        after: 1,
                                        sequence: ["commercial"]
                                    )
                                )
                            }
                            Button("Classic Alternating") {
                                classicAlternatingBreakPattern()
                            }
                        }
                    } else {
                        Stepper(
                            interstitialEvery == 0
                                ? "Break frequency: Off"
                                : "Break every \(interstitialEvery) program items",
                            value: $interstitialEvery,
                            in: 0...1000
                        )
                    }

                    if orderedBreaksEnabled {
                        Text("Each break follows these steps in order. Repeat a type to play more than one clip of that kind.")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ForEach(Array(interstitialSequence.indices), id: \.self) { index in
                            HStack {
                                Text("\(index + 1).")
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(.secondary)
                                    .frame(width: 24, alignment: .trailing)

                                Picker("Step \(index + 1)", selection: interstitialSequenceBinding(index)) {
                                    ForEach(interstitialTypeOptions, id: \.0) { option in
                                        Text(option.1).tag(option.0)
                                    }
                                }
                                .labelsHidden()

                                Button {
                                    moveInterstitialStep(index, by: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .disabled(index == interstitialSequence.startIndex)

                                Button {
                                    moveInterstitialStep(index, by: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .disabled(index == interstitialSequence.index(before: interstitialSequence.endIndex))

                                Button(role: .destructive) {
                                    interstitialSequence.remove(at: index)
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }

                        HStack {
                            Button("Add Step") {
                                interstitialSequence.append("commercial")
                            }
                            Button("Classic TV Break") {
                                interstitialSequence = ["station-id", "commercial", "commercial", "bumper"]
                            }
                        }
                    } else if !cyclicBreaksEnabled {
                        Stepper(
                            "Clips per break: \(interstitialCount)",
                            value: $interstitialCount,
                            in: 1...20
                        )
                        .disabled(interstitialEvery == 0)
                    }

                    if interstitialPlaylists.isEmpty {
                        Text("Select at least one playlist to use interstitials.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else if !cyclicBreaksEnabled && interstitialEvery == 0 {
                        Text("Pools are configured, but insertion is disabled until break frequency is above 0.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else if cyclicBreaksEnabled {
                        Text("Cyclic mode ignores the single break-frequency setting. Pool weights only choose between playlists of the same requested type.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else if orderedBreaksEnabled {
                        Text("Ordered mode uses pool weights only when more than one playlist can satisfy the same step type.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("Weights are relative. For example 20 / 35 / 45 behaves like 20% / 35% / 45%.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                }
                if editorSection == 3 {
                Section("Audience / Progress") {
                    Toggle("Kids-only filtering", isOn: $kidsOnly)
                    Toggle("Allow adult animation", isOn: $adult)
                    Toggle("Prefer unwatched episodes", isOn: $unwatched)
                    Toggle("Follow Plex watch progress", isOn: $syncWatchProgress)
                }

                Section("Show Overrides") {
                    Text("One show title per line.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextEditor(text: $includeShows).frame(minHeight: 80)
                        .foregroundColor(.primary)
                    Text("Included shows")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextEditor(text: $excludeShows).frame(minHeight: 80)
                        .foregroundColor(.primary)
                    Text("Excluded shows")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                }
                if let validationMessage {
                    Section {
                        Text(validationMessage).foregroundColor(.red)
                    }
                }
            }
            .padding()
        }
        .task {
            if model.playlists.isEmpty {
                await model.loadPlaylists()
            }
        }
    }

    private func parsedYear(_ value: String) -> Int? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : Int(trimmed)
    }

    private func lines(_ value: String) -> [String] {
        value.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func save() {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validationMessage = "Name is required."
            return
        }
        guard !playlist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validationMessage = "Playlist name is required."
            return
        }

        let minYear = parsedYear(yearMin)
        let maxYear = parsedYear(yearMax)
        if !yearMin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && minYear == nil {
            validationMessage = "Minimum year must be a number."
            return
        }
        if !yearMax.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && maxYear == nil {
            validationMessage = "Maximum year must be a number."
            return
        }
        if let minYear, let maxYear, minYear > maxYear {
            validationMessage = "Minimum year cannot be greater than maximum year."
            return
        }
        if orderedBreaksEnabled && interstitialSequence.isEmpty {
            validationMessage = "Ordered breaks need at least one step."
            return
        }
        if cyclicBreaksEnabled && interstitialBreakPattern.isEmpty {
            validationMessage = "Cyclic breaks need at least one break rule."
            return
        }
        if cyclicBreaksEnabled && interstitialBreakPattern.contains(where: { $0.sequence.isEmpty }) {
            validationMessage = "Every cyclic break rule needs at least one clip type."
            return
        }

        let request = StationUpdateRequest(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description,
            enabled: enabled,
            playlist: playlist.trimmingCharacters(in: .whitespacesAndNewlines),
            preset: preset,
            yearMin: minYear,
            yearMax: maxYear,
            kidsOnly: kidsOnly,
            adult: adult,
            perShow: perShow,
            total: total,
            avoidRecent: avoidRecent,
            minShowGap: minShowGap,
            seasonal: seasonal,
            specialEvery: specialEvery,
            interstitialPlaylists: interstitialPlaylists.sorted(),
            interstitialPools: interstitialPlaylists.sorted().map {
                InterstitialPool(
                    playlist: $0,
                    type: interstitialTypes[$0] ?? "general",
                    weight: max(1, interstitialWeights[$0] ?? 1)
                )
            },
            interstitialSequence: orderedBreaksEnabled ? interstitialSequence : [],
            interstitialBreakPattern: cyclicBreaksEnabled ? interstitialBreakPattern : [],
            interstitialEvery: interstitialEvery,
            interstitialCount: interstitialCount,
            runtimeBlockMinutes: runtimeBlockMinutes,
            runtimeBlockCount: runtimeBlockCount,
            unwatched: unwatched,
            syncWatchProgress: syncWatchProgress,
            includeShows: lines(includeShows),
            excludeShows: lines(excludeShows)
        )

        Task {
            if let updated = await model.updateStation(original, request: request) {
                onSaved(updated)
                dismiss()
            }
        }
    }
}

enum MediaOrganizerFilter: String, CaseIterable, Identifiable {
    case review = "Needs Review"
    case ready = "Ready to Apply"
    case unchanged = "Already Organized"
    case all = "All"

    var id: String { rawValue }
}

struct MediaOrganizerView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel

    @State private var sourcePath = ""
    @State private var destinationPath = ""
    @State private var operationMode = "source"
    @State private var folderMode = "none"
    @State private var recursive = true
    @State private var includeLowConfidence = false
    @State private var rescanPlex = false
    @State private var confirmApply = false
    @State private var showAdvancedRules = false
    @State private var reviewedSources: Set<String> = []
    @State private var reviewedTitles: [String: String] = [:]
    @State private var reviewedTypes: [String: String] = [:]
    @State private var organizerFilter: MediaOrganizerFilter = .review
    @State private var organizerSearch = ""
    @State private var excludePatternsText = ""
    @State private var deleteExcluded = false
    @State private var selectedPresetID = ""
    @State private var presetName = ""
    @State private var presetDescription = ""

    private var plan: MediaOrganizerResponse? { model.mediaOrganizer }

    private var unresolvedReviewCount: Int {
        plan?.items.filter {
            $0.confidence == "low" &&
            $0.reviewed != true &&
            !reviewedSources.contains($0.source)
        }.count ?? 0
    }

    private var filteredItems: [MediaOrganizerItem] {
        guard let plan else { return [] }
        let query = organizerSearch
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        return plan.items.filter { item in
            let matchesFilter: Bool
            switch organizerFilter {
            case .review:
                matchesFilter =
                    item.confidence == "low" &&
                    item.reviewed != true &&
                    !reviewedSources.contains(item.source)
            case .ready:
                matchesFilter =
                    item.action != "unchanged" &&
                    (
                        includeLowConfidence ||
                        item.confidence != "low" ||
                        item.reviewed == true ||
                        reviewedSources.contains(item.source)
                    )
            case .unchanged:
                matchesFilter = item.action == "unchanged"
            case .all:
                matchesFilter = true
            }

            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            let reviewedTitle = reviewedTitles[item.source] ?? item.title
            let reviewedType = reviewedTypes[item.source] ?? item.type
            return [
                item.originalName,
                item.proposedName,
                item.source,
                item.folder,
                reviewedTitle,
                reviewedType,
                item.metadataTitle ?? ""
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }
    }

    private var actionableCount: Int {
        plan?.items.filter {
            $0.action != "unchanged" &&
            (
                includeLowConfidence ||
                $0.confidence != "low" ||
                reviewedSources.contains($0.source)
            )
        }.count ?? 0
    }

    private var reviewedOverrides: [MediaOrganizerOverrideRequest] {
        guard let plan else { return [] }
        return plan.items.compactMap { item in
            let hasReview = reviewedSources.contains(item.source)
            let editedTitle = reviewedTitles[item.source]
            let editedType = reviewedTypes[item.source]
            let changed = (editedTitle != nil && editedTitle != item.title) ||
                (editedType != nil && editedType != item.type)
            guard hasReview || changed else { return nil }
            return MediaOrganizerOverrideRequest(
                source: item.source,
                title: (editedTitle ?? item.title).trimmingCharacters(in: .whitespacesAndNewlines),
                type: editedType ?? item.type
            )
        }
    }

    private func titleBinding(_ item: MediaOrganizerItem) -> Binding<String> {
        Binding(
            get: { reviewedTitles[item.source] ?? item.title },
            set: { value in
                reviewedTitles[item.source] = value
                reviewedSources.insert(item.source)
            }
        )
    }

    private func typeBinding(_ item: MediaOrganizerItem) -> Binding<String> {
        Binding(
            get: { reviewedTypes[item.source] ?? item.type },
            set: { value in
                reviewedTypes[item.source] = value
                reviewedSources.insert(item.source)
            }
        )
    }

    private func reviewedBinding(_ item: MediaOrganizerItem) -> Binding<Bool> {
        Binding(
            get: { reviewedSources.contains(item.source) || item.reviewed == true },
            set: { selected in
                if selected {
                    reviewedSources.insert(item.source)
                    if reviewedTitles[item.source] == nil {
                        reviewedTitles[item.source] = item.title
                    }
                    if reviewedTypes[item.source] == nil {
                        reviewedTypes[item.source] = item.type
                    }
                } else {
                    reviewedSources.remove(item.source)
                }
            }
        )
    }

    private var excludePatterns: [String] {
        excludePatternsText
            .split(whereSeparator: { $0 == "\n" || $0 == "," })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var excludedCount: Int {
        plan?.excludedCount ?? 0
    }

    private var selectedPreset: MediaOrganizerPreset? {
        model.mediaOrganizerPresets.first { $0.id == selectedPresetID }
    }

    private var canSavePreset: Bool {
        !presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func loadPreset(_ preset: MediaOrganizerPreset) {
        selectedPresetID = preset.id
        presetName = preset.name
        presetDescription = preset.description
        excludePatternsText = preset.excludePatterns.joined(separator: "\n")
        deleteExcluded = false
    }


    private var organizerHeader: some View {
        HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Media Organizer")
                        .font(.largeTitle.bold())
                    Text("Scan folders, review proposed changes, and organize media safely.")
                        .foregroundColor(.secondary)
                }
                Spacer()
                NavigationLink(destination: DuplicateScanView()) {
                    Label("Duplicates & Quality", systemImage: "square.on.square")
                }
                .buttonStyle(.bordered)
                NavigationLink(destination: ArchiveImportView()) {
                    Label("Import RAR Archives", systemImage: "archivebox")
                }
                .buttonStyle(.bordered)
            }
    }

    private var mediaFolderSelectionSection: some View {
        GroupBox("1 · Select Media Folders") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("Source folder", text: $sourcePath)
                            .foregroundColor(.primary)
                            .disabled(BuildFlavor.current.isAppStore)
                        Button("Browse…") { chooseFolder { sourcePath = $0 } }
                    }

                    Picker("File location", selection: $operationMode) {
                        Text("Use source location").tag("source")
                        Text("Move to new destination").tag("move")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: operationMode) { newValue in
                        if newValue == "source" {
                            destinationPath = ""
                        }
                    }

                    if operationMode == "move" {
                        HStack {
                            TextField("Destination folder", text: $destinationPath)
                                .foregroundColor(.primary)
                                .disabled(BuildFlavor.current.isAppStore)
                            Button("Browse…") { chooseFolder { destinationPath = $0 } }
                        }

                        if destinationPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Label("Choose a destination before scanning in move mode.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    } else {
                        Text("With No folders selected below, files stay in their current folders and are renamed in place.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Picker("Folder organization", selection: $folderMode) {
                        Text("No folders — leave files where they are").tag("none")
                        Text("A–Z / # folders").tag("alpha")
                        Text("Media type folders").tag("type")
                    }
                    .pickerStyle(.menu)

                    if BuildFlavor.current.isAppStore {
                        Text("App Store builds use folders you explicitly authorize with Browse. Permission is retained securely for future launches.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Toggle("Scan subfolders recursively", isOn: $recursive)

                    GroupBox("Exclusion Settings") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Picker("Preset", selection: $selectedPresetID) {
                                    Text("Custom / Unsaved").tag("")
                                    ForEach(model.mediaOrganizerPresets) { preset in
                                        Text(preset.name).tag(preset.id)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(maxWidth: 280)
                                .onChange(of: selectedPresetID) { newValue in
                                    guard !newValue.isEmpty,
                                          let preset = model.mediaOrganizerPresets.first(where: { $0.id == newValue })
                                    else { return }
                                    loadPreset(preset)
                                }

                                Button(showAdvancedRules ? "Hide Rules" : "Edit Rules") {
                                    showAdvancedRules.toggle()
                                }

                                Spacer()
                            }

                            if showAdvancedRules {
                                TextField("Preset name", text: $presetName)
                                    .foregroundColor(.primary)
                                    .textFieldStyle(.roundedBorder)

                                TextField("Preset description (optional)", text: $presetDescription)
                                    .foregroundColor(.primary)
                                    .textFieldStyle(.roundedBorder)

                                HStack {
                                    Text("Exclude patterns")
                                        .font(.headline)
                                    Spacer()
                                    Button("Add Sample Rules") {
                                        let preset = ["sample.*", "*/sample/*"]
                                        let existing = Set(excludePatterns.map { $0.lowercased() })
                                        let additions = preset.filter { !existing.contains($0.lowercased()) }
                                        let current = excludePatternsText.trimmingCharacters(in: .whitespacesAndNewlines)
                                        excludePatternsText = ([current].filter { !$0.isEmpty } + additions)
                                            .joined(separator: "\n")
                                        selectedPresetID = ""
                                    }
                                }

                                TextEditor(text: $excludePatternsText)
                                    .foregroundColor(.primary)
                                    .font(.system(.body, design: .monospaced))
                                    .frame(minHeight: 90)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(.quaternary)
                                    )

                                HStack {
                                    Button(selectedPresetID.isEmpty ? "Save New Preset" : "Update Preset") {
                                        Task {
                                            if let saved = await model.saveMediaOrganizerPreset(
                                                id: selectedPresetID.isEmpty ? nil : selectedPresetID,
                                                name: presetName,
                                                description: presetDescription,
                                                excludePatterns: excludePatterns
                                            ) {
                                                loadPreset(saved)
                                            }
                                        }
                                    }
                                    .disabled(!canSavePreset)

                                    if !selectedPresetID.isEmpty {
                                        Button("Save As New") {
                                            Task {
                                                if let saved = await model.saveMediaOrganizerPreset(
                                                    id: nil,
                                                    name: presetName,
                                                    description: presetDescription,
                                                    excludePatterns: excludePatterns,
                                                    createNew: true
                                                ) {
                                                    loadPreset(saved)
                                                }
                                            }
                                        }
                                        .disabled(!canSavePreset)

                                        Button("Delete Preset", role: .destructive) {
                                            let deleting = selectedPresetID
                                            Task {
                                                if await model.deleteMediaOrganizerPreset(id: deleting) {
                                                    selectedPresetID = ""
                                                    presetName = ""
                                                    presetDescription = ""
                                                    excludePatternsText = ""
                                                }
                                            }
                                        }
                                    }
                                }

                                Text("Case-insensitive glob patterns, one per line or comma-separated. Example: sample.*, */sample/*")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else if let selectedPreset {
                                Text(selectedPreset.description.isEmpty ? selectedPreset.excludePatterns.joined(separator: ", ") : selectedPreset.description)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(4)
                    }

                    HStack {
                        Button {
                            Task { await scan() }
                        } label: {
                            Label("Scan / Preview", systemImage: "magnifyingglass")
                        }
                        .disabled(
                            sourcePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || model.mediaOrganizerScanning
                            || (operationMode == "move" && destinationPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        )

                        if model.mediaOrganizerScanning {
                            ProgressView()
                                .controlSize(.small)
                        }

                        Spacer()

                        Text("Preview-only until Apply is confirmed.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(4)
                .disabled(model.mediaOrganizerScanning)
            }
    }

    @ViewBuilder
    private var mediaScanProgressSection: some View {
        if let scanJob = model.mediaOrganizerScanJob {
                GroupBox("Scan Progress") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(scanProgressTitle(scanJob))
                                    .font(.headline)
                                if let detail = scanJob.detail, !detail.isEmpty, scanJob.isActive {
                                    Text(detail)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                            }

                            Spacer()

                            Text(formatElapsed(scanJob.elapsedSeconds))
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondary)

                            if scanJob.isActive {
                                Button("Cancel Scan", role: .destructive) {
                                    Task { await model.cancelMediaOrganizerScan() }
                                }
                                .disabled(scanJob.cancelRequested || scanJob.status == "cancelling")
                            }
                        }

                        if scanJob.phase == "analyzing",
                           let total = scanJob.totalCount,
                           total > 0 {
                            ProgressView(
                                value: Double(scanJob.processedCount),
                                total: Double(total)
                            )
                        } else if scanJob.isActive {
                            ProgressView()
                        } else if scanJob.status == "completed" {
                            ProgressView(value: 1, total: 1)
                        }

                        HStack(spacing: 16) {
                            if scanJob.discoveredCount > 0 {
                                Label(
                                    "\(scanJob.discoveredCount) found",
                                    systemImage: "film.stack"
                                )
                            }
                            if let total = scanJob.totalCount, total > 0 {
                                Label(
                                    "\(scanJob.processedCount) / \(total) analyzed",
                                    systemImage: "magnifyingglass"
                                )
                            }
                            if scanJob.excludedCount > 0 {
                                Label(
                                    "\(scanJob.excludedCount) excluded",
                                    systemImage: "nosign"
                                )
                            }
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    .padding(4)
                }
            }
    }

    @ViewBuilder
    private var mediaPlanSection: some View {
        if let plan {
                HStack(spacing: 12) {
                    organizerMetric("Videos", plan.count)
                    organizerMetric("Excluded", excludedCount)
                    organizerMetric("Needs Review", unresolvedReviewCount)
                    organizerMetric("Will Change", actionableCount)
                    Spacer()
                    Text(plan.destination)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack(spacing: 12) {
                    Picker("Show", selection: $organizerFilter) {
                        ForEach(MediaOrganizerFilter.allCases) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 620)

                    TextField("Search files, titles, folders…", text: $organizerSearch)
                        .foregroundColor(.primary)
                        .textFieldStyle(.roundedBorder)
                }

                if let excluded = plan.excludedItems, !excluded.isEmpty {
                    DisclosureGroup("Excluded Files (\(excluded.count))") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(excluded.prefix(100)) { item in
                                HStack {
                                    Image(systemName: "nosign")
                                        .foregroundColor(.secondary)
                                    Text(item.relativePath)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Text(item.matchedPattern)
                                        .font(.caption.monospaced())
                                        .foregroundColor(.secondary)
                                }
                            }
                            if excluded.count > 100 {
                                Text("Showing first 100 of \(excluded.count) excluded files.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.top, 6)
                    }
                }

                GroupBox("2 · Review Proposed Changes") {
                    if plan.items.isEmpty {
                        Text("No supported video files were found.")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else if filteredItems.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: organizerFilter == .review ? "checkmark.circle" : "line.3.horizontal.decrease.circle")
                                .font(.system(size: 32))
                                .foregroundColor(.secondary)
                            Text(
                                organizerFilter == .review && organizerSearch.isEmpty
                                    ? "Review queue is clear."
                                    : "No files match this filter."
                            )
                            .font(.headline)
                            Text(
                                organizerFilter == .review && organizerSearch.isEmpty
                                    ? "Low-confidence files will appear here after the next scan."
                                    : "Try another filter or search term."
                            )
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 180)
                    } else {
                        List(filteredItems) { item in
                            MediaOrganizerRow(
                                item: item,
                                destination: normalizedDestination,
                                folderMode: folderMode,
                                reviewedTitle: titleBinding(item),
                                reviewedType: typeBinding(item),
                                reviewed: reviewedBinding(item),
                                onAnalyzed: { analyzed in
                                    reviewedTitles[item.source] = analyzed.title
                                    reviewedTypes[item.source] = analyzed.type
                                }
                            )
                        }
                        .frame(minHeight: 320)
                    }
                }

                GroupBox("3 · Confirm File Operations") {
                VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Toggle("Include low-confidence filename guesses", isOn: $includeLowConfidence)
                        .help("Low-confidence files look like generic names such as video_0047.mp4. Edit the title/type in Step 2 before applying when needed.")

                    if excludedCount > 0 {
                        Toggle("Delete excluded files", isOn: $deleteExcluded)
                            .help("Permanently deletes only files matched by the explicit exclude patterns when Apply is confirmed.")
                    }

                    Toggle("Trigger Plex library rescan after changes", isOn: $rescanPlex)
                        .help("Requests a refresh of Plex libraries after file operations finish.")

                    Spacer()

                    Button(role: .destructive) {
                        confirmApply = true
                    } label: {
                        Label(applyButtonTitle, systemImage: operationMode == "move" ? "folder.badge.plus" : "pencil")
                    }
                    .disabled(actionableCount == 0 || model.loading || model.mediaOrganizerScanning)
                }

                if deleteExcluded && excludedCount > 0 {
                    Label("Warning: \(excludedCount) excluded files will be permanently deleted when you confirm Apply.", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundColor(.red)
                }
                if unresolvedReviewCount > 0 && !includeLowConfidence {
                    Label(
                        "\(unresolvedReviewCount) low-confidence file\(unresolvedReviewCount == 1 ? "" : "s") will remain untouched for review.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                }
                }
            }
    }

    private var organizerContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                organizerHeader
                mediaFolderSelectionSection
                mediaScanProgressSection
                mediaPlanSection
            }
            .padding(24)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(theme.pageBackground)
        .groupBoxStyle(PlexCardGroupBoxStyle())
        .navigationTitle("Media Organizer")
        .task {
            if model.mediaOrganizerPresets.isEmpty {
                await model.loadMediaOrganizerPresets()
            }
        }
    }

    private var applyConfirmationMessage: String {
        var message = confirmationSummary
        if deleteExcluded && excludedCount > 0 {
            let suffix = excludedCount == 1 ? "" : "s"
            message += " It will also permanently delete \(excludedCount) excluded file\(suffix)."
        }
        if rescanPlex {
            message += " Plex will be asked to rescan its libraries afterward."
        }
        message += " Existing files are never overwritten, and a JSON manifest is saved for the operation."
        return message
    }

    private func applyConfirmedOrganization() async {
        guard authorizedForStoreOperation() else { return }
        let ok = await model.applyMediaOrganizer(
            path: sourcePath,
            destination: normalizedDestination,
            recursive: recursive,
            folderMode: folderMode,
            includeLowConfidence: includeLowConfidence,
            deleteExcluded: deleteExcluded,
            rescanPlex: rescanPlex,
            excludePatterns: excludePatterns,
            overrides: reviewedOverrides
        )
        if ok {
            await scan()
        }
    }

    var body: some View {
        organizerContent
            .alert("Apply file organization?", isPresented: $confirmApply) {
                Button("Cancel", role: .cancel) {}
                Button(confirmActionTitle, role: .destructive) {
                    Task {
                        await applyConfirmedOrganization()
                    }
                }
            } message: {
                Text(applyConfirmationMessage)
            }
    }

    private func scanProgressTitle(_ job: MediaOrganizerScanJob) -> String {
        switch job.status {
        case "queued":
            return "Scan queued…"
        case "cancelling":
            return "Cancelling scan…"
        case "cancelled":
            return "Scan cancelled"
        case "failed":
            return "Scan failed"
        case "completed":
            return "Scan complete"
        default:
            switch job.phase {
            case "discovering":
                return job.discoveredCount > 0
                    ? "Finding videos… \(job.discoveredCount) found"
                    : "Finding videos…"
            case "analyzing":
                if let total = job.totalCount, total > 0 {
                    return "Analyzing \(job.processedCount) of \(total) files"
                }
                return "Analyzing files…"
            case "finalizing":
                return "Finalizing scan results…"
            default:
                return "Scanning…"
            }
        }
    }

    private func formatElapsed(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private var normalizedDestination: String? {
        guard operationMode == "move" else { return nil }
        let trimmed = destinationPath.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private var applyButtonTitle: String {
        if operationMode == "source" && folderMode == "none" {
            return "Rename \(actionableCount) File\(actionableCount == 1 ? "" : "s")"
        }
        if operationMode == "move" {
            return "Move & Rename \(actionableCount)"
        }
        return "Organize & Rename \(actionableCount)"
    }

    private var confirmActionTitle: String {
        if operationMode == "source" && folderMode == "none" {
            return "Rename in Place"
        }
        if operationMode == "move" {
            return "Move & Rename"
        }
        return "Organize & Rename"
    }

    private var confirmationSummary: String {
        if operationMode == "source" && folderMode == "none" {
            return "Curator will rename \(actionableCount) file\(actionableCount == 1 ? "" : "s") in place."
        }
        if operationMode == "move" {
            return "Curator will move and rename \(actionableCount) file\(actionableCount == 1 ? "" : "s") into the selected destination."
        }
        return "Curator will organize and rename \(actionableCount) file\(actionableCount == 1 ? "" : "s") inside the source location."
    }

    private func scan() async {
        guard authorizedForStoreOperation() else { return }

        reviewedSources.removeAll()
        reviewedTitles.removeAll()
        reviewedTypes.removeAll()
        organizerFilter = .review
        organizerSearch = ""
        await model.scanMediaOrganizer(
            path: sourcePath.trimmingCharacters(in: .whitespacesAndNewlines),
            destination: normalizedDestination,
            recursive: recursive,
            excludePatterns: excludePatterns,
            folderMode: folderMode
        )
    }

    private func authorizedForStoreOperation() -> Bool {
        guard BuildFlavor.current.isAppStore else { return true }

        let source = sourcePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty,
              SecurityScopedMediaAccess.shared.isAuthorized(path: source)
        else {
            model.error = "Choose the source folder with Browse so Plex Curator can access it in the App Store sandbox."
            return false
        }

        if let destination = normalizedDestination,
           !SecurityScopedMediaAccess.shared.isAuthorized(path: destination) {
            model.error = "Choose the destination folder with Browse so Plex Curator can access it in the App Store sandbox."
            return false
        }

        return true
    }

    private func chooseFolder(_ completion: (String) -> Void) {
        let panel = NSOpenPanel()
        panel.title = "Choose Media Folder"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let path = try SecurityScopedMediaAccess.shared.authorize(url)
            completion(path)
            model.error = nil

            if BuildFlavor.current.isAppStore {
                Task {
                    do {
                        try await AppStoreBackendRuntime.shared.reloadMediaFolderAccess()
                    } catch {
                        model.error = error.localizedDescription
                    }
                }
            }
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func organizerMetric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(theme.softFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}


struct DuplicateScanView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var folder = ""
    @State private var recursive = true
    @State private var job: DuplicateScanJob?
    @State private var busy = false
    @State private var cancelling = false
    @State private var issue: String?
    @State private var filter = "all"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Duplicates & Quality").font(.largeTitle.bold())
                Text("Compare exact copies and possible alternate-quality versions. This scan never moves or deletes files.")
                    .foregroundColor(.secondary)
                GroupBox("1 · Select Media Folder") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            TextField("Media folder", text: $folder)
                                .foregroundColor(.primary)
                                .disabled(busy || job?.active == true || BuildFlavor.current.isAppStore)
                            Button("Browse…") { chooseFolder() }
                                .disabled(busy || job?.active == true)
                        }
                        Toggle("Scan subfolders recursively", isOn: $recursive)
                            .disabled(busy || job?.active == true)
                        HStack {
                            Button("Scan for Duplicates") { Task { await start() } }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.accent)
                                .disabled(busy || job?.active == true || folder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            if let job, job.active {
                                Button("Cancel Scan") { Task { await cancel() } }
                                    .disabled(cancelling || job.status == "cancelling")
                                Button("Refresh Status") { Task { await poll() } }
                                    .disabled(busy)
                            }
                        }
                    }.padding(4)
                }
                if let job {
                    GroupBox("2 · Scan Progress") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(job.status.capitalized) — \(job.phase.capitalized)")
                                .font(.headline)
                            if job.active {
                                if let total = job.total, total > 0 {
                                    ProgressView(value: Double(min(job.current, total)), total: Double(total))
                                    Text("\(job.current) of \(total) files").font(.caption)
                                } else {
                                    ProgressView()
                                    Text("\(job.current) files processed").font(.caption)
                                }
                            }
                            if let error = job.error { Text(error).foregroundColor(.red).textSelection(.enabled) }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let result = job.result { results(result) }
                }
                if let issue { Text(issue).foregroundColor(.red).textSelection(.enabled) }
            }
            .padding(24)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(theme.pageBackground)
        .groupBoxStyle(PlexCardGroupBoxStyle())
        .navigationTitle("Duplicates & Quality")
    }

    private func results(_ result: DuplicateScanResult) -> some View {
        let visible = result.groups.enumerated().filter { filter == "all" || $0.element.kind == filter }
        return GroupBox("3 · Review Results") {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(result.scanned) files scanned · \(result.groups.count) candidate groups")
                    .font(.headline)
                Text("Exact-copy potential savings (logical file size): \(size(result.groups.compactMap { $0.potentialBytes }.reduce(0, +)))")
                if !result.ffprobeAvailable {
                    Text("ffprobe is unavailable. Quality comparisons are limited to filename matches; no preferred version is suggested.")
                        .foregroundColor(.orange)
                }
                Picker("Show", selection: $filter) {
                    Text("All").tag("all")
                    Text("Exact copies").tag("exact")
                    Text("Possible versions").tag("possible_version")
                }.pickerStyle(.segmented)
                if visible.isEmpty { Text("No matching candidate groups.").foregroundColor(.secondary) }
                ForEach(visible, id: \.offset) { entry in
                    groupCard(entry.element)
                }
                if !result.errors.isEmpty {
                    DisclosureGroup("Scan issues (\(result.errors.count))") {
                        ForEach(Array(result.errors.enumerated()), id: \.offset) { entry in
                            Text("\(entry.element.path): \(entry.element.error)")
                                .font(.caption).textSelection(.enabled)
                        }
                    }
                }
                Text("A file can appear in both categories. Verify editions, subtitles, audio and Plex references before removing anything.")
                    .font(.caption).foregroundColor(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func groupCard(_ group: DuplicateGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(group.kind == "exact" ? "Exact content match" : "Possible same-title version")
                .font(.headline)
            if let savings = group.potentialBytes { Text("Potential savings: \(size(savings))").font(.caption) }
            if let reason = group.reason { Text(reason).font(.caption).foregroundColor(.secondary) }
            ForEach(group.files) { file in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(URL(fileURLWithPath: file.path).lastPathComponent).fontWeight(.semibold)
                        Spacer()
                        if group.suggestedKeep == file.path { Text("Higher-resolution candidate").font(.caption).foregroundColor(.secondary) }
                        Text(size(file.bytes)).font(.caption)
                    }
                    Text(file.path).font(.caption).foregroundColor(.secondary).textSelection(.enabled)
                    if let q = file.quality {
                        Text("\(q.width) × \(q.height) · \(q.codec ?? "Unknown codec") · \(q.hdr ? "HDR" : "HDR not detected") · \(q.audioChannels) audio channels")
                            .font(.caption)
                        Text("Audio: \(q.audioLanguages.joined(separator: ", ")) · Runtime: \(Int(q.duration / 60)) min")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.softFill, in: RoundedRectangle(cornerRadius: 8))
            }
        }.padding(12).background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            folder = try SecurityScopedMediaAccess.shared.authorize(url)
            issue = nil
        } catch { issue = error.localizedDescription }
    }

    @MainActor private func start() async {
        guard !busy, job?.active != true else { return }
        busy = true
        issue = nil
        job = nil
        defer { busy = false }
        do {
            let path = folder.trimmingCharacters(in: .whitespacesAndNewlines)
            if BuildFlavor.current.isAppStore {
                guard SecurityScopedMediaAccess.shared.isAuthorized(path: path) else {
                    issue = "Choose the folder using Browse to grant access."
                    return
                }
                try await AppStoreBackendRuntime.shared.reloadMediaFolderAccess()
            }
            job = try await model.api.startDuplicateScan(path: path, recursive: recursive)
            await pollWhileActive()
        } catch { issue = error.localizedDescription }
    }

    @MainActor private func poll() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        issue = nil
        do { await pollWhileActive() }
    }

    @MainActor private func pollWhileActive() async {
        do {
            while let current = job, current.active {
                try await Task.sleep(nanoseconds: 1_000_000_000)
                job = try await model.api.duplicateScanStatus(id: current.id)
            }
        } catch { issue = error.localizedDescription }
    }

    @MainActor private func cancel() async {
        guard let current = job, current.active, !cancelling else { return }
        cancelling = true
        defer { cancelling = false }
        do {
            _ = try await model.api.cancelDuplicateScan(id: current.id)
            if !busy { await poll() }
        } catch { issue = error.localizedDescription }
    }
}

struct ArchiveImportView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel

    @State private var sourcePath = ""
    @State private var destinationPath = ""
    @State private var recursive = true
    @State private var mediaOnly = true
    @State private var status: ArchiveImportStatus?
    @State private var preview: ArchiveImportResponse?
    @State private var loading = false
    @State private var applying = false
    @State private var confirmImport = false

    private var archiveHeader: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("RAR Archive Import")
                .font(.largeTitle.bold())
            Text("Unpack RAR archives from a folder tree, preserve the source hierarchy, and copy extracted media into a new destination.")
                .foregroundColor(.secondary)
        }
    }

    private var archiveSourceSection: some View {
        GroupBox("1 · Source and Destination") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TextField("Source folder containing RAR files", text: $sourcePath)
                        .foregroundColor(.primary)
                        .disabled(BuildFlavor.current.isAppStore)
                    Button("Browse…") { chooseFolder { sourcePath = $0 } }
                }

                HStack {
                    TextField("Destination folder", text: $destinationPath)
                        .foregroundColor(.primary)
                        .disabled(BuildFlavor.current.isAppStore)
                    Button("Browse…") { chooseFolder { destinationPath = $0 } }
                }

                Toggle("Scan subfolders recursively", isOn: $recursive)
                Toggle("Copy media and companion files only", isOn: $mediaOnly)
                    .help("Copies supported video files plus subtitles/NFO files. Turn off to copy every extracted file.")

                if let status {
                    if status.available {
                        Label(
                            "RAR extraction available via \(status.extractor ?? "system extractor")",
                            systemImage: "checkmark.circle"
                        )
                        .foregroundColor(.green)
                    } else {
                        Label(
                            "No supported RAR extractor was found. Install unar, unrar, or 7-Zip.",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .foregroundColor(.orange)
                    }
                }

                Text("Example: Source/Show/Season 1/archive.rar → Destination/Show/Season 1/<files from archive>. Child folders stored inside the archive are preserved too.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Button {
                        Task { await loadPreview() }
                    } label: {
                        Label("Scan RAR Archives", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .disabled(
                        loading
                        || sourcePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || destinationPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || status?.available == false
                    )

                    if loading {
                        ProgressView()
                            .controlSize(.small)
                    }

                    Spacer()
                }
            }
            .padding(4)
        }
    }

    @ViewBuilder
    private var archivePreviewSection: some View {
        if let preview {
            HStack(spacing: 12) {
                metric("Archives", preview.archiveCount)
                metric("Ready", preview.readyCount)
                metric("Blocked", preview.blockedCount)
                Spacer()
                Text("Extractor: \(preview.extractor)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            GroupBox("2 · Preview Import Layout") {
                if preview.items.isEmpty {
                    Text("No primary .rar archives were found.")
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 100)
                } else {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(preview.items) { item in
                            archivePreviewRow(item)
                        }
                    }
                }
            }

            GroupBox("3 · Import") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("RAR archives remain untouched. Extracted files are copied to the destination; existing files are never overwritten.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Button(role: .destructive) {
                        confirmImport = true
                    } label: {
                        Label(
                            applying ? "Importing…" : "Extract & Copy \(preview.readyCount) Archive\(preview.readyCount == 1 ? "" : "s")",
                            systemImage: "square.and.arrow.down"
                        )
                    }
                    .disabled(applying || preview.readyCount == 0)
                }
                .padding(4)
            }

            if let copied = preview.copiedCount, copied > 0 {
                Label("Copied \(copied) extracted file\(copied == 1 ? "" : "s").", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
            }

            if let errors = preview.errors, !errors.isEmpty {
                GroupBox("Import Errors") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(errors) { item in
                            Text("\(URL(fileURLWithPath: item.archive).lastPathComponent): \(item.error)")
                                .font(.caption)
                                .foregroundColor(.red)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
        }
    }

    private func archivePreviewRow(_ item: ArchiveImportItem) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Image(systemName: item.status == "blocked" ? "exclamationmark.triangle.fill" : "archivebox")
                    .foregroundColor(item.status == "blocked" ? .red : .secondary)
                Text(URL(fileURLWithPath: item.archive).lastPathComponent)
                    .font(.headline)
                Spacer()
                Text("\(item.fileCount) file\(item.fileCount == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Source parent: \(item.relativeParent.isEmpty ? "(source root)" : item.relativeParent)")
                .font(.caption)
                .foregroundColor(.secondary)

            Text("Destination: \(item.destinationParent)")
                .font(.caption.monospaced())
                .textSelection(.enabled)

            if item.status == "blocked" {
                Text("Blocked: archive contains unsafe paths and will not be extracted.")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.red)
            } else if !item.files.isEmpty {
                Text(item.files.prefix(6).joined(separator: " • "))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(3)
                if item.files.count > 6 {
                    Text("+ \(item.files.count - 6) more")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(10)
        .background(theme.softFill, in: RoundedRectangle(cornerRadius: 8))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                archiveHeader
                archiveSourceSection
                archivePreviewSection
            }
            .padding(24)
            .frame(maxWidth: 1050, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(theme.pageBackground)
        .navigationTitle("RAR Archive Import")
        .groupBoxStyle(PlexCardGroupBoxStyle())
        .task {
            await loadStatus()
        }
        .alert("Extract and copy RAR contents?", isPresented: $confirmImport) {
            Button("Cancel", role: .cancel) {}
            Button("Extract & Copy", role: .destructive) {
                Task { await applyImport() }
            }
        } message: {
            Text("The original RAR archives will not be deleted. Extracted files will be copied to the destination while preserving the source parent folders and archive child folders.")
        }
    }

    private func metric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(theme.softFill, in: RoundedRectangle(cornerRadius: 10))
    }

    private func loadStatus() async {
        do {
            status = try await model.api.archiveImportStatus()
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func loadPreview() async {
        guard authorizedFolders() else { return }
        loading = true
        defer { loading = false }

        do {
            preview = try await model.api.previewArchiveImport(
                source: sourcePath.trimmingCharacters(in: .whitespacesAndNewlines),
                destination: destinationPath.trimmingCharacters(in: .whitespacesAndNewlines),
                recursive: recursive,
                mediaOnly: mediaOnly
            )
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func applyImport() async {
        guard authorizedFolders() else { return }
        applying = true
        defer { applying = false }

        do {
            let result = try await model.api.applyArchiveImport(
                source: sourcePath.trimmingCharacters(in: .whitespacesAndNewlines),
                destination: destinationPath.trimmingCharacters(in: .whitespacesAndNewlines),
                recursive: recursive,
                mediaOnly: mediaOnly
            )
            preview = result
            model.message = "RAR import copied \(result.copiedCount ?? 0) file(s) with \(result.errorCount ?? 0) error(s)."
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func authorizedFolders() -> Bool {
        guard BuildFlavor.current.isAppStore else { return true }
        let source = sourcePath.trimmingCharacters(in: .whitespacesAndNewlines)
        let destination = destinationPath.trimmingCharacters(in: .whitespacesAndNewlines)

        guard SecurityScopedMediaAccess.shared.isAuthorized(path: source) else {
            model.error = "Choose the archive source folder with Browse so Plex Curator can access it."
            return false
        }
        guard SecurityScopedMediaAccess.shared.isAuthorized(path: destination) else {
            model.error = "Choose the archive destination folder with Browse so Plex Curator can access it."
            return false
        }
        return true
    }

    private func chooseFolder(_ completion: (String) -> Void) {
        let panel = NSOpenPanel()
        panel.title = "Choose Folder"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let path = try SecurityScopedMediaAccess.shared.authorize(url)
            completion(path)
            model.error = nil

            if BuildFlavor.current.isAppStore {
                Task {
                    do {
                        try await AppStoreBackendRuntime.shared.reloadMediaFolderAccess()
                    } catch {
                        model.error = error.localizedDescription
                    }
                }
            }
        } catch {
            model.error = error.localizedDescription
        }
    }
}


struct MediaOrganizerRow: View {
    @EnvironmentObject var model: AppModel
    let item: MediaOrganizerItem
    let destination: String?
    let folderMode: String
    @Binding var reviewedTitle: String
    @Binding var reviewedType: String
    @Binding var reviewed: Bool
    let onAnalyzed: (MediaOrganizerItem) -> Void

    @State private var analyzing = false
    @State private var visualSuggestion: MediaVisualSuggestion?

    private var displayItem: MediaOrganizerItem {
        model.analyzedMediaItems[item.source] ?? item
    }

    private var confidenceSymbol: String {
        switch item.confidence {
        case "high": return "checkmark.seal.fill"
        case "medium": return "checkmark.circle"
        default: return "exclamationmark.triangle.fill"
        }
    }

    private var confidenceText: String {
        item.confidence.capitalized
    }

    private var typeText: String {
        switch item.type {
        case "station-id": return "Station ID"
        case "bumper": return "Bumper"
        case "commercial": return "Commercial"
        case "promo": return "Promo"
        default: return "General"
        }
    }

    private var reviewFrameMessage: String {
        switch displayItem.reviewFrameStatus {
        case "ffmpeg-missing":
            return "Visual review unavailable: ffmpeg is not installed."
        case "duration-unavailable":
            return "Visual review unavailable: video duration could not be read."
        case "failed":
            return "Visual review frames could not be extracted."
        case "deferred":
            return "Visual review deferred for fast bulk scanning."
        default:
            return "No visual review frames available."
        }
    }

    private func formatTimestamp(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: confidenceSymbol)
                .frame(width: 22)
                .foregroundColor(item.confidence == "low" ? .orange : .secondary)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.originalName)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text("→")
                        .foregroundColor(.secondary)
                    Text(item.folder.isEmpty ? item.proposedName : "\(item.folder)/\(item.proposedName)")
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(.callout)

                HStack(spacing: 12) {
                    Label(typeText, systemImage: "tag")
                    Label(confidenceText, systemImage: "waveform.path.ecg")
                    Text("Name from \(item.titleSource)")
                }
                .font(.caption)
                .foregroundColor(.secondary)

                if let frames = displayItem.reviewFrames, !frames.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(frames) { frame in
                            if let url = model.api.mediaOrganizerFrameURL(frame.frameId) {
                                VStack(alignment: .leading, spacing: 3) {
                                    AsyncImage(url: url) { phase in
                                        switch phase {
                                        case .empty:
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(.quaternary)
                                                ProgressView()
                                                    .controlSize(.small)
                                            }
                                        case .success(let image):
                                            image
                                                .resizable()
                                                .scaledToFill()
                                        case .failure:
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(.quaternary)
                                                Image(systemName: "photo")
                                                    .foregroundColor(.secondary)
                                            }
                                        @unknown default:
                                            EmptyView()
                                        }
                                    }
                                    .frame(width: 150, height: 84)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))

                                    Text(formatTimestamp(frame.timestampSeconds))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                } else if displayItem.confidence == "low" {
                    Text(reviewFrameMessage)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                if item.confidence == "low" && (displayItem.reviewFrames ?? []).isEmpty {
                    Button {
                        analyzing = true
                        Task {
                            if let analyzed = await model.analyzeMediaOrganizerItem(
                                source: item.source,
                                destination: destination,
                                folderMode: folderMode
                            ) {
                                onAnalyzed(analyzed)

                                let urls = (analyzed.reviewFrames ?? []).compactMap {
                                    model.api.mediaOrganizerFrameURL($0.frameId)
                                }
                                let suggestion = await MediaVisualAnalyzer.analyze(frameURLs: urls)
                                visualSuggestion = suggestion

                                if let title = suggestion.title, !title.isEmpty {
                                    reviewedTitle = title
                                }
                                if let type = suggestion.type {
                                    reviewedType = type
                                }
                            }
                            analyzing = false
                        }
                    } label: {
                        if analyzing {
                            HStack {
                                ProgressView().controlSize(.small)
                                Text("Analyzing…")
                            }
                        } else {
                            Label("Analyze Mystery Clip", systemImage: "film.stack")
                        }
                    }
                    .disabled(analyzing)
                    .padding(.top, 4)
                }

                if let suggestion = visualSuggestion,
                   !suggestion.recognizedText.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Label("Apple Vision text", systemImage: "text.viewfinder")
                            .font(.caption.bold())
                        Text(suggestion.summary)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)

                        if suggestion.title != nil || suggestion.type != nil {
                            Text("Suggestion only — review before approving.")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if item.confidence == "low" || item.reviewed == true {
                    VStack(alignment: .leading, spacing: 8) {
                        if item.confidence == "low" {
                            Label("Edit low-confidence guess", systemImage: "pencil")
                                .font(.caption.bold())
                                .foregroundColor(.orange)
                        }
                        TextField("Filename title", text: $reviewedTitle)
                            .foregroundColor(.primary)
                            .textFieldStyle(.roundedBorder)

                        HStack {
                            Picker("Type", selection: $reviewedType) {
                                Text("General").tag("general")
                                Text("Station ID").tag("station-id")
                                Text("Bumper").tag("bumper")
                                Text("Commercial").tag("commercial")
                                Text("Promo").tag("promo")
                            }
                            .frame(maxWidth: 220)

                            Toggle("Reviewed / approve", isOn: $reviewed)
                        }
                    }
                    .padding(.top, 4)
                }
            }

            Spacer()

            if item.action == "unchanged" {
                Text("Already organized")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 5)
    }
}

struct SchedulesView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var searchText = ""
    @State private var scheduleToEdit: ScheduleSummary?

    private var filteredSchedules: [ScheduleSummary] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return model.schedules }

        return model.schedules.filter { schedule in
            [
                schedule.id,
                schedule.description,
                schedule.playlist,
                schedule.blocks.map { $0.name }.joined(separator: " "),
                schedule.blocks.compactMap { $0.preset }.joined(separator: " ")
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Schedules")
                        .font(.title2.bold())
                    Text("Build time-based programming blocks and recurring lineups.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text("\(model.schedules.count) schedules")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            Divider()

            List(filteredSchedules) { schedule in
                HStack(spacing: 10) {
                    NavigationLink(destination: ScheduleDetailView(schedule: schedule)) {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(theme.accent.opacity(0.12))
                            Image(systemName: "calendar")
                                .foregroundColor(theme.accent)
                        }
                        .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(schedule.id.replacingOccurrences(of: "-", with: " ").capitalized)
                                .font(.headline)
                            if matchingAutomation(schedule)?.loaded == true {
                                StatusBadge(text: "Automated", good: true)
                            }
                        }
                        Text(schedule.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Text(schedule.blocks.map { $0.name }.joined(separator: "  •  "))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 3) {
                        Text(duration(schedule.totalMinutes))
                        Text("\(schedule.blocks.count) blocks")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                    .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)

                    Button {
                        scheduleToEdit = schedule
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    .buttonStyle(.bordered)
                    .help("Edit this schedule")
                }
            }
            .listStyle(InsetListStyle())
        }
        .navigationTitle("Schedules")
        .tint(theme.accent)
        .searchable(text: $searchText, prompt: "Search schedules or blocks")
        .toolbar {
            Button("Reload") {
                Task {
                    await model.loadSchedules()
                    await model.loadAutomation()
                }
            }
        }
        .task {
            async let schedules: Void = model.loadSchedules()
            async let automation: Void = model.loadAutomation()
            _ = await (schedules, automation)
        }
        .sheet(item: $scheduleToEdit) { schedule in
            ScheduleEditorView(schedule: schedule) { _ in
                Task { await model.loadSchedules() }
                scheduleToEdit = nil
            }
            .environmentObject(model)
            .frame(minWidth: 700, minHeight: 720)
        }
    }

    private func matchingAutomation(_ schedule: ScheduleSummary) -> AutomationJob? {
        model.automationJobs.first { $0.name == schedule.id }
    }

    private func duration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 { return "\(remainder)m" }
        if remainder == 0 { return "\(hours)h" }
        return "\(hours)h \(remainder)m"
    }
}

struct ScheduleDetailView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var schedule: ScheduleSummary

    @State private var playlistName: String
    @State private var replaceExisting = true
    @State private var avoidRecent = 150
    @State private var minShowGap = 2
    @State private var seasonal = "auto"
    @State private var specialEvery = 8
    @State private var unwatched = false
    @State private var followWatchProgress = true
    @State private var preview: SchedulePreviewResponse?
    @State private var isLoading = false
    @State private var showRename = false
    @State private var renameText = ""
    @State private var confirmDelete = false
    @State private var confirmBuild = false
    @State private var showEditor = false

    init(schedule: ScheduleSummary) {
        _schedule = State(initialValue: schedule)
        _playlistName = State(initialValue: schedule.playlist)
    }

    private let columns = [
        GridItem(.adaptive(minimum: 190, maximum: 240), spacing: 18)
    ]

    var body: some View {
        HSplitView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(schedule.id.replacingOccurrences(of: "-", with: " ").capitalized)
                            .font(.title.bold())
                        Text(schedule.description)
                            .foregroundColor(.secondary)

                        HStack(spacing: 12) {
                            Label(duration(schedule.totalMinutes), systemImage: "clock")
                            Label("\(schedule.blocks.count) blocks", systemImage: "square.stack.3d.up")
                            if automationJob?.loaded == true {
                                StatusBadge(text: "Automation loaded", good: true)
                            } else if automationJob != nil {
                                StatusBadge(text: "Automation not loaded", good: false)
                            }
                        }
                        .font(.caption)
                    }

                    HStack {
                        Button("Edit Schedule") { showEditor = true }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accent)
                        Spacer()
                    }

                    GroupBox("Programming Blocks") {
                        VStack(spacing: 0) {
                            ForEach(Array(schedule.blocks.enumerated()), id: \.element.id) { offset, block in
                                ScheduleTimelineRow(
                                    block: block,
                                    startMinute: startMinute(for: offset)
                                )
                                if offset < schedule.blocks.count - 1 {
                                    Divider().padding(.leading, 60)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GroupBox("Build Options") {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("Plex playlist", text: $playlistName)
                                .foregroundColor(.primary)
                            Toggle("Replace existing playlist", isOn: $replaceExisting)
                            Toggle("Prefer unwatched episodes", isOn: $unwatched)
                            Toggle("Follow Plex watch progress", isOn: $followWatchProgress)

                            Stepper(
                                "Avoid recent episodes: \(avoidRecent)",
                                value: $avoidRecent,
                                in: 0...10000,
                                step: 10
                            )
                            Stepper(
                                "Minimum show gap: \(minShowGap)",
                                value: $minShowGap,
                                in: 0...20
                            )
                            Stepper(
                                "Seasonal special frequency: \(specialEvery)",
                                value: $specialEvery,
                                in: 1...50
                            )

                            Picker("Seasonal mode", selection: $seasonal) {
                                Text("Automatic").tag("auto")
                                Text("None").tag("none")
                                Text("Halloween").tag("halloween")
                                Text("Christmas").tag("christmas")
                            }

                            HStack {
                                Button("Preview Lineup") {
                                    Task { await loadPreview() }
                                }
                                Button(replaceExisting ? "Build / Replace Now" : "Build Now") {
                                    confirmBuild = true
                                }
                            }

                            Text("Clock-time automation is managed in the Automation screen. Preview is read-only; Build generates a fresh lineup using these settings.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
            }
            .frame(minWidth: 380, idealWidth: 440)

            Group {
                if isLoading {
                    ProgressView("Programming lineup…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let preview {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("Preview")
                                    .font(.title2.bold())
                                Spacer()
                                Text("\(preview.itemCount) items")
                                    .foregroundColor(.secondary)
                            }

                            ForEach(preview.blocks) { block in
                                GroupBox {
                                    LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                                        ForEach(block.items) { item in
                                            PlaylistMediaCard(item: item)
                                        }
                                    }
                                } label: {
                                    HStack {
                                        Text(block.name)
                                        Spacer()
                                        Text("\(block.minutes) min • \(block.itemCount) items")
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 42))
                            .foregroundColor(.secondary)
                        Text("Preview the programmed lineup before building it.")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 520)
        }
        .navigationTitle(schedule.playlist)
        .sheet(isPresented: $showEditor) {
            ScheduleEditorView(schedule: schedule) { updated in
                schedule = updated
                playlistName = updated.playlist
            }
            .environmentObject(model)
            .frame(minWidth: 640, minHeight: 620)
        }
        .alert(isPresented: $confirmBuild) {
            Alert(
                title: Text(replaceExisting ? "Build and replace playlist?" : "Build playlist?"),
                message: Text("A fresh \(duration(schedule.totalMinutes)) lineup will be programmed into \(playlistName)."),
                primaryButton: .default(Text("Build Now")) {
                    Task { await buildNow() }
                },
                secondaryButton: .cancel()
            )
        }
    }

    private var automationJob: AutomationJob? {
        model.automationJobs.first { $0.name == schedule.id }
    }

    private func startMinute(for index: Int) -> Int {
        schedule.blocks.prefix(index).reduce(0) { $0 + $1.minutes }
    }

    private func duration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 { return "\(remainder)m" }
        if remainder == 0 { return "\(hours)h" }
        return "\(hours)h \(remainder)m"
    }

    private func clockOffset(_ minute: Int) -> String {
        let hours = minute / 60
        let minutes = minute % 60
        return String(format: "+%d:%02d", hours, minutes)
    }

    private func optionsRequest() -> ScheduleOptionsRequest {
        ScheduleOptionsRequest(
            playlist: playlistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : playlistName.trimmingCharacters(in: .whitespacesAndNewlines),
            avoidRecent: avoidRecent,
            minShowGap: minShowGap,
            seasonal: seasonal,
            specialEvery: specialEvery,
            unwatched: unwatched,
            ignoreWatchProgress: !followWatchProgress
        )
    }

    private func loadPreview() async {
        isLoading = true
        defer { isLoading = false }
        do {
            preview = try await model.api.schedulePreview(
                id: schedule.id,
                request: optionsRequest()
            )
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func buildNow() async {
        let options = optionsRequest()
        let request = ScheduleBuildRequest(
            playlist: options.playlist,
            avoidRecent: options.avoidRecent,
            minShowGap: options.minShowGap,
            seasonal: options.seasonal,
            specialEvery: options.specialEvery,
            unwatched: options.unwatched,
            ignoreWatchProgress: options.ignoreWatchProgress,
            replace: replaceExisting
        )

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await model.api.buildSchedule(
                id: schedule.id,
                request: request
            )
            model.message = "Built \(response.playlist) with \(response.itemCount) items."
            NotificationManager.shared.send(
                title: "Plex Curator Schedule",
                body: "Built \(response.playlist) with \(response.itemCount) items."
            )
            await model.loadPlaylists()
            preview = nil
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }
}

struct ScheduleEditorView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let original: ScheduleSummary
    let onSaved: (ScheduleSummary) -> Void
    @State private var description: String
    @State private var playlist: String
    @State private var blocks: [BlockDraft]
    @State private var saving = false

    struct BlockDraft: Identifiable {
        let id = UUID()
        var name: String
        var type: String
        var preset: String
        var minutes: Int
        var seasonal: String
    }

    init(schedule: ScheduleSummary, onSaved: @escaping (ScheduleSummary) -> Void) {
        original = schedule
        self.onSaved = onSaved
        _description = State(initialValue: schedule.description)
        _playlist = State(initialValue: schedule.playlist)
        _blocks = State(initialValue: schedule.blocks.map {
            BlockDraft(name: $0.name, type: $0.type ?? "cartoons", preset: $0.preset ?? "", minutes: $0.minutes, seasonal: $0.seasonal ?? "")
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Edit Schedule").font(.title2.bold())
                Spacer()
                Button("Cancel") { dismiss() }
                Button(saving ? "Saving…" : "Save") { save() }
                    .buttonStyle(.borderedProminent).tint(theme.accent)
                    .disabled(saving || playlist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || blocks.isEmpty)
            }
            Form {
                TextField("Description", text: $description)
                    .foregroundColor(.primary)
                TextField("Plex playlist", text: $playlist)
                    .foregroundColor(.primary)
                Section("Programming Blocks") {
                    ForEach($blocks) { $block in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                TextField("Block name", text: $block.name)
                                    .foregroundColor(.primary)
                                Button(role: .destructive) { blocks.removeAll { $0.id == block.id } } label: { Image(systemName: "trash") }
                                    .disabled(blocks.count == 1)
                            }
                            Picker("Type", selection: $block.type) { Text("Cartoons").tag("cartoons"); Text("Movie").tag("movie") }
                            TextField("Preset", text: $block.preset)
                                .foregroundColor(.primary)
                            Stepper("Minutes: \(block.minutes)", value: $block.minutes, in: 1...1440, step: 5)
                            Picker("Seasonal override", selection: $block.seasonal) {
                                Text("Use default").tag(""); Text("Automatic").tag("auto"); Text("None").tag("none"); Text("Halloween").tag("halloween"); Text("Christmas").tag("christmas")
                            }
                        }.padding(.vertical, 6)
                    }
                    Button("Add Block") { blocks.append(BlockDraft(name: "New Block", type: "cartoons", preset: "all-cartoons", minutes: 60, seasonal: "")) }
                }
            }
        }.padding(20)
    }

    private func save() {
        saving = true
        let request = ScheduleUpdateRequest(
            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
            playlist: playlist.trimmingCharacters(in: .whitespacesAndNewlines),
            blocks: blocks.map {
                ScheduleBlockUpdateRequest(
                    name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Block" : $0.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    type: $0.type,
                    preset: $0.preset.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0.preset.trimmingCharacters(in: .whitespacesAndNewlines),
                    minutes: $0.minutes,
                    seasonal: $0.seasonal.isEmpty ? nil : $0.seasonal
                )
            }
        )
        Task {
            if let updated = await model.updateSchedule(original, request: request) { onSaved(updated); dismiss() }
            saving = false
        }
    }
}

struct ScheduleTimelineRow: View {
    let block: ScheduleBlockDefinition
    let startMinute: Int

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(offset)
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 52, alignment: .trailing)

            RoundedRectangle(cornerRadius: 6)
                .fill(Color.accentColor.opacity(0.16))
                .frame(width: 8, height: max(36, CGFloat(block.minutes) * 0.55))

            VStack(alignment: .leading, spacing: 3) {
                Text(block.name)
                    .font(.headline)
                HStack(spacing: 8) {
                    Text(block.type?.capitalized ?? "Block")
                    if let preset = block.preset {
                        Text(preset)
                    }
                    Text("\(block.minutes) min")
                    if let seasonal = block.seasonal {
                        Text(seasonal.capitalized)
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 6)
    }

    private var offset: String {
        let hours = startMinute / 60
        let minutes = startMinute % 60
        return String(format: "+%d:%02d", hours, minutes)
    }
}

struct PlaylistsView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var showCreatePlaylist = false
    @State private var searchText = ""
    @State private var filterMode = 0
    @State private var sortMode = 0

    private var stationOutputNames: Set<String> {
        Set(model.stations.map(\.playlist))
    }

    private var scheduleOutputNames: Set<String> {
        Set(model.schedules.map(\.playlist))
    }

    private var interstitialPoolNames: Set<String> {
        Set(
            model.stations.flatMap { station in
                station.interstitialPools.map(\.playlist)
                    + station.interstitialPlaylists
            }
        )
    }

    private var managedOutputNames: Set<String> {
        stationOutputNames.union(scheduleOutputNames)
    }

    private var emptyCount: Int {
        model.playlists.filter { ($0.itemCount ?? 0) == 0 }.count
    }

    private var smartCount: Int {
        model.playlists.filter(\.smart).count
    }

    private var filteredPlaylists: [PlaylistSummary] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var result = model.playlists.filter { playlist in
            let matchesFilter: Bool
            switch filterMode {
            case 1:
                matchesFilter = managedOutputNames.contains(playlist.title)
            case 2:
                matchesFilter = interstitialPoolNames.contains(playlist.title)
            case 3:
                matchesFilter = playlist.smart
            case 4:
                matchesFilter = (playlist.itemCount ?? 0) == 0
            default:
                matchesFilter = true
            }

            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            return [
                playlist.title,
                playlist.playlistType ?? "",
                managedOutputNames.contains(playlist.title) ? "managed station schedule" : "",
                interstitialPoolNames.contains(playlist.title) ? "interstitial bumper commercial promo" : "",
                playlist.smart ? "smart" : "",
                (playlist.itemCount ?? 0) == 0 ? "empty" : ""
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }

        switch sortMode {
        case 1:
            result.sort {
                let lhs = $0.itemCount ?? 0
                let rhs = $1.itemCount ?? 0
                if lhs == rhs {
                    return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
                return lhs > rhs
            }
        case 2:
            result.sort {
                let lhs = $0.updatedAt ?? ""
                let rhs = $1.updatedAt ?? ""
                if lhs == rhs {
                    return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
                return lhs > rhs
            }
        default:
            result.sort {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        }

        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.playlistLoadError {
                HStack {
                    Image(systemName: "exclamationmark.triangle")
                    Text(error).font(.callout).textSelection(.enabled)
                    Spacer()
                    Button("Retry") { Task { await model.loadPlaylists() } }
                }
                .padding()
            }
            HStack(spacing: 12) {
                playlistMetric("TOTAL", model.playlists.count)
                playlistMetric("MANAGED", model.playlists.filter { managedOutputNames.contains($0.title) }.count)
                playlistMetric("INTERSTITIAL", model.playlists.filter { interstitialPoolNames.contains($0.title) }.count)
                playlistMetric("EMPTY", emptyCount)
                playlistMetric("SMART", smartCount)
                Spacer()
            }
            .padding()

            Divider()

            if model.playlistLoading && model.playlists.isEmpty {
                ProgressView("Loading Plex playlists…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredPlaylists.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.stack").font(.largeTitle)
                    Text(model.playlistLoadError != nil ? "Unable to load playlists" : model.playlists.isEmpty ? "No playlists found" : "No matching playlists")
                        .font(.headline)
                    Text(model.playlists.isEmpty ? "Refresh your Plex connection or create a playlist." : "Clear the search or change the filter.")
                        .foregroundColor(.secondary)
                    if model.playlists.isEmpty {
                        Button("Create Playlist") { showCreatePlaylist = true }
                    } else {
                        Button("Clear Filters") { searchText = ""; filterMode = 0 }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredPlaylists) { playlist in
                    NavigationLink(destination: PlaylistDetailView(playlist: playlist)) {
                        HStack(spacing: 12) {
                            Image(systemName: playlist.smart ? "sparkles.rectangle.stack" : "rectangle.stack")
                                .font(.title2)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 5) {
                                Text(playlist.title)
                                    .font(.headline)

                                HStack(spacing: 8) {
                                    Text("\(playlist.itemCount ?? 0) items")
                                    if let type = playlist.playlistType {
                                        Text(type.capitalized)
                                    }
                                    if let updated = formattedUpdatedAt(playlist.updatedAt) {
                                        Text("Updated \(updated)")
                                    }
                                }
                                .font(.caption)
                                .foregroundColor(.secondary)

                                HStack(spacing: 6) {
                                    if stationOutputNames.contains(playlist.title) {
                                        playlistBadge("Station")
                                    }
                                    if scheduleOutputNames.contains(playlist.title) {
                                        playlistBadge("Schedule")
                                    }
                                    if interstitialPoolNames.contains(playlist.title) {
                                        playlistBadge("Interstitial")
                                    }
                                    if playlist.smart {
                                        playlistBadge("Smart")
                                    }
                                    if (playlist.itemCount ?? 0) == 0 {
                                        playlistBadge("Empty")
                                    }
                                }
                            }

                            Spacer()
                        }
                        .padding(.vertical, 5)
                    }
                }
                .listStyle(InsetListStyle())
            }
        }
        .sheet(isPresented: $showCreatePlaylist) {
            PlaylistMediaPicker(playlistName: nil) { await model.loadPlaylists() }
                .environmentObject(model)
        }
        .navigationTitle("Playlists")
        .tint(theme.accent)
        .searchable(text: $searchText, prompt: "Search playlists")
        .toolbar {
            Picker("Filter", selection: $filterMode) {
                Text("All").tag(0)
                Text("Managed").tag(1)
                Text("Interstitial").tag(2)
                Text("Smart").tag(3)
                Text("Empty").tag(4)
            }
            .frame(width: 140)

            Picker("Sort", selection: $sortMode) {
                Text("Name").tag(0)
                Text("Most Items").tag(1)
                Text("Recently Updated").tag(2)
            }
            .frame(width: 150)

            Button {
                Task {
                    await model.loadPlaylists()
                    await model.loadSchedules()
                }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .disabled(model.playlistLoading)

            Button {
                showCreatePlaylist = true
            } label: {
                Label("New Playlist", systemImage: "plus")
            }
        }
        .task {
            await model.loadPlaylists()
            if model.schedules.isEmpty {
                await model.loadSchedules()
            }
        }
    }

    private func playlistMetric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text("\(value)")
                .font(.title3.bold())
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(theme.softFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func playlistBadge(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.secondary.opacity(0.12))
            .clipShape(Capsule())
    }

    private func formattedUpdatedAt(_ value: String?) -> String? {
        guard let value,
              let date = ISO8601DateFormatter().date(from: value)
        else {
            return nil
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

struct PlaylistMediaPicker: View {
    private enum SearchState {
        case idle
        case searching(String)
        case results(String, [MediaItem])
        case failed(String, String)
    }

    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let playlistName: String?
    let onSaved: () async -> Void
    @State private var name = ""
    @State private var query = ""
    @State private var searchState = SearchState.idle
    @State private var selection: [MediaItem] = []
    @State private var busy = false
    @State private var error: String?

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(playlistName == nil ? "Create Playlist" : "Add Media").font(.title2.bold())
            if playlistName == nil {
                TextField("Playlist name", text: $name).textFieldStyle(.roundedBorder)
                    .foregroundColor(.primary)
            }
            HStack {
                TextField("Search Plex media", text: $query)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await search() } }
                Button("Search") { Task { await search() } }
                    .disabled(busy || trimmedQuery.isEmpty)
            }
            if let error { Text(error).foregroundColor(.red).textSelection(.enabled) }
            searchResults
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text("\(selection.count) selected")
            if !selection.isEmpty {
                ScrollView {
                    VStack(alignment: .leading) {
                        ForEach(selection) { item in
                            HStack {
                                Text(item.displayTitle)
                                Spacer()
                                Button("Remove") { selection.removeAll { $0.ratingKey == item.ratingKey } }
                                    .disabled(busy)
                            }
                        }
                    }
                }.frame(maxHeight: 100)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.disabled(busy)
                Button(playlistName == nil ? "Create" : "Add Selected") { Task { await save() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(busy || selection.isEmpty || (playlistName == nil && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 480)
        .background(theme.pageBackground)
        .foregroundColor(.primary)
        .tint(theme.accent)
    }

    @ViewBuilder
    private var searchResults: some View {
        switch searchState {
        case .idle:
            Text("Search Plex to find media to add.")
                .foregroundStyle(.secondary)
        case .searching(let submittedQuery):
            ProgressView("Searching for “\(submittedQuery)”…")
        case .failed(let submittedQuery, let message):
            VStack(spacing: 8) {
                Label("Search for “\(submittedQuery)” failed.", systemImage: "exclamationmark.triangle")
                Text(message).foregroundStyle(.secondary).textSelection(.enabled)
            }
        case .results(let submittedQuery, let results):
            if results.isEmpty {
                Text("No results for “\(submittedQuery)”.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Results for “\(submittedQuery)”")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    List(results) { item in
                        Button {
                            if let index = selection.firstIndex(where: { $0.ratingKey == item.ratingKey }) {
                                selection.remove(at: index)
                            } else { selection.append(item) }
                        } label: {
                            HStack {
                                Image(systemName: selection.contains(where: { $0.ratingKey == item.ratingKey }) ? "checkmark.circle.fill" : "circle")
                                Text(item.displayTitle)
                                Spacer()
                                Text(item.type ?? "").foregroundColor(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(Int(item.ratingKey) == nil || busy)
                    }
                }
            }
        }
    }

    private func search() async {
        let submittedQuery = trimmedQuery
        guard !busy, !submittedQuery.isEmpty else { return }
        busy = true
        defer { busy = false }
        error = nil
        searchState = .searching(submittedQuery)

        do {
            let results = try await model.api.searchPlaylistMedia(submittedQuery)
            searchState = .results(submittedQuery, results)
        } catch {
            searchState = .failed(submittedQuery, error.localizedDescription)
        }
    }

    private func save() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        error = nil
        do {
            let keys = selection.compactMap { Int($0.ratingKey) }
            if let playlistName {
                try await model.api.addPlaylistItems(name: playlistName, ratingKeys: keys)
            } else {
                try await model.api.createPlaylist(name: name, ratingKeys: keys)
            }
            await onSaved()
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

struct PlaylistDetailView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var playlist: PlaylistSummary

    @State private var detail: PlaylistDetailResponse?
    @State private var showRename = false
    @State private var renameText = ""
    @State private var confirmDelete = false
    @State private var searchText = ""
    @State private var itemFilter = 0
    @State private var isLoading = false
    @State private var confirmDeduplicate = false
    @State private var isDeduplicating = false
    @State private var showCopy = false
    @State private var copyName = ""
    @State private var itemPendingRemoval: MediaItem?
    @State private var mutatingPlaylistItemId: Int?
    @State private var showAddMedia = false

    private var editingUnavailable: Bool {
        isLoading || isDeduplicating || mutatingPlaylistItemId != nil
    }

    private struct PlaylistEntry: Identifiable {
        let item: MediaItem
        let originalIndex: Int

        var id: String {
            if let playlistItemID = item.playlistItemId {
                return "entry-\(playlistItemID)"
            }
            return "position-\(originalIndex)-\(item.ratingKey)"
        }
    }

    private var items: [MediaItem] {
        detail?.items ?? []
    }

    private var duplicateRatingKeys: Set<String> {
        let groups = Dictionary(
            grouping: items.filter { !$0.ratingKey.isEmpty },
            by: \.ratingKey
        )
        return Set(
            groups
                .filter { $0.value.count > 1 }
                .map { $0.key }
        )
    }

    private var duplicateExtraCount: Int {
        let groups = Dictionary(
            grouping: items.filter { !$0.ratingKey.isEmpty },
            by: \.ratingKey
        )
        return groups.values.reduce(0) { partial, group in
            partial + max(0, group.count - 1)
        }
    }

    private var totalRuntimeMinutes: Int {
        items.compactMap(\.durationMinutes).reduce(0, +)
    }

    private var watchedCount: Int {
        items.filter(\.watched).count
    }

    private var yearRange: String {
        let years = items.compactMap(\.year)
        guard let minimum = years.min(),
              let maximum = years.max()
        else {
            return "Unknown"
        }
        return minimum == maximum ? "\(minimum)" : "\(minimum)–\(maximum)"
    }

    private var mediaTypeSummary: String {
        let counts = Dictionary(grouping: items, by: { ($0.type ?? "unknown").lowercased() })
            .mapValues { $0.count }

        return counts.keys.sorted().map { type in
            "\(counts[type] ?? 0) \(type)\((counts[type] ?? 0) == 1 ? "" : "s")"
        }
        .joined(separator: " • ")
    }

    private var filteredItems: [PlaylistEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let entries = items.enumerated().map { PlaylistEntry(item: $0.element, originalIndex: $0.offset) }
        return entries.filter { entry in
            let item = entry.item
            let matchesFilter: Bool
            switch itemFilter {
            case 1:
                matchesFilter = !item.watched
            case 2:
                matchesFilter = item.watched
            case 3:
                matchesFilter = duplicateRatingKeys.contains(item.ratingKey)
            default:
                matchesFilter = true
            }

            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            return [
                item.title ?? "",
                item.showTitle ?? "",
                item.summary ?? "",
                item.contentRating ?? "",
                item.year.map(String.init) ?? "",
                item.type ?? ""
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }
    }

    private let columns = [
        GridItem(.adaptive(minimum: 190, maximum: 240), spacing: 18)
    ]

    private let summaryColumns = [
        GridItem(.adaptive(minimum: 130, maximum: 190), spacing: 12)
    ]

    init(playlist: PlaylistSummary) {
        _playlist = State(initialValue: playlist)
        _renameText = State(initialValue: playlist.title)
    }

    var body: some View {
        Group {
            if isLoading && detail == nil {
                ProgressView("Loading playlist…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let detail {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        GroupBox("Playlist Summary") {
                            VStack(alignment: .leading, spacing: 12) {
                                LazyVGrid(columns: summaryColumns, alignment: .leading, spacing: 12) {
                                    detailMetric("ITEMS", "\(detail.itemCount)")
                                    detailMetric("RUNTIME", formattedRuntime(totalRuntimeMinutes))
                                    detailMetric("WATCHED", "\(watchedCount) / \(detail.itemCount)")
                                    detailMetric("YEARS", yearRange)
                                    detailMetric("DUPLICATES", "\(duplicateExtraCount)")
                                }

                                if !mediaTypeSummary.isEmpty {
                                    Text(mediaTypeSummary)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                if duplicateExtraCount > 0 {
                                    Label(
                                        "\(duplicateExtraCount) duplicate entr\(duplicateExtraCount == 1 ? "y" : "ies") detected by Plex rating key.",
                                        systemImage: "exclamationmark.triangle"
                                    )
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                            ForEach(filteredItems) { entry in
                                let item = entry.item
                                PlaylistMediaCard(
                                    item: item,
                                    editable: !playlist.smart && item.playlistItemId != nil,
                                    canMoveUp: (item.position ?? 1) > 1,
                                    canMoveDown: (item.position ?? detail.itemCount) < detail.itemCount,
                                    isMutating: mutatingPlaylistItemId != nil && mutatingPlaylistItemId == item.playlistItemId,
                                    editingDisabled: editingUnavailable,
                                    onMoveUp: { move(item, direction: "up") },
                                    onMoveDown: { move(item, direction: "down") },
                                    onRemove: { itemPendingRemoval = item }
                                )
                            }
                        }
                    }
                    .padding(20)
                }
                .overlay(alignment: .topTrailing) {
                    Text("\(filteredItems.count) shown")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(12)
                }
            } else {
                VStack(spacing: 12) {
                    Text("Playlist could not be loaded.")
                    Button("Retry") { Task { await load() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(playlist.title)
        .searchable(text: $searchText, prompt: "Search this playlist")
        .toolbar {
            Picker("Items", selection: $itemFilter) {
                Text("All").tag(0)
                Text("Unwatched").tag(1)
                Text("Watched").tag(2)
                Text("Duplicates").tag(3)
            }
            .frame(width: 130)
            .disabled(detail == nil)

            Button {
                showAddMedia = true
            } label: {
                Label("Add Media", systemImage: "plus")
            }
            .disabled(playlist.smart || detail == nil || editingUnavailable)

            Menu {
                Button("Reload") { Task { await load() } }
                    .disabled(isLoading)
                Button("Rename") { renameText = playlist.title; showRename = true }
                    .disabled(playlist.smart)
                Button("Duplicate") { copyName = playlist.title + " Copy"; showCopy = true }
                    .disabled(playlist.smart || items.isEmpty)
                if duplicateExtraCount > 0 && !playlist.smart {
                    Button(isDeduplicating ? "Cleaning…" : "Remove Duplicates") {
                        confirmDeduplicate = true
                    }
                    .disabled(isDeduplicating)
                }
                Divider()
                Button("Delete Playlist", role: .destructive) { confirmDelete = true }
            } label: {
                Label("Playlist Actions", systemImage: "ellipsis.circle")
            }
            .disabled(editingUnavailable)
        }
        .sheet(isPresented: $showAddMedia) {
            PlaylistMediaPicker(playlistName: playlist.title) {
                await load()
                await model.loadPlaylists()
            }.environmentObject(model)
        }
        .sheet(isPresented: $showCopy) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Save As New Playlist").font(.title2.bold())
                Text("Create a new Plex playlist with the current items and order.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                TextField("New playlist name", text: $copyName)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { showCopy = false }
                    Button("Create Copy") {
                        Task {
                            let value = copyName.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !value.isEmpty, await model.copyPlaylist(playlist, to: value) != nil {
                                showCopy = false
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .disabled(
                        copyName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || copyName.trimmingCharacters(in: .whitespacesAndNewlines) == playlist.title
                    )
                }
            }
            .padding(20)
            .frame(width: 440)
            .background(theme.pageBackground)
            .foregroundColor(.primary)
            .tint(theme.accent)
        }
        .sheet(isPresented: $showRename) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Rename Playlist").font(.title2.bold())
                TextField("Playlist name", text: $renameText)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { showRename = false }
                    Button("Rename") {
                        Task {
                            let value = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !value.isEmpty, let updated = await model.renamePlaylist(playlist, to: value) {
                                playlist = updated
                                showRename = false
                                await load()
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(theme.accent)
                    .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || renameText == playlist.title)
                }
            }
            .padding(20)
            .frame(width: 420)
            .background(theme.pageBackground)
            .foregroundColor(.primary)
            .tint(theme.accent)
        }
        .confirmationDialog(
            "Remove item from \(playlist.title)?",
            isPresented: Binding(
                get: { itemPendingRemoval != nil },
                set: { if !$0 { itemPendingRemoval = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove from Playlist", role: .destructive) {
                guard let item = itemPendingRemoval else { return }
                itemPendingRemoval = nil
                mutate(item) {
                    await model.removePlaylistItem(item, from: playlist)
                }
            }
            Button("Cancel", role: .cancel) { itemPendingRemoval = nil }
        } message: {
            Text("This removes only the playlist entry. The media file remains in Plex.")
        }
        .confirmationDialog(
            "Remove duplicate entries from \(playlist.title)?",
            isPresented: $confirmDeduplicate,
            titleVisibility: .visible
        ) {
            Button("Remove \(duplicateExtraCount) Duplicate\(duplicateExtraCount == 1 ? "" : "s")") {
                guard !editingUnavailable else { return }
                isDeduplicating = true
                Task {
                    defer { isDeduplicating = false }
                    let succeeded = await model.deduplicatePlaylist(playlist) != nil
                    await reloadAfterMutation(succeeded: succeeded)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Plex Curator keeps the first occurrence of each media item and removes only repeated playlist entries. Media files are not deleted.")
        }
        .confirmationDialog("Delete \(playlist.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) {
                Task { if await model.deletePlaylist(playlist) { dismiss() } }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes the playlist from Plex. The underlying media files are not deleted.")
        }
        .task { await load() }
    }

    private func move(_ item: MediaItem, direction: String) {
        mutate(item) {
            await model.movePlaylistItem(item, in: playlist, direction: direction)
        }
    }

    private func mutate(_ item: MediaItem, operation: @escaping () async -> Bool) {
        guard !editingUnavailable, let itemID = item.playlistItemId else { return }
        mutatingPlaylistItemId = itemID
        Task {
            defer { mutatingPlaylistItemId = nil }
            let succeeded = await operation()
            await reloadAfterMutation(succeeded: succeeded)
        }
    }

    private func detailMetric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.headline)
        }
    }

    private func formattedRuntime(_ minutes: Int) -> String {
        guard minutes > 0 else { return "Unknown" }
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 {
            return "\(remainder)m"
        }
        return "\(hours)h \(remainder)m"
    }

    private func reloadAfterMutation(succeeded: Bool) async {
        await load(preservingMutationError: !succeeded)
        await model.loadPlaylists()
    }

    private func load(preservingMutationError: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            detail = try await model.api.playlistDetail(name: playlist.title)
            if !preservingMutationError {
                model.error = nil
            }
        } catch {
            if !preservingMutationError {
                model.error = error.localizedDescription
            }
        }
    }
}

struct PlaylistMediaCard: View {
    @EnvironmentObject var model: AppModel
    let item: MediaItem
    var editable = false
    var canMoveUp = false
    var canMoveDown = false
    var isMutating = false
    var editingDisabled = false
    var onMoveUp: (() -> Void)? = nil
    var onMoveDown: (() -> Void)? = nil
    var onRemove: (() -> Void)? = nil

    private var artworkHeight: CGFloat {
        item.type == "episode" ? 120 : 260
    }

    private var artworkWidth: Int {
        item.type == "episode" ? 360 : 240
    }

    private var requestedHeight: Int {
        item.type == "episode" ? 203 : 360
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color.secondary.opacity(0.12))

                if item.thumbAvailable == true,
                   let url = model.api.artworkURL(
                    ratingKey: item.ratingKey,
                    width: artworkWidth,
                    height: requestedHeight
                   ) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .empty:
                            ProgressView()
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .failure:
                            Image(systemName: item.type == "episode" ? "tv" : "film")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                        @unknown default:
                            EmptyView()
                        }
                    }
                } else {
                    Image(systemName: item.type == "episode" ? "tv" : "film")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: artworkHeight)
            .clipShape(RoundedRectangle(cornerRadius: 9))

            Text(item.displayTitle)
                .font(.headline)
                .lineLimit(2)

            HStack(spacing: 6) {
                if let rating = item.contentRating, !rating.isEmpty {
                    Text(rating)
                }
                if let minutes = item.durationMinutes {
                    Text("\(minutes) min")
                }
                if item.watched {
                    Image(systemName: "checkmark.circle.fill")
                        .help("Watched")
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)

            if let summary = item.summary, !summary.isEmpty {
                Text(summary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(3)
            }

            if editable {
                Divider()
                HStack(spacing: 8) {
                    Button {
                        onMoveUp?()
                    } label: {
                        Image(systemName: "arrow.up")
                    }
                    .disabled(!canMoveUp)
                    .help("Move up")

                    Button {
                        onMoveDown?()
                    } label: {
                        Image(systemName: "arrow.down")
                    }
                    .disabled(!canMoveDown)
                    .help("Move down")

                    Spacer()

                    if isMutating {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Button(role: .destructive) {
                            onRemove?()
                        } label: {
                            Image(systemName: "trash")
                        }
                        .help("Remove from playlist")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(editingDisabled || isMutating)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct MovieCuratorView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel

    @State private var genre = ""
    @State private var yearMin = ""
    @State private var yearMax = ""
    @State private var maxRuntime = ""
    @State private var contentRatings = ""
    @State private var minAudience = ""
    @State private var minCritic = ""
    @State private var watchMode = 0
    @State private var randomize = false
    @State private var limit = 50
    @State private var playlistName = "Curated Movies"
    @State private var replaceExisting = true
    @State private var previewItems: [MediaItem] = []
    @State private var isLoading = false
    @State private var validationMessage: String?
    @State private var confirmCreate = false

    private let columns = [
        GridItem(.adaptive(minimum: 190, maximum: 240), spacing: 18)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Movie Curator")
                            .font(.largeTitle.bold())
                            .foregroundColor(.primary)
                        Text("Filter your Plex movie library and build a playlist from the results.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if !previewItems.isEmpty {
                        Text("\(previewItems.count) matches")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(theme.accent.opacity(0.16), in: Capsule())
                    }
                }

                HStack(alignment: .top, spacing: 22) {
                    VStack(alignment: .leading, spacing: 18) {
                        GroupBox("Filters") {
                            VStack(alignment: .leading, spacing: 12) {
                                labeledMovieField("Genre", placeholder: "Comedy, Horror, Drama…", text: $genre)

                                HStack(spacing: 12) {
                                    labeledMovieField("Year minimum", placeholder: "1980", text: $yearMin)
                                    labeledMovieField("Year maximum", placeholder: "2026", text: $yearMax)
                                }

                                labeledMovieField("Maximum runtime", placeholder: "Minutes", text: $maxRuntime)
                                labeledMovieField("Content ratings", placeholder: "G, PG, PG-13", text: $contentRatings)

                                HStack(spacing: 12) {
                                    labeledMovieField("Audience rating", placeholder: "0–10", text: $minAudience)
                                    labeledMovieField("Critic rating", placeholder: "0–10", text: $minCritic)
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Watch state")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.primary)
                                    Picker("Watch state", selection: $watchMode) {
                                        Text("Any").tag(0)
                                        Text("Unwatched").tag(1)
                                        Text("Watched").tag(2)
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.segmented)
                                }

                                Toggle("Randomize results", isOn: $randomize)
                                Stepper("Result limit: \(limit)", value: $limit, in: 1...500)
                            }
                        }

                        GroupBox("Playlist") {
                            VStack(alignment: .leading, spacing: 12) {
                                labeledMovieField("Playlist name", placeholder: "Curated Movies", text: $playlistName)
                                Toggle("Replace existing playlist", isOn: $replaceExisting)
                            }
                        }

                        if let validationMessage {
                            Label(validationMessage, systemImage: "exclamationmark.triangle.fill")
                                .font(.callout.weight(.semibold))
                                .foregroundColor(.red)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await preview() }
                            } label: {
                                Label("Preview", systemImage: "eye")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accent)

                            Button {
                                if validate() {
                                    confirmCreate = true
                                }
                            } label: {
                                Label(
                                    replaceExisting ? "Create / Replace" : "Create Playlist",
                                    systemImage: "rectangle.stack.badge.plus"
                                )
                            }
                            .buttonStyle(.bordered)
                            .disabled(previewItems.isEmpty)
                        }
                    }
                    .frame(width: 410, alignment: .topLeading)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("Preview")
                                .font(.title3.bold())
                                .foregroundColor(.primary)
                            Spacer()
                            if isLoading {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)

                        Divider()

                        Group {
                            if isLoading && previewItems.isEmpty {
                                ProgressView("Filtering movies…")
                                    .frame(maxWidth: .infinity, minHeight: 420)
                            } else if previewItems.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: "film.stack")
                                        .font(.system(size: 46))
                                        .foregroundColor(theme.accent)
                                    Text("Choose filters and preview your movie lineup.")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    Text("Matching movies will appear here.")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 420)
                            } else {
                                LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                                    ForEach(previewItems) { item in
                                        PlaylistMediaCard(item: item)
                                    }
                                }
                                .padding(18)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 500, alignment: .topLeading)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(theme.cardBorder, lineWidth: 1)
                    )
                }
            }
            .frame(maxWidth: 1180, alignment: .topLeading)
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(theme.pageBackground)
        .groupBoxStyle(PlexCardGroupBoxStyle())
        .navigationTitle("Movie Curator")
        .alert(isPresented: $confirmCreate) {
            Alert(
                title: Text(replaceExisting ? "Create or replace playlist?" : "Create playlist?"),
                message: Text("\(playlistName) will contain \(previewItems.count) movies."),
                primaryButton: .default(Text("Continue")) {
                    Task { await createPlaylist() }
                },
                secondaryButton: .cancel()
            )
        }
    }

    private func labeledMovieField(
        _ label: String,
        placeholder: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
            TextField(placeholder, text: text)
                .foregroundColor(.primary)
                .textFieldStyle(.roundedBorder)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func parseInt(_ value: String, label: String) -> Int? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let parsed = Int(trimmed) else {
            validationMessage = "\(label) must be a whole number."
            return nil
        }
        return parsed
    }

    private func parseDouble(_ value: String, label: String) -> Double? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let parsed = Double(trimmed) else {
            validationMessage = "\(label) must be a number."
            return nil
        }
        return parsed
    }

    private func validate() -> Bool {
        validationMessage = nil
        guard !playlistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validationMessage = "Playlist name is required."
            return false
        }

        let minYear = parseInt(yearMin, label: "Minimum year")
        if validationMessage != nil { return false }
        let maxYear = parseInt(yearMax, label: "Maximum year")
        if validationMessage != nil { return false }
        _ = parseInt(maxRuntime, label: "Maximum runtime")
        if validationMessage != nil { return false }
        let audience = parseDouble(minAudience, label: "Audience rating")
        if validationMessage != nil { return false }
        let critic = parseDouble(minCritic, label: "Critic rating")
        if validationMessage != nil { return false }

        if let minYear, let maxYear, minYear > maxYear {
            validationMessage = "Minimum year cannot be greater than maximum year."
            return false
        }
        if let audience, !(0...10).contains(audience) {
            validationMessage = "Audience rating must be between 0 and 10."
            return false
        }
        if let critic, !(0...10).contains(critic) {
            validationMessage = "Critic rating must be between 0 and 10."
            return false
        }
        return true
    }

    private func ratings() -> [String] {
        contentRatings
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func filterRequest() -> MovieFilterRequest? {
        validationMessage = nil
        let minYear = parseInt(yearMin, label: "Minimum year")
        if validationMessage != nil { return nil }
        let maxYear = parseInt(yearMax, label: "Maximum year")
        if validationMessage != nil { return nil }
        let runtime = parseInt(maxRuntime, label: "Maximum runtime")
        if validationMessage != nil { return nil }
        let audience = parseDouble(minAudience, label: "Audience rating")
        if validationMessage != nil { return nil }
        let critic = parseDouble(minCritic, label: "Critic rating")
        if validationMessage != nil { return nil }

        if let minYear, let maxYear, minYear > maxYear {
            validationMessage = "Minimum year cannot be greater than maximum year."
            return nil
        }

        return MovieFilterRequest(
            library: "Movies",
            genre: genre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : genre,
            yearMin: minYear,
            yearMax: maxYear,
            maxRuntime: runtime,
            contentRatings: ratings(),
            minAudience: audience,
            minCritic: critic,
            watched: watchMode == 2,
            unwatched: watchMode == 1,
            random: randomize,
            limit: limit
        )
    }

    private func preview() async {
        guard let request = filterRequest() else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let response = try await model.api.moviePreview(request)
            previewItems = response.items
            model.message = "Movie preview found \(response.count) matches."
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func createPlaylist() async {
        guard validate(), let filter = filterRequest() else { return }

        let request = MoviePlaylistRequest(
            library: filter.library,
            genre: filter.genre,
            yearMin: filter.yearMin,
            yearMax: filter.yearMax,
            maxRuntime: filter.maxRuntime,
            contentRatings: filter.contentRatings,
            minAudience: filter.minAudience,
            minCritic: filter.minCritic,
            watched: filter.watched,
            unwatched: filter.unwatched,
            random: filter.random,
            limit: filter.limit,
            playlist: playlistName.trimmingCharacters(in: .whitespacesAndNewlines),
            replace: replaceExisting
        )

        do {
            let response = try await model.api.createMoviePlaylist(request)
            model.message = "Created \(response.playlist) with \(response.itemCount) movies."
            NotificationManager.shared.send(
                title: "Plex Curator",
                body: "Created \(response.playlist) with \(response.itemCount) movies."
            )
            await model.loadPlaylists()
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }
}

struct WishlistView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel

    struct Draft: Identifiable, Hashable {
        let id: UUID
        var title: String
        var year: Int?

        init(id: UUID = UUID(), title: String, year: Int?) {
            self.id = id
            self.title = title
            self.year = year
        }
    }

    @State private var wishlists: [WishlistSummary] = []
    @State private var selectedWishlistID = ""
    @State private var response: WishlistResponse?
    @State private var drafts: [Draft] = []
    @State private var playlistMatches: [WishlistPlaylistMatch] = []
    @State private var searchText = ""
    @State private var filter = 0
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var isDiscovering = false
    @State private var editorPresented = false
    @State private var settingsPresented = false
    @State private var creatingWishlist = false
    @State private var confirmDeleteWishlist = false
    @State private var editingID: UUID?
    @State private var editorTitle = ""
    @State private var editorYear = ""
    @State private var settingsName = ""
    @State private var settingsDescription = ""
    @State private var settingsLibrary = "Movies"
    @State private var settingsKeywords = ""

    private var filteredEntries: [WishlistEntry] {
        guard let entries = response?.entries else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return entries.filter { entry in
            let statusMatches: Bool
            switch filter {
            case 1: statusMatches = !entry.found
            case 2: statusMatches = entry.found
            default: statusMatches = true
            }

            guard statusMatches else { return false }
            guard !query.isEmpty else { return true }

            return [
                entry.requestedTitle,
                entry.matchedTitle ?? "",
                entry.requestedYear.map(String.init) ?? ""
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }
    }

    private var keywordValues: [String] {
        settingsKeywords
            .split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("Wishlist", selection: $selectedWishlistID) {
                    ForEach(wishlists) { wishlist in
                        Text(wishlist.name).tag(wishlist.id)
                    }
                }
                .frame(maxWidth: 300)
                .onChange(of: selectedWishlistID) { _ in
                    Task { await loadSelectedWishlist() }
                }

                Button {
                    beginCreateWishlist()
                } label: {
                    Label("New Wishlist", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .foregroundColor(.primary)

                Button {
                    beginEditSettings()
                } label: {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.bordered)
                .foregroundColor(.primary)
                .disabled(response == nil)

                Spacer()

                Button {
                    Task { await discoverPlaylists() }
                } label: {
                    Label(
                        isDiscovering ? "Searching…" : "Find Plex Playlists",
                        systemImage: "magnifyingglass"
                    )
                }
                .buttonStyle(.bordered)
                .foregroundColor(.primary)
                .disabled(response == nil || isDiscovering || (response?.keywords.isEmpty ?? true))

                if !playlistMatches.isEmpty {
                    Button {
                        Task { await importMatchingPlaylists() }
                    } label: {
                        Label("Import \(playlistMatches.count) Match\(playlistMatches.count == 1 ? "" : "es")", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                }
            }
            .padding()

            if let response {
                HStack(spacing: 18) {
                    metric("FOUND", response.foundCount)
                    metric("MISSING", response.missingCount)
                    metric("TOTAL", response.totalCount)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(response.library)
                            .font(.subheadline.bold())
                        Text(response.keywords.isEmpty ? "No Plex playlist keywords" : response.keywords.joined(separator: ", "))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        beginAdd()
                    } label: {
                        Label("Add Item", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)

                    Button("Reload") { Task { await loadSelectedWishlist() } }
                        .buttonStyle(.bordered)
                        .foregroundColor(.primary)
                }
                .padding(.horizontal)
                .padding(.bottom)
            }

            if !playlistMatches.isEmpty {
                GroupBox("Matching Plex Playlists") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(playlistMatches.prefix(8)) { playlist in
                            HStack {
                                Image(systemName: "rectangle.stack")
                                Text(playlist.title)
                                Spacer()
                                Text(playlist.matchedKeywords.joined(separator: ", "))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        if playlistMatches.count > 8 {
                            Text("+ \(playlistMatches.count - 8) more")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(4)
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }

            Divider()

            if isLoading && response == nil {
                ProgressView("Loading wishlist…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if wishlists.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checklist")
                        .font(.system(size: 42))
                        .foregroundColor(.secondary)
                    Text("No Wishlists Yet")
                        .font(.title2.bold())
                    Text("Create a wishlist, add entries manually, or use keywords to pull items from matching Plex playlists.")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 520)
                    Button("Create Wishlist") {
                        beginCreateWishlist()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredEntries) { entry in
                    HStack(spacing: 12) {
                        WishlistRow(entry: entry)

                        Spacer(minLength: 10)

                        Button {
                            beginEdit(entry)
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        .buttonStyle(.bordered)
                        .foregroundColor(.primary)

                        Button(role: .destructive) {
                            delete(entry)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.bordered)
                        .help("Remove from wishlist")
                    }
                }
            }
        }
        .navigationTitle("Wishlist")
        .background(theme.pageBackground)
        .foregroundColor(.primary)
        .tint(theme.accent)
        .groupBoxStyle(PlexCardGroupBoxStyle())
        .searchable(text: $searchText, prompt: "Search selected wishlist")
        .toolbar {
            Picker("Status", selection: $filter) {
                Text("All").tag(0)
                Text("Missing").tag(1)
                Text("Found").tag(2)
            }
            .pickerStyle(SegmentedPickerStyle())
            .frame(width: 230)
        }
        .sheet(isPresented: $editorPresented) {
            VStack(alignment: .leading, spacing: 16) {
                Text(editingID == nil ? "Add Wishlist Item" : "Edit Wishlist Item")
                    .font(.title2.bold())

                TextField("Title", text: $editorTitle)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)

                TextField("Year (optional)", text: $editorYear)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)

                Text("The year helps Plex Curator distinguish titles with the same name.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    Spacer()
                    Button("Cancel") { editorPresented = false }
                    Button(isSaving ? "Saving…" : "Save") {
                        saveEditor()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .disabled(
                        isSaving
                        || editorTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || (!editorYear.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && Int(editorYear) == nil)
                    )
                }
            }
            .padding(22)
            .frame(width: 440)
            .background(theme.pageBackground)
            .foregroundColor(.primary)
            .tint(theme.accent)
        }
        .sheet(isPresented: $settingsPresented) {
            VStack(alignment: .leading, spacing: 16) {
                Text(creatingWishlist ? "Create Wishlist" : "Wishlist Settings")
                    .font(.title2.bold())

                TextField("Wishlist name", text: $settingsName)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)

                TextField("Description", text: $settingsDescription)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)

                TextField("Plex library", text: $settingsLibrary)
                    .foregroundColor(.primary)
                    .textFieldStyle(.roundedBorder)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Plex playlist keywords")
                        .font(.headline)
                    TextField("Example: kids, scary, halloween", text: $settingsKeywords)
                        .foregroundColor(.primary)
                        .textFieldStyle(.roundedBorder)
                    Text("Any Plex playlist whose name contains one of these keywords can be discovered and imported into this wishlist.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                HStack {
                    if !creatingWishlist {
                        Button("Delete Wishlist", role: .destructive) {
                            settingsPresented = false
                            confirmDeleteWishlist = true
                        }
                    }
                    Spacer()
                    Button("Cancel") { settingsPresented = false }
                    Button(isSaving ? "Saving…" : "Save") {
                        Task { await saveWishlistSettings() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .disabled(
                        isSaving
                        || settingsName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || settingsLibrary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
            .padding(22)
            .frame(width: 520)
            .background(theme.pageBackground)
            .foregroundColor(.primary)
            .tint(theme.accent)
        }
        .alert("Delete this wishlist?", isPresented: $confirmDeleteWishlist) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task { await deleteSelectedWishlist() }
            }
        } message: {
            Text("This removes the wishlist definition and its entries from Plex Curator. It does not delete Plex media or playlists.")
        }
        .task { await loadWishlists() }
    }

    private func metric(_ label: String, _ value: Int) -> some View {
        VStack {
            Text("\(value)").font(.title2.bold())
            Text(label).font(.caption).foregroundColor(.secondary)
        }
    }

    private func beginCreateWishlist() {
        creatingWishlist = true
        settingsName = ""
        settingsDescription = ""
        settingsLibrary = "Movies"
        settingsKeywords = ""
        settingsPresented = true
    }

    private func beginEditSettings() {
        guard let response else { return }
        creatingWishlist = false
        settingsName = response.name
        settingsDescription = response.description
        settingsLibrary = response.library
        settingsKeywords = response.keywords.joined(separator: ", ")
        settingsPresented = true
    }

    private func beginAdd() {
        editingID = nil
        editorTitle = ""
        editorYear = ""
        editorPresented = true
    }

    private func beginEdit(_ entry: WishlistEntry) {
        if let draft = drafts.first(where: {
            $0.title.caseInsensitiveCompare(entry.requestedTitle) == .orderedSame
                && $0.year == entry.requestedYear
        }) {
            editingID = draft.id
        } else {
            let draft = Draft(title: entry.requestedTitle, year: entry.requestedYear)
            drafts.append(draft)
            editingID = draft.id
        }
        editorTitle = entry.requestedTitle
        editorYear = entry.requestedYear.map(String.init) ?? ""
        editorPresented = true
    }

    private func saveEditor() {
        let title = editorTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let yearText = editorYear.trimmingCharacters(in: .whitespacesAndNewlines)
        let year = yearText.isEmpty ? nil : Int(yearText)

        if let editingID,
           let index = drafts.firstIndex(where: { $0.id == editingID }) {
            drafts[index].title = title
            drafts[index].year = year
        } else {
            drafts.append(Draft(title: title, year: year))
        }

        Task {
            await persistEntries()
            editorPresented = false
        }
    }

    private func delete(_ entry: WishlistEntry) {
        drafts.removeAll {
            $0.title.caseInsensitiveCompare(entry.requestedTitle) == .orderedSame
                && $0.year == entry.requestedYear
        }
        Task { await persistEntries() }
    }

    private var entryRequests: [WishlistItemRequest] {
        drafts.map {
            WishlistItemRequest(
                title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines),
                year: $0.year
            )
        }
        .filter { !$0.title.isEmpty }
    }

    private func persistEntries() async {
        guard let response else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            _ = try await model.api.updateWishlist(
                id: response.id,
                name: response.name,
                description: response.description,
                library: response.library,
                keywords: response.keywords,
                entries: entryRequests
            )
            model.message = "Saved \(response.name) (\(entryRequests.count) items)."
            model.error = nil
            await loadWishlists(selecting: response.id)
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func saveWishlistSettings() async {
        isSaving = true
        defer { isSaving = false }

        do {
            if creatingWishlist {
                let created = try await model.api.createWishlist(
                    name: settingsName.trimmingCharacters(in: .whitespacesAndNewlines),
                    description: settingsDescription.trimmingCharacters(in: .whitespacesAndNewlines),
                    library: settingsLibrary.trimmingCharacters(in: .whitespacesAndNewlines),
                    keywords: keywordValues
                )
                settingsPresented = false
                await loadWishlists(selecting: created.id)
                model.message = "Created wishlist \(created.name)."
            } else if let response {
                let updated = try await model.api.updateWishlist(
                    id: response.id,
                    name: settingsName.trimmingCharacters(in: .whitespacesAndNewlines),
                    description: settingsDescription.trimmingCharacters(in: .whitespacesAndNewlines),
                    library: settingsLibrary.trimmingCharacters(in: .whitespacesAndNewlines),
                    keywords: keywordValues,
                    entries: entryRequests
                )
                settingsPresented = false
                await loadWishlists(selecting: updated.id)
                model.message = "Updated wishlist \(updated.name)."
            }
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func deleteSelectedWishlist() async {
        guard let response else { return }
        do {
            try await model.api.deleteWishlist(id: response.id)
            model.message = "Deleted wishlist \(response.name)."
            model.error = nil
            selectedWishlistID = ""
            self.response = nil
            drafts = []
            playlistMatches = []
            await loadWishlists()
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func discoverPlaylists() async {
        guard let response else { return }
        isDiscovering = true
        defer { isDiscovering = false }
        do {
            let result = try await model.api.wishlistPlaylistMatches(id: response.id)
            playlistMatches = result.playlists
            model.message = result.count == 0
                ? "No Plex playlists matched this wishlist's keywords."
                : "Found \(result.count) matching Plex playlist\(result.count == 1 ? "" : "s")."
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func importMatchingPlaylists() async {
        guard let response else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let result = try await model.api.importWishlistPlaylists(
                id: response.id,
                playlistNames: playlistMatches.map(\.title)
            )
            model.message = "Imported \(result.importedCount) new item\(result.importedCount == 1 ? "" : "s") from \(result.playlistCount) Plex playlist\(result.playlistCount == 1 ? "" : "s")."
            model.error = nil
            playlistMatches = []
            await loadWishlists(selecting: response.id)
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func loadWishlists(selecting preferredID: String? = nil) async {
        isLoading = true
        defer { isLoading = false }
        do {
            wishlists = try await model.api.wishlists()
            let candidate = preferredID ?? selectedWishlistID
            let nextID = wishlists.contains(where: { $0.id == candidate })
                ? candidate
                : (wishlists.first?.id ?? "")

            if nextID.isEmpty {
                selectedWishlistID = ""
                response = nil
                drafts = []
            } else if selectedWishlistID == nextID {
                await loadSelectedWishlist()
            } else {
                // Updating the Picker selection triggers its onChange handler,
                // which performs the detail fetch exactly once.
                selectedWishlistID = nextID
            }
            model.error = nil
        } catch {
            model.error = error.localizedDescription
        }
    }

    private func loadSelectedWishlist() async {
        let requestedID = selectedWishlistID
        guard !requestedID.isEmpty else { return }

        isLoading = true
        defer {
            if selectedWishlistID == requestedID {
                isLoading = false
            }
        }

        do {
            let loaded = try await model.api.wishlist(id: requestedID)
            guard selectedWishlistID == requestedID else { return }

            response = loaded
            drafts = loaded.entries.map {
                Draft(title: $0.requestedTitle, year: $0.requestedYear)
            }
            playlistMatches = []
            model.error = nil
        } catch {
            guard selectedWishlistID == requestedID else { return }
            model.error = error.localizedDescription
        }
    }
}


struct WishlistRow: View {
    @EnvironmentObject var model: AppModel
    let entry: WishlistEntry

    var body: some View {
        HStack(spacing: 12) {
            if let item = entry.item,
               item.thumbAvailable == true,
               let url = model.api.artworkURL(ratingKey: item.ratingKey, width: 90, height: 135) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .empty:
                        ProgressView()
                    default:
                        Image(systemName: "film")
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 60, height: 90)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.secondary.opacity(0.1))
                    Image(systemName: "film")
                        .foregroundColor(.secondary)
                }
                .frame(width: 60, height: 90)
            }

            Image(systemName: entry.found ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundColor(entry.found ? .green : .orange)

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.requestedTitle)
                    .font(.headline)

                HStack {
                    if let year = entry.requestedYear {
                        Text(String(year))
                    }
                    if let matched = entry.matchedTitle,
                       matched.caseInsensitiveCompare(entry.requestedTitle) != .orderedSame {
                        Text("Matched: \(matched)")
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Spacer()

            Text(entry.found ? "In Plex" : "Missing")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var searchText = ""
    @State private var stationID = ""
    @State private var limit = 150

    private var filteredHistory: [HistoryItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return model.history }

        return model.history.filter { item in
            [
                item.showTitle,
                item.episodeTitle,
                item.channelName,
                "S\(String(format: "%02d", item.seasonNumber))E\(String(format: "%02d", item.episodeNumber))"
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(query)
        }
    }

    private var uniqueShowCount: Int {
        Set(model.history.map(\.showTitle)).count
    }

    private var uniqueChannelCount: Int {
        Set(model.history.map(\.channelName)).count
    }

    private var sortedStations: [Station] {
        model.stations.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private var summaryHeader: some View {
        HStack(spacing: 18) {
            historyMetric("LOADED", model.history.count)
            historyMetric("SHOWN", filteredHistory.count)
            historyMetric("SHOWS", uniqueShowCount)
            historyMetric("CHANNELS", uniqueChannelCount)
            Spacer()
        }
        .padding()
    }

    @ViewBuilder
    private var historyContent: some View {
        if filteredHistory.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
                Text(emptyMessage)
                    .font(.headline)
                if model.history.isEmpty {
                    Button("Load History") {
                        Task { await reload() }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(filteredHistory) { item in
                historyRow(item)
            }
        }
    }

    private var emptyMessage: String {
        model.history.isEmpty
            ? "No history loaded."
            : "No history matches the current search."
    }

    private var stationPicker: some View {
        Picker("Station", selection: $stationID) {
            Text("All Stations").tag("")
            ForEach(sortedStations) { station in
                Text(station.name).tag(station.id)
            }
        }
        .frame(width: 170)
    }

    private var limitPicker: some View {
        Picker("Limit", selection: $limit) {
            Text("150").tag(150)
            Text("500").tag(500)
            Text("1000").tag(1000)
        }
        .frame(width: 90)
    }

    var body: some View {
        VStack(spacing: 0) {
            summaryHeader
            Divider()
            historyContent
        }
        .navigationTitle("History")
        .searchable(text: $searchText, prompt: "Search show, episode, or station")
        .toolbar {
            stationPicker
            limitPicker
            Button("Copy Visible") {
                copyVisibleHistory()
            }
            .disabled(filteredHistory.isEmpty)
            Button("Reload") {
                Task { await reload() }
            }
        }
        .task {
            if model.stations.isEmpty {
                await model.loadStations()
            }
            await reload()
        }
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(historyTitle(item))
                    .font(.headline)
                Text(displayChannel(item.channelName))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Text(item.displayDate)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func historyTitle(_ item: HistoryItem) -> String {
        let season = String(format: "%02d", item.seasonNumber)
        let episode = String(format: "%02d", item.episodeNumber)
        return "\(item.showTitle) S\(season)E\(episode) — \(item.episodeTitle)"
    }

    private func reload() async {
        await model.loadHistory(
            stationID: stationID.isEmpty ? nil : stationID,
            limit: limit
        )
    }

    private func historyMetric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text("\(value)")
                .font(.title3.bold())
        }
        .frame(minWidth: 70, alignment: .leading)
    }

    private func displayChannel(_ value: String) -> String {
        if value.hasPrefix("station:") {
            let stationID = String(value.dropFirst("station:".count))
            return model.stations.first(where: { $0.id == stationID })?.name
                ?? stationID.replacingOccurrences(of: "-", with: " ").capitalized
        }
        return value
    }

    private func copyVisibleHistory() {
        let text = filteredHistory.map { item in
            "\(item.displayDate)\t\(displayChannel(item.channelName))\t"
            + "\(item.showTitle)\t"
            + "S\(String(format: "%02d", item.seasonNumber))"
            + "E\(String(format: "%02d", item.episodeNumber))\t"
            + item.episodeTitle
        }
        .joined(separator: "\n")

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        model.message = "Copied \(filteredHistory.count) visible history entries."
    }
}

struct HealthView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @State private var filterMode = 1
    @State private var searchText = ""

    private var checks: [DoctorCheck] {
        model.doctor?.checks ?? []
    }

    private var filteredChecks: [DoctorCheck] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return checks.filter { check in
            let normalized = check.status.uppercased()
            let matchesFilter: Bool
            switch filterMode {
            case 1:
                matchesFilter = normalized != "PASS"
            case 2:
                matchesFilter = normalized == "PASS"
            default:
                matchesFilter = true
            }

            guard matchesFilter else { return false }
            guard !query.isEmpty else { return true }

            return [check.label, check.detail, check.status]
                .joined(separator: " ")
                .lowercased()
                .contains(query)
        }
    }

    private var passedCount: Int {
        checks.filter { $0.status.uppercased() == "PASS" }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("System Health")
                            .font(.title2.bold())
                        Text("Diagnostics for Plex, the local API, storage, and automation.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    StatusBadge(
                        text: model.status?.plex.connected == true ? "Plex Connected" : "Plex Offline",
                        good: model.status?.plex.connected == true
                    )
                }

                HStack(spacing: 12) {
                    healthMetric("RESULT", model.doctor?.result ?? "Unknown")
                    healthMetric("PASSED", "\(passedCount)")
                    healthMetric("WARNINGS", "\(model.doctor?.warnings ?? 0)")
                    healthMetric("FAILURES", "\(model.doctor?.failures ?? 0)")
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            Divider()

            if checks.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "stethoscope")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("No diagnostic results loaded.")
                        .font(.headline)
                    Button("Run Diagnostics") {
                        Task { await model.refreshHealth() }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredChecks) { check in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: healthIcon(check.status))
                            .foregroundColor(healthColor(check.status))
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(check.label)
                                    .font(.headline)
                                Text(check.status.uppercased())
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.12))
                                    .clipShape(Capsule())
                            }

                            Text(check.detail)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                        }

                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Health")
        .tint(theme.accent)
        .searchable(text: $searchText, prompt: "Search diagnostics")
        .toolbar {
            Picker("Show", selection: $filterMode) {
                Text("All").tag(0)
                Text("Issues").tag(1)
                Text("Passed").tag(2)
            }
            .frame(width: 120)

            if BuildFlavor.current.supportsAutomationManagement {
                NavigationLink(destination: AutomationView()) {
                    Label("Automation", systemImage: "clock.badge.checkmark")
                }
            }

            if BuildFlavor.current.supportsExternalLogFiles {
                NavigationLink(destination: LogsView()) {
                    Label("Logs", systemImage: "doc.text.magnifyingglass")
                }
            }

            Button {
                Task { await model.refreshHealth() }
            } label: {
                Label("Run Diagnostics", systemImage: "arrow.clockwise")
            }
        }
    }

    private func healthMetric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func healthIcon(_ status: String) -> String {
        switch status.uppercased() {
        case "PASS":
            return "checkmark.circle.fill"
        case "FAIL", "ERROR":
            return "xmark.octagon.fill"
        default:
            return "exclamationmark.triangle.fill"
        }
    }

    private func healthColor(_ status: String) -> Color {
        switch status.uppercased() {
        case "PASS":
            return .green
        case "FAIL", "ERROR":
            return .red
        default:
            return .orange
        }
    }
}

struct AutomationView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @ObservedObject private var storeAutomation = StoreAutomationManager.shared
    @ObservedObject private var storeScheduler = StoreAutomationScheduler.shared
    @State private var confirmJob: AutomationJob?
    @State private var confirmAction: String?
    @State private var changingStoreAutomation = false

    var body: some View {
        Group {
            if BuildFlavor.current.isAppStore {
                storeAutomationView
            } else {
                directAutomationView
            }
        }
        .navigationTitle("Automation")
        .groupBoxStyle(PlexCardGroupBoxStyle())
    }

    private func automationMetric(_ title: String, _ count: Int, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(theme.accent)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption2).foregroundColor(.secondary)
                Text("\(count)").font(.title2.bold())
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.softFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var storeAutomationView: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Automation").font(.title.bold())
                    Text("Scheduled jobs running inside the app sandbox")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Refresh") {
                    Task {
                        storeAutomation.refresh()
                        await storeScheduler.reload(api: model.api)
                    }
                }
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    GroupBox("Background Automation") {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Launch Plex Curator at login")
                                        .font(.headline)
                                    Text("Uses Apple's ServiceManagement framework. No external plist files or LaunchAgents are installed.")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                Toggle(
                                    "",
                                    isOn: Binding(
                                        get: { storeAutomation.enabled },
                                        set: { value in
                                            Task {
                                                changingStoreAutomation = true
                                                await storeAutomation.setEnabled(value)
                                                changingStoreAutomation = false
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .disabled(changingStoreAutomation)
                            }

                            Divider()

                            HStack {
                                Text("Status")
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(storeAutomation.statusText)
                                    .fontWeight(.medium)
                            }

                            if storeAutomation.requiresApproval {
                                Label(
                                    "macOS requires approval before Plex Curator may launch automatically.",
                                    systemImage: "exclamationmark.triangle.fill"
                                )
                                .font(.caption)
                                .foregroundColor(.orange)

                                Button("Open Login Items Settings") {
                                    storeAutomation.openLoginItemsSettings()
                                }
                            }

                            if let error = storeAutomation.lastError, !error.isEmpty {
                                Label(error, systemImage: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.red)
                                    .textSelection(.enabled)
                            }

                            Text("Closing the Plex Curator window does not stop scheduled work. Choosing Quit Plex Curator stops the scheduler until the app launches again.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(4)
                    }

                    HStack(spacing: 12) {
                        automationMetric("SCHEDULED", storeScheduler.jobs.count, icon: "calendar")
                        automationMetric("RUNNING", storeScheduler.runningJob == nil ? 0 : 1, icon: "arrow.triangle.2.circlepath")
                    }

                    GroupBox("Scheduled Jobs") {
                        VStack(spacing: 0) {
                            if storeScheduler.jobs.isEmpty {
                                HStack {
                                    if storeScheduler.lastSchedulerError == nil {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text("Loading Store automation jobs…")
                                            .foregroundColor(.secondary)
                                    } else {
                                        Text("Automation jobs could not be loaded.")
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                            } else {
                                ForEach(Array(storeScheduler.jobs.enumerated()), id: \.element.id) { index, job in
                                    HStack(alignment: .center, spacing: 12) {
                                        Image(systemName: storeScheduler.runningJob == job.name
                                              ? "arrow.triangle.2.circlepath"
                                              : "clock.badge.checkmark")
                                            .foregroundColor(.secondary)
                                            .frame(width: 24)

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(job.name)
                                                .font(.headline)
                                            Text(job.description)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                            HStack(spacing: 12) {
                                                Text(storeScheduler.scheduleText(for: job))
                                                Text("Last run: \(storeScheduler.lastRunText(for: job))")
                                            }
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                        }

                                        Spacer()

                                        Button(storeScheduler.runningJob == job.name ? "Running…" : "Run Now") {
                                            Task {
                                                let ok = await storeScheduler.runNow(job, api: model.api)
                                                model.message = ok
                                                    ? "Ran \(job.name)."
                                                    : nil
                                                if !ok, let error = storeScheduler.lastSchedulerError {
                                                    model.error = error
                                                }
                                            }
                                        }
                                        .disabled(storeScheduler.runningJob != nil)
                                    }
                                    .padding(.vertical, 9)

                                    if index < storeScheduler.jobs.count - 1 {
                                        Divider()
                                    }
                                }
                            }

                            if let error = storeScheduler.lastSchedulerError, !error.isEmpty {
                                Divider()
                                Label(error, systemImage: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                    .textSelection(.enabled)
                                    .padding(.top, 10)
                            }
                        }
                        .padding(4)
                    }

                    GroupBox("Troubleshooting") {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Use Refresh to reload the scheduler and job history.", systemImage: "arrow.clockwise")
                            Label("A job that fails will report its scheduler error above.", systemImage: "exclamationmark.triangle")
                            Label("If background runs stop after restarting your Mac, verify Launch at Login is approved.", systemImage: "gearshape")
                        }
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    }

                    GroupBox("How Store Automation Works") {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(
                                "The scheduler remains active when the main window is closed.",
                                systemImage: "rectangle.on.rectangle"
                            )
                            Label(
                                "Launch at login restores automation after a Mac restart or sign-in.",
                                systemImage: "power"
                            )
                            Label(
                                "Jobs execute inside the bundled sandboxed backend and successful daily runs are protected from duplicates.",
                                systemImage: "checkmark.shield"
                            )

                            Text("The Direct Download edition continues to use its existing LaunchAgents and is not changed by these Store settings.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .task {
            storeAutomation.refresh()
            await storeScheduler.reload(api: model.api)
        }
    }

    private var directAutomationView: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Automation").font(.title.bold())
                    Text("Manage scheduled jobs and macOS LaunchAgents")
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Reload") { Task { await model.loadAutomation() } }
            }
            .padding()

            Divider()

            HStack(spacing: 12) {
                automationMetric("TOTAL JOBS", model.automationJobs.count, icon: "calendar")
                automationMetric("ACTIVE", model.automationJobs.filter(\.loaded).count, icon: "checkmark.circle")
                automationMetric("NEEDS ATTENTION", model.automationJobs.filter { (!$0.loaded && !$0.protected) || (($0.lastExitCode ?? 0) != 0) }.count, icon: "exclamationmark.circle")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            List(model.automationJobs) { job in
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(job.loaded ? Color.green.opacity(0.10) : theme.softFill)
                        Image(systemName: job.loaded ? "checkmark.circle.fill" : "clock.badge.exclamationmark")
                            .foregroundColor(job.loaded ? .green : .secondary)
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(job.name).font(.headline)
                            if job.protected {
                                Text("Protected")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.15))
                                    .clipShape(Capsule())
                            }
                        }
                        Text(job.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        HStack(spacing: 10) {
                            Text(job.loaded ? "Loaded" : "Not loaded")
                            if let state = job.state { Text("State: \(state)") }
                            if let exit = job.lastExitCode { Text("Last exit: \(exit)") }
                            if let runs = job.runs { Text("Runs: \(runs)") }
                        }
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        if let exit = job.lastExitCode, exit != 0 {
                            Label("Last run failed (exit \(exit)). Open Logs for details.", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundColor(.red)
                        } else if !job.loaded && !job.protected {
                            Label("Not active — install this job to enable scheduled runs.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    NavigationLink(destination: LogsView(initialJob: job.name)) {
                        Label("Logs", systemImage: "doc.text")
                    }

                    Button("Run Now") {
                        confirmAction = "run-now"
                        confirmJob = job
                    }
                    .disabled(job.protected && job.name == "api-server")

                    if job.loaded || job.plistExists {
                        Button("Remove") {
                            confirmAction = "uninstall"
                            confirmJob = job
                        }
                        .disabled(job.protected)
                    } else {
                        Button("Install") {
                            confirmAction = "install"
                            confirmJob = job
                        }
                    }
                }
                .padding(.vertical, 7)
            }
            .listStyle(InsetListStyle())
        }
        .task { await model.loadAutomation() }
        .alert(item: $confirmJob) { job in
            let action = confirmAction ?? ""
            let title: String
            let message: String
            switch action {
            case "install":
                title = "Install \(job.name)?"
                message = "This will install and load its LaunchAgent."
            case "uninstall":
                title = "Remove \(job.name)?"
                message = "This will unload the LaunchAgent and remove its plist."
            default:
                title = "Run \(job.name) now?"
                message = "This will trigger the automation immediately."
            }
            return Alert(
                title: Text(title),
                message: Text(message),
                primaryButton: .default(Text("Continue")) {
                    Task { await model.automationAction(job, action: action) }
                },
                secondaryButton: .cancel()
            )
        }
    }
}

struct LogsView: View {
    @EnvironmentObject var model: AppModel
    @State private var job: String
    @State private var errors = false
    @State private var lineLimit = 250
    @State private var searchText = ""

    init(initialJob: String = "api-server") {
        _job = State(initialValue: initialJob)
    }

    private var filteredLines: [String] {
        let lines = model.log?.lines ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return lines }
        return lines.filter { $0.lowercased().contains(query) }
    }

    private var availableJobNames: [String] {
        var names = model.automationJobs.map(\.name)
        if !job.isEmpty && !names.contains(job) {
            names.append(job)
        }
        return Array(Set(names)).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("Job", selection: $job) {
                    ForEach(availableJobNames, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .frame(width: 190)

                Picker("Stream", selection: $errors) {
                    Text("Output").tag(false)
                    Text("Errors").tag(true)
                }
                .frame(width: 110)

                Picker("Lines", selection: $lineLimit) {
                    Text("100").tag(100)
                    Text("250").tag(250)
                    Text("1000").tag(1000)
                    Text("5000").tag(5000)
                }
                .frame(width: 95)

                Button("Load") {
                    Task { await load() }
                }

                Button("Copy Visible") {
                    copyLines(filteredLines)
                }
                .disabled(filteredLines.isEmpty)

                if let path = model.log?.path, !path.isEmpty {
                    Button("Reveal Log") {
                        NSWorkspace.shared.activateFileViewerSelecting([
                            URL(fileURLWithPath: path)
                        ])
                    }
                }

                Spacer()

                if let log = model.log {
                    Text("\(filteredLines.count) / \(log.lines.count) lines")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()

            Divider()

            if model.log == nil {
                VStack(spacing: 10) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("Choose a job and load its log.")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredLines.isEmpty {
                Text("No log lines match the current search.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView([.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(filteredLines.enumerated()), id: \.offset) { index, line in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(.secondary)
                                    .frame(width: 42, alignment: .trailing)

                                Text(line)
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundColor(logColor(line))
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
        }
        .navigationTitle("Logs")
        .searchable(text: $searchText, prompt: "Search loaded log")
        .task {
            if model.automationJobs.isEmpty {
                await model.loadAutomation()
            }
            if availableJobNames.contains(job) {
                await load()
            }
        }
    }

    private func load() async {
        guard !job.isEmpty else { return }
        await model.loadLogs(job: job, errors: errors, lines: lineLimit)
    }

    private func copyLines(_ lines: [String]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        model.message = "Copied \(lines.count) log lines."
    }

    private func logColor(_ line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("error")
            || lower.contains("exception")
            || lower.contains("traceback")
            || lower.contains("fatal")
            || lower.contains("failed") {
            return .red
        }
        if lower.contains("warn") {
            return .orange
        }
        return .primary
    }
}

struct SettingsView: View {
    @Environment(\.plexTheme) private var theme
    @EnvironmentObject var model: AppModel
    @AppStorage(PlexAppearance.preferenceKey) private var appearance = PlexAppearance.system

    @State private var plexURL = "http://127.0.0.1:32400"
    @State private var plexToken = ""
    @State private var savingPlex = false

    private var apiAddress: String {
        BuildFlavor.current.apiAddress
    }

    private var apiKeyExists: Bool {
        FileManager.default.fileExists(atPath: model.api.apiKeyPath)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GroupBox("Appearance") {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("Color scheme", selection: $appearance) {
                            ForEach(PlexAppearance.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                        Text("Changes apply to the entire app, including playlist editors and native dialogs.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Plex Connection") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            StatusBadge(
                                text: model.status?.plex.connected == true
                                    ? "Plex Connected"
                                    : "Plex Setup Needed",
                                good: model.status?.plex.connected == true
                            )
                            if model.plexConfig?.tokenPresent == true {
                                StatusBadge(text: "Token Saved", good: true)
                            }
                            Spacer()
                        }

                        TextField("Plex server URL", text: $plexURL)
                            .foregroundColor(.primary)
                            .textFieldStyle(RoundedBorderTextFieldStyle())

                        SecureField(
                            model.plexConfig?.tokenPresent == true
                                ? "Plex token (leave blank to keep the saved token)"
                                : "Plex token",
                            text: $plexToken
                        )
                        .foregroundColor(.primary)
                        .textFieldStyle(RoundedBorderTextFieldStyle())

                        Text("For a local Plex server, the default URL is usually http://127.0.0.1:32400. The token is stored only in ~/.config/plex-curator/.env and is never displayed back in the app.")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 10) {
                            Button(savingPlex ? "Saving…" : "Save & Test Plex") {
                                Task { await savePlex() }
                            }
                            .disabled(
                                savingPlex
                                || plexURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            )

                            Button("Reload Saved Settings") {
                                Task { await loadPlexSettings() }
                            }

                            Spacer()
                        }

                        if let error = model.plexConfig?.error, !error.isEmpty {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .textSelection(.enabled)
                        } else if let server = model.plexConfig?.serverName {
                            setting("Server", server)
                            setting("Version", model.plexConfig?.serverVersion ?? "Unknown")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Connection Health") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            StatusBadge(
                                text: model.status == nil ? "API Needs Attention" : "API Responding",
                                good: model.status != nil
                            )
                            StatusBadge(
                                text: model.status?.plex.connected == true ? "Plex Connected" : "Plex Needs Attention",
                                good: model.status?.plex.connected == true
                            )
                            Spacer()
                            Button("Run Diagnostics") {
                                Task { await model.refreshHealth() }
                            }
                        }
                        if model.status == nil {
                            Label("The local backend has not returned a status. Confirm Plex Curator is installed, then check the API service in Automation or the application logs.", systemImage: "exclamationmark.triangle")
                                .foregroundColor(.orange)
                                .font(.caption)
                        } else if model.status?.plex.connected != true {
                            Label(model.status?.plex.error ?? "Plex could not be reached. Verify the server URL, token, and that Plex Media Server is running.", systemImage: "exclamationmark.triangle")
                                .foregroundColor(.orange)
                                .font(.caption)
                                .textSelection(.enabled)
                        } else {
                            Label("The local API and Plex server are responding.", systemImage: "checkmark.circle")
                                .font(.caption)
                        }
                        if model.status == nil {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Recovery steps")
                                    .font(.subheadline.bold())
                                Text(BuildFlavor.current.isAppStore
                                     ? "Quit and reopen Plex Curator to restart its bundled backend. If the problem continues, review the application diagnostics and confirm access permissions."
                                     : "Open Automation to check the API service, or quit and reopen Plex Curator. If the service still cannot start, inspect the installer health report in ~/Library/Logs/PlexCurator/installer-health.txt.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                if !BuildFlavor.current.isAppStore {
                                    Button("Reveal Installer Health Report") {
                                        let report = FileManager.default.homeDirectoryForCurrentUser
                                            .appendingPathComponent("Library/Logs/PlexCurator/installer-health.txt")
                                        if FileManager.default.fileExists(atPath: report.path) {
                                            NSWorkspace.shared.activateFileViewerSelecting([report])
                                        } else {
                                            model.error = "Installer health report not found. Run the installer or review the application logs."
                                        }
                                    }
                                }
                            }
                        }
                        if let report = model.doctor {
                            setting("Diagnostics", report.result)
                            setting("Warnings", String(report.warnings))
                            setting("Failures", String(report.failures))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Local API") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            StatusBadge(
                                text: model.status == nil ? "API Unavailable" : "API Connected",
                                good: model.status != nil
                            )
                            Spacer()
                        }

                        setting("API address", apiAddress)
                        setting("Exposure", "localhost only")
                        setting("CORS", "disabled")

                        HStack(spacing: 10) {
                            Button("Copy API Address") {
                                copyToPasteboard(apiAddress)
                                model.message = "Copied local API address."
                            }

                            Button("Refresh Connection") {
                                Task { await model.refreshHealth() }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Distribution") {
                    VStack(alignment: .leading, spacing: 10) {
                        setting("Edition", BuildFlavor.current.displayName)
                        setting("Sandbox", BuildFlavor.current.usesAppSandbox ? "Enabled" : "Not required")
                        setting("State", BuildFlavor.current.stateStorageDescription)

                        if BuildFlavor.current.isAppStore {
                            Text("This build uses App Store-safe capabilities. External installer and LaunchAgent controls are intentionally unavailable.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !BuildFlavor.current.isAppStore {
                    GroupBox("API Key") {
                        VStack(alignment: .leading, spacing: 10) {
                            setting("Path", model.api.apiKeyPath)
                            setting("Status", apiKeyExists ? "Present" : "Missing")

                            HStack(spacing: 10) {
                                Button("Copy Key Path") {
                                    copyToPasteboard(model.api.apiKeyPath)
                                    model.message = "Copied API key path."
                                }

                                Button("Reveal in Finder") {
                                    revealAPIKey()
                                }
                                .disabled(!apiKeyExists)
                            }

                            Text("The app never displays the API key value here; it only uses the local file for authenticated write actions.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                GroupBox("Backend") {
                    VStack(alignment: .leading, spacing: 10) {
                        setting("Curator", model.status.map { "v\($0.curatorVersion)" } ?? "Unavailable")
                        setting("API", model.status.map { "v\($0.apiVersion)" } ?? "Unavailable")
                        setting("Stations", "\(model.status?.stationCount ?? model.stations.count)")
                        setting("Enabled", "\(model.status?.enabledStationCount ?? model.stations.filter(\.enabled).count)")
                        setting("Libraries", "\(model.status?.plex.libraries.count ?? 0)")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Recovery") {
                    HStack(spacing: 14) {
                        NavigationLink(destination: HealthView()) {
                            Label("Health", systemImage: "heart.text.square")
                        }
                        if BuildFlavor.current.supportsAutomationManagement {
                            NavigationLink(destination: AutomationView()) {
                                Label("Automation", systemImage: "clock.badge.checkmark")
                            }
                        }
                        if BuildFlavor.current.supportsExternalLogFiles {
                            NavigationLink(destination: LogsView()) {
                                Label("Logs", systemImage: "doc.text.magnifyingglass")
                            }
                        }
                        Spacer()
                        Button("Run Diagnostics") {
                            Task { await model.refreshHealth() }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("Settings")
        .tint(theme.accent)
        .task {
            await loadPlexSettings()
        }
        .groupBoxStyle(PlexCardGroupBoxStyle())
    }

    private func loadPlexSettings() async {
        await model.loadPlexConfig()
        if let saved = model.plexConfig {
            plexURL = saved.url
        }
        plexToken = ""
    }

    private func savePlex() async {
        savingPlex = true
        defer { savingPlex = false }

        let token = plexToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = await model.savePlexConfig(
            url: plexURL.trimmingCharacters(in: .whitespacesAndNewlines),
            token: token.isEmpty ? nil : token
        )
        if saved {
            plexToken = ""
        }
    }

    private func setting(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 130, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
            Spacer()
        }
    }

    private func copyToPasteboard(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }

    private func revealAPIKey() {
        let url = URL(fileURLWithPath: model.api.apiKeyPath)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
