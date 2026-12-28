//
//  TrafficModels.swift
//  流量簿 / Liuliangbu
//
//  The offline data model. Everything here is local: there is no networking
//  code in this file, no analytics, no accounts.
//
//  Milestone 1 kept invented placeholder rows here. Milestone 2 removed them:
//  live values now come from RateSampler (whole Mac) and AppTrafficSampler
//  (per process), and history lives in HistoryModels.swift.
//

import Foundation
import SwiftData

// MARK: - A single traffic sample

/// One measurement of the whole-Mac network speed at a point in time.
@Model
final class TrafficSample {
    /// When the sample was taken.
    var timestamp: Date
    /// Bytes per second uploaded (↑) at that moment.
    var uploadBytesPerSecond: Double
    /// Bytes per second downloaded (↓) at that moment.
    var downloadBytesPerSecond: Double
    /// Interface the numbers belong to, e.g. "en0". Empty when unknown.
    var interfaceName: String

    init(timestamp: Date,
         uploadBytesPerSecond: Double,
         downloadBytesPerSecond: Double,
         interfaceName: String = "") {
        self.timestamp = timestamp
        self.uploadBytesPerSecond = uploadBytesPerSecond
        self.downloadBytesPerSecond = downloadBytesPerSecond
        self.interfaceName = interfaceName
    }
}

// MARK: - Per-application totals

/// A rolled-up per-application total, kept for future long-range summaries.
///
/// Milestone 2 fills the Top Apps list from `AppHourlyUsage` (history buckets)
/// rather than from this table, so this type is only here for the data model
/// shape that later milestones (export, per-app quota) will use.
@Model
final class AppTrafficSummary {
    /// Display name of the application.
    var appName: String
    /// Bundle identifier, when known.
    var bundleIdentifier: String
    /// Total bytes uploaded by this app.
    var uploadBytes: Double
    /// Total bytes downloaded by this app.
    var downloadBytes: Double
    /// Which period this summary covers ("today", "week", "month").
    var period: String

    init(appName: String,
         bundleIdentifier: String,
         uploadBytes: Double,
         downloadBytes: Double,
         period: String) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.uploadBytes = uploadBytes
        self.downloadBytes = downloadBytes
        self.period = period
    }

    /// Upload + download, used for ranking.
    var totalBytes: Double { uploadBytes + downloadBytes }
}
