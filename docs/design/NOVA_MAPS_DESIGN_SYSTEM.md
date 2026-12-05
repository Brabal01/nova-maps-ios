# Nova Maps design system

The approved V7 direction uses adaptive white and charcoal surfaces, teal actions and the existing blue driving route. Screens use system text roles and native iOS interactions. The route and transit badge colors retain their separate data roles.

| Role | Implementation |
|---|---|
| Sheet and HUD | White system background or charcoal. `NovaGlassSheetModifier` applies solid fill, a border and a restrained elevation. Increase Contrast strengthens the border. |
| Cards and rows | Semantic primary and secondary text on quiet grouped surfaces. `novaGlassCard` uses a bordered surface with no per-card shadow. Selected rows carry a visible outline and accessibility traits. |
| Primary action | `NovaPrimaryActionStyle` uses a solid deep teal fill, white text, at least 52 pt, and a distinct disabled treatment. Use a verb and one primary action per task. |
| Ordinary controls | `NovaLayout.tap` is 44 pt. Labels remain visible where the purpose is ambiguous. Symbols back up state and warnings. |
| Floating controls | The map rail uses public iOS 26 glass when available. It uses iOS 18 material with an opaque treatment for Reduce Transparency or Increase Contrast. |
| Data styling | Route geometry retains the established route palette and native MapKit rendering. Radar symbols distinguish fixed, traffic-light, combined, section-entry and section-exit evidence. Transit lines retain supplied colors and text names. |
| Typography | System Dynamic Type. Tabular figures for speed, elapsed time, ETA and distance. Primary maneuver instructions can reflow. Search and place actions expose meaningful VoiceOver labels. |
| Motion and feedback | Use the existing haptic preference. Reduce Motion disables large rail and panel transitions. Live position remains distinct from explicit tap feedback. |

This specification covers the current shared primitives. Individual secondary screens adopt them where their view hierarchy uses these components. [Redesign inventory](SCREEN_REDESIGN_SPECIFICATION.md) · [Visual evidence and remaining checks](V7_VISUAL_QA_REPORT.md)
