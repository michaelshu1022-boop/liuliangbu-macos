//
//  ProxyAttributionReader.swift
//  流量簿 / Liuliangbu
//
//  Can this Mac tell whether traffic is going through a VPN or proxy?
//
//  WHAT IS ACTUALLY READABLE, LOCALLY AND WITHOUT PRIVILEGES
//    • Which network interfaces are up (getifaddrs) — a VPN tunnel appears as
//      `utunN`, `pppN`, `ipsecN` or `tapN`/`tunN`.
//    • Whether the default route currently goes through one of those tunnels
//      (`route -n get default`), which is the honest test for "is traffic
//      being sent through the VPN".
//    • Whether the system has a proxy configured for the current network
//      service (CFNetworkCopySystemProxySettings).
//
//  WHAT IS NOT READABLE
//  Per-connection attribution ("this byte went through the proxy") would need
//  a network extension with special entitlements. Without it we can only say
//  whether a tunnel/proxy is active on the machine, which is what the UI shows.
//  When none of the signals can be read, the state is `.unavailable` and the UI
//  says so — it never guesses.
//

import Foundation
import Darwin
import CFNetwork

/// What the system can honestly say about VPN / proxy use right now.
enum ProxyAttribution: Sendable, Equatable {
    /// A tunnel interface is up and carries the default route.
    case tunnel(interfaceName: String)
    /// No tunnel is carrying the default route, but a proxy is configured.
    case proxy(description: String)
    /// Both a tunnel and a proxy were seen.
    case tunnelAndProxy(interfaceName: String, proxy: String)
    /// Readable, and nothing suggests VPN or proxy use.
    case direct
    /// The system signals could not be read.
    case unavailable(reason: String)

    /// True when traffic is likely going through a VPN or proxy.
    var isAttributed: Bool {
        switch self {
        case .tunnel, .proxy, .tunnelAndProxy: return true
        case .direct, .unavailable: return false
        }
    }
}

/// Reads the local VPN / proxy signals.
enum ProxyAttributionReader {
    /// Interface name prefixes macOS uses for tunnels.
    private static let tunnelPrefixes = ["utun", "ppp", "ipsec", "tap", "tun"]

    /// One reading. Cheap; called alongside the per-app sample.
    static func read() -> ProxyAttribution {
        let tunnel = defaultRouteInterface().flatMap { name -> String? in
            tunnelPrefixes.contains(where: { name.hasPrefix($0) }) ? name : nil
        }
        let proxy = systemProxyDescription()

        switch (tunnel, proxy) {
        case (let name?, let description?):
            return .tunnelAndProxy(interfaceName: name, proxy: description)
        case (let name?, nil):
            return .tunnel(interfaceName: name)
        case (nil, let description?):
            return .proxy(description: description)
        case (nil, nil):
            // Neither signal could be read at all: say so instead of "direct".
            guard canReadInterfaces() else {
                return .unavailable(reason: "interfaces unreadable")
            }
            return .direct
        }
    }

    // MARK: - Default route

    /// The interface the default route currently uses, from `route -n get default`.
    private static func defaultRouteInterface() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/sbin/route")
        process.arguments = ["-n", "get", "default"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return nil
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard let text = String(data: data, encoding: .utf8) else { return nil }
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("interface:") {
                return trimmed
                    .replacingOccurrences(of: "interface:", with: "")
                    .trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    // MARK: - System proxy settings

    /// A short description of the system proxy, or nil when none is configured.
    private static func systemProxyDescription() -> String? {
        guard let unmanaged = CFNetworkCopySystemProxySettings() else { return nil }
        let settings = unmanaged.takeRetainedValue() as NSDictionary

        var parts: [String] = []
        if let http = settings["HTTPEnable"] as? Int, http != 0,
           let host = settings["HTTPProxy"] as? String, !host.isEmpty {
            let port = settings["HTTPPort"] as? Int ?? 0
            parts.append(port > 0 ? "HTTP \(host):\(port)" : "HTTP \(host)")
        }
        if let https = settings["HTTPSEnable"] as? Int, https != 0,
           let host = settings["HTTPSProxy"] as? String, !host.isEmpty {
            let port = settings["HTTPSPort"] as? Int ?? 0
            parts.append(port > 0 ? "HTTPS \(host):\(port)" : "HTTPS \(host)")
        }
        if let socks = settings["SOCKSEnable"] as? Int, socks != 0,
           let host = settings["SOCKSProxy"] as? String, !host.isEmpty {
            let port = settings["SOCKSPort"] as? Int ?? 0
            parts.append(port > 0 ? "SOCKS \(host):\(port)" : "SOCKS \(host)")
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    // MARK: - Interfaces

    /// Whether the interface list can be read at all.
    private static func canReadInterfaces() -> Bool {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0 ensurePointer: do { if pointer != nil { freeifaddrs(pointer) } }
        return pointer != nil
    }
}
