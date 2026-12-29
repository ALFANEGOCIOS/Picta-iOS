import Foundation

/// Estructura estándar paginada observada en api.picta.cu (/v2/*)
struct PictaPaginatedResponse<Item: Decodable>: Decodable {
    let count: Int
    let next: String?
    let previous: String?
    let results: [Item]
}

/// Canal de una publicación. En los endpoints observados Picta lo devuelve
/// como objeto en /v2/publicacion/ y como texto en algunas listas.
struct PictaChannelReference: Decodable, Hashable {
    let nombre: String?

    init(from decoder: Decoder) throws {
        if let value = try? decoder.singleValueContainer().decode(String.self) {
            nombre = value
            return
        }
        let object = try decoder.container(keyedBy: CodingKeys.self)
        nombre = try object.decodeIfPresent(String.self, forKey: .nombre)
    }

    private enum CodingKeys: String, CodingKey {
        case nombre
    }
}

/// Campos alineados con la respuesta real observada de GET /v2/publicacion/.
struct PictaPublication: Decodable, Identifiable, Hashable {
    let id: Int
    let nombre: String?
    let slugUrl: String?
    let descripcion: String?
    let urlImagen: String?
    let canal: PictaChannelReference?
    let canalNombreLegacy: String?
    let duracion: String?
    let fechaPublicado: String?
    let urlManifiesto: String?
    let urlDescarga: String?

    var displayTitle: String {
        nombre ?? slugUrl ?? "Publicación #\(id)"
    }

    var displayChannel: String? {
        canal?.nombre ?? canalNombreLegacy
    }

    var imageURL: URL? {
        guard let raw = urlImagen, !raw.isEmpty else { return nil }
        return URL(string: raw, relativeTo: URL(string: "https://www.picta.cu"))?.absoluteURL
    }

    /// URL del manifiesto DASH publicada por la API. Es la fuente correcta para el motor DASH.
    var manifestURL: URL? {
        guard let raw = urlManifiesto, let url = URL(string: raw),
              url.scheme == "https", url.host == "videos.picta.cu",
              url.pathExtension.lowercased() == "mpd" else { return nil }
        return url
    }

    /// AVPlayer solo puede usar directamente HLS o archivos compatibles, no manifiestos MPD.
    var avPlayerCompatibleURL: URL? {
        let candidates = [urlDescarga, urlManifiesto].compactMap { $0 }
        for raw in candidates {
            guard let url = URL(string: raw), url.scheme == "https" else { continue }
            let ext = url.pathExtension.lowercased()
            if ["m3u8", "mp4", "m4v", "mov"].contains(ext) { return url }
        }
        return nil
    }

    var webURL: URL? {
        // El slug está presente en la API, pero el HAR no documenta de forma
        // concluyente la ruta pública de detalle. Se conserva la ruta conocida
        // por el prototipo y se valida en el iPhone durante las pruebas.
        guard let slug = slugUrl, !slug.isEmpty,
              let encoded = slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return URL(string: "https://www.picta.cu/")
        }
        return URL(string: "https://www.picta.cu/medias/\(encoded)")
    }

    enum CodingKeys: String, CodingKey {
        case id, nombre, descripcion, duracion, canal
        case slugUrl = "slug_url"
        case urlImagen = "url_imagen"
        case canalNombreLegacy = "canal_nombre"
        case fechaPublicado = "fecha_publicado"
        case urlManifiesto = "url_manifiesto"
        case urlDescarga = "url_descarga"
    }
}

/// Respuesta observada para endpoints que envuelven los elementos en `results`
/// pero no devuelven necesariamente todos los campos de la paginación.
struct PictaResultsResponse<Item: Decodable>: Decodable {
    let results: [Item]
}

/// Sección destacada (/v2/seccion/)
struct PictaSection: Decodable, Identifiable {
    let id: Int
    let nombre: String?
    let descripcion: String?
}

/// Lista de reproducción o recomendaciones (/v2/lista_reproduccion_canal/)
struct PictaPlaylistItem: Decodable, Identifiable {
    let id: Int
    let nombre: String?
    let slugUrl: String?

    enum CodingKeys: String, CodingKey {
        case id
        case nombre
        case slugUrl = "slug_url"
    }
}

/// Comentario: el usuario llega anidado como objeto `usuario.username`.
struct PictaComment: Decodable, Identifiable {
    let id: Int
    let texto: String?
    let fecha: String?
    let usuario: CommentUser?

    var usuarioNombre: String? { usuario?.username }

    struct CommentUser: Decodable {
        let username: String?
    }
}

/// Perfil autenticado (/v2/usuario/me/)
struct PictaUserProfile: Decodable {
    let id: Int?
    let username: String?
    let nombre: String?
}

/// Comprobación de membresía (/v2/canal/es_miembro/)
struct PictaMembershipStatus: Decodable {
    let esMiembro: Bool?

    enum CodingKeys: String, CodingKey {
        case esMiembro = "is_member"
    }
}

/// Consulta de suscripciones (/v2/suscripcion/)
struct PictaSubscription: Decodable, Identifiable {
    let id: Int
    let canalId: Int?
    let canalNombre: String?

    enum CodingKeys: String, CodingKey {
        case id
        case canalId = "canal_id"
        case canalNombre = "canal_nombre"
    }
}

/// Consulta de valoración (/v2/voto/)
struct PictaVoteStatus: Decodable {
    let id: Int?
    let publicacionId: Int?
    let usuarioId: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case publicacionId = "publicacion_id"
        case usuarioId = "usuario_id"
    }
}

/// Referencia técnica de los manifiestos MPEG-DASH en videos.picta.cu.
/// Nota importante para iOS:
/// Los manifiestos (.mpd) usan MPEG-DASH con audio/vídeo separados (.m4s / .mp4)
/// y protección CENC (PSSH). AVPlayer nativo no reproduce DASH/CENC directamente.
/// Esta app NO intenta evadir la protección; delega la reproducción al reproductor
/// autorizado de Picta dentro de WKWebView.
enum PictaVideoReference {
    static let baseURL = "https://videos.picta.cu"
    static let supportedQualities = ["144p (256×144)", "240p (426×240)", "360p (640×360)", "480p (854×480)", "720p (1280×720)", "1080p (1920×1080)"]

    static func manifestURL(videoID: String) -> URL? {
        URL(string: "\(baseURL)/videos/\(videoID)/manifest.mpd")
    }
}
