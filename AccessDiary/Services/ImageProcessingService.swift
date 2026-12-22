import Foundation
import UIKit

enum ImageProcessingService {
    /// Resizes and compresses user-selected photos off the main actor so SwiftData stays fast.
    static func compressJPEGData(from rawData: Data, maxDimension: CGFloat = 1600, quality: CGFloat = 0.78) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: rawData) else { return nil }
            let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
            let longestSide = max(pixelSize.width, pixelSize.height)
            let scale = longestSide > maxDimension ? (maxDimension / longestSide) : 1.0
            let targetSize = CGSize(
                width: max(1, floor(pixelSize.width * scale)),
                height: max(1, floor(pixelSize.height * scale))
            )

            let format = UIGraphicsImageRendererFormat()
            format.scale = 1.0
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
            let resized = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            return resized.jpegData(compressionQuality: quality)
        }.value
    }
}
