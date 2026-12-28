//
//  Formatters.swift
//  流量簿 / Liuliangbu
//
//  Small presentation helpers shared by the menu bar and the main window.
//  Nothing here touches the network.
//

import Foundation

/// Formats a number of bytes into a short, human readable string.
/// Example: 1_048_576 -> "1.0 MB" (English), "1.0 MB" (Chinese).
enum ByteFormat {
    private static let units = ["B", "KB", "MB", "GB", "TB"]

    /// - Parameter bytes: an amount of traffic in bytes.
    /// - Returns: e.g. "0 B", "812 KB", "3.4 MB".
    static func string(_ bytes: Double) -> String {
        var value = max(0, bytes)
        var index = 0
        while value >= 1024 && index < units.count - 1 {
            value /= 1024
            index += 1
        }
        if index == 0 {
            return "\(Int(value)) \(units[index])"
        }
        return String(format: "%.1f %@", value, units[index])
    }

    /// A per-second rate, e.g. "1.4 MB/s".
    static func rate(_ bytesPerSecond: Double) -> String {
        string(bytesPerSecond) + "/s"
    }
}

/// The three selectable periods shown on the Overview screen.
/// The raw value is stable and is what gets persisted in local storage.
enum TrafficPeriod: String, CaseIterable, Identifiable, Sendable {
    case today
    case week
    case month

    var id: String { rawValue }

    /// Localized name. Keys live in Resources/Localization/*.lproj/Localizable.strings.
    var localizedTitle: String {
        switch self {
        case .today: return L.t("period.today")
        case .week: return L.t("period.week")
        case .month: return L.t("period.month")
        }
    }
}
