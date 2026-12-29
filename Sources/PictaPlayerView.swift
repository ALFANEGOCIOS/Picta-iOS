import SwiftUI
import AVKit
import AVFoundation

#if PLAYER_DASH
import UPlayer
#endif

/// Pantalla de reproducción compartida. Cada target usa un motor distinto:
/// PictaNative = AVPlayer directo (HLS/MP4); PictaDASH = UPlayer (MPD -> HLS virtual).
struct PictaPlayerSheet: View {
    let publication: PictaPublication

    @Environment(\.dismiss) private var dismiss
    @State private var showWebFallback = false

    var body: some View {
        NavigationStack {
            Group {
                #if PLAYER_DASH
                if let manifestURL = publication.manifestURL {
                    VStack(spacing: 0) {
                        DASHPlayerView(url: manifestURL)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(16 / 9, contentMode: .fit)
                        Text("Motor DASH experimental. UPlayer no implementa DRM/CENC; si Picta exige descifrado para este vídeo, la reproducción puede fallar.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .padding(.horizontal)
                        playerInformation
                    }
                } else {
                    unavailableSource(message: "La API no devolvió una URL MPD válida para esta publicación.")
                }
                #else
                if let mediaURL = publication.avPlayerCompatibleURL {
                    VStack(spacing: 0) {
                        NativeAVPlayerView(url: mediaURL)
                            .aspectRatio(16 / 9, contentMode: .fit)
                        playerInformation
                    }
                } else {
                    unavailableSource(message: nativeUnsupportedMessage)
                }
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color.black)
            .navigationTitle(publication.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .sheet(isPresented: $showWebFallback) {
                if let webURL = publication.webURL {
                    PictaWebPlayerSheet(url: webURL, title: publication.displayTitle)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "link")
                        Text("No hay dirección web disponible.")
                    }
                    .padding()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var playerInformation: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(publication.displayTitle)
                .font(.headline)
            if let channel = publication.displayChannel {
                Text(channel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let duration = publication.duracion {
                Label(duration, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private func unavailableSource(message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "video.slash")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)
            Text("No se puede reproducir con este motor")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if publication.webURL != nil {
                Button {
                    showWebFallback = true
                } label: {
                    Label("Probar reproductor oficial de Picta", systemImage: "safari")
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.88, green: 0.11, blue: 0.28))
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    #if !PLAYER_DASH
    private var nativeUnsupportedMessage: String {
        if let manifest = publication.urlManifiesto,
           URL(string: manifest)?.pathExtension.lowercased() == "mpd" {
            return "Picta entrega este vídeo mediante MPEG-DASH (.mpd). AVPlayer no admite MPD directamente. Esta versión solo prueba fuentes HLS (.m3u8) o MP4 directas."
        }
        return "La API no proporcionó una URL HLS o MP4 directa que AVPlayer pueda reproducir."
    }
    #endif
}

private struct NativeAVPlayerView: View {
    let url: URL
    @State private var player: AVPlayer

    init(url: URL) {
        self.url = url
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                do {
                    try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                    try AVAudioSession.sharedInstance().setActive(true)
                } catch {
                    // La reproducción sigue siendo posible aunque no se pueda activar la sesión de audio.
                }
                player.play()
            }
            .onDisappear {
                player.pause()
            }
    }
}

#if PLAYER_DASH
private struct DASHPlayerView: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true

        let engine = UPlayer()
        let processors = UPlayerAssetProcessorsQueue()
        processors.add(processor: UPlayerMetadataDownloader(id: "metadataDownloader"))
        processors.add(processor: UPlayerMPDParser(id: "mpdParser"))
        processors.add(processor: UPlayerSegmentBaseHLSGenerator(id: "segmentBaseGenerator"))
        processors.add(processor: UPlayerMPDToMP4Resolver(id: "mp4Resolver"))
        processors.add(processor: UPlayerHLSGenerator(id: "hlsGenerator"))
        engine.assetProcessorsQueue = processors

        controller.player = engine.avPlayer
        context.coordinator.engine = engine
        engine.play(url: url)
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        // La URL queda fijada al crear esta pantalla; SwiftUI no debe reiniciar el pipeline.
    }

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.engine?.stop()
        controller.player?.pause()
        controller.player = nil
    }

    final class Coordinator {
        var engine: UPlayer?
    }
}
#endif
