//
//  SwipeToDeleteRow.swift
//  RecipeFlow
//

import SwiftUI

/// A row that is swiped to the left to show two buttons in its place: Keep and Delete. The row's title stays as it is.
/// Nothing is deleted by the swipe itself, however far it goes. The two buttons stay until one is picked.
struct SwipeToDeleteRow<Content: View>: View {
    /// A tap on the row, when its buttons are not showing.
    let onTap: () -> Void
    let onDelete: () -> Void
    @ViewBuilder let content: Content

    @State private var offset: CGFloat = 0
    @State private var isOpen = false
    @State private var isSideways = false
    /// The farthest the finger has gone in this touch, to tell a tap from a swipe.
    @State private var moved: CGFloat = 0

    private let buttonWidth: CGFloat = 52
    /// Where the row rests with the two buttons showing.
    private var openOffset: CGFloat { -buttonWidth * 2 - 4 }
    private let ink = Color(red: 61 / 255, green: 36 / 255, blue: 30 / 255)
    private let orange = Color(red: 201 / 255, green: 79 / 255, blue: 37 / 255)

    var body: some View {
        ZStack(alignment: .trailing) {
            content
                // All of this is put on before the row is moved, so it moves with it and does not cover the buttons.
                .contentShape(Rectangle())
                // One gesture for the row: a tap opens its recipe, and a swipe never also counts as a tap.
                .simultaneousGesture(touch)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default) { if !isOpen { onTap() } }
                .offset(x: offset)
            // Over the row, not under it, so they get a tap whatever the row's own touch area is.
            if offset < 0 { buttons }
        }
        .accessibilityAction(named: "Show Keep and Delete") { open() }
    }

    // MARK: The two buttons

    private var buttons: some View {
        HStack(spacing: 0) {
            Button(action: keep) {
                Image(systemName: "xmark")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(ink)
                    .frame(width: buttonWidth)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Keep")
            .accessibilityIdentifier("keepButton")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(orange)
                    .frame(width: buttonWidth)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete")
            .accessibilityIdentifier("deleteButton")
        }
        // Only once the row has come to rest with them showing.
        .accessibilityHidden(!isOpen)
        .opacity(min(1, Double(-offset / 40)))
    }

    // MARK: Swiping

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                moved = max(moved, hypot(value.translation.width, value.translation.height))
                // With the buttons showing, the row stays where it is until one is picked.
                guard !isOpen, moved >= 12 else { return }
                if !isSideways {
                    // Mostly sideways, or it is the list's own scrolling.
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                    isSideways = true
                }
                var next = min(0, value.translation.width)
                // A little give past the buttons, so it feels pulled, and no further: it never deletes.
                if next < openOffset { next = openOffset + (next - openOffset) * 0.15 }
                offset = max(next, openOffset * 1.25)
            }
            .onEnded { _ in
                defer { moved = 0 }
                guard isSideways else {
                    // A touch that stayed put is a tap, which does nothing while the buttons are showing.
                    if moved < 12, !isOpen { onTap() }
                    return
                }
                isSideways = false
                if offset < openOffset / 2 {
                    open()
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { offset = 0 }
                }
            }
    }

    private func open() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = openOffset
            isOpen = true
        }
    }

    private func keep() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = 0
            isOpen = false
        }
    }
}
