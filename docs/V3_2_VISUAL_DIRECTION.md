# V3.2 visual direction

The supplied sketch is a reference for composition. Its dark map, upper trailing controls, small floating area action and bottom result sheet set the emphasis. Place names, streets and marker positions are illustrative. Nova Maps uses its own layout, SF Symbols and Apple MapKit data.

| Reference | Decision |
| --- | --- |
| [Apple Maps product screenshots](https://www.apple.com/maps/) and [iOS 26 design and Maps screenshots](https://www.apple.com/newsroom/2025/06/apple-elevates-the-iphone-experience-with-ios-26/) | Let the map carry most of the view. Separate the primary maneuver from travel totals. Keep the route dominant and use the space beneath system bars |
| [Apple materials](https://developer.apple.com/design/human-interface-guidelines/materials), [search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields) and [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) | Put system glass on small floating controls. Use readable adaptive surfaces for the sheet and navigation. Use a short field prompt and separate dismissal and clearing |
| [MapKit nearby places sample](https://developer.apple.com/documentation/mapkit/interacting-with-nearby-points-of-interest) | Resolve completions through MapKit, and use the same response for map pins and result rows |
| [Google Maps place examples](https://blog.google/products-and-platforms/products/maps/google-maps-restaurant-tips-tricks/) | Keep a distinct map and result hierarchy. Show supported category and address fields |
| [Waze driving imagery](https://www.waze.com/) and [Sygic navigation imagery](https://eshop.sygic.com/) | Make the measured speed and the next action legible at a glance. Road-data work stays on the roadmap |
| [Citymapper app screenshot](https://citymapper.com/) and [Publit project](https://github.com/elija-7580/Publit) | Review as future transit references. V3.2 uses the current road, cycling and walking modes |

The UK iPhone guide URL in the brief returned HTTP 429 or an unavailable response. The iOS 26 search guide was partially available. The Apple Maps product imagery, iOS 26 materials and MapKit documentation provided the primary evidence.

## V3.1 behavior

The recorded V3.1 simulator screenshots show that resolved fixture results can have map annotations. Source inspection confirms two gaps for ordinary searching. Submitting text left the panel in the expanded typing posture and only the separate Show results on map action disabled tracking and fitted a camera. The list also used a broad postal address and neutral map markers. A suggestion appeared as a row with a magnifier and had no coordinate before resolution. These behaviors explain how a list can be visible while the relevant pins are outside the visible viewport. The supplied sketch is design evidence and does not diagnose any individual physical-device episode.
