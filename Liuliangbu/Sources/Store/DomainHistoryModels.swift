//
//  DomainHistoryModels.swift
//  流量簿 / Liuliangbu
//
//  Local history for the domain view: one row per hour per domain, plus one
//  row per hour for the proxy/VPN attribution that was in effect.
//
//  All of it lives in the app's own SwiftData file on this Mac. No account,
//  no upload.
//

import Foundation
import SwiftData

/// One hour of traffic for one domain (or remote address).
@Model
final class DomainHourlyUsage {
    /// Start of the hour this bucket covers (local time).
    var hourStart: Date
    /// Host name when the system resolved it locally, otherwise the address.
    var domain: String
    /// Numeric address the counters belong to.
    var address: String
    var uploadBytes: Double
    var downloadBytes: Double

    init(hourStart: Date,
         domain: String,
         address: String,
         uploadBytes: Double = 0,
         downloadBytes: Double = 0) {
        self.hourStart = hourStart
        self.domain = domain
        self.address = address
        self.uploadBytes = uploadBytes
        self.downloadBytes = downloadBytes
    }

    var totalBytes: Double { uploadBytes + downloadBytes }
}

/// One hour's proxy/VPN attribution state, so history can say whether the
/// usage recorded in that hour went through a tunnel or proxy.
@Model
final class AttributionHourlyUsage {
    /// Start of the hour this row covers (local time).
    var hourStart: Date
    /// "tunnel", "proxy", "tunnelAndProxy", "direct" or "unavailable".
    var kind: String
    /// Human-readable detail (interface name or proxy description).
    var detail: String
    /// How many readings in this hour had this state.
    var observationCount: Int

    init(hourStart: Date, kind: String, detail: String = "", observationCount: Int = 0) {
        self.hourStart = hourStart
        self.kind = kind
        self.detail = detail
        self.observationCount = observationCount
    }
}
