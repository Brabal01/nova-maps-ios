# V6 Google Places Technical Readiness Review

**Status:** Technical assessment only (zero paid APIs activated, zero financial commitments, zero SDK dependencies added).

## 1. Current Search Architecture Audit (`PlaceSearchProvider`)
- `Sources/Search/PlaceSearchProvider.swift` already isolates `SearchEngine` behind a clean `@MainActor protocol PlaceSearchProvider` with `suggest`, `cancelSuggestions`, `results`, and `cancelSearch`.
- **Gap to close before V6 implementation:**
  - `PlaceSuggestion` currently stores `completion: MKLocalSearchCompletion` (MapKit-coupled). For V6, introduce a provider-agnostic `PlaceSuggestionToken` enum (`.apple(MKLocalSearchCompletion)` | `.google(placeID: String, sessionToken: String)`).
  - `PlaceResult` currently wraps `item: MKMapItem`. For V6, generalize `PlaceResult` into a provider-agnostic model carrying `provider: PlaceProviderKind`, `id`, `title`, `shortAddress`, `point: GeoPoint`, `category`, optional `appleItem: MKMapItem?`, and optional `googlePlaceID: String?`, plus optional rich metadata (`rating`, `reviewCount`, `openingHours`, `photoReferences`).
  - `LocalLibrary` (`SavedPinReference`) currently supports `.coordinate(GeoPoint)` and `.apple(String)`. Extending it with `.google(String)` preserves backward compatibility with all existing saved pins.

## 2. Business Details, POIs, Photos & Reviews
- **Apple MapKit** continues to provide free Look Around, native POI taps (`MKMapFeatureAnnotation`), and `MKMapItemDetailViewController`.
- **Google Places API (New)** provides richer business photos, structured opening hours, ratings/reviews, price levels, and global address coverage.
- **Places UI Kit (iOS):** Google's Places UI Kit provides pre-built, attribution-compliant detail/photo/review components at lower per-request cost than raw Place Details SKU calls, and handles mandatory Google attribution automatically.

## 3. EEA Rules & Apple MapKit Coexistence Terms
- **Google Maps Platform Terms (Section 3.2.3 & EEA Addendum):**
  - Historically, Google Places content could only be displayed on a Google Map unless covered by the **EEA (European Economic Area) specific terms** or explicit Places API terms for non-Google maps.
  - **CRITICAL PRE-IMPLEMENTATION CHECK FOR V6:** Before enabling Google Places results on Apple `MKMapView` in Czechia/EEA, verify the active Google Maps Platform EEA Terms of Service (specifically displaying Google Places pins/results on a third-party map such as Apple MapKit, required `"Powered by Google"` logo/attribution placement, and whether Place IDs may be stored indefinitely vs. refreshed — Google permits storing Place IDs indefinitely, while caching ratings/photos/hours is strictly prohibited beyond transient session display).
  - **Never mix Apple route context with Google data** (`docs/DATA_LICENSING.md`). Keep Apple/Google search provider selection explicit in Settings (`Automatic / Google Places / Apple Maps`) with clear attribution.

## 4. Operational Cost & SideStore / LiveContainer Impact
- **Billing & Quotas:** Google Places API (New) requires a Google Cloud Billing account (free monthly credit tier per SKU: Autocomplete session-billed, Place Details Essentials/Pro/Enterprise tiers, Place Photos per photo load).
- **Cost controls required in V6:**
  - Mandatory session tokens for Autocomplete → Place Details bundling.
  - Field masks (`X-Goog-FieldMask`) requesting only displayed fields (never `*`).
  - On-demand photo loading (only when opening Place Detail, never in search result list).
  - Hard daily/monthly budget caps + API key bundle-ID restriction (`cz.novamaps.ios`) + graceful fallback to `ApplePlaceSearchProvider` if key is absent or quota exceeded (essential for open-source / SideStore builds where no embedded private API key should ship in git!).

## 5. Recommended V6 Implementation Sequence
1. Refactor `PlaceSuggestion` and `PlaceResult` to provider-agnostic tokens without touching Apple behavior.
2. Add Settings switch (`Apple Maps` default when no key configured; `Google Places` opt-in with user/build-configured key).
3. Implement `GooglePlacesSearchProvider` using REST (`places.googleapis.com/v1`) or Places UI Kit with strict `FieldMask`, session tokens, and mandatory `"Powered by Google"` attribution.
4. Keep `SideStore` build 100% functional without any Google API key or special entitlements.
