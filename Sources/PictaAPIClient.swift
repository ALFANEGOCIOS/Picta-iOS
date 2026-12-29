import Foundation

enum PictaAPIError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case decodingFailed(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "La dirección de la API de Picta no es válida."
        case .httpStatus(let code):
            return "El servidor respondió con código HTTP \(code)."
        case .decodingFailed(let error):
            return "No se pudo interpretar la respuesta de Picta: \(error.localizedDescription)"
        }
    }
}

/// Cliente HTTP basado exclusivamente en los endpoints GET verificados en api.picta.cu.
/// No incluye login, renovación de tokens, cierre de sesión, envío de votos ni POST
/// de visitas/reproducciones porque esos esquemas aún no están documentados.
actor PictaAPIClient {
    static let shared = PictaAPIClient()

    private let baseURL = URL(string: "https://api.picta.cu")!
    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
    }

    private func get<T: Decodable>(
        path: String,
        queryItems: [URLQueryItem] = []
    ) async throws -> T {
        // Construir la ruta relativa evita que appendingPathComponent trate
        // "/v2/..." como un único componente y codifique separadores.
        guard let endpointURL = URL(string: path, relativeTo: baseURL)?.absoluteURL,
              var components = URLComponents(url: endpointURL, resolvingAgainstBaseURL: false) else {
            throw PictaAPIError.invalidURL
        }

        if !queryItems.isEmpty {
            components.queryItems = (components.queryItems ?? []) + queryItems
        }

        guard let url = components.url else {
            throw PictaAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Nota: Si la sesión usa cookies del navegador o token Bearer,
        // deberá inyectarse aquí cuando se documente el flujo oficial de autenticación.

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw PictaAPIError.invalidURL
        }
        guard (200...299).contains(http.statusCode) else {
            throw PictaAPIError.httpStatus(http.statusCode)
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw PictaAPIError.decodingFailed(error)
        }
    }

    // MARK: - A. Publicaciones y contenido

    /// GET /v2/publicacion/
    func fetchPublications(
        page: Int = 1,
        pageSize: Int = 20,
        ids: [Int]? = nil,
        canalNombreRaw: String? = nil,
        slugUrlRaw: String? = nil,
        ordering: String? = nil
    ) async throws -> PictaPaginatedResponse<PictaPublication> {
        var items = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "page_size", value: String(pageSize))
        ]
        if let ids, !ids.isEmpty {
            items.append(URLQueryItem(name: "id__in", value: ids.map(String.init).joined(separator: ",")))
        }
        if let canalNombreRaw, !canalNombreRaw.isEmpty {
            items.append(URLQueryItem(name: "canal_nombre_raw", value: canalNombreRaw))
        }
        if let slugUrlRaw, !slugUrlRaw.isEmpty {
            items.append(URLQueryItem(name: "slug_url_raw", value: slugUrlRaw))
        }
        if let ordering, !ordering.isEmpty {
            items.append(URLQueryItem(name: "ordering", value: ordering))
        }
        return try await get(path: "/v2/publicacion/", queryItems: items)
    }

    /// GET /v2/seccion/
    func fetchSections() async throws -> PictaPaginatedResponse<PictaSection> {
        try await get(
            path: "/v2/seccion/",
            queryItems: [
                URLQueryItem(name: "activo", value: "true"),
                URLQueryItem(name: "ordering", value: "-prioridad"),
                URLQueryItem(name: "page_size", value: "5"),
                URLQueryItem(name: "for_today", value: "true"),
                URLQueryItem(name: "page", value: "1")
            ]
        )
    }

    /// GET /v2/lista_reproduccion_canal/
    func fetchChannelPlaylists() async throws -> PictaPaginatedResponse<PictaPlaylistItem> {
        try await get(path: "/v2/lista_reproduccion_canal/")
    }

    /// GET /v2/lista_reproduccion_canal/listar_recomendados/
    func fetchRecommendations(
        idPublicacion: Int,
        tipologiaNombre: String = "capitulo"
    ) async throws -> PictaResultsResponse<PictaPublication> {
        try await get(
            path: "/v2/lista_reproduccion_canal/listar_recomendados/",
            queryItems: [
                URLQueryItem(name: "id_publicacion", value: String(idPublicacion)),
                URLQueryItem(name: "tipologia_nombre", value: tipologiaNombre)
            ]
        )
    }

    // MARK: - B. Usuario autenticado

    /// GET /v2/usuario/me/
    /// Pendiente: login, refresh de tokens y logout aún no están documentados.
    func fetchCurrentUser() async throws -> PictaUserProfile {
        try await get(path: "/v2/usuario/me/")
    }

    // MARK: - C. Comentarios

    /// GET /v2/comentario/
    func fetchComments(
        publicacionId: Int,
        page: Int = 1,
        pageSize: Int = 10
    ) async throws -> PictaPaginatedResponse<PictaComment> {
        try await get(
            path: "/v2/comentario/",
            queryItems: [
                URLQueryItem(name: "publicacion_id", value: String(publicacionId)),
                URLQueryItem(name: "page", value: String(page)),
                URLQueryItem(name: "page_size", value: String(pageSize))
            ]
        )
    }

    // MARK: - D. Canales y suscripciones

    /// GET /v2/canal/es_miembro/
    func checkChannelMembership(canalId: Int) async throws -> PictaMembershipStatus {
        try await get(
            path: "/v2/canal/es_miembro/",
            queryItems: [URLQueryItem(name: "canal_id", value: String(canalId))]
        )
    }

    /// GET /v2/suscripcion/
    func fetchSubscriptions(
        canalId: Int? = nil,
        usuarioNombreRaw: String? = nil
    ) async throws -> PictaPaginatedResponse<PictaSubscription> {
        var items: [URLQueryItem] = []
        if let canalId {
            items.append(URLQueryItem(name: "canal_id", value: String(canalId)))
        }
        if let usuarioNombreRaw, !usuarioNombreRaw.isEmpty {
            items.append(URLQueryItem(name: "usuario_nombre_raw", value: usuarioNombreRaw))
        }
        return try await get(path: "/v2/suscripcion/", queryItems: items)
    }

    // MARK: - E. Valoraciones (solo lectura)

    /// GET /v2/voto/
    /// Pendiente: operación para enviar un voto aún no está documentada.
    func fetchVote(usuarioId: Int, publicacionId: Int) async throws -> PictaPaginatedResponse<PictaVoteStatus> {
        try await get(
            path: "/v2/voto/",
            queryItems: [
                URLQueryItem(name: "usuario_id", value: String(usuarioId)),
                URLQueryItem(name: "publicacion_id", value: String(publicacionId))
            ]
        )
    }

    // MARK: - F. Pendientes de esquema JSON
    // - POST /v1/visita/ (cuerpo JSON por documentar)
    // - POST /v1/reproduccion/ (cuerpo JSON por documentar)
    // - Socket.IO en https://natio.picta.cu/socket.io/ (eventos y auth por documentar)
}
