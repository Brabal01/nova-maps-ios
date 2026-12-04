# V6.10 Functional Recovery and Premium UI/UX 3.0

## Baseline verification

| Item | Result |
|---|---|
| Local development branch | `feature/v6-10-functional-recovery-premium-ui`, created from audited V6.9. |
| Audited V6.9 revision | `8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af` matches the remote V6.9 head. |
| Build 45 revision | `83a87ee27d9c454040a1e49f5c5726b6e2057e71`. Four Markdown files differ from the audited revision. |
| Baseline release | `2.1.0` build `45`, minimum iOS 18.0. The installed-bundle plist inside the IPA confirms `cz.novamaps.ios`, iPhone device family, iPhoneOS SDK 27.2 and `location` and `audio` declarations. [Fast IPA run 47364402054](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054) succeeded in compile, packaging and IPA validation. |
| Baseline distribution | `UNVERIFIED — DEVICE TEST BUILD`. The manifest says automated tests `NOT RUN`. [SideStore artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102). |
| Recomputed ZIP SHA-256 | `8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f` |
| Recomputed embedded IPA SHA-256 | `e5d2330aa49a1bb2e02cb1374bab1b30186ed6118199ba77afec6d1710eb6933`, matching the manifest. IPA size 5,106,484 bytes. |
| V6.10 version targets | `2.2.0`, build `46` for functional recovery and build `47` for final, subject to the next unused build number at packaging time. Neither target build has run. |

Build 45 supersedes the older build 44 references in the V6.9 milestone header and manual verification instructions. The [project status](PROJECT_STATUS.md), final V6.9 checkpoint and the artifact manifest agree on build 45.

## Routing deployment check

The configured OSRM host is `router.project-osrm.org`. For the public Prague landmark coordinates `14.42076,50.08804;14.43128,50.08304`, the `driving`, `foot` and `bike` route paths each returned `Ok`, 2,317 m, 274.6 s and the same encoded geometry SHA-256 `e22ff24cd674a6f8a54424439636fd76bb70166181c50f537c266e17ce2c1821`. All three table paths returned 274.6 s / 2,317 m outbound and 465.5 s / 4,070.7 m inbound. A second pair, `14.40894,50.08694;14.41625,50.08617`, yielded 1,657.3 m and 299.7 s for all three route paths with encoded geometry SHA-256 `2e9c8cc9e34c9b610c2e08259ec1b60b883c30b58643d41c8516d8e3838dc2f0`. OSRM profiles encode routing behavior when extracting the graph. [OSRM HTTP profile contract](https://project-osrm.org/docs/v26.4.0/http).

The functional checkpoint starts by gating OSRM route, alternatives and matrix requests on verified driving capability. Explicit provider selection stays saved, and an eligible alternative follows the existing fallback policy. The planner will report the effective provider and the disposition of requested avoidances.

## Audit reconciliation

All five supplied audit files are available in [docs/audit](audit/), including the register, design controls, coverage index and device plan. The [resolution matrix](audit/AUDIT_RESOLUTION_MATRIX.md) records all 24 original findings and additional cases. Source inspection established production call paths and control conditions. Runtime, simulator, audio hardware, physical-device and performance evidence will be recorded against the tested commit.

## Manual verification registration

GitHub identifies `main` at `0dfebf061936dabfe9ff136b5c90b4948dfc4dca` as the default branch. The branch tree has the historical `.github/workflows/ios.yml`. GitHub lists Fast IPA Build and iOS build, and the named Full Verification workflow endpoint returns HTTP 404. GitHub requires the manual workflow to exist on the default branch. [GitHub manual workflow documentation](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow).

The proposed default-branch registration PR adds `.github/workflows/full-verification.yml` at the same path as V6.9 with only the `workflow_dispatch` trigger. Use the existing V6.9 workflow definition and dispatch it with ref `feature/v6-9-background-navigation-battery-stability` pinned by the observed head SHA. Verify the run SHA before assigning evidence to build 45. The default tree lacks the V6.9 verification scripts, so baseline and milestone runs must select their feature branch. Approval for the registration change is pending.

Baseline run inputs would enable Debug units, Debug UI and Release Smoke with an empty filter. The exporter currently omits V6.8 maneuver preview captures. The [visual proposal](design/SCREEN_REDESIGN_SPECIFICATION.md) records the current screenshot evidence and the planned capture states.

## Checkpoints

| Checkpoint | Delivery | Evidence expected |
|---|---|---|
| 1. Functional recovery | Provider capability boundary, accepted-itinerary edits, recovery and parking consistency, road alert policy and delivery in guided driving and foreground Free Drive. | Local checks and deterministic regression coverage. Push coherent checkpoint for Fast IPA and wait for it to finish. Publish the exact artifact and SHA-256 values. |
| 2. UI foundation | Semantic design tokens and controls, main map, search, place, planner, route comparison and settings. | Approved concept, baseline captures where available, and local commits. |
| 3. Navigation experience | Mode-specific guidance, preview, speed, lanes, warnings, Free Drive, itinerary, parking and recovery. | Production-path UI fixtures and a first complete rendered review. |
| 4. Visual polish and release | Address review findings and remaining audit items, compare light/dark, verify accessibility and Czech/English, run regression gates. | Second rendered review and final consistency pass. Fast IPA and separate manual verification evidence. |

The [iPhone 14 checklist](audit/DEVICE_AND_BACKLOG.md#physical-device-plan) covers fresh install and upgrade, SideStore and LiveContainer, lawful road-warning checks, saved data, locked-screen guidance, Bluetooth, offline recovery, camera gestures, long use and visual/accessibility review. Its device results are pending.

## Next step

Close the first Grill Me round on the verification registration, UI direction, road-alert audio priority and optional external Waze action. Begin Checkpoint 1 with the OSRM provider-contract tests and the accepted-itinerary transaction.
