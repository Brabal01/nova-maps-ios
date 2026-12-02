# Nova Maps design system

## Color and materials

Use adaptive iOS system backgrounds and the primary and secondary text roles. `NovaPalette` uses blue for the active route, current selection and controls. A darker adaptive green fills the Start action so its white label retains contrast. Success uses green with a checkmark or explicit text. Orange marks advisory traffic or route conditions. Red marks critical location problems, the simulation banner accent and destructive actions. Alternative and traveled route lines are gray. Their line weights and the selected alternative checkmark establish a second visual distinction.

`novaSurface` uses native regular, interactive Liquid Glass for the small floating map control group on iOS 26+. On iOS 18 it uses regular material with a discrete border. Detail panels and guidance use an opaque adaptive surface so their type stays legible above bright, dark or satellite imagery. Reduce Transparency and Increase Contrast use the opaque fallback for floating controls too.

## Interaction

- Use `NovaLayout` for standard spacing, corners and a minimum 44-point target for frequently used controls.
- Use system text styles and reflow numbers and controls at larger Dynamic Type sizes. Monospaced digits stabilize changing distances and times.
- Pair selected states and warnings with a label, checkmark or status symbol. Label icon-only controls for VoiceOver. Manual panel height has an accessibility adjustable action.
- Use native menus, Form, buttons, Share Sheet and system viewer surfaces. Keep the primary action close to the context it affects.
- Use system feedback selectively and respect the app's haptic setting. Panel transitions and camera moves respect Reduce Motion.
- Prefer short progress text, empty results and actionable error text. Present only supported functionality.

The native Apple map stays underneath app controls and retains its own attribution. Shared visual tokens can support future search providers, transit and road data when those integrations supply valid information.

[Apple material guidance](https://developer.apple.com/design/human-interface-guidelines/materials) · [SwiftUI Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) · [Apple accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
