import SwiftUI
import WebKit
import UIKit
import Combine

@MainActor
final class WebViewController: ObservableObject {
    @Published var isLoading = false
    @Published var progress = 0.0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var currentURL: URL?

    weak var webView: WKWebView?

    func load(url: URL) {
        guard let webView, webView.url != url else { return }
        isLoading = true
        webView.load(URLRequest(url: url))
    }

    func reload() {
        guard let webView else { return }
        isLoading = true
        webView.reload()
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
}

struct PictaWebView: UIViewRepresentable {
    let initialURL: URL
    @ObservedObject var controller: WebViewController

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = [.audio, .video]
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.websiteDataStore = .default()

        let viewportScript = WKUserScript(
            source: """
            (function() {
              var meta = document.querySelector('meta[name="viewport"]');
              if (!meta) {
                meta = document.createElement('meta');
                meta.name = 'viewport';
                document.head.appendChild(meta);
              }
              meta.content = 'width=device-width, initial-scale=1.0, viewport-fit=cover';
            })();
            """,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(viewportScript)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        context.coordinator.observe(webView: webView)
        controller.webView = webView
        controller.currentURL = initialURL
        webView.load(URLRequest(url: initialURL, cachePolicy: .useProtocolCachePolicy))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Solo navegar cuando cambia la URL solicitada por la pestaña. No comparar
        // con uiView.url porque la navegación interna normal de Picta cambiaría esa URL.
        context.coordinator.setRequestedURL(initialURL, in: uiView)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let parent: PictaWebView
        private var lastRequestedURL: URL
        private var progressObserver: NSKeyValueObservation?
        private var backObserver: NSKeyValueObservation?
        private var forwardObserver: NSKeyValueObservation?

        init(_ parent: PictaWebView) {
            self.parent = parent
            self.lastRequestedURL = parent.initialURL
        }

        func setRequestedURL(_ url: URL, in webView: WKWebView) {
            guard url != lastRequestedURL else { return }
            lastRequestedURL = url
            parent.controller.isLoading = true
            webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy))
        }

        func observe(webView: WKWebView) {
            progressObserver = webView.observe(\.estimatedProgress, options: .new) { [weak self] view, _ in
                Task { @MainActor in self?.parent.controller.progress = view.estimatedProgress }
            }
            backObserver = webView.observe(\.canGoBack, options: .new) { [weak self] view, _ in
                Task { @MainActor in self?.parent.controller.canGoBack = view.canGoBack }
            }
            forwardObserver = webView.observe(\.canGoForward, options: .new) { [weak self] view, _ in
                Task { @MainActor in self?.parent.controller.canGoForward = view.canGoForward }
            }
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            parent.controller.reload()
            // El control se cierra en didFinish/didFail, no con un temporizador arbitrario.
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.controller.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.controller.isLoading = false
            parent.controller.progress = 1
            parent.controller.currentURL = webView.url
            webView.scrollView.refreshControl?.endRefreshing()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            finishWithError(webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            finishWithError(webView)
        }

        private func finishWithError(_ webView: WKWebView) {
            parent.controller.isLoading = false
            webView.scrollView.refreshControl?.endRefreshing()
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if ["mailto", "tel"].contains(url.scheme?.lowercased() ?? "") {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            let host = (url.host ?? "").lowercased()
            let isPictaDomain = host == "picta.cu" || host.hasSuffix(".picta.cu")
            if !isPictaDomain && navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                let host = (url.host ?? "").lowercased()
                if host == "picta.cu" || host.hasSuffix(".picta.cu") {
                    webView.load(URLRequest(url: url))
                } else {
                    UIApplication.shared.open(url)
                }
            }
            return nil
        }
    }
}
