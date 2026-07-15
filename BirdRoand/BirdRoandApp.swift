//
//  BirdRoandApp.swift
//  BirdRoand
//
//  App entry point. Owns the AppStore, injects it as an environment object,
//  and applies the persisted theme to the whole window.
//

import SwiftUI

@main
struct BirdRoandApp: App {
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegateApp
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            SplashView()
                .environmentObject(store)
        }
    }
}
