import Foundation
import UIKit
import ImageIO

/// Encodes opaque sRGB values while continuing to recognize older preset names.
enum LauncherAccent {
    static let defaultRGB: UInt32 = 0xC9A96E

    static func rgb(from value: String) -> UInt32? {
        switch value.lowercased() {
        case "green": return 0x1DBA6B // preserve a previously selected custom accent
        case "blue": return 0x55A8FF
        case "purple": return 0xBC8CFF
        case "orange": return 0xFFA457
        default:
            let hex = value.hasPrefix("#") ? String(value.dropFirst()) : value
            guard hex.count == 6, hex.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
            return UInt32(hex, radix: 16)
        }
    }

    static func hex(from color: UIColor) -> String? {
        let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        guard let rgb = resolved.cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                    intent: .defaultIntent, options: nil),
              let values = rgb.components, values.count >= 3 else { return nil }
        func byte(_ value: CGFloat) -> Int { Int((min(1, max(0, value)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(values[0]), byte(values[1]), byte(values[2]))
    }
}

/// Photos are copied into the app's private container, not referenced by a
/// temporary Photos URL. Re-encoding removes metadata and bounds memory usage.
enum LauncherBackground {
    static var fileURL: URL { Paths.files.appending(path: "launcher-background.jpg") }

    static func prepare(imageData: Data) throws -> Data {
        guard imageData.count <= 50_000_000,
              let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 2560,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary),
              let data = UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.85)
        else { throw BackgroundError.invalidImage }
        return data
    }

    static func save(jpegData: Data, to url: URL = fileURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try jpegData.write(to: url, options: .atomic)
    }

    static func remove(at url: URL = fileURL) throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    enum BackgroundError: LocalizedError {
        case invalidImage
        var errorDescription: String? {
            String(localized: "Could not read the image. Choose a photo smaller than 50 MB.")
        }
    }
}
