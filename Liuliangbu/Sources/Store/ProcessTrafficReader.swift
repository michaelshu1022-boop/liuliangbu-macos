//
//  ProcessTrafficReader.swift
//  流量簿 / Liuliangbu
//
//  Real per-process network counters, read from macOS itself.
//
//  HOW IT WORKS
//  macOS ships `nettop`, a system tool that reads each process's network byte
//  counters out of the kernel. We run it in its machine-readable mode for two
//  samples one second apart and subtract them, which gives bytes per second for
//  every process. Nothing leaves the Mac: the tool is local, the output is
//  parsed in memory, and the data never leaves this device.
//
//  WHAT CAN GO WRONG
//  `nettop` is not a public Swift API, so it can fail (removed, denied by a
//  sandbox, or simply returning nothing). Every failure is reported as a typed
//  error so the UI can say "unavailable" instead of inventing numbers.
//

import Foundation

/// One process's row from `nettop`.
struct ProcessTrafficRow: Sendable, Equatable {
    let pid: Int
    let commandName: String
    /// Cumulative bytes received (download) since nettop started.
    let bytesIn: UInt64
    /// Cumulative bytes sent (upload) since nettop started.
    let bytesOut: UInt64
}

/// A per-process rate in bytes per second over one sampling window.
struct ProcessRate: Sendable, Equatable {
    let pid: Int
    let commandName: String
    let uploadBytesPerSecond: Double
    let downloadBytesPerSecond: Double
}

/// Why per-process counters could not be read.
enum ProcessTrafficError: Error, Sendable, Equatable {
    /// `/usr/bin/nettop` was not found or is not executable.
    case toolMissing
    /// The tool failed to start.
    case launchFailed(String)
    /// The tool ran but produced no usable rows.
    case noUsableData
}

/// Reads per-process network counters by driving the system `nettop` tool.
enum ProcessTrafficReader {
    /// Absolute path of the system tool.
    static let toolPath = "/usr/bin/nettop"

    /// Seconds between the two samples nettop takes.
    static let sampleIntervalSeconds = 1
    /// How many samples nettop is asked to take.
    static let sampleCount = 2

    /// Takes one per-process reading. Blocking: call it off the main actor.
    /// - Returns: rates for every process seen in both samples.
    static func sample() -> Result<[ProcessRate], ProcessTrafficError> {
        guard FileManager.default.isExecutableFile(atPath: toolPath) else {
            return .failure(.toolMissing)
        }

        let output: String
        switch runNettop() {
        case .success(let text):
            output = text
        case .failure(let error):
            return .failure(error)
        }

        let occurrences = parseOccurrences(output)

        var rates: [ProcessRate] = []
        for (pid, list) in occurrences where list.count >= 2 {
            // Two samples were requested, so the last two occurrences of the
            // same pid are sample 1 and sample 2.
            let first = list[list.count - 2]
            let last = list[list.count - 1]
            let deltaIn = last.bytesIn >= first.bytesIn ? last.bytesIn - first.bytesIn : 0
            let deltaOut = last.bytesOut >= first.bytesOut ? last.bytesOut - first.bytesOut : 0
            rates.append(ProcessRate(
                pid: pid,
                commandName: last.commandName,
                uploadBytesPerSecond: Double(deltaOut) / Double(sampleIntervalSeconds),
                downloadBytesPerSecond: Double(deltaIn) / Double(sampleIntervalSeconds)
            ))
        }

        return rates.isEmpty ? .failure(.noUsableData) : .success(rates)
    }

    // MARK: - Running the tool

    private static func runNettop() -> Result<String, ProcessTrafficError> {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: toolPath)
        process.arguments = [
            "-x",                        // machine-readable output (comma separated)
            "-P",                        // one summary row per process
            "-L", "\(sampleCount)",      // take two samples, then exit
            "-s", "\(sampleIntervalSeconds)",
            "-J", "bytes_in,bytes_out"   // only the two columns we need
        ]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return .failure(.launchFailed(error.localizedDescription))
        }

        // nettop exits by itself after `sampleCount` samples. Reading to the end
        // of the pipe blocks until it closes stdout.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard let text = String(data: data, encoding: .utf8), !text.isEmpty else {
            return .failure(.noUsableData)
        }
        return .success(text)
    }

    // MARK: - Parsing

    /// Collects every row for each pid, in the order the samples appeared.
    private static func parseOccurrences(_ output: String) -> [Int: [ProcessTrafficRow]] {
        var occurrences: [Int: [ProcessTrafficRow]] = [:]

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let fields = rawLine
                .split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard let label = fields.first, !label.isEmpty else { continue }
            guard let identity = splitIdentity(label) else { continue }

            // Only the two requested columns are numeric.
            let numbers = fields.dropFirst().compactMap { UInt64($0) }
            guard numbers.count >= 2 else { continue }

            let row = ProcessTrafficRow(
                pid: identity.pid,
                commandName: identity.name,
                bytesIn: numbers[0],
                bytesOut: numbers[1]
            )
            occurrences[identity.pid, default: []].append(row)
        }
        return occurrences
    }

    /// nettop labels a process row `command.pid`, for example `Safari.4711`.
    private static func splitIdentity(_ label: String) -> (name: String, pid: Int)? {
        guard let dot = label.lastIndex(of: ".") else { return nil }
        let pidPart = label[label.index(after: dot)...]
        guard let pid = Int(pidPart), pid > 0 else { return nil }
        let name = String(label[..<dot])
        guard !name.isEmpty else { return nil }
        return (name, pid)
    }
}
