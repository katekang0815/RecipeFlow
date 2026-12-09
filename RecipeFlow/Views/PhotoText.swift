//
//  PhotoText.swift
//  RecipeFlow
//

import SwiftUI
import PhotosUI

/// Reads the text in a photo, or says why it could not.
enum PhotoText {
    enum Outcome: Equatable {
        case text(String)
        /// A message for the user.
        case problem(String)
    }

    static func read(_ image: UIImage) async -> Outcome {
        do {
            let recognized = try await TextRecognizer.recognize(in: image)
            return recognized.isEmpty ? .problem("No text found in that photo.") : .text(recognized)
        } catch {
            return .problem("Couldn't read that photo.")
        }
    }

}

extension View {
    /// Lets a button elsewhere offer "Take photo" and "Choose from library" in a dialog.
    /// A photo is cropped, read, and reported to `onOutcome`.
    /// `onBusyChange` is told when the choices, the camera, the library or the crop screen come or go, so the
    /// screen behind can wait for them.
    func photoTextSource(
        title: String,
        isChoosing: Binding<Bool>,
        scan: Binding<Bool> = .constant(false),
        library: Binding<Bool> = .constant(false),
        onBusyChange: ((Bool) -> Void)? = nil,
        onOutcome: @escaping (PhotoText.Outcome) -> Void
    ) -> some View {
        // A library photo is cropped before it is read, like a camera photo, so only the text wanted is read.
        photoSource(title: title, isChoosing: isChoosing, scan: scan, library: library, cropsLibraryPhotos: true, onBusyChange: onBusyChange) { image in
            Task {
                if let image { onOutcome(await PhotoText.read(image)) }
                else { onOutcome(.problem("Couldn't open that photo.")) }
            }
        }
    }

    /// Offers "Take photo" and "Choose from library" in a dialog under `title`. A camera photo is
    /// cropped first. `onImage` gets the picture, or nil when a library photo could not be opened.
    /// With `cropsLibraryPhotos`, a photo from the library is cropped too, like a camera photo.
    func photoSource(
        title: String,
        isChoosing: Binding<Bool>,
        scan: Binding<Bool> = .constant(false),
        library: Binding<Bool> = .constant(false),
        cropsLibraryPhotos: Bool = false,
        onBusyChange: ((Bool) -> Void)? = nil,
        onImage: @escaping (UIImage?) -> Void
    ) -> some View {
        modifier(PhotoSource(
            title: title, isChoosing: isChoosing, scan: scan, library: library, cropsLibraryPhotos: cropsLibraryPhotos,
            onBusyChange: onBusyChange, onImage: onImage
        ))
    }
}

private struct PhotoSource: ViewModifier {
    var title: String
    @Binding var isChoosing: Bool
    /// Set to true to go straight to the camera, as "Take photo" does, without the choices.
    @Binding var scan: Bool
    /// Set to true to go straight to the library, without the choices.
    @Binding var library: Bool
    var cropsLibraryPhotos = false
    var onBusyChange: ((Bool) -> Void)?
    var onImage: (UIImage?) -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var showCameraDenied = false
    /// A library photo waiting to be cropped.
    @State private var photoToCrop: CropItem?

    /// UI tests cannot drive the system photo picker, so with this launch argument
    /// "Choose from library" hands over a made-up picture.
    private static let fakePhoto = ProcessInfo.processInfo.arguments.contains("-fakePhoto")

    /// Something of the photo flow is on screen: the choices, the camera, the library or the crop screen.
    private var isBusy: Bool {
        isChoosing || showLibrary || showCamera || showCameraDenied || photoToCrop != nil
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: isBusy) { _, busy in onBusyChange?(busy) }
            .confirmationDialog(title, isPresented: $isChoosing, titleVisibility: .visible) {
                if CameraPicker.isAvailable {
                    Button("Take photo", action: openCamera)
                }
                Button("Choose from library", action: openLibrary)
            }
            .onChange(of: scan) { _, requested in
                guard requested else { return }
                scan = false
                // Without a camera (the Simulator) it falls back to the library.
                if CameraPicker.isAvailable { openCamera() } else { openLibrary() }
            }
            .onChange(of: library) { _, requested in
                guard requested else { return }
                library = false
                openLibrary()
            }
            .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    libraryPhoto(data.flatMap(UIImage.init(data:)))
                }
            }
            .fullScreenCover(item: $photoToCrop) { item in
                CropView(
                    image: item.image,
                    onDone: { image in
                        photoToCrop = nil
                        onImage(image)
                    },
                    onRetake: {
                        photoToCrop = nil
                        showLibrary = true
                    },
                    retakeTitle: "Choose another"
                )
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraFlow { image in onImage(image) }
            }
            .cameraDeniedAlert(isPresented: $showCameraDenied)
    }

    private func openCamera() {
        CameraAccess.request(granted: { showCamera = true }, denied: { showCameraDenied = true })
    }

    private func openLibrary() {
        if Self.fakePhoto { libraryPhoto(Self.madeUpPhoto()) } else { showLibrary = true }
    }

    /// A photo from the library: cropped first when asked to, otherwise handed on as it is.
    private func libraryPhoto(_ image: UIImage?) {
        if cropsLibraryPhotos, let image {
            photoToCrop = CropItem(image: ImageCropper.upright(image))
        } else {
            onImage(image)
        }
    }

    /// One photo to crop, with one identity for as long as it is on screen. A new identity on each redraw would make
    /// the crop screen present itself again whenever the page behind it changed.
    private struct CropItem: Identifiable {
        let image: UIImage
        let id = UUID()
    }

    private static func madeUpPhoto() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 300, height: 300)).image { context in
            UIColor.brown.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 300, height: 300))
        }
    }
}
