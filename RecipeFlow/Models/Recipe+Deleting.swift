//
//  Recipe+Deleting.swift
//  RecipeFlow
//

import Foundation
import SwiftData

/// Deleting a recipe only moves it to Recently deleted, where it can be brought back. It is removed for good after
/// `daysKept` days, or when it is deleted again from there.
extension Recipe {
    static let daysKept = 30

    func moveToRecentlyDeleted(at date: Date = .now) {
        deletedAt = date
    }

    func restoreFromRecentlyDeleted() {
        deletedAt = nil
    }

    /// Whether it has been in Recently deleted for as long as it is kept there.
    func isExpired(at now: Date = .now) -> Bool {
        guard let deletedAt else { return false }
        return now.timeIntervalSince(deletedAt) >= TimeInterval(Recipe.daysKept * 24 * 60 * 60)
    }

    /// "today", "yesterday" or "5 days ago", by the calendar day it was deleted on.
    func deletedAgo(at now: Date = .now, calendar: Calendar = .current) -> String {
        guard let deletedAt else { return "" }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: deletedAt), to: calendar.startOfDay(for: now)
        ).day ?? 0
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        default: return "\(days) days ago"
        }
    }

    /// Removes for good every recipe that has been in Recently deleted long enough.
    static func purgeExpired(from context: ModelContext, now: Date = .now) {
        guard let all = try? context.fetch(FetchDescriptor<Recipe>()) else { return }
        for recipe in all where recipe.isExpired(at: now) {
            recipe.delete(from: context)
        }
    }
}
