//
//  Showcase.swift
//  RecipeFlow
//

#if DEBUG
import SwiftUI
import SwiftData

/// Sample recipes with drawn pictures, for taking the App Store screenshots in the Simulator.
/// Only in debug builds, and only with -inMemoryStore -seedShowcase, so it never reaches a released app.
enum Showcase {
    static func seed(into context: ModelContext) {
        // Pictures for the cards come from a folder given with -showcaseImages (1.png to 7.png), so they stay out of
        // the project. Without it, the drawn ones below are used.
        let folder = argument("-showcaseImages")
        let recipes: [(title: String, picture: (CGRect) -> Void)] = [
            ("Earl grey macarons", chiffon),
            ("Avocado toast", spaghetti),
            ("Gimbap", gimbap),
            ("Cherry dessert cup", rollCake),
            ("Blueberry pancakes", tofu),
            ("Beef stew", ribs),
            ("Sweet potato rice", soup),
        ]
        // The first is the newest, so it comes first in the list.
        for (index, item) in recipes.enumerated() {
            let recipe = Recipe(title: item.title, createdAt: Date(timeIntervalSinceNow: -Double(index + 1) * 60))
            context.insert(recipe)
            if let folder, let image = UIImage(contentsOfFile: "\(folder)/\(index + 1).png") {
                recipe.thumbnail = Recipe.thumbnailData(from: image)
            } else {
                recipe.thumbnail = picture(item.picture)
            }
            if index == 0 { fillMacarons(recipe, in: context) }
        }
        for (index, title) in ["Pickled radish", "Seasoned spinach"].enumerated() {
            let recipe = Recipe(title: title, createdAt: Date(timeIntervalSinceNow: -Double(index + 20) * 60))
            context.insert(recipe)
            recipe.moveToRecentlyDeleted()
        }
    }

    private static func argument(_ name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: name), flag + 1 < arguments.count else { return nil }
        return arguments[flag + 1]
    }

    // MARK: The macarons recipe

    private static func fillMacarons(_ recipe: Recipe, in context: ModelContext) {
        let ingredients = [
            "- 160g heavy cream A (for tea infusion)",
            "- 70g white couverture chocolate",
            "- 4g Earl Grey tea",
            "- 185g heavy cream B",
            "- 20g sugar",
        ]
        recipe.replaceIngredients(withLines: ingredients, in: context)
        recipe.replaceSteps(with: [
            ParsedStep(title: "Bake in a preheated oven at 150°C (300°F) for 18 minutes."),
            ParsedStep(title: "Let the infused heavy cream chill in the fridge for at least 6 hours before whipping. It's even better if prepared the night before!"),
            ParsedStep(title: "Whip cream B with the sugar until soft peaks form, then fold in the chocolate and sandwich between the shells."),
        ], in: context)
        // The look of two lines: the chocolate in pink and the tea in mint.
        let text = recipe.ingredientsText as NSString
        var runs: [FormatRun] = []
        for (line, color) in [("70g white couverture chocolate", FormatColor.pink), ("4g Earl Grey tea", .mint)] {
            let range = text.range(of: line)
            runs.append(FormatRun(location: range.location, length: range.length, style: CharStyle(color: color)))
        }
        recipe.setFormat(runs.sorted { $0.location < $1.location }, text: text as String, for: .ingredients)
    }

    // MARK: Pictures

    private static func picture(_ draw: @escaping (CGRect) -> Void) -> Data? {
        let size = CGSize(width: 640, height: 640)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(CGRect(origin: .zero, size: size))
        }
        return image.jpegData(compressionQuality: 0.85)
    }

    private static func fill(_ color: UIColor, _ rect: CGRect, oval: Bool = true) {
        color.setFill()
        (oval ? UIBezierPath(ovalIn: rect) : UIBezierPath(roundedRect: rect, cornerRadius: 22)).fill()
    }

    private static func color(_ r: Double, _ g: Double, _ b: Double) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }

    /// A table and a plate, the same under each dish.
    private static func table(_ rect: CGRect, _ cloth: UIColor, plate: UIColor = UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1)) {
        cloth.setFill()
        UIBezierPath(rect: rect).fill()
        fill(UIColor(white: 0, alpha: 0.12), CGRect(x: 56, y: 70, width: 540, height: 540))
        fill(plate, CGRect(x: 50, y: 50, width: 540, height: 540))
        fill(plate.withAlphaComponent(0.9), CGRect(x: 90, y: 90, width: 460, height: 460))
    }

    private static func ribs(_ r: CGRect) {
        table(r, color(60, 62, 58), plate: color(222, 216, 204))
        for (x, y, w, h, c) in [(170.0, 190.0, 190.0, 150.0, color(120, 52, 38)), (330, 260, 170, 140, color(96, 40, 30)),
                                (200, 340, 150, 120, color(214, 120, 50)), (330, 150, 120, 110, color(226, 196, 120)),
                                (400, 360, 90, 90, color(200, 90, 40))] {
            fill(c, CGRect(x: x, y: y, width: w, height: h), oval: false)
        }
        for (x, y) in [(150.0, 300.0), (420.0, 230.0), (260.0, 130.0)] { fill(color(110, 150, 70), CGRect(x: x, y: y, width: 64, height: 64)) }
    }

    private static func spaghetti(_ r: CGRect) {
        table(r, color(88, 96, 70))
        fill(color(226, 170, 60), CGRect(x: 150, y: 190, width: 340, height: 250))
        for i in 0..<6 {
            let inset = CGFloat(i) * 22
            UIColor(red: 0.89, green: 0.64, blue: 0.2, alpha: 1).setStroke()
            let p = UIBezierPath(ovalIn: CGRect(x: 170 + inset, y: 210 + inset * 0.7, width: 300 - inset * 2, height: 210 - inset * 1.4))
            p.lineWidth = 9; p.stroke()
        }
        fill(color(150, 52, 32), CGRect(x: 230, y: 260, width: 120, height: 120))
        fill(color(132, 44, 28), CGRect(x: 330, y: 300, width: 110, height: 110))
    }

    private static func rollCake(_ r: CGRect) {
        table(r, color(225, 220, 205))
        fill(color(120, 150, 70), CGRect(x: 140, y: 180, width: 360, height: 300))
        for i in 1...4 {
            let inset = CGFloat(i) * 38
            color(i % 2 == 0 ? 120 : 238, i % 2 == 0 ? 150 : 235, i % 2 == 0 ? 70 : 205).setStroke()
            let p = UIBezierPath(ovalIn: CGRect(x: 140 + inset, y: 180 + inset * 0.8, width: 360 - inset * 2, height: 300 - inset * 1.6))
            p.lineWidth = 14; p.stroke()
        }
    }

    private static func tofu(_ r: CGRect) {
        table(r, color(52, 50, 48), plate: color(232, 226, 214))
        for (i, y) in [400.0, 300.0, 200.0].enumerated() {
            fill(color(214 - Double(i) * 6, 160 - Double(i) * 6, 70), CGRect(x: 210, y: y, width: 220, height: 96), oval: false)
            fill(color(240, 225, 190), CGRect(x: 250, y: y + 8, width: 70, height: 28), oval: false)
        }
    }

    private static func soup(_ r: CGRect) {
        table(r, color(70, 82, 64), plate: color(236, 230, 214))
        fill(color(222, 214, 190), CGRect(x: 120, y: 120, width: 400, height: 400))
        fill(color(146, 70, 52), CGRect(x: 190, y: 190, width: 190, height: 150), oval: false)
        fill(color(232, 226, 210), CGRect(x: 330, y: 330, width: 130, height: 110), oval: false)
        for (x, y) in [(150.0, 250.0), (230.0, 150.0), (380.0, 170.0), (400.0, 260.0), (180.0, 360.0)] {
            color(170, 206, 90).setStroke()
            let p = UIBezierPath(ovalIn: CGRect(x: x, y: y, width: 70, height: 70)); p.lineWidth = 9; p.stroke()
        }
    }

    private static func gimbap(_ r: CGRect) {
        table(r, color(150, 112, 74), plate: color(206, 168, 118))
        for (x, y) in [(150.0, 190.0), (300.0, 150.0), (330.0, 320.0), (170.0, 350.0)] {
            let d: CGFloat = 150
            fill(color(40, 46, 38), CGRect(x: x, y: y, width: d, height: d))
            fill(color(240, 236, 220), CGRect(x: x + 14, y: y + 14, width: d - 28, height: d - 28))
            fill(color(110, 78, 56), CGRect(x: x + 48, y: y + 44, width: 56, height: 50))
            fill(color(230, 120, 48), CGRect(x: x + 30, y: y + 90, width: 34, height: 30))
            fill(color(90, 150, 70), CGRect(x: x + 88, y: y + 86, width: 34, height: 30))
        }
    }

    private static func chiffon(_ r: CGRect) {
        table(r, color(232, 226, 214))
        fill(color(250, 246, 236), CGRect(x: 120, y: 150, width: 400, height: 380))
        fill(color(238, 228, 206), CGRect(x: 120, y: 330, width: 400, height: 200))
        for i in 0..<14 {
            let angle = Double(i) / 14 * 2 * .pi
            fill(UIColor.white, CGRect(x: 280 + CGFloat(cos(angle)) * 135, y: 270 + CGFloat(sin(angle)) * 85, width: 62, height: 62))
        }
        fill(color(230, 220, 196), CGRect(x: 250, y: 240, width: 140, height: 90))
        for (x, y) in [(190.0, 210.0), (420.0, 330.0), (230.0, 400.0)] { fill(color(62, 70, 140), CGRect(x: x, y: y, width: 18, height: 30)) }
    }
}
#endif
