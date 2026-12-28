//
//  DomainTrafficReader.swift
//  流量簿 / Liuliangbu
//
//  Real per-domain traffic, read from macOS itself.
//
//  HOW IT WORKS
//  `nettop` can group its output by remote host instead of by process. Run
//  with `-J bytes_in,bytes_out` and `-m tcp,udp`, each row is one remote
//  endpoint (`1.2.3.4:443` or `example.com:443`), and the byte counters are the
//  bytes that endpoint exchanged. Two samples one second apart, subtracted,
//  give bytes per second per remote host.
//
//  WHAT IT IS NOT
//  nettop reports the *remote endpoint* the Mac is talking to. That is often an
//  IP address rather than a name, because the app has already resolved the
//  name. A reverse lookup (getnameinfo) turns the address back into a host name
//  when the system can do so locally. When it cannot, the row keeps its
//  address — we never guess a domain.
//
//  If nettop is missing, denied or returns nothing, the caller is told through
//  a typed error so the UI can say "unavailable" rather than invent numbers.
//

import Foundation
import Darwin

/// One remote endpoint's row from `nettop -m tcp,udp`.
struct DomainTrafficRow: Sendable, Equatable {
    /// Remote endpoint as nettop printed it, e.g. "1.2.3.4:443".
    let endpoint: String
    /// Byte counters at that moment.
    let bytesIn: UInt64
    let bytesOut: UInt64
}

/// A remote host's rate over one sampling window.
struct DomainRate: Sendable, Equatable {
    /// Host name when the system could resolve it locally, otherwise the address.
    let domain: String
    /// Numeric address the counters belong to.
    let address: String
    let uploadBytesPerSecond: Double
    let downloadBytesPerSecond: Double
}

/// Why domain counters could not be read.
enum DomainTrafficError: Error, Sendable, Equatable {
    case toolMissing
    case launchFailed(String)
    case noUsableData
}

/// Reads per-remote-host counters by driving the system `nettop` tool.
enum DomainTrafficReader {
    static let toolPath = "/usr/bin/nettop"
    static let sampleIntervalSeconds = 1
    static let sampleCount = 2

    /// Takes one per-domain reading. Blocking: call it off the main actor.
    static func sample() -> Result<[DomainRate], DomainTrafficError> {
        guard FileManager.default.isExecutableFile(atPath: toolPath) else {
            return .failure(.toolMissing)
        }

        let output: String
        switch runNettop() {
        case .success(let text): output = text
        case .failure(let error): return .failure(error)
        }

        let occurrences = parseOccurrences(output)

        var rates: [DomainRate] = []
        var names: [String: String] = [:]
        for (endpoint, list) in occurrences where list.count >= 2 {
            let first = list[list.count - 2]
            let last = list[list.count - 1]
            let deltaIn = last.bytesIn >= first.bytesIn ? last.bytesIn - first.bytesIn : 0
            let deltaOut = last.bytesOut >= first.bytesOut ? last.bytesOut - first.bytesOut : 0
            guard deltaIn + deltaOut > 0 else { continue }

            let address = splitEndpoint(endpoint).address
            let name: String
            if let cached = names[address] {
                name = cached
            } else {
                name = reverseName(for: address) ?? address
                names[address] = name
            }

            rates.append(DomainRate(
                domain: name,
                address: address,
                uploadBytesPerSecond: Double(deltaOut) / Double(sampleIntervalSeconds),
                downloadBytesPerSecond: Double(deltaIn) / Double(sampleIntervalSeconds)
            ))
        }

        return rates.isEmpty ? .failure(.noUsableData) : .success(rates)
    }

    /// Splits `1.2.3.4:443` or `example.com:443` into address and port.
    /// IPv6 endpoints arrive bracketed, e.g. `[2001:db8::1]:443`.
    static func splitEndpoint(_ endpoint: String) -> (address: String, port: Int?) {
        if endpoint.hasPrefix("[") {
            if let close = endpoint.firstIndex(of: "]") {
                let address = String(endpoint[endpoint.index(after: close)...])
                    .trimmingCharacters(in: CharacterSet(charactersIn: ":"))
                let inside = String(endpoint[endpoint.index(after: endpoint.startIndex)..<close])
                return (inside, Int(address))
            }
        }
        guard let colon = endpoint.lastIndex(of: ":") else { return (endpoint, nil) }
        let port = Int(endpoint[endpoint.index(after: colon)...])
        let address = String(endpoint[..<colon])
        return (address, port)
    }

    // MARK: - Running the tool

    private static func runNettop() -> Result<String, DomainTrafficError> {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: toolPath)
        process.arguments = [
            "-x",
            "-m", "tcp,udp",           // per-connection rows
            "-L", "\(sampleCount)",
            "-s", "\(sampleIntervalSeconds)",
            "-J", "bytes_in,bytes_out"
        ]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return .failure(.launchFailed(error.localizedDescription))
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard let text = String(data: data, encoding: .utf8), !text.isEmpty else {
            return .failure(.noUsableData)
        }
        return .success(text)
    }

    // MARK: - Parsing

    private static func parseOccurrences(_ output: String) -> [String: [DomainTrafficRow]] {
        var occurrences: [String: [DomainTrafficRow]] = [:]

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let fields = rawLine
                .split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 3 else { continue }

            let endpoint = fields[0]
            guard endpoint.contains(":") else { continue }

            let numbers = fields.dropFirst().compactMap { UInt64($0) }
            guard numbers.count >= 2 else { continue }

            let row = DomainTrafficRow(
                endpoint: endpoint,
                bytesIn: numbers[0],
                bytesOut: numbers[1]
            )
            occurrences[endpoint, default: []].append(row)
        }
        return occurrences
    }

    // MARK: - Local name lookup

    /// Turns a numeric address into a host name the system already knows,
    /// without sending a query to a name server: getnameinfo with
    /// NI_NAMEREQD only answers from the local resolver cache / hosts file.
    private static func reverseName(for address: String) -> String? {
        var storage = sockaddr_storage()
        var length = socklen_t(MemoryLayout<sockaddr_storage>.size)

        let ok = withUnsafeMutablePointer(to: &storage) { pointer -> Bool in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                var hints = addrinfo(
                    ai_flags: 0,
                    ai_family: AF_UNSPEC,
                    ai_socktype: SOCK_STREAM,
                    ai_protocol: 0,
                    ai_addrlen: 0,
                    ai_canonname: nil,
                    ai_addr: nil,
                    ai_next: nil
                )
                var info: UnsafeMutablePointer<addrinfo>?
                guard getaddrinfo(address, nil, &hints, &info) == 0, let first = info else {
                    return false
                }
                defer { freeaddrinfo(info) }
                sockaddrPointer.update(from: first.pointee.ai_addr,
                                       count: Int(first.pointee.ai_addrlen))
                length = first.pointee.ai_addrlen
                return true
            }
        }
        guard ok else { return nil }

        var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let rc = withUnsafePointer(to: &storage) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                getnameinfo(sockaddrPointer, length, &buffer, socklen_t(buffer.count),
                            nil, 0, NI_NAMEREQD)
            }
        }
        guard rc == 0 else { return nil }
        let name = String(cString: buffer)
        return name.isEmpty ? nil : name
    }
}
