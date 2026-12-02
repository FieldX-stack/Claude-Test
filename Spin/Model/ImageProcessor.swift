import UIKit
import ImageIO
import UniformTypeIdentifiers

/// Background image work: saving originals, making thumbnails, reading EXIF dates,
/// and classifying each photo's mood from its colours.
enum ImageProcessor {
    struct Ingested {
        let item: PhotoItem
        let thumb: UIImage
    }

    static func ingest(data: Data, photosDir: URL, thumbsDir: URL) -> Ingested? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }

        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        var width = props[kCGImagePropertyPixelWidth] as? Int ?? 0
        var height = props[kCGImagePropertyPixelHeight] as? Int ?? 0
        let orientation = props[kCGImagePropertyOrientation] as? UInt32 ?? 1
        if (5...8).contains(orientation) { swap(&width, &height) }

        var ext = "jpg"
        if let type = CGImageSourceGetType(source),
           let preferred = UTType(type as String)?.preferredFilenameExtension {
            ext = preferred
        }

        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 900,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else { return nil }
        let thumb = UIImage(cgImage: cgThumb)

        let id = UUID()
        let fileName = "\(id.uuidString).\(ext)"
        let thumbName = "\(id.uuidString).jpg"
        do {
            try data.write(to: photosDir.appending(path: fileName), options: .atomic)
            if let jpeg = thumb.jpegData(compressionQuality: 0.85) {
                try jpeg.write(to: thumbsDir.appending(path: thumbName), options: .atomic)
            }
        } catch {
            return nil
        }

        if width == 0 || height == 0 {
            width = cgThumb.width
            height = cgThumb.height
        }

        let item = PhotoItem(
            id: id,
            fileName: fileName,
            thumbName: thumbName,
            dateTaken: exifDate(props),
            dateAdded: .now,
            mood: classify(cgThumb),
            pixelWidth: width,
            pixelHeight: height,
            aspect: Double(cgThumb.width) / Double(max(cgThumb.height, 1))
        )
        return Ingested(item: item, thumb: thumb.preparingForDisplay() ?? thumb)
    }

    static func downsample(url: URL, maxPixel: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(maxPixel, 256),
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: EXIF

    private static let exifFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f
    }()

    static func exifDate(_ props: [CFString: Any]) -> Date? {
        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let s = exif[kCGImagePropertyExifDateTimeOriginal] as? String,
           let d = exifFormatter.date(from: s) {
            return d
        }
        if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any],
           let s = tiff[kCGImagePropertyTIFFDateTime] as? String,
           let d = exifFormatter.date(from: s) {
            return d
        }
        return nil
    }

    // MARK: Mood

    /// Averages a 16×16 version of the photo: dark → moody, saturated → intense,
    /// light and soft → bright, warm → cozy.
    static func classify(_ image: CGImage) -> Mood {
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(
                data: buffer.baseAddress,
                width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return .cozy }

        var brightness = 0.0, saturation = 0.0, warmth = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255
            let g = Double(pixels[i + 1]) / 255
            let b = Double(pixels[i + 2]) / 255
            let mx = max(r, g, b), mn = min(r, g, b)
            brightness += mx
            saturation += mx > 0 ? (mx - mn) / mx : 0
            warmth += r - b
        }
        let n = Double(side * side)
        brightness /= n; saturation /= n; warmth /= n

        if brightness < 0.33 { return .moody }
        if saturation > 0.5 && brightness > 0.45 { return .intense }
        if brightness > 0.7 && saturation < 0.4 { return .bright }
        if warmth > 0.04 { return .cozy }
        return brightness > 0.58 ? .bright : .moody
    }
}

extension UIImage {
    /// Tiny version used as a soft, blurred ambient glow.
    func tiny(_ side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            draw(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
    }
}
