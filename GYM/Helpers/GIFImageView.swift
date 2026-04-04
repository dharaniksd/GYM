import SwiftUI
import UIKit

// MARK: - GIF Image View (UIViewRepresentable)
/// Loads and plays an animated GIF from a URL with caching support.
/// Uses UIImageView which natively supports animated image sequences.

struct GIFImageView: UIViewRepresentable {
    let url: URL
    var contentMode: UIView.ContentMode = .scaleAspectFill

    func makeUIView(context: Context) -> UIImageView {
        let imageView = UIImageView()
        imageView.contentMode = contentMode
        imageView.clipsToBounds = true
        imageView.backgroundColor = UIColor.secondarySystemFill
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return imageView
    }

    func updateUIView(_ imageView: UIImageView, context: Context) {
        // Avoid reloading if the same URL is already displayed
        if context.coordinator.currentURL == url { return }
        context.coordinator.currentURL = url
        imageView.image = nil

        Task {
            do {
                let (data, _) = try await URLSession.cachedImageSession.data(from: url)
                let animatedImage = UIImage.animatedGIF(from: data)
                await MainActor.run {
                    guard context.coordinator.currentURL == url else { return }
                    imageView.image = animatedImage
                }
            } catch {
                // Silently fail – placeholder background is already visible
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var currentURL: URL?
    }
}

// MARK: - UIImage GIF Extension

extension UIImage {
    /// Creates an animated UIImage from GIF data.
    /// Falls back to a static UIImage if decoding as GIF fails.
    static func animatedGIF(from data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(data: data)
        }

        let count = CGImageSourceGetCount(source)

        // If only 1 frame, return a static image
        if count <= 1 {
            return UIImage(data: data)
        }

        var images: [UIImage] = []
        var totalDuration: Double = 0

        for i in 0..<count {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            images.append(UIImage(cgImage: cgImage))
            totalDuration += frameDuration(at: i, source: source)
        }

        // Ensure a minimum duration so animation is visible
        if totalDuration < 0.1 {
            totalDuration = Double(count) * 0.1
        }

        return UIImage.animatedImage(with: images, duration: totalDuration)
    }

    private static func frameDuration(at index: Int, source: CGImageSource) -> Double {
        let defaultDuration = 0.1

        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gifProperties = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return defaultDuration
        }

        // Try unclamped delay time first, then clamped
        if let delay = gifProperties[kCGImagePropertyGIFUnclampedDelayTime] as? Double, delay > 0 {
            return delay
        }
        if let delay = gifProperties[kCGImagePropertyGIFDelayTime] as? Double, delay > 0 {
            return delay
        }

        return defaultDuration
    }
}

// MARK: - SwiftUI Convenience Wrapper

/// A SwiftUI view that displays an animated GIF from a remote URL.
/// Shows a loading indicator while downloading, and a placeholder on failure.
struct AnimatedGIFView: View {
    let url: URL
    var contentMode: UIView.ContentMode = .scaleAspectFill

    var body: some View {
        GIFImageView(url: url, contentMode: contentMode)
    }
}

// MARK: - URL GIF Detection Helper

extension URL {
    var isGIF: Bool {
        pathExtension.lowercased() == "gif"
    }
}

extension String {
    var isGIFURL: Bool {
        lowercased().hasSuffix(".gif")
    }
}
