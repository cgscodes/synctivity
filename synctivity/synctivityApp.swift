//
//  synctivityApp.swift
//  synctivity
//
//  Created by Cg Chukwuezi on 12/14/26.
//

import Foundation
import OSLog
import SwiftData
import SwiftUI

@main
struct synctivityApp: App {
    @State private var storage: Result<ModelContainer, Error>?

    var body: some Scene {
        WindowGroup {
            switch storage {
            case let .success(container):
                ContentView()
                    .modelContainer(container)
            case .failure:
                ContentUnavailableView {
                    Label("Local calendar unavailable", systemImage: "exclamationmark.circle")
                } description: {
                    Text("Synctivity couldn’t open its local calendar. Try again to reopen the existing store.")
                } actions: {
                    Button("Try Again") { openStore() }
                }
            case nil:
                ProgressView("Opening calendar")
                    .task {
                        if storage == nil { openStore() }
                    }
            }
        }
        #if os(macOS)
        .defaultSize(width: 1440, height: 900)
        #endif
    }

    private func openStore() {
        storage = Result {
            do {
                #if DEBUG
                let environment = ProcessInfo.processInfo.environment
                if environment["XCTestConfigurationFilePath"] != nil || environment["XCTestSessionIdentifier"] != nil {
                    return try LocalCalendarStore.makeContainer(inMemory: true)
                }
                #endif
                #if DEBUG && targetEnvironment(simulator)
                if let value = ProcessInfo.processInfo.environment["SYNCTIVITY_VERIFICATION_STORE"],
                   let id = UUID(uuidString: value) {
                    let url = FileManager.default.temporaryDirectory
                        .appending(path: "academic-\(id.uuidString).store")
                    return try LocalCalendarStore.makeContainer(url: url)
                }
                #endif
                return try LocalCalendarStore.makeContainer()
            } catch {
                let failure = error as NSError
                Logger(subsystem: "synctivity", category: "LocalCalendar")
                    .error("Store open failed (\(failure.domain, privacy: .private), \(failure.code))")
                throw error
            }
        }
    }
}
