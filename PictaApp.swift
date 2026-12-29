import SwiftUI
import WebKit
import AVFoundation

@main
struct PictaApp: App {
    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }
    var body: some Scene {
        WindowGroup {
            TabView {
                Portada().tabItem { Label("Videos", systemImage: "play.rectangle") }
                Web(url: URL(string: "https://www.picta.cu")!)
                    .tabItem { Label("Web / Cuenta", systemImage: "person.circle") }
            }
        }
    }
}

struct Video: Decodable, Identifiable {
    let nombre: String
    let slug_url: String
    let url_imagen: String?
    let duracion: String?
    var id: String { slug_url }
    var pagina: URL? { URL(string: "https://www.picta.cu/medias/" + slug_url) }
    var miniatura: URL? { url_imagen.flatMap { URL(string: $0 + "_350x200") } }
}

struct Respuesta: Decodable { let results: [Video] }

@MainActor
final class Modelo: ObservableObject {
    @Published var videos: [Video] = []
    @Published var error: String?
    @Published var cargando = false
    private var pagina = 1

    func cargar(desdeCero: Bool = false) async {
        if cargando { return }
        cargando = true
        defer { cargando = false }
        if desdeCero { pagina = 1 }
        let url = URL(string: "https://api.picta.cu/v2/publicacion/?page=\(pagina)&page_size=20&ordering=-fecha_publicado")!
        do {
            let (datos, respuesta) = try await URLSession.shared.data(from: url)
            let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
            guard codigo == 200 else {
                error = "El servidor respondió \(codigo)"
                return
            }
            let nuevos = try JSONDecoder().decode(Respuesta.self, from: datos).results
            if desdeCero { videos = [] }
            let vistos = Set(videos.map(\.id))
            videos += nuevos.filter { !vistos.contains($0.id) }
            pagina += 1
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct Portada: View {
    @StateObject private var modelo = Modelo()
    @State private var filtro = ""

    private var visibles: [Video] {
        filtro.isEmpty ? modelo.videos
            : modelo.videos.filter { $0.nombre.localizedCaseInsensitiveContains(filtro) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let error = modelo.error {
                    Text(error).foregroundStyle(.red)
                }
                ForEach(visibles) { video in
                    NavigationLink {
                        if let url = video.pagina {
                            Web(url: url).navigationTitle(video.nombre)
                                .navigationBarTitleDisplayMode(.inline)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: video.miniatura) { imagen in
                                imagen.resizable().scaledToFill()
                            } placeholder: { Color.gray.opacity(0.3) }
                            .frame(width: 120, height: 68)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading) {
                                Text(video.nombre).lineLimit(2)
                                Text(video.duracion ?? "").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Button(modelo.cargando ? "Cargando…" : "Cargar más") {
                    Task { await modelo.cargar() }
                }
                .disabled(modelo.cargando)
            }
            .navigationTitle("Picta")
            .searchable(text: $filtro, prompt: "Filtrar lo cargado")
            .refreshable { await modelo.cargar(desdeCero: true) }
            .task { if modelo.videos.isEmpty { await modelo.cargar() } }
        }
    }
}

struct Web: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinador { Coordinador() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.preferences.isElementFullscreenEnabled = true
        let web = WKWebView(frame: .zero, configuration: config)
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinador: NSObject, WKUIDelegate {
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
            return nil
        }
    }
}
