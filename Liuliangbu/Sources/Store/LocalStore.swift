//
//  LocalStore.swift
//  流量簿 / Liuliangbu
//
//  A tiny local-only store wrapper around SwiftData. It keeps the model
//  container in one place so the app entry point, the menu bar and the
//  Overview screen all read the same offline data.
//
//  Milestone 2: the store no longer inserts invented placeholder rows. Every
//  number shown in the app is either measured on this Mac or explicitly marked
//  as unavailable.
//

import Foundation
import SwiftData

/// Holds the on-disk SQLite store that lives inside the app's own container.
/// Nothing is sent anywhere; the file never leaves the Mac.
///
/// Not marked `@MainActor`: SwiftUI's `App` struct creates it as a `@State`
/// default value, and `ModelContainer` is safe to hold across actors.
final class LocalStore {
    let container: ModelContainer

    init() {
        let schema = Schema([
            TrafficSample.self,
            AppTrafficSummary.self,
            HourlyUsage.self,
            AppHourlyUsage.self,
            DomainHourlyUsage.self,
            AttributionHourlyUsage.self
        ])

        do {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // If the on-disk store cannot be opened, fall back to memory so the
            // app still runs. This is local-only anyway.
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            container = try! ModelContainer(for: schema, configurations: [memory])
        }
    }

    /// The main context used by SwiftUI's @Query.
    var context: ModelContext { container.mainContext }
}
