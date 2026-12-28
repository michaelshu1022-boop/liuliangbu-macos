//
//  RateSampler.swift
//  流量簿 / Liuliangbu
//
//  A small, strictly local speed monitor.
//
//  HOW IT WORKS
//  macOS exposes cumulative byte counters for every network interface through
//  `getifaddrs(3)` — the same numbers `netstat -ib` prints. Every second we read
//  the counters for the interfaces that are up, subtract the previous reading
//  and get bytes per second. That measures traffic on this Mac only.
//
//  NO SPECIAL PERMISSION
//  `getifaddrs` is a read-only, unprivileged call. It needs no helper tool, no
//  kernel extension and no network access of its own. If the counters cannot be
//  read, the sampler falls back to a clearly labelled placeholder reading.
//

import Foundation
import Observation

/// A snapshot of the current upload / download speed.
struct RateReading: Sendable, Equatable {
    var uploadBytesPerSecond: Double
    var downloadBytesPerSecond: Double
    /// True when the numbers came from the interface counters, false when they
    /// are the labelled placeholder.
    var isMeasured: Bool
    /// Interface the reading came from, e.g. "en0".
    var interfaceName: String
}

/// Reads interface byte counters once a second and publishes the rate.
///
/// Threading note: only ever used from the main actor (SwiftUI). The sampling
/// loop is an explicitly main-actor `Task`, so `reading` is mutated in one
/// place and never shared across threads.
@Observable
final class RateSampler {
    /// Latest reading. Starts as a zeroed placeholder until the first sample.
    private(set) var reading = RateReading(
        uploadBytesPerSecond: 0,
        downloadBytesPerSecond: 0,
        isMeasured: false,
        interfaceName: ""
    )

    private var task: Task<Void, Never>?
    private var previousCounters: [String: (up: UInt64, down: UInt64)] = [:]

    /// Begins sampling as soon as the app creates the sampler, so the menu bar
    /// has live numbers whether or not the main window is open.
    init() {
        start()
    }

    /// Starts sampling every second. Safe to call more than once.
    func start() {
        guard task == nil else { return }
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    /// Stops the background sampling task.
    func stop() {
        task?.cancel()
        task = nil
    }

    /// One read of the interface counters, converted into a rate.
    private func tick() {
        let counters = Self.readInterfaceCounters()

        guard !counters.isEmpty else {
            // Could not read the counters: keep the placeholder, clearly marked.
            reading = RateReading(
                uploadBytesPerSecond: Self.placeholderUpload,
                downloadBytesPerSecond: Self.placeholderDownload,
                isMeasured: false,
                interfaceName: ""
            )
            return
        }

        var up = 0.0
        var down = 0.0
        var busiest = ""
        var busiestTotal = 0.0

        for (name, current) in counters {
            guard let previous = previousCounters[name] else { continue }
            // Counters only grow, but they wrap on some hardware: clamp at zero.
            let deltaUp = current.up >= previous.up ? current.up - previous.up : 0
            let deltaDown = current.down >= previous.down ? current.down - previous.down : 0
            up += Double(deltaUp)
            down += Double(deltaDown)
            if Double(deltaUp + deltaDown) > busiestTotal {
                busiestTotal = Double(deltaUp + deltaDown)
                busiest = name
            }
        }

        previousCounters = counters

        reading = RateReading(
            uploadBytesPerSecond: up,
            downloadBytesPerSecond: down,
            isMeasured: true,
            interfaceName: busiest
        )
    }

    /// Reads the 64-bit byte counters of every interface that is up.
    /// - Returns: interface name → (uploaded bytes, downloaded bytes).
    private static func readInterfaceCounters() -> [String: (up: UInt64, down: UInt64)] {
        var result: [String: (up: UInt64, down: UInt64)] = [:]
        var interfacePointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfacePointer) == 0, let first = interfacePointer else {
            return result
        }
        defer { freeifaddrs(interfacePointer) }

        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            // Only the link-layer entry carries the byte counters.
            guard let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_LINK),
                  let data = interface.ifa_data else { continue }

            // IFF_UP means the interface is actually carrying traffic.
            let flags = Int32(interface.ifa_flags)
            guard (flags & IFF_UP) != 0 else { continue }

            let stats = data.withMemoryRebound(to: if_data.self, capacity: 1) { $0.pointee }
            let name = String(cString: interface.ifa_name)
            // Loopback is local-only traffic; leave it out of the totals.
            guard !name.hasPrefix("lo") else { continue }
            result[name] = (UInt64(stats.ifi_obytes), UInt64(stats.ifi_ibytes))
        }
        return result
    }

    // Placeholder numbers, shown only when the counters cannot be read.
    static let placeholderUpload: Double = 18_000
    static let placeholderDownload: Double = 96_000
}
