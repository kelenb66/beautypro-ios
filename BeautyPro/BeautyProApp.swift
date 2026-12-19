//
//  BeautyProApp.swift
//  可乐美化包 Pro
//
//  by可乐
//

import SwiftUI

@main
struct BeautyProApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
        }
    }
}
