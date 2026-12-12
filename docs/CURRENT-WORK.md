# Current work

## Floating cards, map status and connection choice · 12 December 2026

This is work on `codex/session-safety-spotlight`. It has no release number or
IPA. The speed controls and provisional duration pickers stay as they were.

- Both maps show a compact green check for a recent accepted simulation
  update. Tap the check for Connection details. Tap the turn for directions.
  The scale and separate update row are gone. Both tours explain the check.
  Both route menus offer Mode & speed, Route details and End route and hold
  location. Advanced keeps its own map tools outside that menu.
- Check-ins, deadline progress, retry and confirmation use compact floating
  cards. A successful clear command and a fresh, unflagged iPhone reading
  are separate results. A fresh contradictory reading restores the unfinished
  marker and the option to retry. Elsepin cannot inspect another app’s cache.
- Setup supports an installed LocalDevVPN and an experimental WireGuard
  option. Profile export requires an explicit action. The keys live in the
  phone’s Keychain. Keep the exported client profile private and delete the
  file after import. See [setup](../SETUP.md#wireguard-setup),
  [privacy](PRIVACY.md#what-confirmation-means) and the
  [local interoperability check](../Vendor/RouteIndex/README.md#local-wireguard-helper).
- Hardware acceptance remains open. Verify profile import, paired developer
  connection, backgrounding, app termination, a fresh clear after relaunch,
  and stop with location permission granted or denied on an actual iPhone.
  Simulator attachments show validation data and exercise no real device.

## Session safety and guided setup · 12 December 2026

Branch `codex/session-safety-spotlight` starts at `bd6cd3e`. This work is
unpackaged. The initial pass retained the existing speed controls and map layouts. The temporary
duration menus are pending design review. Do not treat them as approved.

- `FirstRunView.swift` presents the map choice, comparison and required safety
  acknowledgment before connection setup. The Terms of Service cover emergency
  location uncertainty and limitations of liability. Obtain legal review before
  relying on the terms. The notice is available in Settings at any time.
- `SpotlightTour.swift`, `RootView.swift` and `SettingsView.swift` guide people
  through the map and real Appearance, Connection and Session safety screens.
  Tour examples do not issue location commands.
- `SessionLifetime.swift`, `SpoofSession.swift` and `SessionNotifications.swift`
  implement the wall-clock schedule, location write guard, recurring check-ins
  and clear acknowledgement. See [setup](../SETUP.md#session-safety),
  [privacy](PRIVACY.md#emergency-location) and [backup compatibility](BACKUPS.md#session-safety-preferences).
- [Initial verification](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48952071403)
  at `a2384af` passed the unsigned build, 806 Swift tests, 143 script tests and
  six simulator tests. Visual review caught the map mode picker behind the
  Appearance tour card. The follow-up scrolls it into view and checks visibility.
- [Follow-up verification](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48953908142)
  at `284b9ab` passed the unsigned build, 806 Swift tests, 143 script tests,
  the helper jobs and 11 of 13 standard-size UI cases. Both tours, pairing
  demo, six map states and safety timer outcomes were captured on iPhone 17
  simulator with iOS 27.2. Two UI tests assumed an old Cancel button after
  saving or a button-only query for the Settings link. Both passed in the
  [focused recheck](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48956250771)
  at `57ecf13`. The recheck changed the tests and workflow only. All 13 focused
  cases passed across these runs with identical app code.
- The simulator uses a dummy pairing provider and accelerated session boundaries.
  Test signing, iPhone pairing, notification delivery, actual clear responses
  and suspend/resume behavior on hardware before shipping. No inference about
  dispatchers’ location data follows from simulator tests.

## Build 119 map views, names and backup export · 11 December 2026

The changes follow build 119. The feature originated in
`HonorableLordFishy/Elsepin-post-119` at `91bc09e` on top of `fdc6b21`.
Integration and validation use the original Elsepin repository. This work
does not package a new IPA. Use the next available build number when packaging.

### Implemented

| Item | Change | Files |
| --- | --- | --- |
| 1 Simple map | `MapViewMode` stored inside the existing `locus.mapInterface` value. Settings → Appearance → Map view (Simple \| Advanced), separate from Map surfaces. Simple shows search, recenter and a quiet idle hint; place preview card with Teleport here, Route here and a Save pin star; a compact summary keeps distance, progress, Pause/Resume, Stop and directions. Tap the destination for details. Stop stays available while holding a location, including under a selected place or prepared route. Search and map tap share the preview. Route here stages the normal preview with `RoutePlanner.previewPlan` instead of opening the full planner; with no route origin the planner stays open as an explicit recovery, and a failed build reopens it with the error, never a dead end. Missing or unknown values open Advanced. Presets and Minimize UI are never rewritten. | `Shared/MapInterfacePreferences.swift`, `Elsepin/Support/SessionPreferences.swift` (existing load), `AppearanceSettingsView.swift`, `MapHomeView.swift`, `RootView.swift`, `RoutePlaceSearchSheet.swift`, `RoutePlanner.previewPlan`, `SpoofSession.clearPinPreview()` |
| 2 Liquid Glass | Map labels and map controls drop the opaque theme inset and 1.5-point rim. They keep the map visible through a regular native glass center and a 0.5-point adaptive hairline. Solid, Reduce Transparency, Increased Contrast and pre-iOS-26 paths unchanged. | `Elsepin/Support/Theme.swift`, `Shared/MapSurfacePolicy.swift` |
| 3 Save pin | Star, Simple place card, map-level recent pin and along-route Save pin use a compact 230-point naming card over the map instead of a medium or full-screen sheet. Quick editor scrolls for the keyboard, keeps the draft identity and coordinates, and has Cancel/Save identifiers. Search closes before the card opens. | `PinEditor.swift`, `MapFavoriteButton.swift`, `MapHomeView.swift`, `RoutePlaceSearchSheet.swift` |
| 4 Names | One 60-Character cap for new and explicitly renamed pins, routes, stop labels and areas (`String.count`). Over-limit input is shown and blocked, never clipped. An unchanged legacy name over 60 stays valid, including a long stop label from an older trip. Generated route duplicates shorten only the generated copy to fit, and provider/file names keep the stored 120 limit. Stored compatibility checks are unchanged. Compact destination labels use one line with a tail ellipsis and open route details on tap. | `Shared/NameLimits.swift`, `NameLimitCaption.swift`, `PinEditor.swift`, `SavedPlaceEditorSheet.swift`, `NamedAreasView.swift`, `TripViews.swift`, `RoutePlannerSheet.swift`, `RoutePlaceSearchSheet.swift`, `RoutePlacesEditor.swift`, `SpoofSession.swift`, `TripLibrary.swift`, `RoutePlanner.swift` |
| 5 Backup export | “Export this backup?” is anchored to the Export backup row, not the screen. The row is full-width, semibold and accent-tinted with an identifier. The duplicate-export guard and scope/file behavior are unchanged. | `LibraryBackupView.swift` |

Item 6 is a separate proposal in [Maps paste / import](MAPS-PASTE-IMPORT-PROPOSAL.md).
The four-state sketch is in [Simple map states](BUILD-119-MAP-SIMPLE.md).

### Integration checks

Simple previews use the selected pin ID and session command generation.
A dismissed or replaced request cannot present its result or an error over a newer place.
The validation simulator provides delayed directions, a held origin and a missing origin.
Save tests read persisted names and coordinates in a fresh process.

[Map validation](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48931082984)
at `7b5e1a7` passed all 16 simulator checks, 797 Swift tests, and the unsigned
app and extension build. All 143 Python tests passed. The generated project
matches the one checked in here. [Backup validation](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48930742922)
at `91bc09e` passed all three file and export tests. No backup code changed after that run.

The native tests use standard iPhone text size. A partial sheet drag followed by
release tests snap-back. Continuous reversal under one finger and device pairing
still require a physical phone.

## Build 117 · Map and Settings baseline

Build 117 uses build 115 (`32cbc14`) as the visual reference for Map and Settings. Afterhours, the coastal welcome and the four search-free Library tabs carry forward. Expanded pin and route folders indent their children. Map search shows the selected icon. The zoom ruler keeps its original width calculation with space below the rule. Settings uses grouped rows and swipe removal for panel shortcuts.

First run has four use choices and three comparison priorities. The comparison leads to the iPhone setup checklist. People can verify the connection or choose Set up later to open the map. An interrupted checklist resumes on relaunch. The fourth use choice immediately shows a full-screen restriction for this app installation. The marker is stored in the app’s private Application Support directory and excluded from backup. Removing the app and its data clears it. The website and public stable release are managed separately. The first question gates Continue for three seconds. Selecting the restricted answer shows a separate countdown, followed by a visual message. A locked relaunch opens the final screen directly.

## Website comparison and appearance · 10 December 2026

The website now compares Vanish Mobile, Ghost Me, and Elsepin using their published prices and documented features. Its Appearance studio shares one local icon preference across the landing page, guide, privacy page, and credits. Four native captures show the map, planner, active trip, and Library. The setup guide includes FlareStore installation from iPhone and a desktop signing option. [Website verification](../website/VERIFICATION.md)

## Private build 115 and live appearance studio · 10 December 2026

Build 115 replaces the first-run explanatory copy with two short questions and a dedicated nine-feature comparison of Vanish Mobile, Elsepin and GeoPort for iOS. The empty Library shows full-width Find a place and Create a route actions. Category dividers sit between the cells. The private iPhone package uses native source `32cbc14`. Both arm64 executables have encryption ID zero. The owner’s private GitHub Actions workflow retains the raw IPA for seven days. [Private IPA](https://github.com/N3moStudio/Elsepin/actions/runs/48661331968/artifacts/16461689928)

The iOS 26.5 simulator completed the six guided cases and produced 15 clean screenshots. The save-a-place journey needed one retry while opening the search field. The production device build and all 780 Swift tests passed. [Simulator checks and screenshots](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48661815160) · [Device compilation](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48661271356)

The iOS 27.2 suite passed five of the six cases, including the active-route case on retry. The large-text case initially timed out during a diagnostic accessibility query before reaching onboarding. Screenshot validation now checks the actual pixels for the diagnostic banner. The isolated large-text journey passed on the same iOS version. [iOS 27.2 focused rerun](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48669227777)

The public site includes the ten-row comparison, in-place photo previews and revised studio materials and tab bar. Its export passed 10 Python tests, 51 browser checks and 29 accessibility scans. Final production pages, scripts, images and GitHub artwork matched their verified source files. [Website](https://elsepin.onrender.com/) · [Public website commit](https://github.com/N3moStudio/Elsepin-Releases/commit/55319ac581af899c15195d6d5d75f1159bca6575)

## Guided welcome and website · 10 December 2026

The build 114 UI candidate on `codex/guided-first-run-114` offers a skippable welcome, two needs questions and a three-app comparison. Settings → Welcome guide lets an existing installation replay it. Native source `8277fe332ce217e4e3ceb1f67cebe04d135e2fdc` passed device compilation, 780 Swift tests and five focused iPhone UI journeys, including a pixel check for the Ready artwork. The build was validated without packaging an IPA. [Native checks and 13 clean screenshots](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48653288146)

The approved public website export is live at [Elsepin](https://elsepin.onrender.com/), from the [website-only production revision](https://github.com/N3moStudio/Elsepin-Releases/commit/c4502616dbc49f56d26c32cc1e47da7edfdb2560). The [public GitHub project](https://github.com/N3moStudio/Elsepin-Releases) links to the site and carries the clean screenshot strip. The optional GitHub Pages workflow is ready for an owner to enable Pages. See [screenshot sources](../website/SCREENSHOTS.md) for future exports.

## Private build 112 candidate · 5 December 2026

The codex/build112-session-map branch starts at verified build 111 commit 1abb36a4b0254efc6807688fec12a8630aca4c44. Stop now ends local movement immediately and keeps an unacknowledged clear available in Connection details. Fresh Teleport checks bootstrap availability and expires stale requests. The candidate also changes joystick tracking, preset preview and controls, Appearance migration, and direct Wi-Fi diagnostics. See the [interaction audit](UI-POLISH.md#build-112-interaction-audit). The candidate requires exact-source native verification and encrypted pickup before device acceptance. The one-minute VPN startup test provides signing evidence only.

Build 111 on `codex/build111-route-map` integrates the leg editor, acknowledged route jumps, map presets, compact sizes and experimental VPN visibility. New directions is the default across routing families. Restore is a separate choice while the movement mode is stable. In Settings, the circle on Appearance toggles Minimize UI, and Display & alerts contains its presets. Enable the optional shield under Development VPN (Experimental). Speed is available in Panel shortcuts.

The first build 111 simulator pass confirmed the leg, preset and VPN flows. A follow-up fixes the compact-size and reset interaction checks, waits for sheet dismissal before consuming a jump acknowledgement, and uses per-capture XCTest attachments for turn measurements. At high speeds the visible marker can trace short, verified corners between two acknowledged positions. Native write cadence stays independent of this display animation. Verify the close-turn appearance on a signed phone. The build 108 Files-picker restore journey still needs its own verification. [First candidate run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47437076048).

Build 110 development adds a **Development VPN** Settings row, compact map shortcut and explicit direct Wi-Fi test. A successful pairing handshake to the iPhone’s own Wi-Fi address enables selecting that path for the real Teleport and Stop commands. Physical verification remains open. The one-minute signing test is a separate option. [Device steps](DEVELOPMENT-TUNNEL.md).

The opt-in VPN now has a one-minute connection test, native iOS status, cancellation, disconnect and removal in Settings. Signed-device acceptance and developer traffic remain open. Use the [prototype handoff](DEVELOPMENT-TUNNEL.md) for scope and device steps.

## Earlier provider signing check

The separate tunnel branch has an opt-in, unsigned Release build and passing Settings and recovery UI checks at `72c1d01`. The probe changes no traffic routes. The next check requires iOS VPN consent and a provider execution receipt from the owner’s signing method. [Handoff](DEVELOPMENT-TUNNEL.md) · [Native run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47300075527).

## Development tunnel experiment · 4 December 2026

On `codex/development-tunnel-settings`, Settings → Connection → Development tunnel
shows the external provider and a matching-address observation. The LocalDevVPN action
uses the same launch/install behavior from Settings and Connection help. The advanced
address editor moved to this page. The phone still needs to verify the handoff, the
interface copy, and a real setup check. Windows passed 135 Python tests and the app
identity, appearance, and helper archive checks. The native simulator tests for
Settings and Connection help still need a run. See the [provider handoff](DEVELOPMENT-TUNNEL.md)
for configuration ownership, verification and pending signing work. This branch is
separate from the Build 108 candidate below.

## Build 108 pickup candidate

Continue on `codex/build108-phone-feedback`. The loaded-map joystick check passed with all three target speeds on the implementation at `34a1333`. The candidate retains all native coordinate acknowledgements, updates app-wide joystick status at second resolution, and combines visually subpoint motion until the map marker moves a full screen point. Lock screen, network transitions and physical motion remain signed-phone checks. Require production and the full iOS 26.2 suite on the same source before activating the encrypted delivery binding. [Focused evidence](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47286704677) · [Checklist](BUILD-108-CHECKLIST.md).

## Build 108 verification handoff · 3 December 2026

Continue from `codex/build108-phone-feedback` at `d4afdcb7079926c0afd0f260e143075b4ac79c99`. The previous full candidate passed 34 of 37 UI methods. Its two marker failures came from a readiness check on the native segmented control. Six direct user taps now pass on the marker confirmation branch. An independent XCTest method for each map workload retains the first and repeat results within the original time limit. All three still run in full verification. [Earlier full result](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47264128853) · [Focused result](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47273246446) · [Current full run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47274934273).

The joystick now uses the native acknowledgement time for elapsed movement and discards timing debt after a stall. With the real map open and a synthetic adapter, the two post-fix 200 mph observations were 199.72 and 198.83 mph. Both recorded 11 updates against a minimum of 12. Preserve this failure in the performance handoff. Signed-iPhone cadence, apparent motion, heat, force-quit and network transitions still require the phone checks. [Timing fix trial](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47271725124) · [Render cleanup trial](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47274300548).

## Build 108 native checkpoint · 3 December 2026

Continue from `codex/build108-phone-feedback`. Source `6ecbcf5be24ff4926ee924714a76041d452cd94c` passed production verification. Its iOS 26.2 functional job reported marker and map-zoom failures after successful startup. Independently, the launch/tab benchmark and selective settings backup passed. Compare the failing assertions with the passive control-event and zoom diagnostics before changing either control. The local screenshot-coverage commit `6376644` adds synthetic evidence for the held label, width setting, restored route and active map at two zoom levels. The working build 107 IPA and empty encrypted-pickup binding remain available. [Full run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47255364137) · [Focused diagnostic](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47260463219).

## Historical checkpoint · Build 108 · 3 December 2026

`codex/build108-phone-feedback` source `4e0236d2e970df4b01b99012208afb9e4d72a68c`
passes 131 local Python checks, identity, generated-project appearance and helper
archive checks. The earlier native diagnostic at `7989811` passed production and
the live Rust-link check, 757 Swift, 131 Python, seven Rust and host/simulator adapter
checks. On iPhone 17/iOS 26.2, 30 UI methods passed and two named assertions failed.
See the [change ledger](CHANGE-LEDGER.md) for the failure locations and repairs.
[Native diagnostic 47242770806](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47242770806).

The focused map recheck uses `1bb00b5` on a separate branch. Its status was in
progress at this checkpoint. Packaging requires both native jobs on the exact
candidate source. The independent encrypted pickup controls are prepared at
`31a3d65` with an empty source/run binding. The candidate has no verified IPA.
[Focused recheck 47251029370](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47251029370).

Track the remaining native, simulator and signed-phone work in the
[Build 108 checklist](BUILD-108-CHECKLIST.md). The [map measurement plan](BUILD-108-MAP-VALIDATION.md)
defines the timing and process metrics. The [transport evidence](BUILD108-TRANSPORT-SIGNING.md)
records the external LocalDevVPN fallback and signing boundary.

## Verified local fallback · Build 107

The 20,331,691-byte `Elsepin-2.6.1-build-107.ipa` is locally verified and remains
available. SHA-256 `66f56f9c6b3f72e9b69e6549d7ca7cc06eab9b0e7a0d598bffaefa92c01d6560`.
Its ciphertext pickup was deleted after the verified receipt. Preserve this IPA
until its replacement is verified. [Package, receipt and cleanup record](../PROJECT_STATUS.md#last-verified-package--build-107).
