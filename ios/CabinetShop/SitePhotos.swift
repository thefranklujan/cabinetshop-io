import Foundation
import ImageIO
import UniformTypeIdentifiers

private struct PhotoScope: Hashable {
    let shop, user, job: String

    func directory(in root: URL) throws -> URL {
        var url = root
        for value in [shop, user, job] {
            guard !value.isEmpty else { throw CocoaError(.fileNoSuchFile) }
            // Encode independently so even local IDs cannot resolve to a path or sibling scope.
            url.appendPathComponent(value.utf8.map { String(format: "%02x", $0) }.joined(), isDirectory: true)
        }
        return url
    }
}

private enum PhotoKind: String, Codable, CaseIterable {
    case site = "Measure / site"
    case drawing = "Drawing"
    case punch = "Punch list"
}

private struct SitePhoto: Codable, Identifiable {
    let id: UUID
    let added: Date
    let kind: PhotoKind
    let caption: String
    let preview: Data
}

private struct PhotoDraft {
    let jpeg: Data
    let preview: Data
}

// The archive never receives a library URL or asset identifier. Only re-encoded pixels are kept.
private actor PhotoArchive {
    static let shared = PhotoArchive()
    private let root: URL
    init(base: URL = .applicationSupportDirectory) {
        root = base.appendingPathComponent("SitePhotos", isDirectory: true)
    }

    func prepare(_ data: Data) throws -> PhotoDraft {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { throw CocoaError(.fileReadCorruptFile) }
        func scaled(_ edge: Int) throws -> Data {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: edge,
                kCGImageSourceShouldCacheImmediately: true
            ]
            let result = NSMutableData()
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let output = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
            guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
            return result as Data
        }
        return try PhotoDraft(jpeg: scaled(3072), preview: scaled(360))
    }

    func save(_ draft: PhotoDraft, kind: PhotoKind, caption: String, scope: PhotoScope) throws -> SitePhoto {
        let note = SitePhoto(id: UUID(), added: Date(), kind: kind,
                             caption: caption.trimmingCharacters(in: .whitespacesAndNewlines), preview: draft.preview)
        // Publish the record and photo together. An interrupted import cannot hide older photos.
        let parent = try scope.directory(in: root)
        let folder = parent.appendingPathComponent(".import-" + note.id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.complete])
        do {
            var directory = root
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            let options: Data.WritingOptions = [.atomic, .completeFileProtection]
            try draft.jpeg.write(to: folder.appendingPathComponent("photo.jpg"), options: options)
            try PropertyListEncoder().encode(note).write(to: folder.appendingPathComponent("record.plist"), options: options)
            try FileManager.default.moveItem(at: folder, to: parent.appendingPathComponent(note.id.uuidString, isDirectory: true))
            return note
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    func list(_ scope: PhotoScope) throws -> [SitePhoto] {
        let folder = try scope.directory(in: root)
        let children: [URL]
        do {
            children = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        } catch CocoaError.fileReadNoSuchFile { return [] }
        var records = [SitePhoto]()
        for child in children where UUID(uuidString: child.lastPathComponent) != nil {
            let data = try Data(contentsOf: child.appendingPathComponent("record.plist"))
            let record = try PropertyListDecoder().decode(SitePhoto.self, from: data)
            guard record.id.uuidString == child.lastPathComponent else { throw CocoaError(.fileReadCorruptFile) }
            records.append(record)
        }
        return records.sorted { $0.added > $1.added }
    }

    func read(_ id: UUID, scope: PhotoScope) throws -> Data {
        let folder = try scope.directory(in: root).appendingPathComponent(id.uuidString)
        return try Data(contentsOf: folder.appendingPathComponent("photo.jpg"))
    }

    func remove(_ id: UUID, scope: PhotoScope) throws {
        let folder = try scope.directory(in: root).appendingPathComponent(id.uuidString)
        try FileManager.default.removeItem(at: folder)
    }
}

import SwiftUI
import PhotosUI

struct SitePhotos: View {
    @Environment(Workspace.self) private var store
    let jobID: String

    var body: some View {
        Group {
            if store.shop.tier == .full, let job = store.job(jobID) {
                let scope = PhotoScope(shop: store.shop.id, user: store.userID, job: jobID)
                PhotoNotebook(scope: scope, name: job["name"], canWrite: store.shop.canWrite).id(scope)
            } else {
                ContentUnavailableView("Job unavailable", systemImage: "photo")
            }
        }
        .navigationTitle("Job photos")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PhotoNotebook: View {
    let scope: PhotoScope
    let name: String
    let canWrite: Bool
    @State private var picked: PhotosPickerItem?
    @State private var draft: PhotoDraft?
    @State private var caption = ""
    @State private var kind = PhotoKind.site
    @State private var photos: [SitePhoto] = []
    @State private var busy = false
    @State private var failure: String?

    var body: some View {
        List {
            Section {
                Label("Only on this iPhone", systemImage: "iphone")
                    .font(.headline)
                Text("These copies stay in this app for your account and shop. They don’t sync to the team or the web. Keep your originals. Deleting the app removes these copies.")
                    .font(.footnote).foregroundStyle(.secondary)
            } header: { Text(name) }
            if canWrite { importSection }
            if busy { ProgressView() }
            if let failure {
                Section {
                    Text(failure).foregroundStyle(.red)
                    Button("Reload photos") { Task { await load() } }
                }
            }
            ForEach(PhotoKind.allCases, id: \.self) { category in
                let matching = photos.filter { $0.kind == category }
                if !matching.isEmpty {
                    Section(category.rawValue) {
                        ForEach(matching) { photo in
                            NavigationLink {
                                PhotoViewer(photo: photo, scope: scope, canWrite: canWrite) {
                                    photos.removeAll { $0.id == photo.id }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    preview(photo.preview)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(photo.caption.isEmpty ? category.rawValue : photo.caption).lineLimit(3)
                                        Text(photo.added.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            if photos.isEmpty && draft == nil && !busy && failure == nil {
                ContentUnavailableView("No local photos", systemImage: "photo.on.rectangle")
            }
        }
        .task { await load() }
        .task(id: picked) {
            guard let picked else { return }
            busy = true
            defer { busy = false }
            do {
                guard let bytes = try await picked.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadCorruptFile) }
                let prepared = try await PhotoArchive.shared.prepare(bytes)
                try Task.checkCancellation()
                draft = prepared
                failure = nil
            } catch {
                if !Task.isCancelled { failure = "Couldn’t open this photo. Try a different image." }
            }
            self.picked = nil
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private func preview(_ data: Data) -> some View {
        if let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill().frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 10)).accessibilityHidden(true)
        }
    }

    private var importSection: some View {
        Section {
            if let draft {
                HStack { preview(draft.preview); Text("New photo").font(.headline) }
                Picker("Category", selection: $kind) {
                    ForEach(PhotoKind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                TextField("Caption, room or dimensions", text: $caption, axis: .vertical).lineLimit(2...6)
                Button("Save on this iPhone") {
                    Task {
                        guard !busy else { return }
                        busy = true
                        defer { busy = false }
                        do {
                            let note = try await PhotoArchive.shared.save(draft, kind: kind, caption: caption, scope: scope)
                            photos.insert(note, at: 0)
                            self.draft = nil
                            caption = ""
                            failure = nil
                        } catch { failure = "Couldn’t save this copy. Check your iPhone’s storage and try again." }
                    }
                }
                Button("Cancel") { self.draft = nil; caption = "" }
            } else {
                PhotosPicker(selection: $picked, matching: .images) {
                    Label("Choose a photo", systemImage: "photo.badge.plus")
                }
            }
        }.disabled(busy)
    }

    private func load() async {
        busy = true
        defer { busy = false }
        do {
            photos = try await PhotoArchive.shared.list(scope)
            failure = nil
        } catch { failure = "Couldn’t load the local photos. Unlock this iPhone and try again." }
    }
}

private struct PhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    let photo: SitePhoto
    let scope: PhotoScope
    let canWrite: Bool
    let removed: () -> Void
    @State private var image: UIImage?
    @State private var confirm = false
    @State private var failure: String?

    var body: some View {
        VStack {
            if let image {
                ZoomedPhoto(image: image).accessibilityLabel(photo.caption.isEmpty ? photo.kind.rawValue : photo.caption)
            } else if failure == nil { ProgressView() }
            if !photo.caption.isEmpty {
                ViewThatFits(in: .vertical) {
                    Text(photo.caption).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    ScrollView { Text(photo.caption).textSelection(.enabled) }
                }.frame(maxHeight: 100).padding(.horizontal)
            }
            if let failure { Text(failure).foregroundStyle(.red) }
            Text("Local copy · Pinch to zoom").font(.footnote).foregroundStyle(.secondary)
        }
        .navigationTitle(photo.kind.rawValue)
        .toolbar {
            if canWrite {
                Button("Remove local copy", systemImage: "trash") { confirm = true }
                    .confirmationDialog("Remove this copy and its caption from this iPhone?", isPresented: $confirm, titleVisibility: .visible) {
                        Button("Remove local copy", role: .destructive) {
                            Task {
                                do {
                                    try await PhotoArchive.shared.remove(photo.id, scope: scope)
                                    removed()
                                    dismiss()
                                } catch { failure = "Couldn’t remove the local copy." }
                            }
                        }
                    } message: { Text("The original in Photos will stay where it is.") }
            }
        }
        .task {
            do {
                let data = try await PhotoArchive.shared.read(photo.id, scope: scope)
                guard let decoded = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
                image = decoded
            } catch { failure = "Couldn’t open the local copy." }
        }
    }
}

private struct ZoomedPhoto: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> PhotoScrollView { PhotoScrollView(image: image) }
    func updateUIView(_ uiView: PhotoScrollView, context: Context) {}
}

private final class PhotoScrollView: UIScrollView, UIScrollViewDelegate {
    private let picture: UIImageView
    private var viewport = CGSize.zero

    init(image: UIImage) {
        picture = UIImageView(image: image)
        super.init(frame: .zero)
        delegate = self
        contentInsetAdjustmentBehavior = .never
        addSubview(picture)
        contentSize = picture.bounds.size
    }
    required init?(coder: NSCoder) { nil }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { picture }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        if viewport != bounds.size {
            viewport = bounds.size
            let fit = min(bounds.width / picture.bounds.width, bounds.height / picture.bounds.height)
            maximumZoomScale = max(4, fit * 6)
            minimumZoomScale = fit
            zoomScale = fit
        }
        let x = max(0, (bounds.width - picture.frame.width) / 2)
        let y = max(0, (bounds.height - picture.frame.height) / 2)
        let inset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
        if contentInset != inset { contentInset = inset }
    }
}
