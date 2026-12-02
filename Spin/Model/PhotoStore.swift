import SwiftUI
import PhotosUI
import Observation

/// Keeps the photo collection in the app's Documents folder:
///   Photos/  original files (full resolution, untouched)
///   Thumbs/  900 px JPEG thumbnails for the wheel and grid
///   library.json  the index
@MainActor
@Observable
final class PhotoStore {
    private(set) var items: [PhotoItem] = []
    private(set) var importTotal = 0
    private(set) var importDone = 0
    var isImporting: Bool { importTotal > 0 }

    private let thumbCache = NSCache<NSString, UIImage>()
    let photosDir: URL
    let thumbsDir: URL
    private let indexURL: URL

    init() {
        let docs = URL.documentsDirectory
        photosDir = docs.appending(path: "Photos", directoryHint: .isDirectory)
        thumbsDir = docs.appending(path: "Thumbs", directoryHint: .isDirectory)
        indexURL = docs.appending(path: "library.json")
        let fm = FileManager.default
        try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: thumbsDir, withIntermediateDirectories: true)
        thumbCache.countLimit = 160
        load()
    }

    // MARK: Queries

    func items(for mood: Mood?) -> [PhotoItem] {
        guard let mood else { return items }
        return items.filter { $0.mood == mood }
    }

    func url(for item: PhotoItem) -> URL {
        photosDir.appending(path: item.fileName)
    }

    func cachedThumbnail(for item: PhotoItem) -> UIImage? {
        thumbCache.object(forKey: item.id.uuidString as NSString)
    }

    func thumbnail(for item: PhotoItem) async -> UIImage? {
        let key = item.id.uuidString as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        let path = thumbsDir.appending(path: item.thumbName).path(percentEncoded: false)
        let image = await Task.detached(priority: .userInitiated) {
            UIImage(contentsOfFile: path)?.preparingForDisplay()
        }.value
        if let image { thumbCache.setObject(image, forKey: key) }
        return image
    }

    /// Decodes the original file. `maxPixel` caps the longest side so very large
    /// (48 MP) photos don't exhaust memory; 12 and 24 MP shots load at native size.
    func fullImage(for item: PhotoItem, maxPixel: Int) async -> UIImage? {
        let url = url(for: item)
        return await Task.detached(priority: .userInitiated) {
            ImageProcessor.downsample(url: url, maxPixel: maxPixel)
        }.value
    }

    // MARK: Import / delete

    func importPhotos(_ selection: [PhotosPickerItem]) async {
        guard !selection.isEmpty else { return }
        importTotal = selection.count
        importDone = 0
        let pDir = photosDir
        let tDir = thumbsDir
        for pick in selection {
            if let data = try? await pick.loadTransferable(type: Data.self) {
                let result = await Task.detached(priority: .userInitiated) {
                    ImageProcessor.ingest(data: data, photosDir: pDir, thumbsDir: tDir)
                }.value
                if let result {
                    thumbCache.setObject(result.thumb, forKey: result.item.id.uuidString as NSString)
                    items.append(result.item)
                }
            }
            importDone += 1
        }
        items.sort { $0.sortDate < $1.sortDate }
        save()
        importTotal = 0
        importDone = 0
    }

    func delete(_ ids: Set<UUID>) {
        let fm = FileManager.default
        for item in items where ids.contains(item.id) {
            try? fm.removeItem(at: photosDir.appending(path: item.fileName))
            try? fm.removeItem(at: thumbsDir.appending(path: item.thumbName))
            thumbCache.removeObject(forKey: item.id.uuidString as NSString)
        }
        items.removeAll { ids.contains($0.id) }
        save()
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([PhotoItem].self, from: data) else { return }
        let fm = FileManager.default
        items = decoded
            .filter { fm.fileExists(atPath: photosDir.appending(path: $0.fileName).path(percentEncoded: false)) }
            .sorted { $0.sortDate < $1.sortDate }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}
