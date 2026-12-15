//
//  synctivityApp.swift
//  synctivity
//
//  Created by Cg Chukwuezi on 12/14/26.
//

import SwiftUI

@main
struct synctivityApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .defaultSize(width: 1440, height: 900)
        #endif
    }
}
