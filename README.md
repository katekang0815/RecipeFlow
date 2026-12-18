# RecipeFlow

RecipeFlow is a personal recipe notebook for home cooks. It solves the problem of recipes scattered across screenshots, photos, notes and browser tabs: the user keeps each recipe in one place, with ingredients, steps, notes and the source link, and can search them. Text from a photo of a recipe can be read into the recipe so it does not need to be retyped.

## Tech Stack

- **Frontend:** Swift · SwiftUI · UIKit (rich text editing, camera, touch handling) · PhotosUI (photo library) · Canvas animation
- **Text recognition:** Apple Vision OCR, on-device, Korean and English
- **Data:** on-device only (SwiftData) - no accounts, no server, no network calls, no third-party dependencies
- **Testing:** Swift Testing (unit tests) · XCTest / XCUITest (UI tests)
- **Platform:** iOS 17+ · iPhone, portrait · built with Xcode
- **Web pages:** the privacy policy and support page in `docs/`, served by GitHub Pages

## Key Features

- **Photo to text** - Vision reads a recipe photo, and custom parsing puts step numbers back beside their text and splits the steps at those numbers, including formats such as `1.`, `(1)` and `①`. Text with no numbers gets one numbered step per line.
- **The editor** - each section is edited in place with bold, italic, underline, highlight colors, bulleted, dashed and numbered lists, and undo. A `UITextView` wrapped for SwiftUI provides the rich text, since the iOS 17 SwiftUI text field can't.
- **The client** - a thumbnail grid with search, press-and-hold card actions and swipe-to-delete, plus an animated splash screen whose steam is drawn and animated in code.

## Screens

<p align="center">
  <img src="docs/screenshots/home.jpg" alt="My Recipes: a grid of recipe thumbnails with the Add a thumbnail pop-up open" width="280">
  &nbsp;&nbsp;
  <img src="docs/screenshots/add-notes.jpg" alt="A recipe page with ingredients, numbered steps and the Add notes pop-up open" width="280">
</p>

<p align="center">
  <img src="docs/screenshots/new-recipe.jpg" alt="A new recipe with the sections sheet: Ingredients, Steps, Notes and Source link, each with an icon" width="250">
  &nbsp;&nbsp;
  <img src="docs/screenshots/sections-sheet.jpg" alt="A recipe with ingredients and the sections sheet open from the plus button" width="250">
  &nbsp;&nbsp;
  <img src="docs/screenshots/search-delete.jpg" alt="The search list of recipe names, with a name swiped left to show Delete" width="250">
</p>
