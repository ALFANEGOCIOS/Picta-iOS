import SwiftUI

enum PictaSearchMode: String, CaseIterable, Identifiable {
    case title = "Título"
    case channel = "Canal"
    case slug = "Slug"

    var id: String { rawValue }

    var prompt: String {
        switch self {
        case .title: return "Buscar título, serie o palabra clave..."
        case .channel: return "Nombre exacto del canal (canal_nombre_raw)"
        case .slug: return "Slug de la publicación (slug_url_raw)"
        }
    }
}

struct PictaFeedView: View {
    let onPlayPublication: (PictaPublication) -> Void
    let onOpenInWebPlayer: (URL, String) -> Void

    @State private var publications: [PictaPublication] = []
    @State private var currentPage = 1
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var searchMode: PictaSearchMode = .title
    @State private var selectedForComments: PictaPublication?

    private var filteredPublications: [PictaPublication] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard searchMode == .title && !query.isEmpty else {
            return publications
        }
        let normalizedQuery = query.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return publications.filter { item in
            let fields = [item.displayTitle, item.descripcion ?? "", item.displayChannel ?? "", item.slugUrl ?? ""]
            return fields.contains {
                $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    .contains(normalizedQuery)
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Modo de búsqueda", selection: $searchMode) {
                    ForEach(PictaSearchMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .onChange(of: searchMode) { _ in
                    // Cambiar el modo también debe limpiar el filtro anterior del servidor.
                    Task { await reload() }
                }

                Group {
                    if isLoading && publications.isEmpty {
                        ProgressView("Consultando api.picta.cu...")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if let errorMessage, publications.isEmpty {
                        VStack(spacing: 14) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text("No se pudo cargar el catálogo nativo")
                                .font(.headline)
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                            HStack(spacing: 12) {
                                Button("Reintentar") {
                                    Task { await reload() }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color(red: 0.88, green: 0.11, blue: 0.28))

                                if let webURL = URL(string: "https://www.picta.cu") {
                                    Button("Abrir versión web") {
                                        onOpenInWebPlayer(webURL, "Picta Web")
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if filteredPublications.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 34))
                                .foregroundStyle(.secondary)
                            Text("Sin coincidencias para \"\(searchText)\"")
                                .font(.headline)
                            if searchMode == .title && hasMore {
                                Text("La búsqueda por título filtra en las páginas cargadas. Carga la siguiente página para seguir buscando.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 32)
                                Button("Cargar más resultados") {
                                    Task { await loadMore() }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color(red: 0.88, green: 0.11, blue: 0.28))
                            }
                            Button("Limpiar búsqueda") {
                                searchText = ""
                                if searchMode != .title {
                                    Task { await reload() }
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List {
                            ForEach(filteredPublications) { item in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(item.displayTitle)
                                        .font(.headline)
                                        .foregroundStyle(.primary)

                                    if let imageURL = item.imageURL {
                                        AsyncImage(url: imageURL) { phase in
                                            switch phase {
                                            case .success(let image):
                                                image.resizable().scaledToFill()
                                            case .failure:
                                                Rectangle().fill(Color.secondary.opacity(0.15))
                                                    .overlay(Image(systemName: "play.rectangle").foregroundStyle(.secondary))
                                            case .empty:
                                                Rectangle().fill(Color.secondary.opacity(0.10))
                                                    .overlay(ProgressView())
                                            @unknown default:
                                                Rectangle().fill(Color.secondary.opacity(0.10))
                                            }
                                        }
                                        .frame(height: 170)
                                        .frame(maxWidth: .infinity)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }

                                    if let canal = item.displayChannel {
                                        Text(canal)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    if let descripcion = item.descripcion, !descripcion.isEmpty {
                                        Text(descripcion)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }

                                    HStack(spacing: 12) {
                                        if item.manifestURL != nil || item.webURL != nil {
                                            Button {
                                                onPlayPublication(item)
                                            } label: {
                                                Label("Reproducir", systemImage: "play.fill")
                                                    .font(.caption.weight(.semibold))
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(Color(red: 0.88, green: 0.11, blue: 0.28))
                                        }

                                        Button {
                                            selectedForComments = item
                                        } label: {
                                            Label("Comentarios", systemImage: "text.bubble")
                                                .font(.caption.weight(.medium))
                                        }
                                        .buttonStyle(.bordered)
                                    }
                                    .padding(.top, 2)
                                }
                                .padding(.vertical, 6)
                            }

                            if hasMore {
                                HStack {
                                    Spacer()
                                    Button("Cargar más") {
                                        Task { await loadMore() }
                                    }
                                    .disabled(isLoading)
                                    Spacer()
                                }
                            }
                        }
                        .listStyle(.plain)
                        .refreshable {
                            await reload()
                        }
                    }
                }
            }
            .navigationTitle("Catálogo")
            .searchable(text: $searchText, prompt: searchMode.prompt)
            .onSubmit(of: .search) {
                if searchMode != .title {
                    Task { await reload() }
                }
            }
            .task {
                if publications.isEmpty {
                    await reload()
                }
            }
            .sheet(item: $selectedForComments) { publication in
                PictaCommentsSheet(publication: publication)
            }
        }
    }

    private func reload() async {
        currentPage = 1
        hasMore = true
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let response = try await PictaAPIClient.shared.fetchPublications(
                page: 1,
                pageSize: 20,
                canalNombreRaw: searchMode == .channel && !trimmed.isEmpty ? trimmed : nil,
                slugUrlRaw: searchMode == .slug && !trimmed.isEmpty ? trimmed : nil
            )
            publications = response.results
            hasMore = response.next != nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let nextPage = currentPage + 1
        do {
            let response = try await PictaAPIClient.shared.fetchPublications(
                page: nextPage,
                pageSize: 20,
                canalNombreRaw: searchMode == .channel && !trimmed.isEmpty ? trimmed : nil,
                slugUrlRaw: searchMode == .slug && !trimmed.isEmpty ? trimmed : nil
            )
            publications.append(contentsOf: response.results)
            currentPage = nextPage
            hasMore = response.next != nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct PictaCommentsSheet: View {
    let publication: PictaPublication

    @Environment(\.dismiss) private var dismiss
    @State private var comments: [PictaComment] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Cargando comentarios...")
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding()
                } else if comments.isEmpty {
                    Text("No hay comentarios para esta publicación.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    List(comments) { comment in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(comment.usuarioNombre ?? "Usuario")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(comment.texto ?? "")
                                .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Comentarios")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .task {
                isLoading = true
                defer { isLoading = false }
                do {
                    let response = try await PictaAPIClient.shared.fetchComments(
                        publicacionId: publication.id,
                        page: 1,
                        pageSize: 10
                    )
                    comments = response.results
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
