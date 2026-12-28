//
//  MenuBarContentView.swift
//  流量簿 / Liuliangbu
//
//  The dropdown that appears when you click the menu bar item.
//  It shows the current ↑ ↓ speed and lets you open the main window.
//

import SwiftUI

struct MenuBarContentView: View {
    /// Shared with the menu bar label so both show the same numbers.
    let sampler: RateSampler

    /// Observing the manager makes the dropdown redraw when the language
    /// changes; `.id(...)` forces the strings to be read again.
    @State private var language = LanguageManager.shared

    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Group {
            content
        }
        .id(language.choice)
    }

    @ViewBuilder
    private var content: some View {
        // Header: current speed
        Text(L.t("menubar.currentSpeed"))
            .font(.caption)
            .foregroundStyle(.secondary)

        HStack(spacing: 12) {
            Label(ByteFormat.rate(sampler.reading.downloadBytesPerSecond),
                  systemImage: "arrow.down.circle")
                .monospacedDigit()
            Label(ByteFormat.rate(sampler.reading.uploadBytesPerSecond),
                  systemImage: "arrow.up.circle")
                .monospacedDigit()
        }

        if !sampler.reading.isMeasured {
            Text(L.t("menubar.placeholderNotice"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }

        Divider()

        Button(L.t("menubar.openOverview")) {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }

        Button(L.t("menubar.preferences")) {
            openSettings()
            NSApp.activate(ignoringOtherApps: true)
        }

        Divider()

        Text(L.t("menubar.localOnlyNote"))
            .font(.caption2)
            .foregroundStyle(.secondary)

        Button(L.t("menubar.quit")) {
            NSApplication.shared.terminate(nil)
        }
    }
}
