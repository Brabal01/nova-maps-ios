# Navigation Camera 2.0 (V6.2)

Implementation: `Sources/Map/NavigationMap.swift` (`NavigationCameraMath`, `NavigationCameraFrame`, `NavigationCameraController`).

## Forward Look-Ahead Geometry

- **Target Arrow Band:** 70–80% down from the top edge of the usable map area (`usableTop = topOverlayInset`, `usableBottom = viewportHeight - bottomOverlayInset`, default target fraction `0.76`).
- **3D Pitch Calibration:** Compensates for MapKit 3D perspective foreshortening (`pitch = 52°` driving, `44°` walking) so substantially more upcoming road remains visible ahead of the vehicle than behind it across iPhone SE, iPhone 14, and iPhone 18 Pro Max in both portrait and landscape.

## Adaptive Zoom & Stability

- **Speed Regimes (Driving):** Urban (< 50 km/h: ~420–640 m), Arterial (50–86 km/h: ~640–1,120 m), Highway (> 86 km/h: ~1,120–2,000 m).
- **Maneuver Tightening:** Smoothly eases in within 340–450 m of junctions (tighter for roundabouts, sharp turns, and U-turns) with deadband damping to prevent distracting zoom oscillation.
- **Stationary Heading Lock:** When speed < 0.65 m/s, holds the last reliable heading so GPS drift never rotates the map while stopped at a light.
- **GPS Loss:** Dims the vehicle pin and holds the last valid camera pose without fabricating motion.
- **Camera Modes:** Preserves 2D, 3D, route overview, manual pan/zoom exploration, and optional timed auto-recentre without fighting user gestures.
