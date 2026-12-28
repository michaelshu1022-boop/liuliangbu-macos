//
//  MainContentView.swift
//  流量簿 / Liuliangbu
//
//  The main window's two screens, switched with a tab picker:
//   • Overview — per-app live rates, period totals, Top Apps, hourly chart
//     (Milestone 2, unchanged)
//   • Domains  — per-domain traffic and VPN / proxy attribution (Milestone 3)
//
//  The menu bar keeps showing the whole-Mac ↑ ↓ rate either way.
//

import SwiftUI

/// Which screen the main window is showing.
enum MainScreen: String, CaseIterable, Identifiable {
    case overview
    case domains

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .overview: return "screen.overview"
        case .domains: return "screen.domains"
        }
    }
}

struct MainContentView: View {
    let monitor: TrafficMonitor

    @State private var screen: MainScreen = .overview
    @State private var language = LanguageManager.shared
    @State private var request = MainScreenRequest.shared

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $screen) {
                ForEach(MainScreen.allCases) { item in
                    Text(L.t(item.titleKey)).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .frame(maxWidth: 320, alignment: .leading)

            Divider()
                .padding(.top, 12)

            switch screen {
            case .overview:
                OverviewView(monitor: monitor)
            case .domains:
                DomainView(monitor: monitor)
            }
        }
        .id(language.choice)
        .onAppear { screen = request.screen }
        .onChange(of: request.screen) { _, next in
            screen = next
        }
    }
}
