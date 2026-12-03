# Google Places availability and setup

V6.3.1 ships without an in-app Google Places provider. No Google account, Cloud project, billing account, app API key or Google SDK setup is needed. Search uses Apple, Photon/OSM or Apple + Photon Hybrid. Place Detail can open the selected location in Google Maps on request through the public Maps URLs feature.

Google's official iOS Places UI Kit setup requires a Cloud project with billing, the enabled API and an API key. A free usage allowance still uses the billing-enabled platform. Those prerequisites conflict with the V6.3.1 requirements. A future configuration guide depends on an approved integration. [iOS UI Kit setup](https://developers.google.com/maps/documentation/places/ios-sdk/places-ui-kit-get-started) · [Nova Maps integration policy](GOOGLE_PLACES_INTEGRATION_POLICY.md)
