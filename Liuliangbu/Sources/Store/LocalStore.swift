//
//  LocalStore.swift
//  流量簿 / Liuliangbu
//
//  A tiny local-only store wrapper around SwiftData. It keeps the model
//  container in one place so the app entry point, the menu bar and the
//  Overview screen all read the same offline data.
//

import Foundation
import SwiftData

/// Holds the on-disk SQLite store that lives inside the app's own container.
/// Nothing is sent anywhere; the file never leaves the Mac unless the user
/// exports it in a later milestone.
@MainActor
final class LocalStore {
    let container: ModelContainer

    init() {
        do {
            let schema = Schema([TrafficSample.self, AppTrafficSummary.self])
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [configuration])
            seedIfNeeded()
        } catch {
            // If the on-disk store cannot be opened, fall back to memory so the
            // app still runs. This is local-only anyway.
            let schema = Schema([TrafficSample.self, AppTrafficSummary.self])
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: schema, configurations: [memory])
        }
    }

    /// The main context used by SwiftUI's @Query.
    var context: ModelContext { container.mainContext }

    /// Insert a few invented rows the first time the app runs.
    private func seedIfNeeded() {
        let context = container.mainContext
        let existing = (try? context.fetchCount(FetchDescriptor<TrafficSample>())) ?? 0
        guard existing == 0 else { return }

        for sample in PlaceholderData.samples() {
            context.insert(sample)
        }
        for period in ["today", "week", "month"] {
            for summary in PlaceholderData.summaries(period: period) {
                context.insert(summary)
            }
        }
        try? context.save()
    }
}
