//
//  RecipeFlowApp.swift
//  RecipeFlow
//
//  Created by Kate Kang on 10/24/26.
//

import SwiftUI
import SwiftData

@main
struct RecipeFlowApp: App {
    private let container: ModelContainer
    init() {
        // UI tests pass -inMemoryStore so every run starts with no saved recipes.
        let inMemory = CommandLine.arguments.contains("-inMemoryStore")
        container = try! ModelContainer(
            for: Recipe.self, Ingredient.self, Step.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
        )
        // UI tests can start with many recipes, with -seedRecipes and a number, to see a list that has to scroll.
        let arguments = CommandLine.arguments
        if inMemory, let flag = arguments.firstIndex(of: "-seedRecipes"), flag + 1 < arguments.count,
           let count = Int(arguments[flag + 1]) {
            for number in 1...max(1, count) {
                container.mainContext.insert(Recipe(title: "Recipe \(number)", createdAt: Date(timeIntervalSinceNow: -Double(number))))
            }
        }
        #if DEBUG
        // Sample recipes with drawn pictures, for taking the App Store screenshots in the Simulator.
        if inMemory, arguments.contains("-seedShowcase") { Showcase.seed(into: container.mainContext) }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}

/// The recipes, with the opening screen over them at first.
private struct RootView: View {
    /// It is kept here, so the splash shows when the app starts fresh and not on coming back to it.
    @State private var showsSplash = RootView.startsWithSplash

    /// UI tests (with -inMemoryStore) go straight to the recipes, unless they ask for it with -showSplash.
    private static var startsWithSplash: Bool {
        CommandLine.arguments.contains("-showSplash") || !CommandLine.arguments.contains("-inMemoryStore")
    }

    var body: some View {
        ZStack {
            HomeView()
            if showsSplash {
                // Once the drawing has gone, its plain page fades to show the recipes.
                SplashView { withAnimation(.easeInOut(duration: 0.55)) { showsSplash = false } }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }
}
