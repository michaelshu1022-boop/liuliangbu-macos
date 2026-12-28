//
//  TrafficMonitor.swift
//  流量簿 / Liuliangbu
//
//  One place that starts the samplers and feeds their numbers into the local
//  history store. Everything here is local: no account, no network requests,
//  no uploads of traffic data.
//

import Foundation
import Observation
import SwiftData

/// Owns the whole-Mac sampler and the per-app sampler.
///
/// Created once by the app entry point. `attach(context:)` is called from the
/// main window once SwiftUI has supplied the SwiftData context; wiring the
/// history recorder there means the samplers never need a context to exist.
@Observable
final class TrafficMonitor {
    /// Whole-Mac ↑ ↓ live rate (shown in the menu bar).
    let rateSampler = RateSampler()
    /// Per-application live rate and running totals.
    let appSampler = AppTrafficSampler()
    /// Per-domain live rate (Milestone 3).
    let domainSampler = DomainTrafficSampler()
    /// VPN / proxy attribution (Milestone 3).
    let proxySampler = ProxyAttributionSampler()

    /// Writes samples into local SwiftData history buckets, once attached.
    private(set) var recorder: HistoryRecorder?

    private var historyTask: Task<Void, Never>?

    /// Starts sampling. Safe to call more than once.
    func start() {
        appSampler.start()
        rateSampler.start()
        domainSampler.start()
        proxySampler.start()
    }

    /// Connects the local SwiftData store and begins recording history.
    @MainActor
    func attach(context: ModelContext) {
        guard recorder == nil else { return }
        recorder = HistoryRecorder(context: context)
        start()
        startHistoryLoop()
    }

    /// Writes the latest numbers into history once a second.
    ///
    /// The samplers report bytes per second, so adding one reading per second
    /// sums to the bytes transferred during that second.
    private func startHistoryLoop() {
        guard historyTask == nil else { return }
        historyTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, let recorder = self.recorder else { return }

                let machine = self.rateSampler.reading
                if machine.isMeasured {
                    recorder.recordMachineSample(
                        uploadBytesPerSecond: machine.uploadBytesPerSecond,
                        downloadBytesPerSecond: machine.downloadBytesPerSecond
                    )
                }
                if self.appSampler.state.isMeasuring {
                    recorder.recordAppSample(self.appSampler.rows)
                }
                if self.domainSampler.state.isMeasuring {
                    recorder.recordDomainSample(self.domainSampler.items)
                }
                recorder.recordAttribution(self.proxySampler.attribution)
            }
        }
    }

    /// Stops every background task.
    func stop() {
        historyTask?.cancel()
        historyTask = nil
        appSampler.stop()
        rateSampler.stop()
        domainSampler.stop()
        proxySampler.stop()
    }
}
