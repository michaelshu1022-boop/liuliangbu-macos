//
//  DomainView.swift
//  流量簿 / Liuliangbu
//
//  Milestone 3: the domain / website view and the proxy attribution.
//
//  What is real here:
//   • the domain list and its live rates come from the local nettop counters
//     (DomainTrafficSampler), with a clearly labelled unavailable state
//   • the VPN / proxy attribution comes from the system's own default route and
//     proxy settings (ProxyAttributionSampler), or says it is unavailable
//
//  What is NOT available here:
//   • a trustworthy app ↔ website link — the readable counters do not say which
//     app opened which connection, so it is shown as unavailable, never guessed
//
//  Every string goes through L.t(...) so the screen is fully localized.
//

import SwiftUI
import SwiftData

struct DomainView: View {
    /// Shared samplers (per-domain rates and proxy attribution).
    let monitor: TrafficMonitor

    @State private var language = LanguageManager.shared
    @State private var period: TrafficPeriod = .today

    /// Local domain history, written by HistoryRecorder.
    @Query(sort: \DomainHourlyUsage.hourStart) private var domainHours: [DomainHourlyUsage]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                attributionCard
                liveDomains
                topDomains
                appWebsiteNote
            }
            .padding(24)
        }
        .frame(minWidth: 680, minHeight: 520)
        .id(language.choice)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L.t("domain.title"))
                    .font(.title2.bold())
                Text(L.t("domain.subtitle"))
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

    // MARK: Proxy / VPN attribution

    private var attributionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("domain.attribution.title"))
                .font(.headline)
            attributionContent
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var attributionContent: some View {
        switch monitor.proxySampler.attribution {
        case .tunnel(let name):
            Label(L.t("domain.attribution.tunnel"), systemImage: "lock.shield.fill")
                .foregroundStyle(.green)
            Text(String(format: L.t("domain.attribution.tunnel.detail"), name))
                .font(.caption)
                .foregroundStyle(.secondary)

        case .proxy(let description):
            Label(L.t("domain.attribution.proxy"), systemImage: "arrow.triangle.branch")
                .foregroundStyle(.orange)
            Text(String(format: L.t("domain.attribution.proxy.detail"), description))
                .font(.caption)
                .foregroundStyle(.secondary)

        case .tunnelAndProxy(let name, let proxy):
            Label(L.t("domain.attribution.both"), systemImage: "lock.shield.fill")
                .foregroundStyle(.green)
            Text(String(format: L.t("domain.attribution.both.detail"), name, proxy))
                .font(.caption)
                .foregroundStyle(.secondary)

        case .direct:
            Label(L.t("domain.attribution.direct"), systemImage: "checkmark.circle")
                .foregroundStyle(.secondary)
            Text(L.t("domain.attribution.direct.detail"))
                .font(.caption)
                .foregroundStyle(.secondary)

        case .unavailable:
            Label(L.t("domain.attribution.unavailable"), systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
            Text(L.t("domain.attribution.unavailable.detail"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Live per-domain rates

    private var liveDomains: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("domain.live.title"))
                .font(.headline)

            switch monitor.domainSampler.state {
            case .starting:
                Text(L.t("domain.live.starting"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .unavailable:
                VStack(alignment: .leading, spacing: 4) {
                    Label(L.t("domain.live.unavailable"), systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                    Text(L.t("domain.live.unavailable.detail"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

            case .measuring:
                if monitor.domainSampler.items.isEmpty {
                    Text(L.t("domain.live.empty"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(monitor.domainSampler.items.prefix(15)) { item in
                            HStack(spacing: 8) {
                                Text(item.domain)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 8)
                                DomainRatePair(upload: item.uploadBytesPerSecond,
                                               download: item.downloadBytesPerSecond)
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

    // MARK: Domains from local history

    private var topDomains: some View {
        let rows = HistoryQuery.domainRollups(from: domainHours, period: period)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("domain.usage.title"))
                .font(.headline)

            if rows.isEmpty {
                Text(L.t("domain.usage.empty"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.domain)
                                    .bold()
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                if row.address != row.domain {
                                    Text(row.address)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 8)
                            DomainBytesPair(upload: row.uploadBytes, download: row.downloadBytes)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 8)
                        Divider()
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: App ↔ website

    private var appWebsiteNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(L.t("domain.appWebsite.title"), systemImage: "questionmark.circle")
                .font(.headline)
            Text(L.t("domain.appWebsite.unavailable"))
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

/// Arrow + live rate, used in the live domain rows.
private struct DomainRatePair: View {
    let upload: Double
    let download: Double

    var body: some View {
        HStack(spacing: 6) {
            Label(ByteFormat.rate(upload), systemImage: "arrow.up")
                .foregroundStyle(.blue)
            Label(ByteFormat.rate(download), systemImage: "arrow.down")
                .foregroundStyle(.green)
        }
        .font(.caption)
        .monospacedDigit()
    }
}

/// Arrow + cumulative bytes, used in the history rows.
private struct DomainBytesPair: View {
    let upload: Double
    let download: Double

    var body: some View {
        HStack(spacing: 6) {
            Label(ByteFormat.string(upload), systemImage: "arrow.up")
                .foregroundStyle(.blue)
            Label(ByteFormat.string(download), systemImage: "arrow.down")
                .foregroundStyle(.green)
        }
        .font(.caption)
        .monospacedDigit()
    }
}
