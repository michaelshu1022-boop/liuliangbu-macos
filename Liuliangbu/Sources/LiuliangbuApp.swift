//
//  LiuliangbuApp.swift
//  流量簿 / Liuliangbu
//
//  App entry point.
//
//  This is a native macOS application (SwiftUI, macOS 14+) that lives in the
//  menu bar as a `MenuBarExtra`. It is NOT a website: no HTML, no web view and
//  no local web server.
//
//  Two scenes:
//   • a status item in the menu bar showing the live ↑ ↓ speed and a short menu
//   • a normal main window (opened from that menu) with the Overview screen
//

import SwiftUI
import SwiftData
import AppKit

/// Tiny app delegate so the app keeps running when its window is closed —
/// normal behaviour for a menu bar utility.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct LiuliangbuApp: App {
    /// Lets us act as the app delegate for the window-close behaviour.
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// The offline data store (SwiftData, on this Mac only).
    @State private var store = LocalStore()
    /// Samples the interface counters once a second.
    @State private var sampler = RateSampler()

    var body: some Scene {
        // ── Menu bar item ─────────────────────────────────────────────────
        MenuBarExtra {
            MenuBarContentView(sampler: sampler)
        } label: {
            // Compact live speed: ↑ 18.0 KB/s  ↓ 96.0 KB/s
            Text(menuBarLabel)
                .monospacedDigit()
        }
        .menuBarExtraStyle(.menu)

        // ── Main window ───────────────────────────────────────────────────
        Window(L.t("window.title"), id: "main") {
            OverviewView(sampler: sampler)
        }
        .modelContainer(store.container)
        .defaultSize(width: 720, height: 560)

        // ── Settings window (⌘,) ──────────────────────────────────────────
        Settings {
            PreferencesView()
        }
    }

    /// The text drawn next to the menu bar icon.
    private var menuBarLabel: String {
        let upload = ByteFormat.rate(sampler.reading.uploadBytesPerSecond)
        let download = ByteFormat.rate(sampler.reading.downloadBytesPerSecond)
        return "↑ \(upload)  ↓ \(download)"
    }
}
