# Nova Maps V6.1 — Foundation & Release Safety

## 1. Baseline State
- **Starting branch:** `feature/v6-google-places-smart-search-traffic` (`b5e82b2`, version `1.5.0` build `11`)
- **Target branch:** `feature/v6-1-foundation-release-safety` (version `1.5.1` build `12`)
- **Scope:** Data safety, persistence resilience, schema versioning & migration, transactional import/export, temporary POI enrichment protection, Release-configuration testing, CI/CD reliability, and strict SideStore IPA validation.

## 2. Independent Audit Verification
Each finding from the independent audit was verified directly against `b5e82b2` before writing code:

| Finding | Confirmed in `b5e82b2`? | V6.1 Resolution Status |
| --- | --- | --- |
| **F-003** Silent loss of saved places | Confirmed in `LocalLibrary.swift` & `RouteLibrary.swift` (decode failure reset arrays to `[]`, next write overwrote original blob). | **Implemented and verified** (unit tests; CI run tracked in `PROJECT_STATUS.md`). |
| **F-019** Insecure archive import | Confirmed in `LocalLibrary.importArchiveData` (no size limit, no schema check, no coordinate validation, non-atomic write, no pre-import backup). | **Implemented and verified** (unit tests; CI run tracked in `PROJECT_STATUS.md`). |
| **F-004** Misattributed business data (`PlaceEntityMatcher`) | Confirmed (`stopWords` stripped `hotel`/`restaurace`, matching `Hotel Slavia` to `Restaurace Slavia`). | **Partially implemented** — temporary hard suspension in V6.1 (`PlaceEnrichmentPolicy.isTemporarilySuspended = true`); full `PlaceEntityMatcher` reconstruction deferred to **V6.4**. |
| **F-005** Automatic external POI enrichment without consent | Confirmed (`PlaceEnrichmentService` fired Overpass/Wikidata/Wikimedia queries automatically under default `.automaticHybrid`). | **Partially implemented** — separated `externalPlaceEnrichmentEnabled` (default `false`) and suspended external enrichment in V6.1 (zero network calls); explicit opt-in UX deferred to **V6.4**. |
| **F-011** Gap between tested Debug config and distributed Release IPA | Confirmed (CI only tested `Debug`, uploaded SideStore IPA before tests finished, and did not verify binary for Debug fixture leaks). | **Implemented and verified** (`NovaMaps-ReleaseSmoke` scheme under `SideStore`, `scripts/validate-ipa.py`, strict Verified vs UNVERIFIED IPA gate). |
| **F-023** Hardcoded CI branches | Confirmed (`.github/workflows/ios.yml` listed explicit branch names without `feature/**` or `pull_request`). | **Implemented and verified** (`feature/**`, `pull_request`, `paths-ignore` for docs, concurrency cancellation). |

## 3. Safe Persistence Architecture
- **`Sources/Persistence/PersistenceGuard.swift`**:
  - `VersionedStorageEnvelope<Payload>` with explicit `schemaVersion: Int` and ISO-8601 `savedAt`.
  - `PersistenceHealthState`: `.healthy`, `.recoveredPartial`, `.writeProtectedCorrupted`, `.writeProtectedFutureSchema`.
  - `PersistenceBackupStore`: capped 5-snapshot automatic backup ring (`*.backups.v1`) plus a separate protected quarantine slot (`*.quarantine.v1`) that ring rotation never evicts.
  - `LossyArrayDecoder`: element-by-element JSON array decoding so one corrupted item never drops valid siblings.
  - Zero user addresses, place names, or raw coordinates are written to diagnostic logs.
- **`Sources/Persistence/LocalLibrary.swift`** (`LocalLibrarySchema.currentVersion = 2`, key `library.store.v2`):
  - Automatically migrates legacy `library.pins.v1` and `library.collections.v1` after saving a `.preMigration` backup.
  - Enforces consistency (single `.home`, single `.work`, valid `collectionID` links, finite coordinates).
  - Enters write-protected mode on unrecoverable corruption or future `schemaVersion > 2` (downgrade protection), refusing to overwrite original data.
- **`Sources/Routing/RouteLibrary.swift`** (`RouteLibrarySchema.currentVersion = 2`, key `routing.store.v2`):
  - Applies the same versioned envelope, partial recovery, quarantine protection, and write-protection guard for saved and recent routes.

## 4. Transactional Import & Export (`Sources/Persistence/LibraryImportExport.swift`)
- Strict limits: **5 MB** archive size, **5,000** pins, **200** collections, supported archive versions `1...2`.
- Rejects `NaN`, `Infinity`, out-of-range coordinates (`|lat| > 90`, `|lon| > 180`), invalid roles/references, and malformed JSON without mutating existing state.
- Two-phase flow: `previewImport(_:mode:)` (pure validation + counts) → `commitImport(_:mode:allowPartialCorruptedItems:)` (creates automatic `.preImport`/`.preReplace` backup, builds next snapshot in memory, writes atomically).
- Corrupted items alongside valid entries require explicit user confirmation (`allowPartialCorruptedItems == true`).
- Exact ID/reference deduplication only — never merges distinct nearby places based on name similarity or proximity.

## 5. Recovery Procedure
1. If `LocalLibrary` detects partial corruption, valid items load and a compact recovery banner appears in **Saved places** with 1-tap **Restore from backup**.
2. If unrecoverable corruption or a newer schema version is detected, primary storage is write-protected (quarantine blob preserved) while map and navigation remain fully usable.
3. Users can restore any of the last 5 automatic backups from **Saved places → … → Restore from backup** or explicitly confirm **Reset storage** (quarantine blob remains preserved).

## 6. CI/CD & Release Validation Changes
- `.github/workflows/ios.yml`: triggers on `main`, `feature/**`, `pull_request`, and `workflow_dispatch`; skips macOS runner on docs-only edits (`paths-ignore`).
- `scripts/validate-ipa.py`: validates single `.app`, `arm64`, iOS `18.0`, `cz.novamaps.ios`, version/build match against `project.yml`, EN+CS `Localizable.strings`, `PrivacyInfo.xcprivacy`, `UIBackgroundModes` (`audio`, `location`), When In Use location description, zero Debug fixture strings in executable, zero `_CodeSignature`/`embedded.mobileprovision`/entitlements, ZIP CRC, and SHA-256.
- `scripts/test-release-smoke.sh` + `NovaMaps-ReleaseSmoke` (`SideStore` configuration) + `UITests/ReleaseSmokeTests.swift`: tests actual Release configuration on iPhone simulator without Debug fixtures.
- `scripts/analyze-test-results.py`: surfaces failed tests and flaky retries directly in `$GITHUB_STEP_SUMMARY` and blocks Verified IPA if critical/flaky tests occur.
- `scripts/write-release-manifest.py`: generates `release-manifest.json` linking version, build, commit, branch, SHA-256, and all gate outcomes. Publishes `NovaMaps-SideStore-Verified` only when all gates pass; otherwise publishes explicitly labeled `NovaMaps-SideStore-Diagnostic-UNVERIFIED`.

## 7. Known Limitations & Recommendations for V6.2
- Real-time per-segment traffic feeds in Release remain unpopulated (public `MKRoute` lacks per-segment congestion arrays; Apple native traffic corridor fallback is active). Real traffic segment data integration is scheduled for **V6.2 — Route Rendering & Traffic 2.0**.
- External POI enrichment (Overpass/Wikidata/Wikimedia) remains suspended until **V6.4 — Places & POI Intelligence**.
- Physical iPhone 14 installation via SideStore / LiveContainer remains required to validate real-device upgrade preservation.
