//
//  MenuBarContentView.swift
//  流量簿 / Liuliangbu
//
//  The dropdown that appears when you click the menu bar item.
//  It shows the whole-Mac ↑ ↓ speed, the live top app when the system
//  counters are readable, and lets you open the main window.
//

import SwiftUI

struct MenuBarContentView: View {
    /// Whole-Mac sampler, per-app sampler and history recorder.
    let monitor: TrafficMonitor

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
        // Header: whole-Mac current speed
        Text(L.t("menubar.currentSpeed"))
            .font(.caption)
            .foregroundStyle(.secondary)

        HStack(spacing: 12) {
            Label(ByteFormat.rate(monitor.rateSampler.reading.downloadBytesPerSecond),
                  systemImage: "arrow.down.circle")
                .monospacedDigit()
            Label(ByteFormat.rate(monitor.rateSampler.reading.uploadBytesPerSecond),
                  systemImage: "arrow.up.circle")
                .monospacedDigit()
        }

        if !monitor.rateSampler.reading.isMeasured {
            Text(L.t("menubar.placeholderNotice"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }

        Divider()

        // Per-app: either the busiest app, or an honest "unavailable" line.
        switch monitor.appSampler.state {
        case .measuring:
            if let top = monitor.appSampler.rows.first {
                Text(L.t("menubar.topApp"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Text(top.appName)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Label(ByteFormat.rate(top.uploadBytesPerSecond), systemImage: "arrow.up")
                        .monospacedDigit()
                        .foregroundStyle(.blue)
                    Label(ByteFormat.rate(top.downloadBytesPerSecond), systemImage: "arrow.down")
                        .monospacedDigit()
                        .foregroundStyle(.green)
                }
                .font(.caption)
            } else {
                Text(L.t("apps.live.empty"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

        case .unavailable:
            Text(L.t("apps.live.unavailable"))
                .font(.caption2)
                .foregroundStyle(.orange)

        case .starting:
            Text(L.t("apps.live.starting"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }

        Divider()

        // Milestone 3: a one-line VPN / proxy attribution status, or the
        // honest "unavailable" line when the system signals cannot be read.
        switch monitor.proxySampler.attribution {
        case .tunnel(let name):
            Text(String(format: L.t("menubar.attribution.tunnel"), name))
                .font(.caption2)
                .foregroundStyle(.green)
        case .proxy(let description):
            Text(String(format: L.t("menubar.attribution.proxy"), description))
                .font(.caption2)
                .foregroundStyle(.orange)
        case .tunnelAndProxy(let name, let proxy):
            Text(String(format: L.t("menubar.attribution.both"), name, proxy))
                .font(.caption2)
                .foregroundStyle(.green)
        case .direct:
            Text(L.t("menubar.attribution.direct"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        case .unavailable:
            Text(L.t("menubar.attribution.unavailable"))
                .font(.caption2)
                .foregroundStyle(.orange)
        }

        Divider()

        Button(L.t("menubar.openOverview")) {
            MainScreenRequest.shared.screen = .overview
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }

        Button(L.t("menubar.openDomains")) {
            MainScreenRequest.shared.screen = .domains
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
