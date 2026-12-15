//
//  SwipeToDeleteRow.swift
//  RecipeFlow
//

import SwiftUI

/// A row that is swiped to the left to show a bin in its place. The row's title stays as it is. Nothing is deleted by the
/// swipe itself, however far it goes: the bin is tapped to delete. Sliding the row back to the right puts it back.
struct SwipeToDeleteRow<Content: View, Accessory: View>: View {
    /// A tap on the row, when its buttons are not showing.
    let onTap: () -> Void
    let onDelete: () -> Void
    var deleteLabel = "Delete"
    @ViewBuilder let content: Content
    /// A control of the row's own, at its right end. It is over the row's touches, and moves with the row.
    @ViewBuilder let accessory: Accessory

    @State private var offset: CGFloat = 0
    @State private var isOpen = false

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
                // The row's own touches, from the system's recognizers: a tap opens its recipe, and a swipe to the
                // left (only that, so up and down stay with the list) leaves the buttons. A swipe is never a tap.
                .overlay {
                    SwipeCatcher(
                        // Left to open it, right to put it back.
                        opensToTheLeft: !isOpen,
                        onTap: { if !isOpen { onTap() } },
                        onSwipe: { dragged(by: $0) },
                        onRelease: { released() }
                    )
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default) { if !isOpen { onTap() } }
                .overlay(alignment: .trailing) { accessory }
                .offset(x: offset)
            // Over the row, not under it, so they get a tap whatever the row's own touch area is.
            if offset < 0 { buttons }
        }
        .accessibilityAction(named: "Show Delete") { open() }
    }

    // MARK: The two buttons

    private var buttons: some View {
        // As wide as the room the row has left, so the bin is in the middle of it all the way: it starts at the right
        // edge and slides left with the row to rest in the middle of the slide's range.
        Button(action: onDelete) {
            Image(systemName: "trash")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(orange)
                .frame(width: max(0, -offset))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(deleteLabel)
        .accessibilityIdentifier("deleteButton")
        // Only once the row has come to rest with it showing.
        .accessibilityHidden(!isOpen)
        .opacity(min(1, Double(-offset / 40)))
    }

    // MARK: Swiping

    /// The row is dragged sideways by `dx` from where it was when the drag began.
    private func dragged(by dx: CGFloat) {
        var next = min(0, (isOpen ? openOffset : 0) + dx)
        // A little give past the buttons, so it feels pulled, and no further: it never deletes.
        if next < openOffset { next = openOffset + (next - openOffset) * 0.15 }
        offset = max(next, openOffset * 1.25)
    }

    private func released() {
        if offset < openOffset / 2 {
            open()
        } else {
            close()
        }
    }

    private func open() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = openOffset
            isOpen = true
        }
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.2)) {
            offset = 0
            isOpen = false
        }
    }
}

extension SwipeToDeleteRow where Accessory == EmptyView {
    /// A row with nothing of its own at the right end.
    init(onTap: @escaping () -> Void, onDelete: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(onTap: onTap, onDelete: onDelete, content: content, accessory: { EmptyView() })
    }
}

/// Tap and a sideways swipe on a row, with the system's gesture recognizers. The swipe only begins for a drag that is
/// mostly to the left, so a list under it scrolls up and down as it always does.
private struct SwipeCatcher: UIViewRepresentable {
    /// Which way a swipe may go: to the left while the row is closed, to the right once it is open.
    let opensToTheLeft: Bool
    let onTap: () -> Void
    let onSwipe: (CGFloat) -> Void
    let onRelease: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.panned(_:)))
        pan.delegate = context.coordinator
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: SwipeCatcher
        init(_ parent: SwipeCatcher) { self.parent = parent }

        @objc func tapped() { parent.onTap() }

        @objc func panned(_ pan: UIPanGestureRecognizer) {
            switch pan.state {
            case .changed: parent.onSwipe(pan.translation(in: pan.view).x)
            case .ended, .cancelled, .failed: parent.onRelease()
            default: break
            }
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            let sideways = abs(velocity.x) > abs(velocity.y) * 1.4
            return sideways && (parent.opensToTheLeft ? velocity.x < 0 : velocity.x > 0)
        }
    }
}
