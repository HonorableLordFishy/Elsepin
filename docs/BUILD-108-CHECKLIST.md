# Build 108 requirements and evidence

Use this checklist with [current work](CURRENT-WORK.md), [the change ledger](CHANGE-LEDGER.md), and [the build guide](BUILDING.md). Check an item once its stated acceptance evidence is recorded for the candidate. Log exact source SHA, build, configuration, device and OS, commands or CI run, result, and any remaining limitation.

The packaged baseline is Elsepin 2.6.1 build 107 from `b26d359959ce7f2adda74527772d6568a53241ad`. Native run 47190522031 passed production app and extension compilation, 747 Swift, 127 Python, seven Rust checks, real Rust adapter checks, and 16 UI methods. [Build 107 evidence](RUST-APP-VERIFICATION-107.md).

## Evidence at intake

| Evidence | Observations |
| --- | --- |
| Original iPhone screenshots 1–3 | 1–2 show duplicate Connection help and a nested sheet with a large blank header and repeated explanation. 3 shows the holding label reduced to Irvine, CA. |
| Original iPhone screenshots 4–6 | 4 shows reserved collapsed space. 5 describes a saved-pin visibility threshold of 10 mi across. 6 shows glass working and a short scale bar labeled 2.5 mi. |
| Original iPhone screenshots 7–10 | 7 shows a duplicate outer recalculated-path action. 8 shows collapsed space and a scale to compare with a wide route view. 9–10 show large guidance, controls and cards at close and wide zoom. |
| Original iPhone screenshots 11–12 | 11 shows verbose naming with “Remove name.” 12 shows an already-chosen recent location presented with search and repositioning. |
| User-reported behavior | Possible location restoration on reopen, lingering Live Activity, first-visit blank map, choppy movement at around 85 mph, intermittent material inconsistency, slider-related dismissal, and one SRP failure followed by success. |
| Source-confirmed baseline mechanism | Prior source review identified a best-effort clear in `LocationEngine.prepareForTermination()` and lifecycle wiring. Recheck every authorization and reset path on the candidate. |
| Open hypotheses | Native teardown, iOS restoration, cached external-map readings, camera or map recreation, tile provider latency, stale async results, and the responsible dismissal recognizer each need their own evidence. |

All twelve original iPhone screenshots were reviewed. The collapsed joystick and prepared-route trays each reserve a row solely for a chevron. On both original 1320 × 2868 captures, the top edge sits about 169 raster pixels above the primary action (image 4, y 2054–2223; image 8, y 1892–2061). The two simulator regression cases measure the gap in layout points, with a maximum of 17 points and separate 44-point controls. The route overview in image 8 displays a 0.25 mi legend across a multi-city route. Images 5 and 6 show that the saved-pin threshold measures the full width and the legend only a short segment. The originals remain local. Simulator comparisons use synthetic places.

## Build 108 evidence checkpoint

| Requirements | Source state at 7989811 | Evidence still needed |
| --- | --- | --- |
| 1–2 | Canonical checkout and unchanged 107 receiver package verified. Seven focused local skill adaptations, upstream revisions and license notices reviewed. | None for recovery. |
| 3–4 | Clear removed from termination. Native write token, Stop confirmation, retry status, bounded bootstrap backoff and single help destination implemented. Activity expiry and privacy read at presentation time. | Native UI, force-quit, cellular and other-app observations. |
| 5–6 | Exact-coordinate pin lookup and address fallback, fixed pin editor and 1–200 mph Drive limits with persistence, ETA and movement tests. | Swift and UI execution. |
| 7–11 | Map lifecycle reviewed, narrow camera-follow and acknowledged-marker animation changes, compact trays, effective surfaces and speed-slider navigation protection. | Matched visual timing, native layout/gesture checks and physical energy. |
| 12–14 | Per-leg path provenance, favorite planner saves, reviewed bidirectional instruction jumps and a single fixed-coordinate favorite flow. | Native and persistence regression results. |
| 15 | Targets/tooling switched to Elsepin and checked. App/extension identifiers, ActivityKit concrete type, data contracts and legal notices retained. | XcodeGen output recovered and production Rust linkage verified on 7989811. |
| 16 | FlareStore distribution entitlement inventory reviewed. Local signing checker and bounded authentication-failure cleanup added. | No supported same-device tunnel or signed provider result. |
| 17 | Local integration checks passed. Native run 47242770806 requested; encrypted delivery depends on exact-source pass. | Native results, measurements, receipt, cleanup and signed phone evidence. |

## 1. Baseline and build identity

- [ ] Verify the canonical origin, continuation branch, commit ancestry, active worktrees, dirty files, and newer handoffs. Record where unfinished work was preserved.
- [ ] Use the next unused build number, 108 or higher, aligned across the app and affected extensions. Preserve the working 107 IPA through verified replacement.

## 2. Skills and platform references

- [x] Inspect local skills, preserve customized guidance, and document the original upstream sources, exact revisions, licenses, and selected project-local installs. See [skill provenance](SKILL-PROVENANCE.md).
- [ ] Apply the local refactor and code-simplifier guidance where appropriate. Use current Apple references for platform decisions. [MapKit](https://developer.apple.com/documentation/mapkit), [Live Activity lifecycle](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities), [app lifecycle](https://developer.apple.com/documentation/uikit/managing-your-app-s-life-cycle), [Network Extension](https://developer.apple.com/documentation/networkextension/nepackettunnelprovider).

## 3. Session retention and explicit Stop

- [ ] Audit app lifecycle, startup, native teardown, connection replacement, error, and retry clear/reset paths. Verify app-issued clear counts on launch, background, termination, and connection loss, including a force-quit without a callback.
- [ ] Persist intent, progress, paused/running state, and last confirmed position. Reopening and losing connectivity retain that evidence, show verified/reconnecting/unavailable transport state, and issue neither an unauthorized clear nor a different position. Compare actual command evidence with Google Maps observations.
- [ ] Use “Stop spoofing?” with “Stop spoofing” and “Keep spoofing” at applicable entry points. Verify cancel, successful stop, failed clear and retry, suppression of stale retry after success, and rejection of late writes or reconnect after Stop. Explain and retain coverage of updated baseline expectations.
- [ ] On signed hardware verify retention separately from whether moving routes execute after force-quit. Record observed OS behavior with timing.

## 4. Connection help, cellular and Live Activities

- [ ] Show a single, concise, titled and actionable help destination. Preserve diagnostic details while removing duplicated user-facing errors, including the redundant developer-connection and LocalDevVPN sentences appended after a failed clear.
- [ ] Use “You’re on cellular. Starting again requires Wi-Fi or a hotspot.” for the Wi-Fi-required path. Adopt capability-aware copy for any verified cellular restart. Compare continuing and restarting over cellular with both tunnel modes, including bounded backoff, cancellation and meaningful status.
- [ ] Verify Live Activity freshness and accurate end conditions across connection loss, relaunch, ordinary backgrounding, lock, confirmed Stop, failed clear and force-quit. Measure system-owned expiration separately from app cleanup.

## 5. Useful location descriptions

- [ ] Prefer saved names, then verified place/street/address, then city or coordinate fallback. Trace city or “Dropped pin” replacement, discard stale results and use bounded, coordinate-appropriate caching.
- [ ] Check specificity and privacy across the map tray, pin details, recents, Library and activity presentation.

## 6. Drive speed

- [ ] Trace the 1–200 mph Drive range through controls, validation, clamping, settings, joystick overrides, route and leg editing, playback, estimates, saved routes, history, recovery and backups. Verify other mode limits.
- [ ] Exercise 85, 199, 200 and above 200 mph, malformed and nonfinite inputs, metric display and round-trip, mode switching, relaunch, restore and backup import/export. Verify the control can reach and display the maximum with valid gestures and layout.
- [ ] Assert actual movement at selected speeds in joystick and route engine, including short segments, turns, stop/wait handling, completion and overshoot.

## 7. First-visit map loading

- [ ] Compare first-visit and repeated zoom at equivalent camera, region, style, network, device, OS and build. Use a new region or controlled simulator without erasing saved user data. Repeat with empty map, many pins and a large route.
- [ ] Measure time to useful content, blank duration, responsiveness, CPU and memory. Record visual timing when tile readiness is unavailable. Compare map identity, camera and style resets, feedback, main-thread time, repeated overlay/annotation geometry, observation and provider timing.
- [ ] Preserve interactive pan, zoom, rotation, following, search, selection and long press. Keep preparation and caching bounded and check memory and network traffic.
- [ ] Separate MapKit rendering from app-owned calculations. Preserve real Rust route index linkage, fallback, validation, memory ownership and concurrency. Use measured evidence for any extra Rust work and record remaining provider limits.

## 8. Movement and following

- [ ] Measure engine timing, native write cadence, delivered coordinates, rendering and camera update cadence separately at low speed, 85 mph and through 200 mph. Compare main-thread work, identity, animation restarts and camera commands.
- [ ] Verify visual continuity without overstating coordinate confirmation. Check that hidden or paused maps avoid costly repeated work and compare CPU and physical-device energy.
- [ ] Keep the marker inside visible bounds before edges, trays, safe areas or the joystick obscure it. Check close/wide zoom, rotation, rapid changes, preserved zoom and heading, manual pan, and explicit return to follow mode.

## 9. Compact map controls

- [ ] Measure actual collapsed heights and visible map area for route cards, map bottom trays and minimized joystick. Reduce padding, icons and redundant guidance while keeping target size, contrast, outlines and native appearance.
- [ ] Verify Smallest, Standard and large accessibility layouts without changing map zoom. Check joystick operation and prominent Show route, Start route with dismiss, Pause, Resume and Stop.

## 10. Surfaces and map scale

- [ ] Check Solid/Glass selection, persistence, live updates and preview accuracy across floating controls, trays, place actions and navigation surfaces. Verify effective appearance under Reduce Transparency, increased contrast, and documented low-power behavior.
- [ ] Check pin visibility against visible map width and scale bar against the real camera. Clarify the threshold copy. Cover cutoff crossings, Fit route, camera commands, pinch, rotation, sheet transitions, orientation and latitude variation.

## 11. Slider and navigation gestures

- [ ] Identify the recognizer that dismisses the screen. Verify centered, far-side and near-miss speed-slider drags, horizontal controls, vertical scrolling and map gestures with small and large text.
- [ ] Preserve leading-edge swipe and Back button behavior, sheet-handle dismissal and intended route-card paging.

## 12. Path provenance and route favorites

- [ ] Label previous and recalculated geometry as Walk/Run, Cycle/E-bike or Drive from routing provenance. Test a walking path used at cycling speed, mixed-mode routes and repeated switching while preserving names, waits, movement settings and instructions.
- [ ] Keep restoration without additional directions requests. Remove the duplicate outer action and retain contextual restore/use actions in the path editor.
- [ ] Verify planner saving creates one Library favorite containing the complete trip from its start, with modes, target speeds, stops and applicable settings. Check relaunch and backup round-trip.

## 13. Direction-step jumps

- [ ] Tap eligible steps to choose lead time and review the actual instruction and position. Use an explicit timed action, and require confirmation before writing a location.
- [ ] Cover forward and backward jumps, progress, instruction, movement section, timing, visited/pending stops and waits. Reject stale or invalid references.
- [ ] Keep along-route jumping for imported/drawn routes without real turn instructions. Check Directions at large text sizes.

## 14. Pin naming and favorites

- [ ] Verify Start and Teleport never prompt for naming. The single star toggles a saved named identity immediately, otherwise opens a naming sheet with “Add to Favorites” and Save/Cancel. Save with Favorites off still saves to Library. Cancel changes no data or movement.
- [ ] Check duplicate handling for the same saved pin and distinct treatment for nearby or same-named places. Check light/dark star state, accessible switch, no “Remove name,” and continued rename access in Library.
- [ ] Save from recent/search at fixed selected coordinates, without search or repositioning inside the save sheet. Keep placement/search in Add a pin. Verify Show pin, Plan route and Save pin individually, including no teleport on saving.

## 15. Branding and maintainability

- [ ] Inventory Locus, relevant Shift, misspellings and obsolete owners across source, resources, generated projects, build products, tests, workflows, scripts, metadata, docs and visible text. Classify current, developer-facing, compatibility, vendor/legal and historical matches.
- [ ] Update appropriate names, including app, Live Activity, Swift package, test suites and theme. Update project.yml, generated Xcode project, workflows, generator, Rust integration and packaging verification. Correct Brand/product.json and check drift without publishing.
- [ ] Verify build/install IDs, groups, signing relationships, Keychain and preference keys, links, backup formats, widget identities, schemas and notices. Document deliberate exceptions and any tested migration.
- [ ] Review concrete duplicate work, view complexity, ownership, observation, stale async work, allocations and disk writes. Check indirect callers, cancellation, errors and isolation. Measure performance and reserve phone battery claims for phone evidence.

## 16. Built-in development tunnel

- [ ] Verify real capability/provisioning/signing for both app and packet-tunnel extension on the intended phone. Confirm configuration ownership, first-use consent, status, cancellation, useful errors, reconnect and conflict handling.
- [ ] Verify the intended traffic scope, ordinary internet and DNS, repeat operation and external LocalDevVPN fallback. Pin and credit any reused vendor code. Confirm pairing and an actual acknowledged developer command on the intended iOS version.
- [ ] Run signed hardware scenarios for Wi-Fi, cellular, transitions, lock, background, force-quit, reboot, reconnect, canceled consent, failed configuration, repeated starts/stops, memory and energy. Keep process-level movement execution and VPN verification independent.
- [ ] Investigate the observed one-time SRP failure and retry cleanup using redacted evidence. Record an exact platform or signing blocker and smallest next step if applicable.

## 17. Final validation, handoff and IPA

- [ ] Run focused regressions as sections change. Finish with portable, production app/extension and native UI validation on the exact candidate SHA. Record changed expectations, failure details and runner versus app attribution. Preserve the assertions and production paths needed to exercise the change.
- [ ] Capture simulator evidence for Smallest, Standard and accessibility sizes, light/dark, Solid/Glass, accessibility overrides and keyboard visible. Compare against the described screenshots and against the originals when available.
- [ ] Track signed-device pairing, 200 mph movement, map responsiveness, session retention, Live Activity behavior, cellular recovery, tunnel, energy and limits separately from simulator. Provide exact short user steps when hardware access is required.
- [ ] Update [project status](../PROJECT_STATUS.md), [current work](CURRENT-WORK.md) and [change ledger](CHANGE-LEDGER.md) with objective, source, results, limitations, compatibility exceptions and next action. Use the authorized remote Mac workflow and existing cost limits.
- [ ] Verify the candidate IPA through the documented authorized delivery path, including source and build identity, archive and binary contents, and authenticated pickup where used. Delete temporary encrypted pickup artifact after receipt verification. Preserve the previous IPA until the replacement is verified. Record package identity, performance tradeoffs and exact remaining phone checks.

## Verification records

| Test evidence | Record on the exact tested source |
| --- | --- |
| Portable and focused regression | Command, configuration, totals, changed expectations, assertions and failures. Include Swift, Python and Rust where relevant. |
| Native production | Mac workflow run and toolchain, App/Live Activity/optional tunnel target compilation and actual integration checks. |
| Native simulator and visual | Run and case IDs, simulator device/OS, assertions, fixture scope, screen captures or recordings, hierarchy evidence, any startup/infra failure. |
| Signed physical iPhone | Model and iOS, install method and entitlements, tunnel/network conditions, exact sequence, command acknowledgements, timing and external app observations. |
| Performance and energy | Equivalent initial/repeat runs, sample count, visual timing, CPU and memory, app work vs provider time, physical-device power traces where possible. |
| Package and pickup | Workflow/head, build numbers, app/extension identity, IPA digest and byte size, expected embedded components, verification of pickup and cleanup. |

Use [VERIFICATION.md](VERIFICATION.md), [UI-POLISH.md](UI-POLISH.md), [ENERGY-REVIEW.md](ENERGY-REVIEW.md) and [BUILT-IN-TUNNEL.md](BUILT-IN-TUNNEL.md) for repo-specific procedures and prior evidence.
