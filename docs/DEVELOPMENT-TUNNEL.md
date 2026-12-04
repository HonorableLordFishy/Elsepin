# Development tunnel handoff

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

An Elsepin-managed provider is gated on a supported transport design and a legitimate
remote tunnel endpoint. Local packet reflection is outside Apple’s documented use.
The experiment adds no provider target or signing claims. FlareStore's published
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
