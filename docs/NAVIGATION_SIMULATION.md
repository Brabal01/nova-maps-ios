# Debug navigation simulation

Build the app in Debug. Open **Settings > Diagnostics** and choose **Simulate driving** or **Simulate walking**. The screen permanently labels this session **SIMULATION**. The embedded two-leg fixture has instructions, an intermediate stop and a final destination. It exercises the real matcher, progress tracker and map surface using its own synthetic input feed.

Use the simulation controls to choose a playback rate, pause, resume, stop, leave the route, reverse, drop fixes or inject poor accuracy. For a waypoint and destination, follow the normal fixture and observe leg progression. Use standard speed for the complete run. Off-route simulation shows the diagnostic without requesting an Apple route. Return to Follow simulated route to move back toward the fixture. The explicit End action stops playback and restores the explorer.

Simulation input is marked at the source and the session rejects fixes from the other source type. It never uses the live location manager, updates the system location, stores a recovery snapshot, or starts speech. The Release SideStore menu excludes the simulation. The Xcode GPX in [TESTING.md](../TESTING.md) is a separate simulator-level exercise for the explorer.
