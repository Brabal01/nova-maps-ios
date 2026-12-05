# Nova Maps verification checklist

Local verification covers static checks on the working tree. GitHub Actions runs the iOS build,
XCTest, simulator UI and SideStore smoke. The owner authorizes publishing the candidate and running
the workflow. Record test evidence against the exact published SHA, with uncommitted changes
reported separately.

## Static checks

- `git diff --check`
- Inspect the complete `git diff`, including pre-existing documentation changes.
- Confirm no persisted key rename and no build/version change.
- Confirm no unofficial Google transport is reachable in Release; the remaining Google files are
  `#if DEBUG` fixtures.
- Confirm native `MKPolylineRenderer` and the existing accepted-route/recovery behavior were not
  replaced.

## GitHub Actions

1. Review the intended files and complete local static checks before publishing. The automatic
   `Fast IPA Build` on a source push checks the package and records XCTest as `NOT RUN`.
2. Dispatch [`Full Verification`](../../.github/workflows/full-verification.yml) for the published
   feature branch. Confirm the actual run `head_sha`. Keep `test_filter` empty and enable
   `run_unit_tests`, `run_ui_tests` and `run_release_smoke` for the integrated verification run.
   The workflow also builds and packages the SideStore candidate. Optional live-provider probes
   remain disabled unless requested for the verification scope.
3. Use a single `test_filter` for targeted diagnosis when needed. A filtered run provides evidence
   for that scope and cannot upload a Verified IPA.
4. Record the run link, SHA, build configuration, pass/fail/skip counts, quality-gate result and
   diagnostic artifacts. Investigate the failed step or test before retrying.

## Simulator/UI journeys

- Multi-result text query stays at the medium detent; explicit "Show on map" may collapse it.
- Settings, saved places and layers share one modal owner; dismiss returns to the expected context.
- Search result tap opens the detail, keeps the pin highlighted and exposes Directions.
- Existing route planner, guidance, radar and transit journeys remain unchanged.

## Device/manual

- Physical iPhone 14: install the approved SideStore build only after K approval.
- Verify saved pins with Google provenance open without a Google request and keep their identity.
- Verify offline, stale, 429 and unavailable provider states show honest status.
- Record the exact build, SHA, install method and result separately from simulator evidence.

## Release gate

`Fast IPA Build` remains `UNVERIFIED — DEVICE TEST BUILD` with tests `NOT RUN` unless the separate
manual `Full Verification` produces the required result. No local checklist item changes that status.
