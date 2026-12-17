//
//  SplashView.swift
//  RecipeFlow
//

import SwiftUI
import Combine

/// The opening screen: a hot pot with a ladle in it, its lid rattling as the steam rises.
/// It leaves by itself, or at a tap: the drawing fades away into the middle, then the recipes fade in.
struct SplashView: View {
    static let seconds = 2.5
    /// How long the drawing takes to go.
    private static let leavingSeconds = 0.6

    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var isLeaving = false

    /// The drawing is laid out in the points of the picture it was cut from: this part of it.
    private static let art = CGRect(x: 40, y: 20, width: 1192, height: 1390)
    /// Every piece was cut out on the whole picture, so they all share its frame.
    private static let picture = CGRect(x: 0, y: 0, width: 1270, height: 1524)
    /// Where the steam leaves the pot, as a point of the picture.
    private static let steamFoot = UnitPoint(x: 0.087, y: 0.443)

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            GeometryReader { screen in
                // As big as fits with a little room around it, then a sixth smaller.
                let fitted = min(screen.size.width * 0.92 / Self.art.width, screen.size.height * 0.7 / Self.art.height)
                let scale = fitted * 5 / 6
                drawing(scale: scale)
                    .frame(width: Self.art.width * scale, height: Self.art.height * scale, alignment: .topLeading)
                    // Going: the whole drawing draws back into its own middle as it fades.
                    // With less motion asked for, it only fades.
                    .scaleEffect(isLeaving && !reduceMotion ? 0.55 : 1)
                    .opacity(isLeaving ? 0 : 1)
                    .position(x: screen.size.width / 2, y: screen.size.height / 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { leave() }
        .accessibilityElement()
        .accessibilityLabel("RecipeFlow")
        .accessibilityIdentifier("splash")
        .task {
            try? await Task.sleep(for: .seconds(Self.seconds))
            if !Task.isCancelled { leave() }
        }
    }

    /// The drawing goes, and when it has gone the splash does, once.
    private func leave() {
        guard !isLeaving else { return }
        withAnimation(.easeInOut(duration: Self.leavingSeconds)) { isLeaving = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.leavingSeconds))
            onDone()
        }
    }

    private func drawing(scale: CGFloat) -> some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            // With less motion asked for, everything holds still: at this moment nothing is shaking.
            let time = reduceMotion ? 1.4 : timeline.date.timeIntervalSince(start)
            // The boiling pot rattles its lid.
            let lid = Self.shake(at: time)
            ZStack(alignment: .topLeading) {
                Color.clear
                placed("SplashPotBody", scale: scale)
                // The lid hops and tips about the middle of its lower edge.
                placed("SplashLid", scale: scale)
                    .rotationEffect(.degrees(3 * lid), anchor: UnitPoint(x: 0.505, y: 0.402))
                    .offset(y: -24 * abs(lid) * scale)
                placed("SplashLadle", scale: scale)
                steam(time: time, scale: scale)
            }
            .offset(x: -Self.art.minX * scale, y: -Self.art.minY * scale)
        }
    }

    /// The steam lifts out of the pot, rises and disappears, and the next one follows it.
    /// With less motion asked for, it is just the picture's steam.
    @ViewBuilder
    private func steam(time: Double, scale: CGFloat) -> some View {
        let width = Self.picture.width * scale, height = Self.picture.height * scale

        if reduceMotion {
            placed("SplashSteam", scale: scale)
        } else {
            // Two of them, half a life apart.
            ForEach(0..<2, id: \.self) { index in
                // Since this one first left the pot, in lives; before that it does not show.
                let lives = time / Self.steamLife - Double(index) * 0.5
                // How far along its present life it is, 0 to 1.
                let age = max(lives, 0).truncatingRemainder(dividingBy: 1)
                // It grows as it leaves the pot.
                let grown = 0.55 + 0.45 * min(age / 0.45, 1)

                // The wave along it goes at half speed.
                WavingSteam(time: time * 0.5, scale: scale, strength: 1)
                    .frame(width: width, height: height)
                    .scaleEffect(grown, anchor: Self.steamFoot)
                    .offset(y: -240 * age * scale)
                    // In quickly, then slowly away.
                    .opacity(min(age / 0.15, 1) * min((1 - age) / 0.6, 1))
            }
        }
    }

    /// How long one rise of the steam takes, in seconds.
    private static let steamLife = 2.8

    /// A piece of the picture, at the picture's size.
    private func placed(_ name: String, scale: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: Self.picture.width * scale, height: Self.picture.height * scale)
    }

    /// When the one shake starts, and how long it lasts, in seconds.
    private static let shakeStart = 0.8
    private static let shakeLength = 0.45

    /// From -1 to 1: three quick swings that die away during the shake, and 0 before and after it.
    static func shake(at time: Double) -> Double {
        let along = (time - shakeStart) / shakeLength
        return along > 0 && along < 1 ? sin(along * 6 * .pi) * (1 - along) : 0
    }
}

/// The picture's steam, drawn in thin slices so it can sway, swell and narrow in waves that travel upward.
private struct WavingSteam: View {
    let time: Double
    let scale: CGFloat
    /// 0 holds it still, as in the picture.
    let strength: Double

    /// Room at each side, in the picture's points, for the steam to swing into.
    private static let room: CGFloat = 130

    var body: some View {
        Canvas { context, size in
            let room = Self.room * scale
            // The picture's size in this view.
            let width = size.width - 2 * room, height = size.height
            let image = context.resolve(Image("SplashSteam"))
            // The steam is in the top part of the picture only.
            let slices = 90
            let slice = height * 0.46 / CGFloat(slices)
            for index in 0..<slices {
                let top = CGFloat(index) * slice
                let y = Double((top + slice / 2) / height)
                // 0 where the steam leaves the pot, 1 at its top.
                let up = min(max((0.443 - y) / 0.43, 0), 1)
                // The middle of the column, which leans to the right as it rises.
                let middle = 0.085 + 0.105 * up
                // The foot holds still, and higher up it moves more.
                let free = min(up / 0.35, 1) * strength
                let sway = 0.018 * free * sin(2 * .pi * (up * 1.1 - time * 0.55))
                let swell = 1 + 0.11 * free * sin(2 * .pi * (up * 1.6 - time * 0.7))
                let ripple = 0.005 * free * sin(2 * .pi * (up * 2.0 - time * 0.8))

                var part = context
                part.clip(to: Path(CGRect(x: 0, y: top, width: size.width, height: slice + 0.5)))
                part.draw(image, in: CGRect(
                    x: room + width * CGFloat(middle + sway - middle * swell), y: -height * CGFloat(ripple),
                    width: width * CGFloat(swell), height: height
                ))
            }
        }
        // Wider than the picture by the room at each side, and still centred on it.
        .padding(.horizontal, -Self.room * scale)
        .allowsHitTesting(false)
    }
}

#Preview {
    SplashView(onDone: {})
}
