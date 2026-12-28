//
//  HistoryModels.swift
//  流量簿 / Liuliangbu
//
//  The local history store: one bucket per hour, for the whole Mac and for
//  each application. Everything lives in the app's own SwiftData file on this
//  Mac; nothing is uploaded and there is no account.
//

import Foundation
import SwiftData

/// One hour of machine-wide traffic.
@Model
final class HourlyUsage {
    /// Start of the hour this bucket covers (local time).
    var hourStart: Date
    /// Bytes uploaded during that hour.
    var uploadBytes: Double
    /// Bytes downloaded during that hour.
    var downloadBytes: Double
    /// How many one-second samples contributed to this bucket.
    var sampleCount: Int

    init(hourStart: Date,
         uploadBytes: Double = 0,
         downloadBytes: Double = 0,
         sampleCount: Int = 0) {
        self.hourStart = hourStart
        self.uploadBytes = uploadBytes
        self.downloadBytes = downloadBytes
        self.sampleCount = sampleCount
    }

    var totalBytes: Double { uploadBytes + downloadBytes }
}

/// One hour of traffic for one application.
@Model
final class AppHourlyUsage {
    /// Start of the hour this bucket covers (local time).
    var hourStart: Date
    /// Stable key for the app: its bundle identifier when known, otherwise the
    /// process command name reported by the system tool.
    var appKey: String
    /// Human-readable name shown in the UI.
    var appName: String
    /// Bytes this app uploaded during that hour.
    var uploadBytes: Double
    /// Bytes this app downloaded during that hour.
    var downloadBytes: Double

    init(hourStart: Date,
         appKey: String,
         appName: String,
         uploadBytes: Double = 0,
         downloadBytes: Double = 0) {
        self.hourStart = hourStart
        self.appKey = appKey
        self.appName = appName
        self.uploadBytes = uploadBytes
        self.downloadBytes = downloadBytes
    }

    var totalBytes: Double { uploadBytes + downloadBytes }
}
