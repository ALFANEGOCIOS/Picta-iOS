# Picta iOS — doble motor de reproducción

Proyecto SwiftUI para uso personal en iPhone. Un solo repositorio genera **dos aplicaciones instalables en paralelo**, con la misma interfaz y catálogo, pero con motores de reproducción distintos.

## Aplicaciones generadas

| App | Bundle ID | Motor | Qué prueba |
|---|---|---|---|
| Picta Native | `cu.personal.picta.native` | Apple AVPlayer / AVKit | Reproducción directa de HLS (`.m3u8`) o MP4. AVPlayer no admite MPEG-DASH (`.mpd`) directamente. |
| Picta DASH | `cu.personal.picta.dash` | UPlayer + AVPlayer | Traduce MPD a una presentación HLS virtual y la entrega a AVPlayer. |

Las dos apps comparten catálogo, modelos, cliente de API, comentarios y navegación. Los identificadores de paquete son distintos, por lo que se pueden instalar simultáneamente.

## Hallazgo importante de la API

La respuesta de `GET https://api.picta.cu/v2/publicacion/` incluye `url_manifiesto`. El modelo `PictaPublication` ahora decodifica ese campo y lo utiliza para entregar el manifiesto correcto al motor DASH. Esto evita construir manualmente la URL usando el ID de publicación, que no es necesariamente el ID del vídeo.

## Limitaciones conocidas de reproducción

- **Picta Native:** si la API entrega únicamente un manifiesto `.mpd`, la app lo identifica y explica por qué AVPlayer no puede abrirlo. Solo reproduce fuentes directas HLS o MP4. Desde esa pantalla se puede abrir el reproductor web oficial como alternativa.
- **Picta DASH:** utiliza la biblioteca experimental [UPlayer](https://github.com/MaximKomlev/UPlayer), que convierte MPEG-DASH a HLS para AVPlayer. Su documentación declara expresamente que **no soporta DRM/CENC**. El manifiesto de Picta que analizamos declara señalización CENC, pero eso por sí solo no prueba que los segmentos estén cifrados. Esta versión permite probar la reproducción normal; si el contenido requiere descifrado DRM, puede fallar. La app no intenta extraer claves, evitar licencias ni eludir protecciones.
- UPlayer se incorpora desde la rama `develop` de su repositorio y no tiene un release etiquetado estable. La compilación de ese target depende de que esa rama siga disponible y compatible con el Xcode del runner.
- La autenticación nativa todavía no está implementada. El flujo de login/refresh de Picta no quedó documentado suficientemente. El catálogo usa los endpoints GET observados; el reproductor web alternativo utiliza las cookies propias de WebKit.
- Los dos IPA se generan **sin firma**. Debes firmarlos con tu Apple ID mediante Sideloadly, AltStore o SideStore antes de instalarlos.

## Compilar ambos IPA desde GitHub (trabajando desde Windows)

1. Crea un repositorio GitHub vacío.
2. Descomprime este ZIP y sube **todo el contenido de la carpeta**, incluida `.github`, `Sources`, `Assets.xcassets`, `project.yml` e `Info.plist`, a la raíz del repositorio.
3. Usa la rama `main`.
4. Abre la pestaña **Actions** y ejecuta **Compilar Picta Native y Picta DASH**. También se ejecuta automáticamente al hacer push a `main`.
5. El workflow compila los dos esquemas por separado y publica dos artefactos:
   - `Picta-Native-AVPlayer-...`
   - `Picta-DASH-UPlayer-...`
6. Descarga cada artefacto. Dentro encontrarás su `.ipa` correspondiente.

El runner `macos-26` de GitHub Actions usa Xcode 26 y Swift 6.2 para resolver la versión actual del paquete UPlayer. El workflow muestra las versiones instaladas en los logs.

## Compilación local en Mac

```bash
brew install xcodegen
xcodegen generate
xcodebuild -resolvePackageDependencies -project PictaDualPlayer.xcodeproj -scheme PictaNative
xcodebuild -resolvePackageDependencies -project PictaDualPlayer.xcodeproj -scheme PictaDASH
```

Después abre `PictaDualPlayer.xcodeproj` en Xcode y selecciona el esquema `PictaNative` o `PictaDASH`.

## Estructura

- `Sources/PictaApp.swift`: entrada SwiftUI compartida.
- `Sources/ContentView.swift`: navegación y presentación del reproductor.
- `Sources/PictaFeedView.swift`: catálogo, búsqueda y comentarios.
- `Sources/PictaModels.swift`: modelos de API, incluido `url_manifiesto`.
- `Sources/PictaAPIClient.swift`: cliente de `api.picta.cu`.
- `Sources/PictaPlayerView.swift`: selección condicional del motor AVPlayer o UPlayer.
- `Sources/PictaWebView.swift`: alternativa al reproductor web oficial.
- `.github/workflows/build-ipa.yml`: compilación de ambos IPA.
- `project.yml`: dos targets y dos esquemas XcodeGen.

## Versión

1.2 (build 3)
