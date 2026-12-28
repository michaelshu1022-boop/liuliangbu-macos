//
//  HistoryQuery.swift
//  流量簿 / Liuliangbu
//
//  Pure value types that turn the hourly history buckets into what the
//  Overview screen draws: period totals, a Top Apps list and an hourly
//  distribution. No SwiftData, no networking — just arithmetic over
//  the rows the store returns.
//

import Foundation

/// One period's rolled-up totals.
struct PeriodTotals: Sendable, Equatable {
    var uploadBytes: Double = 0
    var downloadBytes: Double = 0
    var hasData: Bool = false

    var totalBytes: Double { uploadBytes + downloadBytes }
}

/// One app's rolled-up usage inside a period.
struct AppUsageRollup: Identifiable, Sendable, Equatable {
    let id: String
    let appName: String
    var uploadBytes: Double
    var downloadBytes: Double

    var totalBytes: Double { uploadBytes + downloadBytes }
}

/// One column of the hourly distribution.
/// One domain's usage over a period, rolled up from hourly history.
struct DomainUsageRollup: Identifiable, Sendable, Equatable {
    let id: String
    let domain: String
    let address: String
    let uploadBytes: Double
    let downloadBytes: Double

    var totalBytes: Double { uploadBytes + downloadBytes }
}

struct HourlyBucket: Identifiable, Sendable, Equatable {
    /// Start of the hour this bucket represents.
    let hourStart: Date
    var uploadBytes: Double
    var downloadBytes: Double

    var id: Date { hourStart }
    var totalBytes: Double { uploadBytes + downloadBytes }
}

/// Rolls hourly buckets up for the chosen period.
enum HistoryQuery {
    /// Sums the machine-wide buckets that fall inside the period.
    static func totals(from buckets: [HourlyUsage], period: TrafficPeriod, now: Date = Date()) -> PeriodTotals {
        let lower = HistoryRecorder.start(of: period, now: now)
        var result = PeriodTotals()
        for bucket in buckets where bucket.hourStart >= lower && bucket.hourStart <= now {
            result.uploadBytes += bucket.uploadBytes
            result.downloadBytes += bucket.downloadBytes
            result.hasData = true
        }
        return result
    }

    /// Per-app totals for the period, biggest first.
    /// Rolls per-domain hourly rows up into the period's top domains.
    static func domainRollups(from buckets: [DomainHourlyUsage],
                              period: TrafficPeriod,
                              now: Date = Date(),
                              limit: Int = 12) -> [DomainUsageRollup] {
        let lower = HistoryRecorder.start(of: period, now: now)
        var byDomain: [String: DomainUsageRollup] = [:]

        for bucket in buckets where bucket.hourStart >= lower && bucket.hourStart <= now {
            var entry = byDomain[bucket.domain] ?? DomainUsageRollup(
                id: bucket.domain,
                domain: bucket.domain,
                address: bucket.address,
                uploadBytes: 0,
                downloadBytes: 0
            )
            byDomain[bucket.domain] = DomainUsageRollup(
                id: entry.id,
                domain: entry.domain,
                address: bucket.address,
                uploadBytes: entry.uploadBytes + bucket.uploadBytes,
                downloadBytes: entry.downloadBytes + bucket.downloadBytes
            )
        }

        return byDomain.values
            .filter { $0.totalBytes > 0 }
            .sorted { $0.totalBytes > $1.totalBytes }
            .prefix(limit)
            .map { $0 }
    }

    static func appRollups(from buckets: [AppHourlyUsage],
                           period: TrafficPeriod,
                           now: Date = Date(),
                           limit: Int = 8) -> [AppUsageRollup] {
        let lower = HistoryRecorder.start(of: period, now: now)
        var byKey: [String: AppUsageRollup] = [:]

        for bucket in buckets where bucket.hourStart >= lower && bucket.hourStart <= now {
            var entry = byKey[bucket.appKey] ?? AppUsageRollup(
                id: bucket.appKey,
                appName: bucket.appName,
                uploadBytes: 0,
                downloadBytes: 0
            )
            entry.uploadBytes += bucket.uploadBytes
            entry.downloadBytes += bucket.downloadBytes
            // The most recent name wins, in case a process was renamed.
            entry = AppUsageRollup(id: entry.id,
                                   appName: bucket.appName,
                                   uploadBytes: entry.uploadBytes,
                                   downloadBytes: entry.downloadBytes)
            byKey[bucket.appKey] = entry
        }

        return byKey.values
            .filter { $0.totalBytes > 0 }
            .sorted { $0.totalBytes > $1.totalBytes }
            .prefix(limit)
            .map { $0 }
    }

    /// An hour-by-hour column for the period, in chronological order.
    ///
    /// - Today: 24 buckets, midnight to 23:00.
    /// - Week: 7 days × 24 hours, one bucket per hour.
    /// - Month: one bucket per day of the month so the chart stays readable.
    static func hourly(from buckets: [HourlyUsage],
                       period: TrafficPeriod,
                       now: Date = Date(),
                       calendar: Calendar = .current) -> [HourlyBucket] {
        let lower = HistoryRecorder.start(of: period, now: now)

        switch period {
        case .today, .week:
            var byHour: [Date: HourlyBucket] = [:]
            for bucket in buckets where bucket.hourStart >= lower && bucket.hourStart <= now {
                var entry = byHour[bucket.hourStart] ?? HourlyBucket(
                    hourStart: bucket.hourStart,
                    uploadBytes: 0,
                    downloadBytes: 0
                )
                entry.uploadBytes += bucket.uploadBytes
                entry.downloadBytes += bucket.downloadBytes
                byHour[bucket.hourStart] = entry
            }
            return byHour.values.sorted { $0.hourStart < $1.hourStart }

        case .month:
            var byDay: [Date: HourlyBucket] = [:]
            for bucket in buckets where bucket.hourStart >= lower && bucket.hourStart <= now {
                let day = calendar.startOfDay(for: bucket.hourStart)
                var entry = byDay[day] ?? HourlyBucket(
                    hourStart: day,
                    uploadBytes: 0,
                    downloadBytes: 0
                )
                entry.uploadBytes += bucket.uploadBytes
                entry.downloadBytes += bucket.downloadBytes
                byDay[day] = entry
            }
            return byDay.values.sorted { $0.hourStart < $1.hourStart }
        }
    }
}
