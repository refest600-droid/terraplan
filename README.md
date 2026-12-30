# TerraPlan — 3D Globe, Offline Maps & Trip Itinerary Planner

A cross-platform **Flutter** mobile app (Android & iOS) combining an interactive **3D globe with all 7 continents**, live **3D tilted vector maps with buildings**, downloadable **offline map regions**, and a local **multi-day trip itinerary planner**.

## Why MapLibre + OpenFreeMap / OpenStreetMap?

Google Maps Platform Terms of Service restrict downloading or caching Google map tiles (2D or 3D) for offline use. **TerraPlan** uses **MapLibre GL** (`maplibre_gl`) with **OpenFreeMap** / **OpenStreetMap** vector tiles and bundled **Natural Earth** continent geometry so you get:

- **100% free, no API key required**
- **Real offline map region downloads** stored natively on your device
- **Bundled offline 3D globe** (228 KB Natural Earth 110m world atlas) that works with zero internet connection

## Features

- **Interactive 3D Globe (Offline-Ready)**:
  - Orthographic 3D spinning Earth with atmospheric glow, ocean shading, starfield, graticule grid, and all 7 continents & 177 country borders
  - Drag to rotate, pinch to zoom, quick-jump continent chips (`Europe`, `Asia`, `Africa`, `N. America`, `S. America`, `Oceania`, `Antarctica`)
  - Great-circle geodesic arcs connecting consecutive itinerary stops
  - Long-press anywhere on Earth to drop a custom pin directly into a trip
- **Live 3D Vector Map (`maplibre_gl` + OpenFreeMap)**:
  - Switch seamlessly between **Liberty 3D** (with extruded 3D buildings), **Bright**, and **Positron** styles
  - Full 3D pitch/tilt (up to 60°), compass bearing, and directional lighting
  - Active itinerary route lines & stop markers rendered as native GeoJSON layers
  - Long-press anywhere on the map to pin a custom stop
- **Offline Maps Manager**:
  - Toggle **Offline Mode** (forces MapLibre to read strictly from on-device cache)
  - Download curated city/world map packs (`Istanbul`, `Cappadocia`, `Rome`, `Paris`, `London`, `Tokyo`, `New York City`, `Cairo & Giza`, `Rio de Janeiro`, `Sydney`, `World Continents Overview`)
  - One-tap **Download Trip Area** based on your itinerary bounding box
  - Download custom current map viewport areas
  - View total storage used, live progress bars, and delete cached packs
- **Multi-Day Trip Itineraries**:
  - Create, switch, and delete trips with dates, accent colors, and notes
  - Day-by-day tabs (`Day 1`, `Day 2`, … + add days)
  - Add stops from search or custom coordinates, edit details, **drag-and-drop reorder**, and delete
  - Tap any stop to fly directly into the 3D building view
  - Optional one-tap **Load Example Multi-Continent Trip** (`Istanbul · Rome · Tokyo`)
  - Export any trip as **JSON** or **GPX 1.1** (copy to clipboard or save to device file) and import trips from pasted text or saved exports
  - 100% locally persisted on device via `shared_preferences`
- **Place Search (Online + Offline)**:
  - Online search via OpenStreetMap Nominatim
  - Instant offline search across 55+ major cities & landmarks covering all 7 continents

## Architecture

```text
lib/
├── main.dart
├── data/
│   ├── repositories/     # TripRepository, OfflineRepository
│   └── services/         # LocalStorageService, WorldDataService, GeocodingService, OfflineMapService, ItineraryTransferService
├── domain/
│   └── models/           # TripItinerary, TripDay, ItineraryStop, OfflinePreset, PlaceSearchResult, WorldAtlasData
└── ui/
    ├── core/             # theme.dart, map_styles.dart
    └── features/
        ├── home/         # HomeShell (bottom navigation)
        ├── map/          # MapViewModel, ExploreMapView, Globe3dWidget, PlaceSearchSheet
        ├── itineraries/  # TripsViewModel, TripsListView, TripDetailView, StopEditorSheet, ExportTripSheet, ImportTripSheet
        └── offline/      # OfflineViewModel, OfflineMapsView
```

## Running the App

```bash
flutter pub get
flutter test
flutter run                                # on a connected Android/iOS device or emulator
flutter build apk --release --split-per-abi # smaller production Android APKs per CPU ABI
```

### Web App, APK Downloads & Auto-Updates
- **Browser App (GitHub Pages)**: `https://refest600-droid.github.io/terraplan/` (deployed by [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml))
- **Android APK (GitHub Releases)**: `https://github.com/refest600-droid/terraplan/releases/latest/download/app-arm64-v8a-release.apk`
- **Mandatory / Optional App Updates**: Bump `version:` in `pubspec.yaml` (e.g., `1.0.1+2`) and update `web/app-version.json` (`latestBuild`, `minSupportedBuild`, and/or `forceUpdate: true`). Pushing to `main` automatically rebuilds and publishes the web app, APKs, and `app-version.json`, and existing installed apps prompt (or demand) updating on launch when online.

### Requirements
- Flutter 3.44+ (built & tested with **Flutter 3.50.0 / Dart 3.14.0**)
- Android: `minSdk 24`, `compileSdk 36`
- iOS: standard `NSLocationWhenInUseUsageDescription` already configured in `ios/Runner/Info.plist`
