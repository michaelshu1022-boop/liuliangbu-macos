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
    /// Cached per-domain rows for the current hour, keyed by domain.
    private var currentDomainRows: [String: DomainHourlyUsage] = [:]
    /// Cached attribution rows for the current hour, keyed by "kind|detail".
    private var currentAttributionRows: [String: AttributionHourlyUsage] = [:]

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

    /// Records the per-domain rows produced by one domain sampler pass.
    func recordDomainSample(_ items: [DomainTrafficItem], at date: Date = Date()) {
        guard !items.isEmpty else { return }
        let hour = Self.hourStart(for: date)
        for item in items where item.uploadBytesPerSecond + item.downloadBytesPerSecond > 0 {
            let bucket = domainRow(for: hour, domain: item.domain, address: item.address)
            bucket.uploadBytes += item.uploadBytesPerSecond
            bucket.downloadBytes += item.downloadBytesPerSecond
        }
        saveQuietly()
    }

    /// Records one proxy/VPN attribution reading.
    func recordAttribution(_ attribution: ProxyAttribution, at date: Date = Date()) {
        let hour = Self.hourStart(for: date)
        let (kind, detail) = Self.describe(attribution)
        let bucket = attributionRow(for: hour, kind: kind, detail: detail)
        bucket.observationCount += 1
        saveQuietly()
    }

    /// Maps an attribution to its stored kind and detail strings.
    static func describe(_ attribution: ProxyAttribution) -> (kind: String, detail: String) {
        switch attribution {
        case .tunnel(let name): return ("tunnel", name)
        case .proxy(let description): return ("proxy", description)
        case .tunnelAndProxy(let name, let proxy): return ("tunnelAndProxy", "\(name) · \(proxy)")
        case .direct: return ("direct", "")
        case .unavailable(let reason): return ("unavailable", reason)
        }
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
        currentDomainRows = [:]
        currentAttributionRows = [:]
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

    // MARK: - Domain / attribution buckets

    private func domainRow(for hour: Date, domain: String, address: String) -> DomainHourlyUsage {
        if let cached = currentDomainRows[domain] {
            return cached
        }
        let existing = fetchDomainRow(hour, domain: domain) ?? {
            let created = DomainHourlyUsage(hourStart: hour, domain: domain, address: address)
            context.insert(created)
            return created
        }()
        currentDomainRows[domain] = existing
        return existing
    }

    private func fetchDomainRow(_ hour: Date, domain: String) -> DomainHourlyUsage? {
        var descriptor = FetchDescriptor<DomainHourlyUsage>(
            predicate: #Predicate { $0.hourStart == hour && $0.domain == domain }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func attributionRow(for hour: Date, kind: String, detail: String) -> AttributionHourlyUsage {
        let key = "\(kind)|\(detail)"
        if let cached = currentAttributionRows[key] {
            return cached
        }
        let existing = fetchAttributionRow(hour, kind: kind, detail: detail) ?? {
            let created = AttributionHourlyUsage(hourStart: hour, kind: kind, detail: detail)
            context.insert(created)
            return created
        }()
        currentAttributionRows[key] = existing
        return existing
    }

    private func fetchAttributionRow(_ hour: Date, kind: String, detail: String) -> AttributionHourlyUsage? {
        var descriptor = FetchDescriptor<AttributionHourlyUsage>(
            predicate: #Predicate { $0.hourStart == hour && $0.kind == kind && $0.detail == detail }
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
