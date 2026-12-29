import SwiftUI

struct PictaTab: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let path: String
}

struct PlayerSheetItem: Identifiable {
    let id = UUID()
    let publication: PictaPublication
}

struct ContentView: View {
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @State private var selectedTabId = "home"
    @State private var currentWebURL = URL(string: "https://www.picta.cu/")!
    @StateObject private var webController = WebViewController()
    @State private var playerItem: PlayerSheetItem?

    private let baseURL = URL(string: "https://www.picta.cu")!
    private let accent = Color(red: 0.88, green: 0.11, blue: 0.28)
    private let tabs: [PictaTab] = [
        .init(id: "home", title: "Inicio", icon: "house.fill", path: "/"),
        .init(id: "videos", title: "Videos", icon: "play.rectangle.fill", path: "/medias"),
        .init(id: "live", title: "En Vivo", icon: "dot.radiowaves.left.and.right", path: "/live"),
        .init(id: "channels", title: "Canales", icon: "tv.fill", path: "/channels"),
        .init(id: "account", title: "Perfil", icon: "person.crop.circle.fill", path: "/profile")
    ]

    var body: some View {
        ZStack {
            if networkMonitor.isConnected {
                VStack(spacing: 0) {
                    if selectedTabId == "videos" {
                        PictaFeedView(onPlayPublication: { publication in
                            playerItem = PlayerSheetItem(publication: publication)
                        }, onOpenInWebPlayer: { url, title in
                            selectedTabId = "home"
                            currentWebURL = url
                        })
                    } else {
                        if webController.isLoading && webController.progress < 1 {
                            ProgressView(value: webController.progress)
                                .progressViewStyle(.linear)
                                .tint(accent)
                        }
                        PictaWebView(initialURL: currentWebURL, controller: webController)
                            .ignoresSafeArea(edges: .bottom)
                    }

                    Divider()
                    HStack(spacing: 0) {
                        ForEach(tabs) { tab in
                            Button {
                                selectedTabId = tab.id
                                if tab.id != "videos" {
                                    currentWebURL = URL(string: tab.path, relativeTo: baseURL) ?? baseURL
                                }
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 18, weight: .medium))
                                    Text(tab.title)
                                        .font(.system(size: 10, weight: .medium))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .foregroundStyle(selectedTabId == tab.id ? accent : Color.secondary)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .background(.ultraThinMaterial)
                }
                .sheet(item: $playerItem) { item in
                    PictaPlayerSheet(publication: item.publication)
                }
            } else {
                OfflineFallbackView {
                    if selectedTabId == "videos" {
                        selectedTabId = "home"
                        currentWebURL = baseURL
                    }
                    webController.reload()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct PictaWebPlayerSheet: View {
    let url: URL
    let title: String
    @Environment(\.dismiss) private var dismiss
    @StateObject private var playerController = WebViewController()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if playerController.isLoading && playerController.progress < 1 {
                    ProgressView(value: playerController.progress)
                        .progressViewStyle(.linear)
                        .tint(Color(red: 0.88, green: 0.11, blue: 0.28))
                }
                PictaWebView(initialURL: url, controller: playerController)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }
}

struct OfflineFallbackView: View {
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("Sin conexión a Picta")
                .font(.title3.weight(.semibold))
            Text("Verifica tus datos móviles o Wi-Fi para continuar.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button(action: onRetry) {
                Label("Reintentar", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.88, green: 0.11, blue: 0.28))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
