# Navigation engine

`NavigationSession` owns the lifecycle on the main actor. It consumes value-type routes from the V2 planner and submits replacements through the same provider. `NavigationTracker` has no UI, GPS or network dependency. `NavigationLocationProvider` converts Core Location callbacks to input values. The navigation map receives a separate rendering frame.

## Lifecycle

Start driving or walking from a selected plan. Guided startup requests foreground permission when needed and requires a fresh, precise GPS fix. It compares GPS with the planned origin (85 m driving, 45 m walking). A route over 15 minutes old, a scheduled time outside the three-minute window, or a distant origin requires an explicit recalculation from here. Destinations, remaining stops, mode and avoidance preferences carry forward. The planner origin never substitutes for GPS.

The session moves through preparation, mismatch, guidance, recalculation, GPS unavailable, pause, a confirmed stop, arrival and end. Free Drive and Debug simulation are mutually exclusive with live guidance. A confirmed stop can continue automatically or wait for confirmation. Skipping and inserting stops construct an ordered replacement itinerary. While driving, stop editing requires a reliable stopped speed. A failed edit leaves the previous route available. A confirmed deviation disables stale instructions until a replacement succeeds.

Remaining distance and time use the fraction of the current leg's geometry plus the full Apple metrics for unvisited legs. The current ETA is a local estimate derived from these metrics. An updated Apple duration requires a new route result. GPS and route-request problems surface an estimate warning. The app preserves original step wording and has no separate current-road field. The maneuver icon is a generic guidance symbol. V2 lane metadata remains available for a future verified source.

## Requests and persistence

- Requests run on the existing Apple provider. A generation and cancellation guard prevents a late route result from replacing a newer itinerary. Confirmed automatic deviations must pass a 12-second cooldown. Automatic requests are capped at three in a rolling three-minute window and a repeated origin requires useful movement. Failure backoff is exponential up to 180 seconds. Apple throttling waits at least 90 seconds.
- Driving alternative checks default to every three minutes with a minimum four-minute saving. The same Apple request supplies both the baseline and candidate from the current origin and departure time with the same stops and preferences. A comparable baseline must resemble the current corridor. Offers expire after 45 seconds or 150 m, and require explicit acceptance.
- Optional parking suggestions make one search while the final leg has up to 2 km remaining. The search radius is 1.5 km around the destination. A known parking destination suppresses the search. Choose parking as an intermediate stop or as the driving destination. The latter keeps the original destination in memory for follow-on walking. Availability, prices and hours are unknown.
- The private on-device recovery snapshot keeps the remaining itinerary, settings-dependent route choices and update time for 12 hours. It contains user-selected locations or Apple Place IDs. This snapshot omits route output and actual GPS samples. On relaunch, recovery requires user confirmation, a fresh GPS fix and a fresh route request. Arrival or explicit end clears it. Navigation diagnostic messages omit raw coordinates.

## Camera and audio

The camera uses a native MapKit view, speed- and mode-dependent distance, a maneuver approach zoom, a smoothed heading and a low marker position. Pan, pinch and rotate temporarily stop camera follow. The default return delay is 12 seconds. Overview lasts until the user returns to follow. The gray and blue lines split at verified route progress, while alternative geometry appears only during a proposal. Ending returns to the explorer and its preserved settings.

Speech has full, alerts-only and off modes, plus pause and repeat. Stage keys are scoped to the current session, route and maneuver. Queue replacement, a stale route or a lost fix cancels obsolete cues. The app requests an available Czech, English or automatic system voice and preserves Apple's step language. A differently selected voice may read foreign instruction text. It performs no translation.

`AVAudioSession` uses playback with the voice-prompt mode for actual speech. With ducking on, the session lowers music with `duckOthers` and pauses other spoken audio with `interruptSpokenAudioAndMixWithOthers`. With ducking off, it mixes audio. It deactivates with notification when speech finishes or is cancelled. An interruption drops old speech and new cues follow the current route state. Use the iPhone test plan for calls, Spotify and Bluetooth.

## Background and SideStore

`UIBackgroundModes` includes `location` and `audio`. Ongoing navigation starts in the foreground with When In Use authorization, an appropriate automotive or fitness activity type, navigation accuracy and the background location indicator when enabled. The app reduces work while backgrounded, stops compass updates there and uses audio only for real speech. Free Drive uses foreground updates. End stops the active manager, audio and route work.

A backgrounded app can receive location while its authorized session is running. iOS controls scheduling and suspension. System termination, a crash and a force quit end the active process. A saved itinerary can be offered on a later manual launch. A sideloaded build needs a valid SideStore signing and refresh state. A successful unsigned build verifies bundle configuration. Locked-screen delivery, physical audio routes and signing behavior require a physical iPhone.

[Core Location authorization](https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services) · [Background location updates](https://developer.apple.com/documentation/corelocation/cllocationmanager/allowsbackgroundlocationupdates) · [Voice prompt mode](https://developer.apple.com/documentation/avfaudio/avaudiosession/mode-swift.struct/voiceprompt) · [Mixing with spoken audio](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/interruptspokenaudioandmixwithothers) · [SideStore installation](https://docs.sidestore.io/docs/installation/install)
