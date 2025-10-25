//
//  PushUp30App.swift
//  PushUp30
//
//  Created by gray on 25/10/2025.
//

import SwiftUI

@main
struct PushUp30App: App {
    @StateObject private var store = ChallengeStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
