# Search Experience 2.0 & Apple/Photon Hybrid Search 2.0 (V6.3)

## 1. Unified Single-Tap Place Selection (`PlaceSelectionCoordinator`)

- Eliminated the V6.2 multi-tap friction where tapping an autocomplete suggestion opened an intermediate results list requiring a second tap.
- **Specific place/address suggestion:** Single tap dismisses keyboard, resolves coordinates (0 ms for Photon records, single async lookup for Apple completions with stale-token cancellation), highlights a prominent crimson red pin (`#EA4335`, never clustered), pans the map above the sheet, and opens **Compact Place Detail** immediately.
- **General queries & categories (e.g., "restaurace", "Lidl", "parkoviště"):** Displays all relevant category-colored pins on the map plus a compact results list without auto-selecting the first item. Tapping any pin or row opens Compact Place Detail with horizontal swipe / `< i / N >` paging across results synchronized with the map pin and camera, while `"Back to results"` preserves the batch without re-querying.

## 2. Premium Map Pins, Clustering & Viewport (`SearchMapMarkers`, `SearchViewport`)

- Selected pin uses vibrant crimson red (`SearchMapMarkers.selectedPinTint`), elevated scale, `.required` displayPriority, `.max` zPriority, and `clusteringIdentifier = nil`.
- Expanded `PlaceCategory` to 13 global categories (`restaurants`, `cafes`, `supermarkets`, `hotels`, `fuel`, `parking`, `pharmacies`, `sights`, `atms`, `transit`, `charging`, `shops`, `hospitals`).
- `SearchViewport.fitPoints` uses medoid-based outlier rejection so a single faraway result never zooms out a category viewport excessively.
- `"Search this area"` appears only after meaningful manual map pan/zoom.

## 3. Audit Fixes F-006, F-007 & F-024

- **F-006 (True Hybrid Search 2.0):** `HybridSearchQualityEvaluator` evaluates Apple result count, title relevance, and address completeness. Sparse or low-relevance Apple results are augmented with Photon/OSM results (skipped when Apple is already strong or `lowDataMode` is enabled), then safely deduplicated and globally ranked.
- **F-007 (Real Photon OSM Tag Filtering):** `PhotonPlaceSearchProvider.buildRequestURL` sends official Photon `osm_tag=key:value` query parameters for all 13 categories.
- **F-024 (Safe Multi-Attribute Deduplication):** `PlaceResult.areLikelySamePlace` never merges distinct businesses in the same building (different names, conflicting categories such as hotel vs. café, or different house numbers).

## 4. V6.3.1 Modular Readiness for Google Places

- Per owner decision during V6.3 scoping, real Google Places SDK integration is scheduled for **V6.3.1** (Codex).
- `PlaceProviderKind.googlePlaces` (with `requiresLicenseIsolation == true`), `PlaceSelectionCoordinator`, and `PlaceSearchProvider` are already provider-agnostic so V6.3.1 can plug in EEA-compliant Google Places UI Kit without rewriting Explorer or Place Detail UI.
- `PlaceEnrichmentPolicy.isTemporarilySuspended = true` remains intact until V6.4.
