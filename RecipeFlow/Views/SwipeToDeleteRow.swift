//
//  SwipeToDeleteRow.swift
//  RecipeFlow
//

import SwiftUI

/// A row that is deleted in two steps, so it cannot happen by accident. Swiping it to the left leaves a small bin
/// at the right. Tapping the bin turns the row into a question, "Delete Bread?", with Keep and Delete.
struct SwipeToDeleteRow<Content: View>: View {
    /// Which row is open, so opening one puts another away.
    let id: AnyHashable
    @Binding var openRow: AnyHashable?
    /// What the question names.
    let title: String
    /// A tap on the row, when it is not open.
    let onTap: () -> Void
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    @State private var offset: CGFloat = 0
    @State private var isSideways = false
    @State private var isAsking = false
    /// The farthest the finger has gone in this touch, to tell a tap from a swipe.
    @State private var moved: CGFloat = 0

    /// Where the row rests with the bin showing.
    private let openOffset: CGFloat = -72
    private let ink = Color(red: 61 / 255, green: 36 / 255, blue: 30 / 255)
    private let orange = Color(red: 201 / 255, green: 79 / 255, blue: 37 / 255)
    private let cream = Color(red: 252 / 255, green: 250 / 255, blue: 238 / 255)

    var body: some View {
        ZStack(alignment: .trailing) {
            if isAsking {
                question
            } else {
                content
                    // All of this is put on before the row is moved, so it moves with it and does not cover the bin.
                    .contentShape(Rectangle())
                    // One gesture for the row: a tap opens it (or, when the row is swiped open, only puts it back),
                    // and a swipe never also counts as a tap.
                    .simultaneousGesture(touch)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default) { if offset < 0 { close() } else { onTap() } }
                    .offset(x: offset)
                // Over the row, not under it, so it gets a tap whatever the row's own touch area is.
                if offset < 0 { bin }
            }
        }
        .onChange(of: openRow) { _, now in
            if now != id, offset != 0 || isAsking { close() }
        }
        .accessibilityAction(named: "Delete") { ask() }
    }

    // MARK: The bin

    private var bin: some View {
        Button(action: ask) {
            Image(systemName: "trash")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(orange)
                .frame(width: -openOffset, alignment: .center)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete")
        .accessibilityIdentifier("swipeDeleteButton")
        // Only once the row has come to rest with it showing.
        .accessibilityHidden(offset > openOffset + 1)
        .opacity(min(1, Double(-offset / 40)))
    }

    // MARK: The question

    private var question: some View {
        HStack(spacing: 8) {
            Text("Delete “\(title)”?")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: close) {
                Text("Keep")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .overlay(Capsule().stroke(ink, lineWidth: 1.5))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("keepButton")

            Button(action: onDelete) {
                Text("Delete")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(cream)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Capsule().fill(orange))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("confirmDeleteButton")
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.field))
        .transition(.opacity)
    }

    // MARK: Swiping

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isAsking else { return }
                moved = max(moved, hypot(value.translation.width, value.translation.height))
                guard moved >= 12 else { return }
                if !isSideways {
                    // Mostly sideways, or it is the list's own scrolling.
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                    isSideways = true
                    openRow = id
                }
                let start: CGFloat = offset <= openOffset + 1 ? openOffset : 0
                var next = min(0, start + value.translation.width)
                // A little give past the bin, so it feels pulled and not dragged.
                let limit = openOffset * 1.5
                if next < limit { next = limit + (next - limit) * 0.2 }
                offset = next
            }
            .onEnded { _ in
                defer { moved = 0 }
                guard isSideways else {
                    // A touch that stayed put is a tap.
                    if moved < 12, !isAsking { if offset < 0 { close() } else { onTap() } }
                    return
                }
                isSideways = false
                if offset < openOffset / 2 {
                    withAnimation(.easeOut(duration: 0.2)) { offset = openOffset }
                } else {
                    close()
                }
            }
    }

    private func ask() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = 0
            isAsking = true
        }
        openRow = id
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = 0
            isAsking = false
        }
        if openRow == id { openRow = nil }
    }
}
