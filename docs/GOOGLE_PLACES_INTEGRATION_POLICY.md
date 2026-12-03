# Google Places Integration Policy & EEA Legal Audit (V6.3 → V6.3.1 Handover)

**Status in V6.3:** Research & modular architecture complete; **implementation intentionally deferred to V6.3.1 (Codex)** per owner decision. Zero Google SDK dependencies, zero Google REST calls, zero API keys, and zero billing commitments exist in V6.3.

## 1. Official EEA Terms of Service Analysis (Effective July 8, 2025)

Under the **Google Maps Platform EEA Service Specific Terms** (`https://developers.google.com/maps/comms/eea/places`):

1. **Raw Places API / SDK Restriction ("No Use With Any Map"):**
   - *"Other than latitude, longitude, and `place_id`, Customer must not use Google Maps Content from the Places API With any Map."*
   - Consequently, an EEA-billed app using **Apple MapKit** as its basemap CANNOT legally render raw Google Places names, addresses, ratings, or photos in custom SwiftUI overlays/views alongside Apple Maps.
2. **Official Exemption — Google Places UI Kit (`GooglePlacesSwift`):**
   - Google explicitly exempts **Places UI Kit** components (Place Autocomplete, Place Search, Place Details) from the EEA "No Use With Any Map" restriction, permitting their use alongside third-party maps such as Apple MapKit.
3. **Permitted Storage & Caching:**
   - **`place_id`:** Permitted to store indefinitely (e.g., in Saved Places / Favorites).
   - **`latitude` & `longitude`:** Permitted to cache for up to **30 consecutive calendar days**, after which they must be refreshed or deleted.
   - **Other Google Places content (reviews, ratings, hours, photos):** Must NOT be cached beyond transient session display, and must NOT be extracted/scraped from UI Kit views or merged into OpenStreetMap databases.
4. **Prohibited Practices:**
   - Zero scraping of Google Maps, zero unofficial endpoints, zero reverse engineering, zero third-party API keys, zero merging of Google Places content with Apple/Photon results (`PlaceProviderKind.googlePlaces.requiresLicenseIsolation == true`).

## 2. V6.3.1 Implementation Contract (for Codex)

When implementing Google Places in **V6.3.1**:
1. Add official SPM package `https://github.com/googlemaps/ios-places-sdk` (`GooglePlacesSwift`) in `project.yml`, verifying `MinimumOSVersion == 18.0`, arm64, and SideStore unsigned IPA compatibility (`scripts/validate-ipa.py`).
2. Use **Places UI Kit** components for Google Place Autocomplete / Search / Details alongside Apple MapKit, and extract only permitted `place_id` + coordinates for map pin highlighting and Apple `MKDirections` routing destination handoff.
3. Keep Google Places **OFF by default** until the user explicitly enters their own Keychain-stored API key and enables it in Settings (`DataProvidersSettingsView`).
4. Preserve Apple Maps + Photon/OSM Hybrid 2.0 as the zero-cost default and automatic fallback when no key is configured, quota is reached, or authorization fails.
5. Never embed real API keys in git, `Info.plist`, logs, screenshots, or CI artifacts (`scripts/validate-ipa.py` enforces `noEmbeddedApiKeys`).
