//
//  QuotaModels.swift
//  流量簿 / Liuliangbu
//
//  Milestone 4: traffic limits (quotas) the person sets on this Mac.
//
//  The limit itself is just a stored number. Whether it is exceeded is always
//  worked out from the real local history (HourlyUsage), never from a
//  guess — see QuotaEvaluator.
//

import Foundation
import SwiftData

/// Which period a quota applies to.
enum QuotaPeriod: String, Codable, CaseIterable, Identifiable, Sendable {
    case today
    case week
    case month

    var id: String { rawValue }

    /// The matching history period.
    var trafficPeriod: TrafficPeriod {
        switch self {
        case .today: return .today
        case .week: return .week
        case .month: return .month
        }
    }

    /// Localization key for the period's name.
    var titleKey: String {
        switch self {
        case .today: return "period.today"
        case .week: return "period.week"
        case .month: return "period.month"
        }
    }
}

/// One stored quota: an optional limit per period.
@Model
final class QuotaSettings {
    /// Fixed id so there is exactly one settings row.
    @Attribute(.unique) var id: String = "quota-settings"

    /// Limit in bytes, or nil when no limit is set for that period.
    var todayLimitBytes: Double?
    var weekLimitBytes: Double?
    var monthLimitBytes: Double?

    /// Whether the app should warn when a limit is reached.
    var alertsEnabled: Bool = true

    /// Last time an alert was raised, per period, to avoid nagging.
    var lastAlertAt: Date?

    init(todayLimitBytes: Double? = nil,
         weekLimitBytes: Double? = nil,
         monthLimitBytes: Double? = nil,
         alertsEnabled: Bool = true,
         lastAlertAt: Date? = nil) {
        self.id = "quota-settings"
        self.todayLimitBytes = todayLimitBytes
        self.weekLimitBytes = weekLimitBytes
        self.monthLimitBytes = monthLimitBytes
        self.alertsEnabled = alertsEnabled
        self.lastAlertAt = lastAlertAt
    }

    /// The limit for a period, if one is set.
    func limit(for period: QuotaPeriod) -> Double? {
        switch period {
        case .today: return todayLimitBytes
        case .week: return weekLimitBytes
        case .month: return monthLimitBytes
        }
    }

    /// Stores a limit (nil clears it).
    func setLimit(_ bytes: Double?, for period: QuotaPeriod) {
        switch period {
        case .today: todayLimitBytes = bytes
        case .week: weekLimitBytes = bytes
        case .month: monthLimitBytes = bytes
        }
    }

    /// Whether any period has a limit set.
    var hasAnyLimit: Bool {
        QuotaPeriod.allCases.contains { (limit(for: $0) ?? 0) > 0 }
    }
}
