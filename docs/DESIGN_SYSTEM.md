# Nova Maps design system

## V5.1

V5.1 uses 4/8/12/16 spacing, 44 pt action targets, one resize affordance in the header and scrollable guidance bounded by the usable viewport. Reserve dark fill for motor guidance, semantic surfaces for active travel, and a distinct green sign for provider destinations.

## Road intelligence

The driving HUD keeps GPS speed first and adds a compact road sign only when its numeric value is usable. Road labels, live notices and OSM attribution are shown in the existing navigation overlay. Overspeed pairs red with a warning symbol and an accessible label. Mapped camera notices and pins use orange plus a camera symbol. The new surfaces use adaptive text, shared V3.2 materials and the existing iOS 18 fallback.

## Color and materials

Use adaptive iOS system backgrounds and the primary and secondary text roles. `NovaPalette` uses blue for the active route, current selection and controls. A darker adaptive green fills the Start action so its white label retains contrast. Success uses green with a checkmark or explicit text. Orange marks advisory traffic or route conditions. Red marks critical location problems, the simulation banner accent and destructive actions. Alternative and traveled route lines are gray. Their line weights and the selected alternative checkmark establish a second visual distinction.

`novaSurface` uses native regular, interactive Liquid Glass for small floating controls on iOS 26+. On iOS 18 it uses regular system material. Detail panels and guidance use an opaque adaptive surface so their type stays legible above bright, dark or satellite imagery. Reduce Transparency and Increase Contrast use the opaque fallback for floating controls too.

V3.2 uses a connected neutral sheet with upper corners and a restrained shadow. Result rows use strong primary text with secondary postal text. Orange marks restaurants, brown marks cafés, blue marks parking and transit, teal marks fuel and charging, purple marks hotels, indigo marks shopping and red marks healthcare. Rows and markers use the provider category, with a neutral pin for other real places. A magnifier represents a draft suggestion. The driving maneuver card uses a deep adaptive green with white instruction text. Larger speed digits and a secondary localized unit occupy one compact surface.

## Interaction

- Use `NovaLayout` for standard spacing, corners and a minimum 44-point target for frequently used controls.
- Use system text styles and reflow numbers and controls at larger Dynamic Type sizes. Monospaced digits stabilize changing distances and times.
- Pair selected states and warnings with a label, checkmark or status symbol. Label icon-only controls for VoiceOver. Manual panel height has an accessibility adjustable action.
- Use native menus, Form, buttons, Share Sheet and system viewer surfaces. Keep the primary action close to the context it affects.
- Use system feedback selectively and respect the app's haptic setting. Panel transitions and camera moves respect Reduce Motion.
- Prefer short progress text, empty results and actionable error text. Present only supported functionality.

The native Apple map stays underneath app controls and retains its own attribution. Shared visual tokens can support future search providers, transit and road data when those integrations supply valid information.

[Apple material guidance](https://developer.apple.com/design/human-interface-guidelines/materials) · [SwiftUI Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) · [Apple accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
