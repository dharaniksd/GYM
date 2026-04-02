import SwiftUI
import WebKit

// MARK: – UIViewRepresentable wrapper

struct YouTubeWebView: UIViewRepresentable {
    let videoId: String
    @Binding var didFailLoad: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.navigationDelegate = context.coordinator
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        guard let url = YouTubeHelper.embedURL(for: videoId) else { return }
        let request = URLRequest(url: url)
        uiView.load(request)
    }

    // MARK: Coordinator

    class Coordinator: NSObject, WKNavigationDelegate {
        var parent: YouTubeWebView
        init(_ parent: YouTubeWebView) { self.parent = parent }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.didFailLoad = true
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.didFailLoad = true
        }
    }
}

// MARK: – Higher-level container with fallback

struct YouTubePlayerView: View {
    let videoId: String
    @State private var didFail = false

    var body: some View {
        if didFail {
            fallbackView
        } else {
            YouTubeWebView(videoId: videoId, didFailLoad: $didFail)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color(.systemFill), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    private var fallbackView: some View {
        VStack(spacing: 12) {
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Video unavailable in-app")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                if let watchURL = YouTubeHelper.watchURL(for: videoId) {
                    Link(destination: watchURL) {
                        Label("Open in YouTube", systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
