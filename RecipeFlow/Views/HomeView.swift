//
//  HomeView.swift
//  RecipeFlow
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    /// Every recipe saved, those in Recently deleted too.
    @Query(sort: \Recipe.createdAt, order: .reverse) private var allRecipes: [Recipe]
    /// Whether Recently deleted, under the list of names, is unfolded.
    @State private var showsDeleted = false
    @State private var path: [Recipe] = []
    @State private var choosingThumbnail = false
    /// The recipe whose thumbnail is being changed, or nil when a picture makes a new recipe.
    @State private var thumbnailTarget: Recipe?
    /// The recipe whose small menu (Delete, Edit thumbnail) is open on its card.
    @State private var menuRecipe: Recipe?
    @State private var searching = false
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private let margin: CGFloat = 16
    private let gap: CGFloat = 12

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let side = (geometry.size.width - margin * 2 - gap) / 2
                VStack(alignment: .leading, spacing: 16) {
                    // The title and the search stay where they are; only the cards scroll.
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("My Recipes")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                // A tap on the heading is a tap on the page.
                                .allowsHitTesting(false)
                            Spacer()
                            searchButton
                        }
                        .padding(.horizontal, 4)

                        if searching { searchField }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, 16)
                    // A tap beside the buttons closes the search, or an open card menu.
                    .background(Color.clear.contentShape(Rectangle()).onTapGesture { tappedThePage() })

                    // The room the names or the cards have, so the empty part of it can be tapped to close the search.
                    GeometryReader { page in
                        if showsNameList {
                            // Search open with nothing typed yet: the names of the recipes, stacked, with no thumbnails.
                            // A list, so a name can be swiped to the left to show Delete.
                            List {
                                ForEach(shownRecipes) { recipe in
                                    SwipeToDeleteRow(
                                        onTap: { path.append(recipe) },
                                        onDelete: { recipe.moveToRecentlyDeleted() }
                                    ) {
                                        nameRow(for: recipe)
                                    }
                                    .modifier(PlainListRow(margin: margin))
                                }
                                if !deletedRecipes.isEmpty { recentlyDeleted }
                                // A list does not pass taps through, so its empty part is a last row that takes them.
                                Color.clear
                                    .frame(height: max(80, page.size.height - listHeight))
                                    .contentShape(Rectangle())
                                    .onTapGesture { tappedThePage() }
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                                    .listRowInsets(EdgeInsets())
                                    .accessibilityHidden(true)
                            }
                            .listStyle(.plain)
                            .scrollContentBackground(.hidden)
                        } else {
                            ScrollView {
                                VStack(spacing: 0) {
                                    // With no recipes the plus card is centered on the page instead, see below.
                                    if !recipes.isEmpty {
                                        LazyVGrid(columns: [GridItem(.fixed(side), spacing: gap), GridItem(.fixed(side))], spacing: gap) {
                                            ForEach(shownRecipes) { recipe in
                                                card(for: recipe).frame(height: side)
                                            }
                                            // Search results are only the recipes found, with no plus card.
                                            if !searching { addCard.frame(height: side) }
                                        }
                                        .padding(.horizontal, margin)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: page.size.height, alignment: .top)
                                // The gaps between the cards and the room below them.
                                .background(Color.clear.contentShape(Rectangle()).onTapGesture { tappedThePage() })
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .overlay {
                    if recipes.isEmpty, !searching {
                        // In the middle of the screen, the same size as a card in the grid.
                        addCard
                            .frame(width: side, height: side)
                            // The welcome sits above the plus, without moving it from the middle.
                            .overlay(alignment: .top) {
                                WelcomeView()
                                    .fixedSize()
                                    .alignmentGuide(.top) { $0[.bottom] + 20 }
                                    // Not part of the plus: a tap on it does nothing.
                                    .allowsHitTesting(false)
                            }
                            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                    }
                }
            }
            // The card menu sits above the whole screen. A tap anywhere else on the screen closes it.
            .overlayPreferenceValue(MenuCardKey.self) { anchor in
                if let anchor, let recipe = menuRecipe {
                    GeometryReader { screen in
                        let card = screen[anchor]
                        ZStack(alignment: .topLeading) {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { closeMenu() }
                            cardMenu(for: recipe)
                                .frame(width: min(card.width - 16, 190))
                                .position(x: card.maxX - min(card.width - 16, 190) / 2 - 8, y: card.maxY - 53)
                        }
                    }
                }
            }
            .background(Theme.background.ignoresSafeArea())
            // What has been in Recently deleted long enough goes for good, when the app is opened or come back to.
            .onAppear { Recipe.purgeExpired(from: context) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Recipe.purgeExpired(from: context) }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Recipe.self) { recipe in
                RecipeFlowView(recipe: recipe)
            }
        }
        .tint(Theme.ink)
        .photoSource(
            title: thumbnailTarget == nil ? "Add a thumbnail" : "Edit thumbnail",
            isChoosing: $choosingThumbnail,
            cropsLibraryPhotos: true,
            onImage: addOrReplaceThumbnail
        )
    }

    /// The search is open and nothing is typed: the recipes show as a list of names. Typing filters the cards.
    private var showsNameList: Bool {
        searching && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The recipes in use.
    private var recipes: [Recipe] {
        allRecipes.filter { $0.deletedAt == nil }
    }

    /// The recipes in Recently deleted, the latest deleted first.
    private var deletedRecipes: [Recipe] {
        allRecipes
            .filter { $0.deletedAt != nil }
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    /// About how tall the rows of the list of names are, to know how much empty room is left under them.
    private var listHeight: CGFloat {
        var height = CGFloat(shownRecipes.count) * 60
        if !deletedRecipes.isEmpty {
            height += 52
            if showsDeleted { height += CGFloat(deletedRecipes.count) * 60 + 36 }
        }
        return height
    }

    /// Under the names: the recipes deleted lately, folded away until its heading is tapped.
    @ViewBuilder private var recentlyDeleted: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { showsDeleted.toggle() }
            // The keyboard would cover what has just unfolded.
            searchFocused = false
        } label: {
            HStack(spacing: 6) {
                Text("Recently deleted (\(deletedRecipes.count))")
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .rotationEffect(.degrees(showsDeleted ? 90 : 0))
                Spacer()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.ink.opacity(0.65))
            .padding(.horizontal, 4)
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(showsDeleted ? "Shown" : "Hidden")
        .accessibilityIdentifier("recentlyDeletedHeader")
        .modifier(PlainListRow(margin: margin))

        if showsDeleted {
            ForEach(deletedRecipes) { recipe in
                SwipeToDeleteRow(
                    // It has to be restored before it can be opened.
                    onTap: {},
                    onDelete: { recipe.delete(from: context) },
                    deleteLabel: "Delete forever"
                ) {
                    deletedRow(for: recipe)
                } accessory: {
                    restoreButton(for: recipe)
                }
                .modifier(PlainListRow(margin: margin))
            }
            Text("Removed for good after \(Recipe.daysKept) days")
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink.opacity(0.55))
                .frame(maxWidth: .infinity)
                .modifier(PlainListRow(margin: margin))
        }
    }

    /// A deleted recipe: its name and when it was deleted, fainter than a recipe in use.
    private func deletedRow(for recipe: Recipe) -> some View {
        HStack(spacing: 6) {
            Text(recipe.displayTitle)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink.opacity(0.55))
                .lineLimit(1)
            Text("· " + recipe.deletedAgo())
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink.opacity(0.55))
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 0)
        }
        .padding(.leading, 16)
        // Room for the restore button.
        .padding(.trailing, 52)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.3)))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(recipe.displayTitle + ", deleted " + recipe.deletedAgo())
        .accessibilityIdentifier("deletedRow")
    }

    private func restoreButton(for recipe: Recipe) -> some View {
        Button {
            recipe.restoreFromRecentlyDeleted()
        } label: {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 52)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Restore")
        .accessibilityIdentifier("restoreButton")
    }

    /// Recipes whose title contains the search text. With nothing typed, every recipe shows.
    private var shownRecipes: [Recipe] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return recipes }
        return recipes.filter { $0.title.localizedCaseInsensitiveContains(text) }
    }

    /// A magnifying glass at the right end of the heading line; tapping it opens or closes the field.
    private var searchButton: some View {
        Button {
            if searching {
                closeSearch()
            } else {
                searching = true
                searchFocused = true
            }
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Search")
        .accessibilityIdentifier("searchButton")
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink.opacity(0.5))
            TextField("", text: $query, prompt: Text("Search recipes").foregroundStyle(Theme.ink.opacity(0.45)))
                .foregroundStyle(Theme.ink)
                .tint(Theme.ink)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("searchField")
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.ink.opacity(0.5))
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.field))
        .padding(.horizontal, 4)
    }

    /// The plus card: choose a picture, and it becomes a new recipe card.
    private var addCard: some View {
        Button {
            thumbnailTarget = nil
            choosingThumbnail = true
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(Theme.field)
                Image(systemName: "plus")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add")
        .accessibilityIdentifier("addRecipeButton")
    }

    /// A picture makes a new recipe card, or replaces the thumbnail of the card being edited.
    /// A picture that could not be opened changes nothing.
    private func addOrReplaceThumbnail(_ image: UIImage?) {
        let target = thumbnailTarget
        thumbnailTarget = nil
        guard let image, let data = Recipe.thumbnailData(from: image) else { return }
        if let target {
            target.thumbnail = data
        } else {
            let recipe = Recipe()
            context.insert(recipe)
            recipe.thumbnail = data
        }
    }

    private func card(for recipe: Recipe) -> some View {
        // Not a Button: a Button takes the touch as a tap even after a long hold, which opened the recipe
        // instead of the menu. A tap and a hold on a plain view are told apart properly.
        RecipeCard(recipe: recipe)
            // A tap opens the recipe and a hold opens the menu; a hold is never also a tap.
            .overlay(
                CardTouch(
                    onTap: {
                        // With a menu open, a tap only closes it.
                        if menuRecipe != nil { menuRecipe = nil } else { path.append(recipe) }
                    },
                    onHold: { menuRecipe = recipe }
                )
            )
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(recipe.displayTitle + ", " + summary(of: recipe))
            .accessibilityIdentifier("recipeRow")
            // Tells the screen where the card with the open menu is, so the menu can be drawn above everything.
            .anchorPreference(key: MenuCardKey.self, value: .bounds) { menuRecipe === recipe ? $0 : nil }
    }

    private func closeMenu() { menuRecipe = nil }

    private func closeSearch() {
        searching = false
        searchFocused = false
        query = ""
        showsDeleted = false
    }

    /// A tap on an empty part of the page: closes an open card menu, and the search.
    private func tappedThePage() {
        closeMenu()
        if searching { closeSearch() }
    }

    /// A recipe as just its name, for the search list.
    private func nameRow(for recipe: Recipe) -> some View {
        // Not a Button: a Button also takes a swipe on it as a tap, and opened the recipe. The row it sits in
        // (`SwipeToDeleteRow`) tells a tap from a swipe and opens the recipe on a tap.
        Text(recipe.displayTitle)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.field))
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(recipe.displayTitle + ", " + summary(of: recipe))
            .accessibilityIdentifier("recipeRow")
    }

    /// Delete and Edit thumbnail, in a small panel at the bottom right of the card.
    private func cardMenu(for recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            menuRow("Delete", systemImage: "trash", color: .red, id: "deleteRecipeButton") {
                menuRecipe = nil
                recipe.moveToRecentlyDeleted()
            }
            Divider()
            menuRow("Edit thumbnail", systemImage: "pencil", color: Theme.ink, id: "editThumbnailButton") {
                menuRecipe = nil
                thumbnailTarget = recipe
                choosingThumbnail = true
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private func menuRow(_ title: String, systemImage: String, color: Color, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: 15))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func summary(of recipe: Recipe) -> String {
        let ingredients = recipe.ingredients.filter { !$0.name.isEmpty || !$0.quantity.isEmpty }.count
        let steps = recipe.steps.count
        return "\(ingredients) ingredient\(ingredients == 1 ? "" : "s") · \(steps) step\(steps == 1 ? "" : "s")"
    }
}

/// A recipe's thumbnail. A recipe without one shows its title.
private struct RecipeCard: View {
    let recipe: Recipe

    var body: some View {
        Color.clear
            .overlay {
                if let image = recipe.thumbnailImage {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Theme.field.overlay {
                        Text(recipe.displayTitle)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                            .padding(12)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview("Empty") {
    HomeView()
        .modelContainer(PersistenceController.previewContainer(withSample: false))
}

#Preview("With recipes") {
    HomeView()
        .modelContainer(PersistenceController.previewContainer(withSample: true))
}

/// A row of the list of names, with none of the list's own background, line or margins.
private struct PlainListRow: ViewModifier {
    let margin: CGFloat

    func body(content: Content) -> some View {
        content
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: margin, bottom: 4, trailing: margin))
    }
}

/// Where the card with the open menu is on the screen.
private struct MenuCardKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// Catches a tap and a hold on a card. The tap waits to see whether the touch becomes a hold, so a hold is
/// not also a tap.
private struct CardTouch: UIViewRepresentable {
    var onTap: () -> Void
    var onHold: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.held(_:)))
        hold.minimumPressDuration = 0.4
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
        tap.require(toFail: hold)
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(tap)
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onHold = onHold
    }

    final class Coordinator: NSObject {
        var onTap: () -> Void = {}
        var onHold: () -> Void = {}

        @objc func tapped() { onTap() }

        @objc func held(_ recognizer: UILongPressGestureRecognizer) {
            if recognizer.state == .began { onHold() }
        }
    }
}
