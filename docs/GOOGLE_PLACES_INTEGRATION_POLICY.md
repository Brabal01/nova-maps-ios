# Google Places integration policy

## V6.3.1 decision

Google Places is unavailable as an in-app provider. Nova Maps requires a supported data integration with no Google Cloud project, billing account, paid API, user-supplied key or mandatory Google Maps SDK. Apple MapKit and MKDirections remain the defaults for maps and routing. The search provider picker offers Apple, Photon/OSM and Apple + Photon Hybrid. The reserved license-isolated Google provider identity does not fetch or supply results. External POI enrichment remains suspended until V6.4.

Google's iOS Places UI Kit uses GooglePlacesSwift and permits display alongside another map under the EEA rules. Its setup requires a Cloud project with an attached billing account, enabled Places UI Kit and an API key. Zero charges within a usage allowance still require billing setup. The raw Places SDK and API have additional EEA restrictions when used with another map. The UI Kit is a candidate only if the owner changes the requirements or Google changes the offering. [iOS UI Kit setup](https://developers.google.com/maps/documentation/places/ios-sdk/places-ui-kit-get-started) · [EEA Places guidance](https://developers.google.com/maps/comms/eea/places) · [Attribution and caching policies](https://developers.google.com/maps/documentation/places/ios-sdk/policies)

The Maps Demo Key provides no-cost prototyping for selected web services. It requires an eligible personal Google account and a demo API key. The Places demo omits reviews and consumer photos. Its published supported surfaces exclude the native iOS Places UI Kit, and it is for prototypes. It cannot ship as this production provider. [Maps Demo Key](https://developers.google.com/maps/demo-key) · [Places API setup and limits](https://developers.google.com/maps/documentation/places/web-service/get-api-key)

## Reference projects reviewed

- **Vela Maps** uses the consumer Maps web search and suggestions interfaces (/search and /s in map mode). Requests contain undocumented serialized map parameters. The response parsers depend on positional response fields and web data formats. Place details and popular times come from focused search data, photos use a separate gallery response, and review extraction uses hidden browser pages. Vela documents anonymous cookie sessions, Chrome identity and transport, WebView parsing and a signed remote calibration bundle for web changes. The app code is GPL-3.0. [Vela implementation notes](https://pimpinpumpkin.github.io/Vela/docs/book/talking-to-google/) · [Vela technical specification](https://pimpinpumpkin.github.io/Vela/docs/spec/) · [Vela source and license](https://github.com/PimpinPumpkin/Vela)
- **Kite Maps** is a GPL-3.0 Vela derivative with an iOS client. Its shared client uses anonymous browser cookies and Maps consumer search and suggest responses. It parses undocumented JSON fields for details and image URLs and calls the consumer reviews interface separately. It uses MapLibre for presentation and has an open-data mode. Its code license covers the project code. Rights to Google data are governed separately. [Kite source, README and license](https://github.com/MatteoFX1/kite-maps) · [Kite shared client](https://github.com/MatteoFX1/kite-maps/blob/main/android/core/src/commonMain/kotlin/app/kite/core/Google.kt)
- These consumer interfaces have no documented developer contract for a native Places data feed. Google's consumer terms restrict copying, redistributing and reusing map content in comparable datasets or services. The browser identity, undocumented response shapes and page parsers are incompatible with Nova Maps' integration requirements. No code or authentication material was copied. [Google Maps end-user terms](https://www.google.com/help/terms_maps/)

The existing user-initiated **Open in Google Maps** action remains available. Official Maps URLs open a place or search externally without a project, key or billing and return no place data to Nova Maps. [Maps URLs](https://developers.google.com/maps/documentation/urls/get-started)

## V6.3.2 practical verification

A request to the documented Places Text Search endpoint for cafés in Olomouc with a field mask and no credentials returned HTTP 403 `PERMISSION_DENIED` and zero result objects. The documented Maps URL for Olomouc returned HTTP 200 with an HTML page. The standalone probe in `%TEMP%/nova-maps-v6-3-2-places-probe.ps1` accepts a developer-owned Demo Key through `NOVA_MAPS_GOOGLE_DEMO_KEY` for a private, no-billing positive test. It prints counts and status and keeps credentials and result fields out of its output. Google requires an eligible personal Google account and acceptance of Demo Project terms to issue that key. The prototype was exercised without credentials. [Text Search](https://developers.google.com/maps/documentation/places/web-service/text-search) · [Maps URLs](https://developers.google.com/maps/documentation/urls/get-started) · [Demo Key](https://developers.google.com/maps/demo-key)

With the production constraints retained, the missing dependency is explicit provider authorization for a credential-free, billing-free iOS integration. The authorization must cover autocomplete, search, place fields including photos/reviews when offered, display beside Apple MapKit, and any transient retention and attribution rules. The Kite and Vela software licenses do not supply that authorization. No GPL source was incorporated into Nova Maps.

## Future provider review

Use the existing provider interface and keep Google results license-isolated. Review the current permitted display, attribution, caching, raw-data access and fallback terms before activation. Activate a Google setting or default only after a supported route satisfies the requirements and the integration passes the search and device acceptance checks.

## V6.4.1 experimental implementation status

The experimental provider is keyless, cookie-less and opt-in. It reads only what Google serves anonymously to a logged-out browser and never fabricates `SOCS`/`CONSENT`, never solves a consent wall or CAPTCHA, and never follows an authentication flow.

- **Fetched from the public map-search response:** place identity, name, address, coordinates, category, rating, review count, phone, website, weekly opening hours with timezone, localized open/closed status, editorial description, accessibility/amenity attributes, price level and the hero photograph.
- **Fetched from the public photo-gallery RPC:** up to one page (currently 10 in a limited anonymous session, up to 50 requested) of place photographs with capture dates, plus a next-page cursor. The request carries only the map diversion context header the web client itself sends.
- **Not fetched and never simulated:** individual review text, rating distribution, owner responses, popular times and live busyness. Review text and popular times require Google's rendered/authenticated page, which this app does not load.
- **Retention:** all Google content is memory only (photo page cache 10 minutes, at most 32 places). It is never written to `LocalLibrary`, recent places, saved pins, exports, backups or diagnostics. Saving a Google place stores the provider identity and coordinates only, exactly like other providers.
- **Isolation:** Google records never enter an Apple/Photon/OSM model, never merge across the licence boundary, and are always labelled with their provider.
- **Attribution:** the detail panel shows "Google Places", photos are labelled "Google Maps"/photographer where Google supplied one, and "Open in Google Maps" remains available.

A successful response is still not proof of redistribution permission. The provider stays experimental and never becomes a default without explicit owner approval and an authorization review.
