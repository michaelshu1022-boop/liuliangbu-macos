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
//  Scenes:
//   • a status item in the menu bar showing the whole-Mac live ↑ ↓ speed
//   • a main window (opened from that menu) with the Overview screen
//   • the Settings window (⌘,)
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
    /// Whole-Mac rate sampler + per-app sampler + history recorder.
    @State private var monitor = TrafficMonitor()

    var body: some Scene {
        // ── Menu bar item ─────────────────────────────────────────────────
        MenuBarExtra {
            MenuBarContentView(monitor: monitor)
        } label: {
            // Compact live speed: ↑ 18.0 KB/s  ↓ 96.0 KB/s
            Text(menuBarLabel)
                .monospacedDigit()
        }
        .menuBarExtraStyle(.menu)

        // ── Main window ───────────────────────────────────────────────────
        Window(L.t("window.title"), id: "main") {
            MainContentView(monitor: monitor)
        }
        .modelContainer(store.container)
        .defaultSize(width: 760, height: 720)
        .onAppear { monitor.start() }

        // ── Settings window (⌘,) ──────────────────────────────────────────
        Settings {
            PreferencesView()
        }
    }

    /// The text drawn next to the menu bar icon (whole-Mac rate).
    private var menuBarLabel: String {
        let reading = monitor.rateSampler.reading
        let upload = ByteFormat.rate(reading.uploadBytesPerSecond)
        let download = ByteFormat.rate(reading.downloadBytesPerSecond)
        return "↑ \(upload)  ↓ \(download)"
    }
}
