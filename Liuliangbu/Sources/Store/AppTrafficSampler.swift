//
//  AppTrafficSampler.swift
//  流量簿 / Liuliangbu
//
//  Turns the per-process counters into the app's per-app traffic list.
//
//  STATE IS EXPLICIT
//  The sampler always says which of three things is true:
//    • `.measuring`   — real per-process counters came back and are being used
//    • `.unavailable` — the system tool could not be read; no numbers are shown
//    • `.starting`    — first sample has not completed yet
//  It never presents invented numbers as measured traffic.
//

import Foundation
import Observation

/// One application's live and cumulative traffic.
struct AppTrafficRow: Identifiable, Sendable, Equatable {
    /// Stable identity: bundle id when known, else the process name.
    let id: String
    /// Display name.
    let appName: String
    let pid: Int
    /// Live upload rate in bytes per second.
    let uploadBytesPerSecond: Double
    /// Live download rate in bytes per second.
    let downloadBytesPerSecond: Double
    /// Cumulative bytes uploaded while this app was being watched (today).
    var totalUploadBytes: Double
    /// Cumulative bytes downloaded while this app was being watched (today).
    var totalDownloadBytes: Double

    var totalBytes: Double { totalUploadBytes + totalDownloadBytes }
}

/// What the per-app list currently reflects.
enum AppTrafficState: Sendable, Equatable {
    case starting
    case measuring
    case unavailable(reason: String)

    var isMeasuring: Bool {
        if case .measuring = self { return true }
        return false
    }
}

/// Samples per-process traffic once a second on the main actor's behalf.
@Observable
final class AppTrafficSampler {
    /// Rows for the current second, biggest total first.
    private(set) var rows: [AppTrafficRow] = []
    /// Whether the rows are measured or unavailable.
    private(set) var state: AppTrafficState = .starting
    /// When the last successful sample finished.
    private(set) var lastSampleDate: Date?

    private var task: Task<Void, Never>?
    /// Running totals for this launch, keyed by app id.
    private var lifetimeUpload: [String: Double] = [:]
    private var lifetimeDownload: [String: Double] = [:]
    /// pid → app id, so a name change doesn't duplicate an app.
    private var idByPid: [Int: String] = [:]

    /// Starts sampling. Safe to call more than once.
    func start() {
        guard task == nil else { return }
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                // The tool call blocks for about two seconds, so run it off the
                // main actor and come back with a plain result value.
                let result = await Task.detached(priority: .utility) {
                    ProcessTrafficReader.sample()
                }.value
                self?.ingest(result)
                // nettop already spent the interval sampling; a short pause is
                // enough to avoid back-to-back launches.
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    /// Stops sampling.
    func stop() {
        task?.cancel()
        task = nil
    }

    /// Applies one reader result.
    private func ingest(_ result: Result<[ProcessRate], ProcessTrafficError>) {
        switch result {
        case .failure(let error):
            state = .unavailable(reason: Self.describe(error))
            rows = []

        case .success(let rates):
            var next: [AppTrafficRow] = []
            for rate in rates {
                // Skip idle rows so the list shows apps that actually moved data.
                let moved = rate.uploadBytesPerSecond + rate.downloadBytesPerSecond
                let appId = idByPid[rate.pid] ?? Self.makeAppId(for: rate)
                idByPid[rate.pid] = appId

                lifetimeUpload[appId, default: 0] += rate.uploadBytesPerSecond
                lifetimeDownload[appId, default: 0] += rate.downloadBytesPerSecond

                guard moved > 0 else { continue }
                next.append(AppTrafficRow(
                    id: appId,
                    appName: rate.commandName,
                    pid: rate.pid,
                    uploadBytesPerSecond: rate.uploadBytesPerSecond,
                    downloadBytesPerSecond: rate.downloadBytesPerSecond,
                    totalUploadBytes: lifetimeUpload[appId] ?? 0,
                    totalDownloadBytes: lifetimeDownload[appId] ?? 0
                ))
            }

            rows = next.sorted { $0.totalBytes > $1.totalBytes }
            state = .measuring
            lastSampleDate = Date()
        }
    }

    /// Uses the process name as the app key. A bundle identifier lookup is
    /// deliberately avoided: matching pids to running apps needs extra
    /// entitlements and is not needed for a correct, honest list.
    private static func makeAppId(for rate: ProcessRate) -> String {
        "pid-\(rate.pid)-\(rate.commandName)"
    }

    private static func describe(_ error: ProcessTrafficError) -> String {
        switch error {
        case .toolMissing: return "nettop tool missing"
        case .launchFailed(let message): return "nettop failed: \(message)"
        case .noUsableData: return "nettop returned no rows"
        }
    }
}
