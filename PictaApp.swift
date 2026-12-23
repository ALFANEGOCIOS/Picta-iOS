import SwiftUI
import WebKit
import AVFoundation

@main
struct PictaApp: App {
    init() {
        // Permite oír los videos aunque el iPhone esté en silencio
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            PictaWebView()
                .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}

struct PictaWebView: UIViewRepresentable {
    static let inicio = URL(string: "https://www.picta.cu")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()          // conserva la sesión
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.preferences.isElementFullscreenEnabled = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true

        // Deslizar hacia abajo para recargar
        let refresco = UIRefreshControl()
        refresco.addTarget(context.coordinator,
                           action: #selector(Coordinator.recargar(_:)),
                           for: .valueChanged)
        web.scrollView.refreshControl = refresco
        context.coordinator.web = web

        web.load(URLRequest(url: Self.inicio))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var web: WKWebView?

        @objc func recargar(_ control: UIRefreshControl) {
            if let web, web.url != nil {
                web.reload()
            } else {
                web?.load(URLRequest(url: PictaWebView.inicio))
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.scrollView.refreshControl?.endRefreshing()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!,
                     withError error: Error) {
            mostrar(error, en: webView)
        }

        func webView(_ webView: WKWebView,
                     didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            mostrar(error, en: webView)
        }

        // Abre en la misma vista los enlaces que piden una pestaña nueva
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }

        private func mostrar(_ error: Error, en webView: WKWebView) {
            webView.scrollView.refreshControl?.endRefreshing()
            if (error as NSError).code == NSURLErrorCancelled { return }

            let alerta = UIAlertController(title: "No se pudo cargar",
                                           message: error.localizedDescription,
                                           preferredStyle: .alert)
            alerta.addAction(UIAlertAction(title: "Reintentar", style: .default) { _ in
                webView.load(URLRequest(url: PictaWebView.inicio))
            })
            alerta.addAction(UIAlertAction(title: "Cerrar", style: .cancel))
            webView.window?.rootViewController?.present(alerta, animated: true)
        }
    }
}
