//
//  SectionSheet.swift
//  RecipeFlow
//

import SwiftUI

/// What the sections sheet can add.
enum SectionChoice: Equatable {
    case text(RecipeSection)
    case sourceLink
}

/// The four sections to add to a recipe, in a sheet at the bottom of the page: an icon and a name on each row, with a
/// hairline between. It is drawn on the page itself, not presented over it, so the page behind keeps its keyboard:
/// a text field cannot take it under a presented sheet. Dragging it down puts it away.
struct SectionSheet: View {
    let choose: (SectionChoice) -> Void
    let close: () -> Void

    @State private var drag: CGFloat = 0

    /// The sheet's cream, and the hairline on it.
    static let paper = Color(red: 245 / 255, green: 243 / 255, blue: 224 / 255)
    private static let hairline = Color(red: 198 / 255, green: 196 / 255, blue: 181 / 255)
    private static let rowHeight: CGFloat = 64

    private let rows: [(SectionChoice, String, String)] = [
        (.text(.ingredients), "Ingredients", "SectionCarrot"),
        (.text(.steps), "Steps", "SectionEggplant"),
        (.text(.notes), "Notes", "SectionRadish"),
        (.sourceLink, "Source link", "SectionPeas"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Self.hairline)
                .frame(width: 40, height: 5)
                .padding(.top, 9)
                .padding(.bottom, 14)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .accessibilityHidden(true)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Rectangle().fill(Self.hairline).frame(height: 0.5)
                }
                Button { choose(row.0) } label: {
                    HStack(spacing: 18) {
                        Image(row.2)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 38, height: 38)
                            .accessibilityHidden(true)
                        Text(row.1)
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 28)
                    .frame(height: Self.rowHeight)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
                .fill(Self.paper)
                .shadow(color: .black.opacity(0.12), radius: 16, y: -4)
                // Under the home indicator too.
                .ignoresSafeArea(edges: .bottom)
        )
        .offset(y: max(0, drag))
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation.height }
                .onEnded { value in
                    if value.translation.height > 70 || value.predictedEndTranslation.height > 200 { close() }
                    withAnimation(.easeOut(duration: 0.2)) { drag = 0 }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sectionSheet")
    }
}

#Preview {
    Color.gray.overlay(alignment: .bottom) { SectionSheet(choose: { _ in }, close: {}) }
}
