# Picta para iPhone

Aplicación personal para iOS, construida con SwiftUI. El catálogo y los comentarios se consultan desde la API observada de Picta; la reproducción se abre en el reproductor web de Picta mediante WKWebView.

## Estructura

- `Sources/PictaApp.swift`: punto de entrada.
- `Sources/ContentView.swift`: navegación inferior y reproductor modal.
- `Sources/PictaFeedView.swift`: catálogo, búsqueda local/remota y comentarios.
- `Sources/PictaAPIClient.swift`: cliente HTTP de `https://api.picta.cu`.
- `Sources/PictaModels.swift`: modelos alineados con respuestas JSON del HAR proporcionado.
- `Sources/PictaWebView.swift`: contenedor del reproductor y navegación web.
- `Sources/NetworkMonitor.swift`: estado de conectividad.

## API verificada en el tráfico compartido

- `GET /v2/publicacion/`
- `GET /v2/seccion/`
- `GET /v2/lista_reproduccion_canal/`
- `GET /v2/lista_reproduccion_canal/listar_recomendados/`
- `GET /v2/usuario/me/`
- `GET /v2/comentario/`
- `GET /v2/canal/es_miembro/`
- `GET /v2/suscripcion/`
- `GET /v2/voto/`

No se implementa autenticación nativa todavía: el flujo de login/refresh no quedó documentado en el HAR. La WKWebView usa el almacén de cookies normal de WebKit, pero la sesión de la API nativa no se sincroniza automáticamente con ella.

## Reproducción

El tráfico observado usa manifiestos MPEG-DASH y declara señalización CENC. AVPlayer no reproduce DASH genérico directamente. Por eso esta versión no descarga segmentos ni intenta saltarse controles de acceso: abre la publicación en el reproductor web de Picta. La compatibilidad real del reproductor en iOS debe probarse en el dispositivo.

## Compilar desde Windows con GitHub Actions

1. Sube el contenido de esta carpeta a un repositorio GitHub.
2. Abre **Actions** y ejecuta **Compilar Picta para iPhone** (o haz push a `main`).
3. Descarga el artefacto `Picta-iOS-IPA-...` al terminar el workflow.
4. El IPA se genera **sin firma**. No se instala directamente: debes firmarlo con tu Apple ID mediante Sideloadly, SideStore o AltStore.

También puedes generar el proyecto localmente en un Mac con:

```bash
brew install xcodegen
xcodegen generate
open PictaApp.xcodeproj
```

## Limitaciones que requieren prueba en Picta real

- Las rutas web `/medias/<slug>`, `/live`, `/channels` y `/profile` se conservan del prototipo, pero no quedaron demostradas por las peticiones del HAR. Si alguna devuelve 404, hay que identificar la ruta real en navegación web.
- El catálogo usa los campos de respuesta observados (`url_imagen`, `fecha_publicado`, `canal`, etc.). Picta puede modificar su API sin aviso.
- La búsqueda por título se hace sobre las páginas ya cargadas. Los filtros de canal y slug se envían a la API.
- No hay login nativo, favoritos, historial, escritura de comentarios/votos, notificaciones ni Socket.IO.
- El workflow genera un IPA sin firma. GitHub Actions no puede producir una instalación personal firmada sin configurar certificados/perfiles de Apple.

## Versión

1.1 (build 2)
