//
//  ProxyAttributionSampler.swift
//  流量簿 / Liuliangbu
//
//  Polls the local VPN / proxy signals every few seconds and publishes an
//  honest ProxyAttribution. Nothing is guessed: `.unavailable` is a real
//  answer and is shown as such.
//

import Foundation
import Observation

/// Publishes whether traffic is going through a VPN or proxy.
@Observable
final class ProxyAttributionSampler {
    /// Latest reading. Starts as unavailable until the first read completes.
    private(set) var attribution: ProxyAttribution = .unavailable(reason: "not read yet")

    private var task: Task<Void, Never>?

    /// Starts polling. Safe to call more than once.
    func start() {
        guard task == nil else { return }
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let reading = await Task.detached(priority: .utility) {
                    ProxyAttributionReader.read()
                }.value
                self?.attribution = reading
                // The system's route and proxy settings change rarely.
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    /// Stops polling.
    func stop() {
        task?.cancel()
        task = nil
    }
}
