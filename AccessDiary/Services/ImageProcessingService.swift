import Foundation
import UIKit

enum ImageProcessingService {
    /// Resizes and compresses user-selected photos off the main actor so SwiftData stays fast.
    static func compressJPEGData(from rawData: Data, maxDimension: CGFloat = 1600, quality: CGFloat = 0.78) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: rawData) else { return nil }
            let size = image.size
            let longestSide = max(size.width, size.height)
            let scale = longestSide > maxDimension ? (maxDimension / longestSide) : 1.0
            let targetSize = CGSize(width: floor(size.width * scale), height: floor(size.height * scale))

            let renderer = UIGraphicsImageRenderer(size: targetSize)
            let resized = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            return resized.jpegData(compressionQuality: quality)
        }.value
    }
}
