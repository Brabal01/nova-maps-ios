# Google Places integration policy

## V6.3.1 decision

Google Places is unavailable as an in-app provider. Nova Maps requires a supported data integration with no Google Cloud project, billing account, paid API, user-supplied key or mandatory Google Maps SDK. Apple MapKit and MKDirections remain the defaults for maps and routing. The search provider picker offers Apple, Photon/OSM and Apple + Photon Hybrid. The reserved license-isolated Google provider identity does not fetch or supply results. External POI enrichment remains suspended until V6.4.

Google's iOS Places UI Kit uses GooglePlacesSwift and permits display alongside another map under the EEA rules. Its setup requires a Cloud project with an attached billing account, enabled Places UI Kit and an API key. Zero charges within a usage allowance still require billing setup. The raw Places SDK and API have additional EEA restrictions when used with another map. The UI Kit is a candidate only if the owner changes the requirements or Google changes the offering. [iOS UI Kit setup](https://developers.google.com/maps/documentation/places/ios-sdk/places-ui-kit-get-started) · [EEA Places guidance](https://developers.google.com/maps/comms/eea/places) · [Attribution and caching policies](https://developers.google.com/maps/documentation/places/ios-sdk/policies)

## Reference projects reviewed

- **Vela Maps** uses the consumer Maps web search and suggestions interfaces (/search and /s in map mode). Requests contain undocumented serialized map parameters. The response parsers depend on positional response fields and web data formats. Place details and popular times come from focused search data, photos use a separate gallery response, and review extraction uses hidden browser pages. Vela documents anonymous cookie sessions, Chrome identity and transport, WebView parsing and a signed remote calibration bundle for web changes. The app code is GPL-3.0. [Vela implementation notes](https://pimpinpumpkin.github.io/Vela/docs/book/talking-to-google/) · [Vela technical specification](https://pimpinpumpkin.github.io/Vela/docs/spec/) · [Vela source and license](https://github.com/PimpinPumpkin/Vela)
- **Kite Maps** is a GPL-3.0 Vela derivative with an iOS client. Its README describes direct anonymous lookups against the same Google Maps consumer web surface for search and place taps. It uses MapLibre for presentation and has an open-data mode. Its code license covers the project code. Rights to Google data are governed separately. [Kite source, README and license](https://github.com/MatteoFX1/kite-maps)
- These consumer interfaces have no documented developer contract for a native Places data feed. Google's consumer terms restrict copying, redistributing and reusing map content in comparable datasets or services. The browser identity, undocumented response shapes and page parsers are incompatible with Nova Maps' integration requirements. No code or authentication material was copied. [Google Maps end-user terms](https://www.google.com/help/terms_maps/)

The existing user-initiated **Open in Google Maps** action remains available. Official Maps URLs open a place or search externally without a project, key or billing and return no place data to Nova Maps. [Maps URLs](https://developers.google.com/maps/documentation/urls/get-started)

## Future provider review

Use the existing provider interface and keep Google results license-isolated. Review the current permitted display, attribution, caching, raw-data access and fallback terms before activation. Activate a Google setting or default only after a supported route satisfies the requirements and the integration passes the search and device acceptance checks.
