# Development tunnel handoff

Source `72c1d0186f6ec644b52a90b146ce5a14057b3b24` compiled the opt-in iPhone app, Live Activity and packet-tunnel extension in Release with Xcode 27.2. On iPhone 17 / iOS 26.2, both the Settings navigation and held-session recovery UI methods passed. The device build was unsigned. Installation, consent and an execution receipt from a physically signed extension remain open. [Native results](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47300075527).

The Settings page names the configured provider, LocalDevVPN. It samples the VPN
interface addresses on entry, after returning to Elsepin, and after an endpoint
edit. A matching address can come from another VPN. OS app discovery selects Open
or Get, and that action hands off to LocalDevVPN or the App Store. The existing setup
check and acknowledged commands supply the developer-connection evidence.

| Concern | Current owner | Future Elsepin-owned provider |
| --- | --- | --- |
| VPN configuration | LocalDevVPN manages its iOS configuration. Elsepin opens the app via its existing URL. | An app-side manager would own an explicitly installed configuration for the Elsepin provider bundle. Track missing, loading, ready and denied configurations separately. |
| Provider status | `LocalDevVPN` supplies app discovery and a best-effort matching-address observation. | Use the owned configuration’s system status for connecting, connected, reasserting, disconnecting and disconnected. Show unknown or unavailable when the system state cannot be read. |
| Device endpoint and verification | `TunnelConfig` retains the address under `locus.targetDeviceIP`. `SetupConnectionModel`, `LocationEngine` and `SpoofSession` own verification and recovery. | Keep the provider’s system status distinct from the developer service check. Invalidate old verification when changing the provider or configuration. Preserve existing Stop and uncertain-clear behavior. |

The opt-in project `project.tunnel-check.yml` adds an iOS Packet Tunnel extension and
a signing check under Settings → Connection → Development tunnel. The standard
project continues to use LocalDevVPN. The check seeks system consent and requests a
fresh execution receipt from the extension. The provider ends startup before
configuring routes or DNS. Its nonce must match the current attempt. A matching
receipt verifies that iOS actually launched the signed provider and its shared app
group works. The system VPN switch is expected to return to Off.
The app removes its test configuration after the check. A separate removal action
recovers an interrupted attempt and matches only Elsepin’s marked test configuration.

For signed-device verification, generate the opt-in project with
`xcodegen generate --spec project.tunnel-check.yml`. Sign Elsepin and its embedded
extensions using the intended signing method. Disconnect other VPNs, end the current
Elsepin session, open the Development tunnel settings and tap **Check provider
signing**. Approve the VPN prompt and record the displayed outcome. Repeat with
consent denied and after cancelling. Confirm ordinary connectivity and check that
the temporary configuration disappears from iOS Settings. The current probe has
no data transport. A successful paired command with LocalDevVPN disconnected is
still required for the requested replacement. Apple documents tunneling to a remote
network and does not document a compatibility guarantee for local reflection. FlareStore's published
capability table is preliminary evidence only. The [transport and signing record](BUILD108-TRANSPORT-SIGNING.md)
links Apple’s guidance and documents the local checks for real signatures and profiles.

Before accepting an in-app provider, verify the actual signed containing app and provider
extension separately on a Mac. Check their profile authorizations, application IDs,
expiration and signed claims. Confirm the provider extension point. On the target iPhone,
verify installation and VPN configuration consent, denial and retry, start and stop,
foreground and network transitions, and successful service checks against the supported
endpoint. Confirm that a provider failure leaves recovery and Stop visible, and that
the external LocalDevVPN path remains available while evaluating the new transport.

For this Settings change, verify the navigation and one action per screen on the
simulator. On an iPhone, test Get with LocalDevVPN absent, Open with it present, and
return after changing its state. Verify the address observation never stands in for a
successful setup check. Check the advanced editor’s active-session guard and ensure
the connection help action remains reachable when the last location is unverified.
