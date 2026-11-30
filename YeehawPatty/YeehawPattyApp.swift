//
//  YeehawPattyApp.swift
//  Yeehaw Patty — Cowgirl vs. Cheeseburger
//
//  App entry point. Replace the YeehawPattyApp.swift Xcode generated with this file.
//

import SwiftUI
import UIKit

@main
struct YeehawPattyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            GameView()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}

/// Locks the game to portrait (one-handed thumb play).
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        .portrait
    }
}
