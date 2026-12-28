//
//  OverviewView.swift
//  流量簿 / Liuliangbu
//
//  The main window.
//
//   • period picker: Today / This Week / This Month
//   • period totals for the whole Mac (from local history)
//   • live per-application rates (real system counters, or an explicit
//     "unavailable" notice — never invented numbers)
//   • Top Apps for the chosen period (from local history)
//   • a simple hourly distribution of the period
//   • the privacy note
//
//  Every string goes through L.t(...) so the screen is fully localized.
//

import SwiftUI
import SwiftData
import Charts

struct OverviewView: View {
    /// Shared whole-Mac and per-app samplers plus the history recorder.
    let monitor: TrafficMonitor

    /// Observing the language manager makes the screen redraw when the user
    /// changes language; `.id(...)` forces the strings to be read again.
    @State private var language = LanguageManager.shared

    /// The period the user is looking at.
    @State private var period: TrafficPeriod = .today

    /// Local history rows (written by HistoryRecorder every second).
    @Query(sort: \HourlyUsage.hourStart) private var machineHours: [HourlyUsage]
    @Query(sort: \AppHourlyUsage.hourStart) private var appHours: [AppHourlyUsage]

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                liveApps
                totals
                topApps
                hourlyChart
                privacyNote
            }
            .padding(24)
        }
        .frame(minWidth: 680, minHeight: 520)
        .id(language.choice)
        .task {
            // Give the recorder the SwiftData context and start sampling.
            monitor.attach(context: modelContext)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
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
            .frame(width: 260)
        }
    }

    // MARK: Live per-application rates

    private var liveApps: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L.t("apps.live.title"))
                    .font(.headline)
                Spacer()
                if monitor.appSampler.state.isMeasuring {
                    Label(L.t("apps.live.source.system"), systemImage: "checkmark.seal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            switch monitor.appSampler.state {
            case .starting:
                Text(L.t("apps.live.starting"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)

            case .unavailable:
                // Be explicit: say the system counters could not be read and do
                // not show any numbers.
                VStack(alignment: .leading, spacing: 4) {
                    Label(L.t("apps.live.unavailable"), systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                    Text(L.t("apps.live.unavailable.detail"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)

            case .measuring:
                if monitor.appSampler.rows.isEmpty {
                    Text(L.t("apps.live.empty"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(monitor.appSampler.rows.prefix(12)) { row in
                            HStack(spacing: 8) {
                                Text(row.appName)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 8)
                                LiveRate(tint: .blue,
                                         systemImage: "arrow.up",
                                         text: ByteFormat.rate(row.uploadBytesPerSecond))
                                LiveRate(tint: .green,
                                         systemImage: "arrow.down",
                                         text: ByteFormat.rate(row.downloadBytesPerSecond))
                            }
                            .font(.subheadline)
                            .padding(.vertical, 6)
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Period totals

    private var totals: some View {
        let sum = HistoryQuery.totals(from: machineHours, period: period)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("overview.periodTotals"))
                .font(.headline)

            HStack(spacing: 16) {
                StatCard(title: L.t("overview.upload"),
                         value: ByteFormat.string(sum.uploadBytes),
                         systemImage: "arrow.up.circle.fill",
                         tint: .blue)
                StatCard(title: L.t("overview.download"),
                         value: ByteFormat.string(sum.downloadBytes),
                         systemImage: "arrow.down.circle.fill",
                         tint: .green)
                StatCard(title: L.t("overview.total"),
                         value: ByteFormat.string(sum.totalBytes),
                         systemImage: "sum",
                         tint: .purple)
            }

            if !sum.hasData {
                Text(L.t("overview.history.empty"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Top apps (from local history)

    private var topApps: some View {
        let rollups = HistoryQuery.appRollups(from: appHours, period: period)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("overview.topApps"))
                .font(.headline)

            if rollups.isEmpty {
                Text(L.t("overview.topApps.empty"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rollups.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 8) {
                            Text("\(index + 1).")
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .leading)
                            Text(item.appName)
                                .bold()
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 8)
                            LiveRate(tint: .blue,
                                     systemImage: "arrow.up",
                                     text: ByteFormat.string(item.uploadBytes))
                            LiveRate(tint: .green,
                                     systemImage: "arrow.down",
                                     text: ByteFormat.string(item.downloadBytes))
                        }
                        .font(.subheadline)
                        .padding(.vertical, 8)
                        if index < rollups.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Hourly distribution

    private var hourlyChart: some View {
        let buckets = HistoryQuery.hourly(from: machineHours, period: period)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("history.hourly.title"))
                .font(.headline)

            if buckets.isEmpty {
                Text(L.t("history.hourly.empty"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                Chart(buckets) { bucket in
                    BarMark(
                        x: .value(L.t("history.hourly.axis"), bucket.hourStart,
                                  unit: period == .month ? .day : .hour),
                        y: .value(L.t("overview.upload"), bucket.uploadBytes / 1024)
                    )
                    .foregroundStyle(by: .value(L.t("overview.upload"), L.t("overview.upload")))
                    BarMark(
                        x: .value(L.t("history.hourly.axis"), bucket.hourStart,
                                  unit: period == .month ? .day : .hour),
                        y: .value(L.t("overview.download"), bucket.downloadBytes / 1024)
                    )
                    .foregroundStyle(by: .value(L.t("overview.download"), L.t("overview.download")))
                }
                .chartForegroundStyleScale([
                    L.t("overview.upload"): Color.blue,
                    L.t("overview.download"): Color.green
                ])
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 140)
                .accessibilityLabel(L.t("history.hourly.accessibility"))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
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

// MARK: - Small pieces

/// A tinted arrow-plus-number pair used in the per-app rows.
private struct LiveRate: View {
    let tint: Color
    let systemImage: String
    let text: String

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(text)
                .monospacedDigit()
        }
        .font(.caption)
    }
}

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
