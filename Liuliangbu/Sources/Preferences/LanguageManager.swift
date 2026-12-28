//
//  LanguageManager.swift
//  流量簿 / Liuliangbu
//
//  Language handling for the whole app.
//
//  Two jobs live here:
//   1. `L.t(_:)` — looks a localized string up in the bundle that belongs to the
//      language the user picked. When the app follows the system we return the
//      main bundle's lookup, so macOS's own language preference decides.
//   2. `LanguageManager` — the observable preference the Settings window edits.
//      It is stored in UserDefaults, on this device only.
//
//  Threading note: the object is created and mutated only from the main actor
//  (SwiftUI views and the Settings picker). It is deliberately not marked
//  `@MainActor` so the shared instance can be used as a SwiftUI initial value.
//

import Foundation
import Observation
import SwiftUI

// MARK: - Localized string lookup

/// Translation helper. Every user-visible string in the app goes through this.
enum L {
    /// Looks a string up in the app bundle, honouring the user's choice.
    ///
    /// Keys are the ones in `Localizable.strings` (en / zh-Hans / zh-Hant).
    /// - Parameters:
    ///   - key: the localization key, e.g. "overview.title".
    ///   - fallback: value used when the key is missing everywhere.
    static func t(_ key: String, fallback: String? = nil) -> String {
        let value = LanguageManager.shared.bundle.localizedString(forKey: key, value: nil, table: "Localizable")
        if value == key, let fallback {
            return fallback
        }
        // NSLocalizedString returns the key itself when nothing was found.
        return value
    }
}

// MARK: - Language choice

/// What the user picked in Settings → Language.
/// `system` follows macOS; the other three force a language for this app only.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case english = "en"

    var id: String { rawValue }

    /// Localized label shown in the Settings picker.
    var localizedName: String {
        switch self {
        case .system: return L.t("language.system")
        case .simplifiedChinese: return L.t("language.zhHans")
        case .traditionalChinese: return L.t("language.zhHant")
        case .english: return L.t("language.en")
        }
    }

    /// The .lproj folder to load, or nil to let the system decide.
    var bundleCode: String? {
        switch self {
        case .system: return nil
        case .simplifiedChinese, .traditionalChinese, .english: return rawValue
        }
    }
}

// MARK: - Language manager

/// Observable preference shared by the menu bar, the overview and settings.
@Observable
final class LanguageManager {
    /// Single shared instance; the app is small enough that this keeps the
    /// SwiftUI plumbing simple.
    static let shared = LanguageManager()

    private static let defaultsKey = "liuliangbu.language"

    /// Backing storage for `choice`, so that changing it can also reload the
    /// bundle. Observation tracks reads of this stored property.
    private var storedChoice: AppLanguage

    /// The current choice. Setting it persists the value and re-resolves the
    /// localization bundle used by `L.t`.
    var choice: AppLanguage {
        get { storedChoice }
        set {
            guard newValue != storedChoice else { return }
            storedChoice = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: Self.defaultsKey)
            reloadBundle()
        }
    }

    /// The bundle `L.t` reads from. `Bundle.main` when following the system.
    private(set) var bundle: Bundle = .main

    private init() {
        let stored = UserDefaults.standard.string(forKey: Self.defaultsKey) ?? ""
        self.storedChoice = AppLanguage(rawValue: stored) ?? .system
        reloadBundle()
    }

    /// Picks the right .lproj bundle for the current choice.
    private func reloadBundle() {
        guard let code = storedChoice.bundleCode else {
            // Follow the system: the main bundle already honours the user's
            // macOS language list.
            bundle = .main
            return
        }
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let localized = Bundle(path: path) {
            bundle = localized
        } else {
            // The language folder is missing from the build: fall back to the
            // system lookup rather than showing raw keys.
            bundle = .main
        }
    }
}

// MARK: - SwiftUI helpers

/// Applies the language choice to a view subtree and makes the subtree redraw
/// when the choice changes, because it observes the shared manager.
struct LocalizedRootModifier: ViewModifier {
    @State private var manager = LanguageManager.shared

    func body(content: Content) -> some View {
        content
            .environment(manager)
            .environment(\.locale, manager.choice == .system
                         ? Locale.current
                         : Locale(identifier: manager.choice.rawValue))
    }
}

extension View {
    /// Wrap a root view so it reacts to language changes.
    func localizedRoot() -> some View {
        modifier(LocalizedRootModifier())
    }
}
