//
//  Ai_Photo_Creator_GridApp.swift
//  Ai Photo Creator Grid
//
//  Created by Erdi Elmas on 25/07/2026.
//

import SwiftUI
import CoreData

@main
struct Ai_Photo_Creator_GridApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
                .onAppear {
                    HapticEngine.prepare()
                    AdMobManager.shared.initializeSDK()
                    Task {
                        await SupabaseManager.shared.fetchCatalogData()
                    }
                }
        }
    }
}
