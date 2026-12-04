# Nova Maps V6.5 - Waze integration audit

## 1. Decision

V6.5 does **not** ship Waze data. No authorised keyless read-only Waze source currently satisfies
the project's constraints. The app will not register artificial Waze accounts, impersonate
devices, bypass anti-bot protections, use hidden WebViews, copy GPL code or present another
dataset as Waze.

The provider-independent `RoadAlertProvider` seam is implemented so an authorised Waze for Cities
feed can be added later without rewriting navigation, radar, voice or alert presentation.

## 2. Kite Maps findings

- Repository: `https://github.com/MatteoFX1/kite-maps`
- Audited commit: `41e9a1629f90d509b6bab75d22a884ab19261eac` (2 Dec 2026, Kite 0.8.2).
- Licence: GPL-3.0.
- Relevant files:
  - `android/core/src/commonMain/kotlin/app/kite/core/Waze.kt`
  - `android/core/src/commonMain/kotlin/app/kite/core/WazeCameras.kt`
  - `android/shared/src/commonMain/kotlin/app/kite/WazeWeb.kt`
  - `android/shared/src/commonMain/kotlin/app/kite/WazeHistory.kt`
- What it actually does:
  - Requests `https://www.waze.com/live-map/api/georss?...&types=alerts` with browser-like
    headers, a `Referer` and a persistent cookie session.
  - When Waze returns 401/403, it opens the live-map page first and retries once, then can call a
    hidden WebView fallback.
  - `WazeLive` implements Waze's internal RT protocol (`rtserver/distrib/...`), registers
    anonymous accounts through `clientInfo`/`register`, spoofs device make/model/OS, randomises
    the reported position by up to 500 m and stores the anonymous account on the device.
  - It also fetches Waze map tiles for cameras through `ctilesgcs-*.waze.com`.
- Assessment: this is an undocumented, anti-bot-gated interface and an account/device
  impersonation path. It is not an authorised public data feed. Nova Maps copies no code from it.
- The README claims “Live Waze reports (beta): police, crashes, hazards, weather, roadworks and
  closures”. That claim is accurate for Kite's own bypass-based implementation, not evidence of an
  authorised API.

## 3. Vela Maps findings

- Repository: `https://github.com/PimpinPumpkin/Vela`
- Audited `main` commit: `f594697a3041ebc4ba5838ca5b5fe67b5188262d` (3 Dec 2026).
- Licence: GPL-3.0.
- `main` contains **no Waze provider**. A search for `waze`, `georss`, `TGeoRSS` and `rtserver`
  finds only documentation and unrelated references.
- `docs/ROADMAP-HISTORY.md` records: “Waze's `live-map/api/georss` feed is behind reCAPTCHA
  scoring: four approaches in August 2026, all 403.”
- `docs/book/07-talking-to-google.md` and `SPEC.md` say the Waze feed is reCAPTCHA-gated.
- Pull request `#861` (“Add live Waze crowd alerts…”) proposed a headless-WebView GeoRSS bridge.
  It is **closed, not merged**. The author stated on 3 Dec 2026 that Waze patched the web client
  and the PR no longer works. It is a behavioural reference only; no code was copied.

## 4. Official Waze interfaces

- `https://support.google.com/waze/partners/answer/13458165` documents the **Waze for Cities Data
  Feed**. It is provided to approved partners through Partner Hub. The base URL has the form
  `https://www.waze.com/partnerhub-api/partners/<partner-id>/waze-feeds/<unique-token>` and
  supports `alerts`, `traffic` and `irregularities` in JSON/XML.
- `https://developers.google.com/waze/data-feed/overview` documents **sending** closure/incident
  feeds to Waze (CIFS, ESRI, WZDx, DATEX II). It does not provide a public read API for Waze
  alerts.
- Authorisation is per partner and per approved polygon. The token is a partner secret. There is
  no anonymous, keyless, public read endpoint in the official documentation.

## 5. Live probe

A plain request from this development host to the public live-map GeoRSS endpoint returned
`HTTP 403` with a short HTML “403 Forbidden” body. No bypass was attempted. This confirms the
endpoint is not a usable authorised keyless source from this environment.

## 6. Requirements for a future authorised integration

A future V6.x can add Waze if all of the following are true:

1. Nova Maps or its owner has a Waze for Cities partner agreement and an approved polygon.
2. The feed URL/token is supplied by the owner, stored securely (Keychain), never committed and
   never logged.
3. The Waze Data Feed terms permit the intended display, caching duration and attribution.
4. The feed is used read-only; no reporting, voting or account interaction.
5. The provider is opt-in, disabled by default, with an explicit consent screen explaining the
   external request and the data sent (a small bounding box, never Apple route geometry).
6. A parser handles the documented JSON/XML schema with optional fields, source attribution,
   freshness, expiration and deduplication.
7. The data is memory-only or retained only for the permitted lifetime; no backups, library,
   route exports or persistent diagnostics.
8. Availability, rate limits, error responses and stale data are visible in diagnostics and never
   block navigation.

## 7. V6.5 implementation consequence

- `Sources/RoadIntelligence/RoadAlert.swift` defines the provider-independent `RoadAlert` model,
  `RoadAlertProvider` protocol, `RoadAlertBounds`, `RoadAlertError`, a bounded `RoadAlertStore`
  with source-aware deduplication and expiry, and an OSM enforcement adapter.
- `RoadAlert` preserves category, source, point, optional geometry, direction, road identity,
  severity, report/update timestamps, expiration, confidence (only when supplied), verified speed
  limit, attribution and an optional authorised canonical id for cross-provider association.
- Different providers are kept separate unless they supply the same canonical id. A generic
  police report cannot become a verified camera report.
- Waze availability is reported as `unavailable` with the reason “no authorised keyless source”.
- No Waze toggle, marker, voice prompt or synthetic fixture is presented as live Waze data.
- The workstream remains deferred, not permanently closed.

## 8. Files for a future Waze adapter

A future adapter would add:

- `WazePartnerFeedProvider: RoadAlertProvider`
- a typed JSON/XML parser for the documented Waze Data Feed schema
- Keychain-backed feed URL/token storage and an explicit consent flow
- freshness, attribution and memory-only retention rules
- provider diagnostics and rate-limit/backoff handling

No such adapter is present in V6.5 because no authorised keyless source exists.
