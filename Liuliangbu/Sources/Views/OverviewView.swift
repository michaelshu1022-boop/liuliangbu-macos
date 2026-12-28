//
//  OverviewView.swift
//  流量簿 / Liuliangbu
//
//  The main window: period totals, Top Apps placeholder, and the privacy note.
//  Every string goes through L.t(...) so the screen is fully localized.
//

import SwiftUI
import SwiftData

struct OverviewView: View {
    let sampler: RateSampler

    /// Observing the language manager makes the screen redraw when the user
    /// changes language; `.id(...)` forces the strings to be read again.
    @State private var language = LanguageManager.shared

    /// The period the user is looking at.
    @State private var period: TrafficPeriod = .today

    /// Live rows from the local SwiftData store.
    /// Note: sorting happens in the view (`topRows`) because `totalBytes` is a
    /// computed property and can't be a SwiftData sort key.
    @Query(sort: \AppTrafficSummary.downloadBytes, order: .reverse)
    private var summaries: [AppTrafficSummary]

    /// Rows for the selected period, biggest total first.
    private var topRows: [AppTrafficSummary] {
        summaries
            .filter { $0.period == period.rawValue }
            .sorted { $0.totalBytes > $1.totalBytes }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            totals
            topApps
            privacyNote
        }
        .padding(24)
        .frame(minWidth: 640, minHeight: 480, alignment: .topLeading)
        .id(language.choice)
    }

    // MARK: Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(L.t("overview.title"))
                    .font(.title2.bold())
                Text(L.t("overview.subtitle"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Picker("", selection: $period) {
                ForEach(TrafficPeriod.allCases) { p in
                    Text(p.localizedTitle).tag(p)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)
        }
    }

    // MARK: Period totals

    private var totals: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("overview.periodTotals"))
                .font(.headline)

            HStack(spacing: 16) {
                StatCard(title: L.t("overview.upload"),
                         value: ByteFormat.string(currentUpload),
                         systemImage: "arrow.up.circle.fill",
                         tint: .blue)
                StatCard(title: L.t("overview.download"),
                         value: ByteFormat.string(currentDownload),
                         systemImage: "arrow.down.circle.fill",
                         tint: .green)
                StatCard(title: L.t("overview.total"),
                         value: ByteFormat.string(currentUpload + currentDownload),
                         systemImage: "sum",
                         tint: .purple)
            }

            if !sampler.reading.isMeasured {
                Text(L.t("overview.placeholderNote"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Sum of upload bytes for the chosen period, from the local store.
    private var currentUpload: Double {
        summaries
            .filter { $0.period == period.rawValue }
            .reduce(0) { $0 + $1.uploadBytes }
    }

    /// Sum of download bytes for the chosen period, from the local store.
    private var currentDownload: Double {
        summaries
            .filter { $0.period == period.rawValue }
            .reduce(0) { $0 + $1.downloadBytes }
    }

    // MARK: Top apps

    private var topApps: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("overview.topApps"))
                .font(.headline)

            let rows = topRows
            if rows.isEmpty {
                Text(L.t("overview.topApps.empty"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                        HStack {
                            Text("\(index + 1).")
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .leading)
                            Text(item.appName)
                                .bold()
                            Spacer()
                            Label(ByteFormat.string(item.uploadBytes), systemImage: "arrow.up")
                                .foregroundStyle(.blue)
                                .monospacedDigit()
                            Label(ByteFormat.string(item.downloadBytes), systemImage: "arrow.down")
                                .foregroundStyle(.green)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 8)
                        if index < rows.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Privacy note

    private var privacyNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(L.t("overview.privacy.title"), systemImage: "lock.shield")
                .font(.headline)
            Text(L.t("overview.privacy.body"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Stat card

/// A small card showing one number (upload, download or total).
private struct StatCard: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(tint)
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }
}
