//
//  RecipeFlowView.swift
//  RecipeFlow
//

import SwiftUI
import SwiftData

/// A recipe. A new recipe opens here with just a title and one plus button. The plus drops down
/// Ingredients, Steps, Notes and Source link; each is added from its own photo and then shows in its
/// place, above the plus. A card is edited in place by tapping it, with no edit icon.
struct RecipeFlowView: View {
    var recipe: Recipe

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// What has the keyboard.
    private enum Field: Hashable {
        case title
    }
    @FocusState private var focus: Field?

    /// The title as it is being typed. It is saved to the recipe when editing ends.
    @State private var titleDraft: String

    /// The card being edited, its text, and the text it started with.
    @State private var editing: RecipeSection?
    @State private var draft = ""
    @State private var draftStart = ""
    /// How parts of the draft look (bold, colour, ...), and how they looked when editing began.
    @State private var draftRuns: [FormatRun] = []
    @State private var draftRunsStart: [FormatRun] = []
    /// The card being edited has the keyboard.
    @State private var sectionFocused = false
    @StateObject private var richText = RichTextController()
    /// The scan button asks the camera to open, to read text into the card being edited.
    @State private var scanRequest = false
    /// "Add from library" in the dots' menu was tapped.
    @State private var libraryRequest = false

    /// The card a photo is being added to, and a problem reading it.
    @State private var photoTarget: RecipeSection?
    @State private var choosingPhoto = false
    /// The photo choices, the camera, the library or the crop screen are on screen. The card being edited waits
    /// for them: it is not saved when the keyboard goes.
    @State private var photoBusy = false
    @State private var photoProblem: (section: RecipeSection, text: String)?

    @State private var showLinkEditor = false
    /// The sheet of the four sections. A recipe with nothing in it has it up as its first screen.
    @State private var showSectionSheet = false
    /// The sheet was put away without a choice, so the plus is there to bring it back.
    @State private var sectionSheetDismissed = false
    /// Where the title's box is on the screen, so a tap outside it can tell it is outside.
    @State private var titleFrame = CGRect.zero
    /// The next change of the draft was made here, not typed.
    @State private var ignoreNextDraftChange = false
    /// Earlier states of the card being edited, newest last, for the undo button.
    private struct UndoStep { var text: String; var runs: [FormatRun] }
    @State private var undoStack: [UndoStep] = []
    @State private var lastUndoRecord = Date.distantPast
    /// The menu under the three dots is open.
    @State private var showMoreMenu = false

    init(recipe: Recipe) {
        self.recipe = recipe
        _titleDraft = State(initialValue: recipe.title)
    }

    var body: some View {
        VStack(spacing: 0) {
            // The title stays where it is while the sections scroll below it. It is 6 points higher than the
            // page used to have it, clear of the buttons above, with the sections where they were.
            titleField
                .background(
                    GeometryReader { box in
                        Color.clear
                            .onAppear { titleFrame = box.frame(in: .global) }
                            .onChange(of: box.frame(in: .global)) { _, frame in titleFrame = frame }
                    }
                )
                .padding(.horizontal, 16)
                .padding(.top, 46)
                .padding(.bottom, 2)
                // Tapping beside the title, outside every section, saves the card being edited.
                .background(Color.clear.contentShape(Rectangle()).onTapGesture { closeKeyboard() })
            sectionsScroll
        }
        .background(Theme.background.ignoresSafeArea())
        // While the title is typed into, a tap anywhere but on its box saves it, wherever the tap lands.
        .background(TapOutsideSaves(isActive: focus == .title, inside: titleFrame) { closeKeyboard() })
        // The top bar is drawn here, above the page, so the title can sit up beside it without a bar over it.
        .overlay(alignment: .top) { topBar }
        // The dots menu is drawn here, as wide as its words need. A tap anywhere else closes it.
        .overlayPreferenceValue(SaveAnchorKey.self) { anchor in
            if showMoreMenu, editing != nil, let anchor { moreMenu(at: anchor) }
        }
        .onChange(of: editing) { showMoreMenu = false }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .background(SwipeBackEnabler())
        // The link button above the keyboard opens the source link screen, like Source link in the plus menu.
        .onAppear { richText.openLink = { showLinkEditor = true } }
        .onChange(of: focus) { old, new in
            if old == .title, new != .title { saveTitle() }
            // The keyboard would cover the sheet.
            if new != nil, showSectionSheet { closeSectionSheet() }
        }
        .overlay {
            ZStack(alignment: .bottom) {
                if showSectionSheet {
                    // Behind the sheet, a tap puts it away. A recipe with nothing in it has the sheet up as its first
                    // screen, so its page behind stays in use.
                    if !isEmpty {
                        Color.black.opacity(0.18)
                            .ignoresSafeArea()
                            .onTapGesture { closeSectionSheet() }
                            .transition(.opacity)
                            .accessibilityHidden(true)
                    }
                    SectionSheet(choose: chooseFromSectionSheet, close: closeSectionSheet)
                        .transition(.move(edge: .bottom))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(showSectionSheet)
            .animation(.easeOut(duration: 0.28), value: showSectionSheet)
        }
        .onAppear { showSectionSheetIfEmpty() }
        .onChange(of: isEmpty) { _, empty in
            if empty { showSectionSheetIfEmpty() }
        }
        .onDisappear {
            saveTitle()
            finishEditing()
        }
        .photoTextSource(
            title: "Add \(photoTarget?.noun ?? "")",
            isChoosing: $choosingPhoto, scan: $scanRequest, library: $libraryRequest,
            onBusyChange: { busy in
                photoBusy = busy
                if !busy { returnToEditing() }
            }
        ) { outcome in
            handlePhoto(fakeText(for: photoTarget) ?? outcome)
        }
        .sourceLinkPopUp(
            isPresented: $showLinkEditor,
            current: recipe.sourceURL,
            onSave: { recipe.sourceURL = $0 },
            onRemove: { recipe.sourceURL = nil }
        )
    }

    /// Back, on the left. Undo, more and save are above the section being edited, see `editingButtons`.
    private var topBar: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color(red: 0.98, green: 0.97, blue: 0.73)))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            .accessibilityIdentifier("backButton")

            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }

    /// The dots' menu, drawn over the whole page. Its top is level with the top of the check button, and it ends just
    /// before it.
    private func moreMenu(at anchor: Anchor<CGRect>) -> some View {
        GeometryReader { screen in
            let check = screen[anchor]
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { showMoreMenu = false }
                morePanel
                    .padding(.top, check.minY)
                    .padding(.trailing, screen.size.width - check.minX + 12)
            }
            .frame(width: screen.size.width, height: screen.size.height, alignment: .topTrailing)
        }
    }

    private var morePanel: some View {
            MorePanel(
                scan: {
                    showMoreMenu = false
                    // Reads text from a photo into the card being edited, like "Take photo" when adding a section.
                    guard let editing else { return }
                    photoTarget = editing
                    scanRequest = true
                },
                addFromLibrary: {
                    showMoreMenu = false
                    // The same, with a photo that is already in the library.
                    guard let editing else { return }
                    photoTarget = editing
                    libraryRequest = true
                },
                delete: {
                    showMoreMenu = false
                    deleteSection()
                }
            )
    }

    private var sectionsScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Only the sections that have something show, always in this order.
                    if shows(.ingredients) {
                        editableSection(.ingredients, "Ingredients") {
                            ingredients(recipe.sortedIngredients)
                        }
                    }
                    if shows(.steps) {
                        editableSection(.steps, "Steps") {
                            steps(recipe.sortedSteps)
                        }
                    }
                    if shows(.notes) {
                        editableSection(.notes, "Notes") {
                            notes(recipe.note)
                        }
                    }
                    if hasSourceLink {
                        plainSection("Source link") { sourceLink }
                    }

                    // The one add button stays below the last section. A recipe with nothing in it has the sections
                    // sheet up instead, until it is put away. The button is away while the keyboard is up, so
                    // Scan text is then the way to add a photo's text.
                    if editing == nil, focus == nil, !isEmpty || sectionSheetDismissed {
                        addSectionButton
                    }
                    if let photoProblem {
                        Text(photoProblem.text)
                            .font(.footnote)
                            .foregroundStyle(Theme.ink.opacity(0.7))
                            .allowsHitTesting(false)
                    }
                }
                // At least a page tall, so the empty part of a short page can be tapped to close the keyboard.
                .frame(minHeight: UIScreen.main.bounds.height * 0.8, alignment: .top)
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .padding(.bottom, 16)
                // After the margins, so a tap in them counts too.
                .background(Color.clear.contentShape(Rectangle()).onTapGesture { closeKeyboard() })
            }
            .scrollDismissesKeyboard(.interactively)
            // A short page still drags, so dragging down closes the keyboard.
            .scrollBounceBehavior(.always, axes: .vertical)
            .onChange(of: draft) { _, _ in
                DispatchQueue.main.async { keepCursorInView(proxy) }
            }
            .onChange(of: editing) { _, new in
                // The cursor starts where it was put, at the end of the text unless a row was tapped.
                if new != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { keepCursorInView(proxy) } }
            }
        }
    }

    // MARK: Title

    /// The title is the text field itself, so tapping it edits it and there is no edit icon.
    /// An empty title shows "Add Title" faded, as a hint that it can be typed over.
    private var titleField: some View {
        TextField(
            "",
            text: $titleDraft,
            prompt: Text("Add Title").foregroundStyle(Theme.ink.opacity(0.45)),
            axis: .vertical
        )
        .font(.system(size: 30, weight: .bold))
        .multilineTextAlignment(.center)
        // Room above and below the letters, so Korean letters with tails are not cut off at the bottom.
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 52)
        .foregroundStyle(Theme.ink)
        .tint(Theme.ink)
        .submitLabel(.done)
        .focused($focus, equals: .title)
        .contentShape(Rectangle())
        .onTapGesture {
            // The room around the letters, and an empty field beside its hint, take taps too.
            focus = .title
        }
        .accessibilityIdentifier("recipeTitle")
        .onChange(of: titleDraft) { _, new in
            // A long title wraps, so Return ends editing instead of adding a line.
            if new.contains("\n") {
                titleDraft = new.replacingOccurrences(of: "\n", with: "")
                focus = nil
            }
        }
    }

    /// Closes whatever has the keyboard. A card being edited is saved as its keyboard goes.
    private func closeKeyboard() {
        focus = nil
        sectionFocused = false
    }

    private func saveTitle() {
        let trimmed = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        titleDraft = trimmed
        if recipe.title != trimmed { recipe.title = trimmed }
    }

    // MARK: Sections

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 24, weight: .bold))
            .foregroundStyle(Theme.ink)
            // A tap on a heading goes to the page behind it, which saves the card being edited.
            .allowsHitTesting(false)
    }

    /// A section with no buttons of its own.
    private func plainSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            heading(title)
            content()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(title.lowercased() + "Section")
    }

    /// Undo (once something was typed or pasted), more and save, for the card being edited.
    private var editingButtons: some View {
        // Placed so the dots look centred between the undo arrow and the check circle: the circle fills its
        // square, but the arrow and the dots leave room around them in theirs.
        HStack(spacing: 6) {
            HStack(spacing: 0) {
                if !undoStack.isEmpty { UndoButton(action: undo) }
                MoreButton { showMoreMenu.toggle() }
            }
            // The dots' menu opens in their place, so they (and undo, under it) are not seen through it.
            // They keep their room, so nothing moves.
            .opacity(showMoreMenu ? 0 : 1)
            .padding(.trailing, 6)
            SaveButton { closeKeyboard() }
                .anchorPreference(key: SaveAnchorKey.self, value: .bounds) { $0 }
        }
        // One pill behind all three, in the pale yellow of the back button, that the page shows through.
        .padding(.horizontal, 4)
        .background(Capsule().fill(Color(red: 0.98, green: 0.97, blue: 0.73).opacity(0.65)))
    }

    /// A card that is edited by tapping it. Its heading has a plus for adding more by photo.
    private func editableSection<Content: View>(
        _ section: RecipeSection,
        _ title: String,
        @ViewBuilder display: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // While the card is edited, undo, the dots and the check are at the end of its heading. They are drawn
            // over the row, so the page does not move when they come.
            HStack(spacing: 0) {
                heading(title)
                Spacer(minLength: 0)
            }
            .overlay(alignment: .trailing) {
                if editing == section { editingButtons }
            }

            if editing == section {
                editor(for: section)
            } else {
                display()
                    .contentShape(Rectangle())
                    .onTapGesture { beginEditing(section) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(title.lowercased() + "Section")
    }

    private func shows(_ section: RecipeSection) -> Bool {
        if editing == section { return true }
        switch section {
        case .ingredients: return !recipe.ingredients.isEmpty
        case .steps: return !recipe.steps.isEmpty
        case .notes: return !recipe.note.isEmpty
        }
    }

    private var hasSourceLink: Bool {
        recipe.sourceURL.flatMap(SourceLink.url(from:)) != nil
    }

    /// No section has anything in it yet.
    private var isEmpty: Bool {
        !shows(.ingredients) && !shows(.steps) && !shows(.notes) && !hasSourceLink
    }

    /// Adds a section: it opens empty at once, ready to type or paste into, with the photo choices over it.
    /// Cancelling them leaves it as it is. The source link opens its own pop-up.
    private func addSection(_ section: RecipeSection) {
        photoTarget = section
        beginEditing(section)
        choosingPhoto = true
    }

    /// The only add button: a plus that brings up the sheet of the four sections.
    private var addSectionButton: some View {
        Button { showSectionSheet = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a section")
        .accessibilityIdentifier("addSectionButton")
    }

    /// The sheet was put away without a choice, so the plus is there to bring it back.
    private func closeSectionSheet() {
        showSectionSheet = false
        sectionSheetDismissed = true
    }

    private func chooseFromSectionSheet(_ choice: SectionChoice) {
        showSectionSheet = false
        switch choice {
        case .text(let section): addSection(section)
        case .sourceLink: showLinkEditor = true
        }
    }

    /// A recipe with nothing in it opens with the sheet up, a moment after the page has arrived.
    private func showSectionSheetIfEmpty() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            guard isEmpty, editing == nil, focus == nil, !showSectionSheet, !choosingPhoto, !showLinkEditor else { return }
            sectionSheetDismissed = false
            showSectionSheet = true
        }
    }

    /// For UI tests: the text a photo of this section "contains", from the launch arguments.
    private func fakeText(for section: RecipeSection?) -> PhotoText.Outcome? {
        guard let section,
              let text = UserDefaults.standard.string(forKey: "fakePhotoText.\(section.noun)") else { return nil }
        // Launch arguments cannot carry line breaks, so a test writes them as ⏎.
        return .text(text.replacingOccurrences(of: "⏎", with: "\n"))
    }

    /// The card while it is being edited: its text as a field, and what saving it would do.
    private func editor(for section: RecipeSection) -> some View {
        return VStack(alignment: .leading, spacing: 8) {
            RichTextEditor(
                identifier: "\(section.noun)Editor",
                text: draft,
                runs: draftRuns,
                isFocused: sectionFocused,
                controller: richText,
                onEdit: { text, runs in editorChanged(text, runs) },
                onFocus: { focused in
                    sectionFocused = focused
                    // The keyboard left the card being edited, so save it.
                    if !focused, editing == section, !photoBusy { finishEditing() }
                }
            )
            .overlay(alignment: .topLeading) {
                if draft.isEmpty {
                    Text(section.typingHint)
                        .foregroundStyle(Theme.ink.opacity(0.45))
                        .padding(16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
            .onChange(of: draft) { old, new in
                if section == .steps { startNextStepOnReturn(old: old, new: new) }
            }
        }
        .id(editorID(section))
    }

    private func editorID(_ section: RecipeSection) -> String { "editor-\(section.rawValue)" }

    /// Scrolls so the line being edited is on screen, instead of always the bottom of the card. The cursor's
    /// place in the card is put at the same place in the window, so the card's top stays on screen for a line
    /// near the top, and its bottom for a line near the bottom.
    private func keepCursorInView(_ proxy: ScrollViewProxy) {
        guard let section = editing else { return }
        let fraction = richText.caretFraction() ?? 1
        proxy.scrollTo(editorID(section), anchor: UnitPoint(x: 0.5, y: fraction))
    }

    /// Return in the steps starts the next step where the cursor is, and numbers the steps again.
    private func startNextStepOnReturn(old: String, new: String) {
        if ignoreNextDraftChange {
            ignoreNextDraftChange = false
            return
        }
        guard editing == .steps, let result = StepEditing.splitAtReturn(old: old, new: new), result.text != new else { return }
        ignoreNextDraftChange = true
        // The look of the letters stays with them; the cursor goes in front of the new step's text.
        draftRuns = TextFormat.map(draftRuns, from: new, to: result.text)
        draft = result.text
        richText.requestSelection(String(result.text.prefix(result.caret)).utf16.count)
    }

    // MARK: Changing the text

    /// The text or its look was changed by typing or by a button. Typing in quick succession is one undo step.
    private func editorChanged(_ text: String, _ runs: [FormatRun]) {
        guard text != draft || runs != draftRuns else { return }
        // Typing or pasting is the answer to the photo choices: they go.
        if choosingPhoto, text != draft { choosingPhoto = false }
        recordUndoStep(text: draft, runs: draftRuns, becoming: text)
        if editing == .steps, let numbered = StepEditing.numberingPaste(old: draft, new: text) {
            // Pasted lines are numbered as they arrive.
            draftRuns = TextFormat.map(runs, from: text, to: numbered)
            draft = numbered
            richText.requestSelection(numbered.utf16.count)
        } else {
            draft = text
            draftRuns = runs
        }
    }

    /// Changes the text from here, as a photo does. The look of the letters that stay is kept.
    private func replaceDraft(with text: String, caretAtEnd: Bool = false) {
        recordUndoStep(text: draft, runs: draftRuns, becoming: text)
        draftRuns = TextFormat.map(draftRuns, from: draft, to: text)
        draft = text
        if caretAtEnd { richText.requestSelection(text.utf16.count) }
    }

    // MARK: Undo

    private func recordUndoStep(text: String, runs: [FormatRun], becoming new: String) {
        guard editing != nil else { return }
        let typingOn = text != new && Date().timeIntervalSince(lastUndoRecord) < 1 && abs(new.count - text.count) <= 1
        lastUndoRecord = Date()
        if typingOn, !undoStack.isEmpty { return }
        undoStack.append(UndoStep(text: text, runs: runs))
    }

    private func undo() {
        guard let step = undoStack.popLast() else { return }
        // Only the steps card looks at line breaks, and only when the text changes.
        ignoreNextDraftChange = editing == .steps && step.text != draft
        draft = step.text
        draftRuns = step.runs
        lastUndoRecord = .distantPast
    }

    // MARK: Editing in place

    private func currentText(of section: RecipeSection) -> String {
        switch section {
        case .ingredients: recipe.ingredientsText
        case .steps: recipe.stepsText
        case .notes: recipe.note
        }
    }

    /// Starts editing a card. With a `line`, the cursor goes to the end of that line of the card's text;
    /// otherwise it is at the end of the text.
    private func beginEditing(_ section: RecipeSection, line: Int? = nil) {
        if editing != section {
            finishEditing()
            editing = section
            draft = currentText(of: section)
            draftStart = draft
            draftRuns = recipe.formatRuns(for: section, matching: draft)
            draftRunsStart = draftRuns
            undoStack = []
            let lines = draft.components(separatedBy: "\n")
            if let line {
                let end = lines.prefix(min(line, lines.count - 1) + 1).reduce(0) { $0 + $1.utf16.count + 1 } - 1
                richText.requestSelection(max(0, min(end, draft.utf16.count)))
            } else {
                richText.requestSelection(draft.utf16.count)
            }
        }
        photoProblem = nil
        requestFocus(section)
    }

    private func requestFocus(_ section: RecipeSection) {
        focus = nil
        sectionFocused = true
    }

    /// Saves the card being edited. A blank card empties the section. Ingredients and notes are saved
    /// as written. Steps are saved at their numbers, or a step for each line when there are none.
    private func finishEditing() {
        guard let section = editing else { return }

        let isBlank = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let changed = draftStart != draft
        let restyled = draftRunsStart != draftRuns

        if isBlank {
            if changed { apply(draft, to: section) }
            recipe.setFormat([], text: "", for: section)
        } else if changed || restyled {
            if changed { apply(draft, to: section) }
            // The saved text can differ a little from the typed text (numbers, spaces), so the look is carried over.
            let saved = currentText(of: section)
            recipe.setFormat(TextFormat.map(draftRuns, from: draft, to: saved), text: saved, for: section)
        }
        editing = nil
        sectionFocused = false
        draft = ""
        draftStart = ""
        draftRuns = []
        draftRunsStart = []
        undoStack = []
    }

    private func apply(_ text: String, to section: RecipeSection) {
        switch section {
        case .ingredients: recipe.replaceIngredients(withLines: SectionText.lines(text), in: context)
        case .steps: recipe.replaceSteps(with: StepParser.parse(text), in: context)
        case .notes: recipe.note = SectionText.lines(text).joined(separator: "\n")
        }
    }

    /// Deletes the whole section being edited: its text and its look, and the section goes from the page.
    private func deleteSection() {
        guard let section = editing else { return }
        switch section {
        case .ingredients: recipe.replaceIngredients(withLines: [], in: context)
        case .steps: recipe.replaceSteps(with: [], in: context)
        case .notes: recipe.note = ""
        }
        recipe.setFormat([], text: "", for: section)
        editing = nil
        sectionFocused = false
        draft = ""
        draftStart = ""
        draftRuns = []
        draftRunsStart = []
        undoStack = []
        photoProblem = nil
        focus = nil
    }

    /// The photo choices, the camera or the library went away without a photo, so the keyboard comes back to the
    /// card that was waiting. A moment later, so a step from one screen to the next is not taken for the end.
    private func returnToEditing() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !photoBusy, let editing else { return }
            if !sectionFocused { requestFocus(editing) }
            // The card may never have had the keyboard, if the choices came up before it could take it: ask the
            // text itself, since the page only asks for a keyboard when its own state changes.
            if let text = richText.textView, text.window != nil, !text.isFirstResponder { text.becomeFirstResponder() }
        }
    }

    /// A photo's text is added after what the card already holds, and shown for the user to check.
    /// It is saved like typed text.
    private func handlePhoto(_ outcome: PhotoText.Outcome) {
        guard let target = photoTarget else { return }
        switch outcome {
        case .text(let text):
            if editing != target {
                beginEditing(target)
            } else {
                requestFocus(target)
            }
            replaceDraft(
                with: target == .steps ? SectionText.appendingSteps(text, to: draft) : SectionText.appending(text, to: draft),
                caretAtEnd: true
            )
        case .problem(let message):
            photoProblem = (target, message)
        }
    }

    // MARK: Formatted text

    /// One line of a saved card, with its bold, slanted, underlined and coloured letters. `prefix` is what the
    /// card's text has in front of the line's own text (a step's number). A card that was changed after it was
    /// formatted shows plain.
    private func formattedText(_ section: RecipeSection, line: Int, prefix: String = "", plain: String) -> Text {
        // A blank line still takes up a line's height.
        guard !plain.isEmpty else { return Text(" ") }
        let full = currentText(of: section)
        let runs = recipe.formatRuns(for: section, matching: full)
        guard !runs.isEmpty else { return Text(plain) }
        let lines = full.components(separatedBy: "\n")
        guard line < lines.count else { return Text(plain) }
        let start = lines.prefix(line).reduce(0) { $0 + $1.utf16.count + 1 } + prefix.utf16.count
        let range = NSRange(location: start, length: plain.utf16.count)
        let styles = TextFormat.styles(from: runs, count: full.utf16.count)
        return Text(TextFormat.attributed(full, styles: styles, in: range))
    }

    // MARK: Ingredients

    @ViewBuilder
    private func ingredients(_ items: [Ingredient]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                formattedText(.ingredients, line: index, plain: Recipe.line(for: item))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { beginEditing(.ingredients, line: index) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
    }

    // MARK: Steps

    @ViewBuilder
    private func steps(_ items: [Step]) -> some View {
        // One card for every step, like the ingredients card above it.
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.ink))

                    VStack(alignment: .leading, spacing: 4) {
                        // A step is one paragraph. Steps saved by an older version also have a detail line.
                        formattedText(.steps, line: index, prefix: "\(index + 1). ", plain: step.title)
                            .foregroundStyle(Theme.ink)
                        if !step.detail.isEmpty {
                            Text(step.detail)
                                .foregroundStyle(Theme.ink)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
                .onTapGesture { beginEditing(.steps, line: index) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
    }

    // MARK: Notes

    @ViewBuilder
    private func notes(_ text: String) -> some View {
        formattedText(.notes, line: 0, plain: text)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
            .accessibilityIdentifier("noteText")
    }

    // MARK: Source link

    /// One line like the ingredient card: the link on the left and a pencil to change or remove it.
    private var sourceLink: some View {
        HStack(spacing: 12) {
            if let saved = recipe.sourceURL.flatMap(SourceLink.url(from:)) {
                Link(destination: saved) {
                    Text(saved.absoluteString)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .underline()
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("sourceLink")
            }

            Button { showLinkEditor = true } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Edit source link")
            .accessibilityIdentifier("editSourceLinkButton")
        }
        .padding(.vertical, 10)
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.field))
    }
}

#Preview {
    let container = PersistenceController.previewContainer(withSample: false)
    let recipe = Recipe(title: "Toast")
    container.mainContext.insert(recipe)
    recipe.replaceIngredients(withLines: ["2 slices bread", "1 tbsp butter"], in: container.mainContext)
    recipe.replaceSteps(with: StepParser.parse("1. Toast the bread. Let it cool a little.\n2. Spread the butter on top."), in: container.mainContext)
    return NavigationStack { RecipeFlowView(recipe: recipe) }
        .modelContainer(container)
}

// MARK: - Buttons shown while a card is edited (placeholders)

/// The undo button, with no plate behind it, shown beside the back button once something was typed or pasted.
private struct UndoButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                // The whole 44-point square takes the tap, not just the lines of the arrow.
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Undo")
        .accessibilityIdentifier("undoButton")
    }
}

/// Where the check is, so the dots' menu can be drawn level with it.
private struct SaveAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The three dots, which open the menu.
private struct MoreButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "ellipsis")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
        .accessibilityIdentifier("moreButton")
    }
}

/// Scan text and Add from library (a photo taken, or picked from the library, read into the card being edited, the
/// same as when adding a section) and Delete section. The panel is only as wide as its longest row, with the same room on the left and the right.
/// (The system's own menu has a fixed width, which leaves a wide empty space on the right.)
private struct MorePanel: View {
    let scan: () -> Void
    let addFromLibrary: () -> Void
    let delete: () -> Void

    private let sideRoom: CGFloat = 20

    var body: some View {
        VStack(spacing: 0) {
            row("Scan text", icon: "viewfinder", color: .primary, action: scan)
            Divider().padding(.horizontal, sideRoom)
            row("Add from library", icon: nil, color: .primary, action: addFromLibrary)
            Divider().padding(.horizontal, sideRoom)
            row("Delete section", icon: "trash", color: .red, action: delete)
        }
        .fixedSize()
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.15), radius: 18, y: 8)
    }

    /// `icon` is a system symbol's name, or nil for the drawn picture.
    private func row(_ title: String, icon: String?, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if let icon {
                        Image(systemName: icon).font(.system(size: 19))
                    } else {
                        PictureIcon()
                            // As thick as the lines of the symbols beside it.
                            .stroke(style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                            .frame(width: 22, height: 22)
                    }
                }
                .frame(width: 24)
                Text(title)
                    .font(.system(size: 17))
            }
            .foregroundStyle(color)
            .padding(.horizontal, sideRoom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A picture: a rounded square with a ringed sun and the line of a hill. The system's own picture symbol is wider and
/// filled in. Drawn on a grid of 24 by 24.
private struct PictureIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * unit, y: rect.minY + y * unit) }

        var path = Path(roundedRect: CGRect(origin: point(3, 3), size: CGSize(width: 18 * unit, height: 18 * unit)),
                        cornerRadius: 3 * unit)
        path.addEllipse(in: CGRect(origin: point(7, 7), size: CGSize(width: 4 * unit, height: 4 * unit)))
        // Up from the bottom edge to the crest, and down to the right edge.
        path.move(to: point(6, 21))
        path.addLine(to: point(15, 12.2))
        path.addQuadCurve(to: point(17.6, 12.2), control: point(16.3, 11))
        path.addLine(to: point(21, 15.5))
        return path
    }
}

/// The yellow check: saves the card, the same as tapping outside it.
private struct SaveButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            // No plate of its own: the bar it sits in has one. The whole 44-point square takes the tap.
            Image(systemName: "checkmark")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Save")
        .accessibilityIdentifier("checkButton")
    }
}

/// Keeps the swipe from the left edge going back, which the system turns off when its own top bar is hidden.
/// A tap anywhere on the screen that is not inside `inside`, while `isActive`. It listens on the window, beside
/// whatever the tap lands on, so nothing under the finger is missed or held up: the tap still goes on to it.
private struct TapOutsideSaves: UIViewRepresentable {
    let isActive: Bool
    let inside: CGRect
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        let coordinator = context.coordinator
        coordinator.isActive = isActive
        coordinator.inside = inside
        coordinator.action = action
        coordinator.attachIfNeeded()
    }

    static func dismantleUIView(_ view: UIView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var view: UIView?
        var isActive = false
        var inside = CGRect.zero
        var action: () -> Void = {}
        private var recognizer: UITapGestureRecognizer?

        func attachIfNeeded() {
            guard recognizer == nil, let window = view?.window else {
                // Not in a window yet: try again once the view has been placed.
                if recognizer == nil { DispatchQueue.main.async { [weak self] in self?.attachIfNeeded() } }
                return
            }
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            recognizer = tap
        }

        func detach() {
            recognizer.map { $0.view?.removeGestureRecognizer($0) }
            recognizer = nil
        }

        @objc private func tapped(_ tap: UITapGestureRecognizer) {
            guard isActive, tap.state == .ended else { return }
            if !inside.contains(tap.location(in: nil)) { action() }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

private struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController { Controller() }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}

    private final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = nil
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        }
    }
}
