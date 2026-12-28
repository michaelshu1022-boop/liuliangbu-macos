//
//  HistoryRecorder.swift
//  流量簿 / Liuliangbu
//
//  Writes the one-second samples into local history buckets.
//
//  WHAT IT STORES
//    • HourlyUsage     — one row per hour for the whole Mac (upload/download)
//    • AppHourlyUsage  — one row per hour per application
//  The rows are added up in place, so the database grows by one row per hour
//  rather than one row per second.
//
//  It only ever writes to the local SwiftData file passed in; nothing leaves
//  this Mac and there is no account.
//

import Foundation
import SwiftData

/// Accumulates samples into hourly history rows.
@MainActor
final class HistoryRecorder {
    private let context: ModelContext
    /// Cached machine-wide row for the hour we are currently filling.
    private var currentHourStart: Date?
    private var currentHourRow: HourlyUsage?
    /// Cached per-app rows for the current hour, keyed by app id.
    private var currentAppRows: [String: AppHourlyUsage] = [:]

    init(context: ModelContext) {
        self.context = context
    }

    /// Records one machine-wide sample (the menu bar's ↑ ↓ numbers).
    func recordMachineSample(uploadBytesPerSecond: Double,
                             downloadBytesPerSecond: Double,
                             at date: Date = Date()) {
        let hour = Self.hourStart(for: date)
        let row = machineRow(for: hour)
        row.uploadBytes += uploadBytesPerSecond
        row.downloadBytes += downloadBytesPerSecond
        row.sampleCount += 1
        saveQuietly()
    }

    /// Records the per-app rows produced by one sampler pass.
    func recordAppSample(_ rows: [AppTrafficRow], at date: Date = Date()) {
        guard !rows.isEmpty else { return }
        let hour = Self.hourStart(for: date)
        for row in rows {
            let bucket = appRow(for: hour, appId: row.id, appName: row.appName)
            bucket.uploadBytes += row.uploadBytesPerSecond
            bucket.downloadBytes += row.downloadBytesPerSecond
        }
        saveQuietly()
    }

    // MARK: - Bucket lookup

    private func machineRow(for hour: Date) -> HourlyUsage {
        if currentHourStart == hour, let existing = currentHourRow {
            return existing
        }
        let existing = fetchMachineRow(hour) ?? {
            let created = HourlyUsage(hourStart: hour)
            context.insert(created)
            return created
        }()
        currentHourStart = hour
        currentHourRow = existing
        currentAppRows = [:]
        return existing
    }

    private func fetchMachineRow(_ hour: Date) -> HourlyUsage? {
        var descriptor = FetchDescriptor<HourlyUsage>(
            predicate: #Predicate { $0.hourStart == hour }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func appRow(for hour: Date, appId: String, appName: String) -> AppHourlyUsage {
        if let cached = currentAppRows[appId] {
            return cached
        }
        let existing = fetchAppRow(hour, appId: appId) ?? {
            let created = AppHourlyUsage(hourStart: hour, appKey: appId, appName: appName)
            context.insert(created)
            return created
        }()
        currentAppRows[appId] = existing
        return existing
    }

    private func fetchAppRow(_ hour: Date, appId: String) -> AppHourlyUsage? {
        var descriptor = FetchDescriptor<AppHourlyUsage>(
            predicate: #Predicate { $0.hourStart == hour && $0.appKey == appId }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func saveQuietly() {
        try? context.save()
    }

    // MARK: - Date helpers

    /// The start of the hour containing `date`, in local time.
    static func hourStart(for date: Date, calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return calendar.date(from: parts) ?? date
    }

    /// First moment of the period, in local time.
    static func start(of period: TrafficPeriod, now: Date = Date(), calendar: Calendar = .current) -> Date {
        switch period {
        case .today:
            return calendar.startOfDay(for: now)
        case .week:
            // Start of the current week according to the user's locale.
            let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
            return calendar.date(from: components) ?? calendar.startOfDay(for: now)
        case .month:
            let components = calendar.dateComponents([.year, .month], from: now)
            return calendar.date(from: components) ?? calendar.startOfDay(for: now)
        }
    }
}
