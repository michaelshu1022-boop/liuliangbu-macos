//
//  TrafficModels.swift
//  流量簿 / Liuliangbu
//
//  The offline data model. Everything here is local: there is no networking
//  code in this file, no analytics, no accounts.
//

import Foundation
import SwiftData

// MARK: - A single traffic sample

/// One measurement of the network speed at a point in time.
///
/// Milestone 1 stores a placeholder sample series so the Overview screen has
/// something to show. Later milestones will replace the placeholder values
/// with real per-interface / per-process counters.
@Model
final class TrafficSample {
    /// When the sample was taken.
    var timestamp: Date
    /// Bytes per second uploaded (↑) at that moment.
    var uploadBytesPerSecond: Double
    /// Bytes per second downloaded (↓) at that moment.
    var downloadBytesPerSecond: Double
    /// Interface the numbers belong to, e.g. "en0". Empty for placeholders.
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

/// How much traffic one application used over one period.
///
/// Placeholder rows are created on first launch so "Top Apps" has content
/// before real per-process accounting exists.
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

// MARK: - Sample data (clearly a placeholder)

/// Seed values used on first launch so the UI is not empty.
/// The values are invented; they are labelled as placeholders in the UI.
enum PlaceholderData {
    static func samples(now: Date = Date()) -> [TrafficSample] {
        let base: [(Double, Double)] = [
            (12_400, 82_000), (18_900, 96_500), (9_800, 64_200),
            (22_100, 140_000), (15_600, 118_400), (6_300, 74_900)
        ]
        return base.enumerated().map { index, pair in
            TrafficSample(
                timestamp: now.addingTimeInterval(Double(-index) * 5),
                uploadBytesPerSecond: pair.0,
                downloadBytesPerSecond: pair.1,
                interfaceName: "en0"
            )
        }
    }

    static func summaries(period: String) -> [AppTrafficSummary] {
        [
            AppTrafficSummary(appName: "Safari", bundleIdentifier: "com.apple.Safari",
                              uploadBytes: 4_200_000, downloadBytes: 61_300_000, period: period),
            AppTrafficSummary(appName: "Messages", bundleIdentifier: "com.apple.MobileSMS",
                              uploadBytes: 12_800_000, downloadBytes: 8_900_000, period: period),
            AppTrafficSummary(appName: "Music", bundleIdentifier: "com.apple.Music",
                              uploadBytes: 900_000, downloadBytes: 19_500_000, period: period)
        ]
    }
}
