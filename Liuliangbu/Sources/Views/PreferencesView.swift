//
//  PreferencesView.swift
//  流量簿 / Liuliangbu
//
//  The Settings window. Milestone 1 gives it one job: choosing the language.
//

import SwiftUI

struct PreferencesView: View {
    /// Changing this persists the choice and swaps the string bundle.
    @Bindable private var language = LanguageManager.shared

    var body: some View {
        Group {
            content
        }
        .id(language.choice)
    }

    @ViewBuilder
    private var content: some View {
        Form {
            Section {
                Picker(L.t("settings.language"), selection: $language.choice) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.localizedName).tag(lang)
                    }
                }
                .pickerStyle(.radioGroup)
            } header: {
                Text(L.t("settings.language"))
            } footer: {
                Text(L.t("settings.language.footer"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text(L.t("settings.privacySummary"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text(L.t("settings.privacy"))
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .padding(.vertical, 8)
    }
}
