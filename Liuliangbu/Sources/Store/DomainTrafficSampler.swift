//
//  DomainTrafficSampler.swift
//  流量簿 / Liuliangbu
//
//  Turns the per-remote-host counters into the Domain view's list, and keeps
//  the honest three-state answer: measuring, unavailable, starting.
//
//  APP ↔ WEBSITE
//  A reliable "this app talked to this domain" link needs per-connection
//  ownership, which the readable counters do not give us. So the app↔site
//  mapping is reported as unavailable rather than guessed. The domain list
//  itself is real: it comes from the same local nettop counters.
//

import Foundation
import Observation

/// One domain's live rate and running totals.
struct DomainTrafficItem: Identifiable, Sendable, Equatable {
    /// Host name or address; also the identity.
    let id: String
    let domain: String
    let address: String
    let uploadBytesPerSecond: Double
    let downloadBytesPerSecond: Double
    var totalUploadBytes: Double
    var totalDownloadBytes: Double

    var totalBytes: Double { totalUploadBytes + totalDownloadBytes }
}

/// What the domain list currently reflects.
enum DomainTrafficState: Sendable, Equatable {
    case starting
    case measuring
    case unavailable(reason: String)

    var isMeasuring: Bool {
        if case .measuring = self { return true }
        return false
    }
}

/// Whether app ↔ website mapping can be shown.
enum AppWebsiteMappingState: Sendable, Equatable {
    /// The local counters do not say which app opened which connection.
    case unavailable

    var isAvailable: Bool { false }
}

/// Samples per-domain traffic about once a second.
@Observable
final class DomainTrafficSampler {
    /// Domains for the last window, biggest total first.
    private(set) var items: [DomainTrafficItem] = []
    private(set) var state: DomainTrafficState = .starting
    private(set) var lastSampleDate: Date?
    /// Always unavailable in this milestone; shown as a labelled notice.
    private(set) var appWebsiteMapping: AppWebsiteMappingState = .unavailable

    private var task: Task<Void, Never>?
    private var lifetimeUpload: [String: Double] = [:]
    private var lifetimeDownload: [String: Double] = [:]

    /// Starts sampling. Safe to call more than once.
    func start() {
        guard task == nil else { return }
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let result = await Task.detached(priority: .utility) {
                    DomainTrafficReader.sample()
                }.value
                self?.ingest(result)
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    /// Stops sampling.
    func stop() {
        task?.cancel()
        task = nil
    }

    private func ingest(_ result: Result<[DomainRate], DomainTrafficError>) {
        switch result {
        case .failure(let error):
            state = .unavailable(reason: Self.describe(error))
            items = []

        case .success(let rates):
            var next: [DomainTrafficItem] = []
            for rate in rates {
                lifetimeUpload[rate.domain, default: 0] += rate.uploadBytesPerSecond
                lifetimeDownload[rate.domain, default: 0] += rate.downloadBytesPerSecond
                next.append(DomainTrafficItem(
                    id: rate.domain,
                    domain: rate.domain,
                    address: rate.address,
                    uploadBytesPerSecond: rate.uploadBytesPerSecond,
                    downloadBytesPerSecond: rate.downloadBytesPerSecond,
                    totalUploadBytes: lifetimeUpload[rate.domain] ?? 0,
                    totalDownloadBytes: lifetimeDownload[rate.domain] ?? 0
                ))
            }
            items = next.sorted { $0.totalBytes > $1.totalBytes }
            state = .measuring
            lastSampleDate = Date()
        }
    }

    private static func describe(_ error: DomainTrafficError) -> String {
        switch error {
        case .toolMissing: return "nettop tool missing"
        case .launchFailed(let message): return "nettop failed: \(message)"
        case .noUsableData: return "nettop returned no domain rows"
        }
    }
}
