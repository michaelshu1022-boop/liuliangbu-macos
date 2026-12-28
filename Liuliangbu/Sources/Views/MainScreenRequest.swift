//
//  MainScreenRequest.swift
//  流量簿 / Liuliangbu
//
//  Lets the menu bar dropdown ask the main window to switch to a screen
//  (Overview or Domains). `openWindow(id:)` can only open the window; this
//  carries which screen to show across that call.
//

import Foundation
import Observation

@Observable
final class MainScreenRequest {
    /// The app has one main window, so one shared request is enough.
    static let shared = MainScreenRequest()

    /// The screen the window should be showing.
    var screen: MainScreen = .overview

    private init() {}
}
