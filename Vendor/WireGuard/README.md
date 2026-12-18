WireGuardKit from https://github.com/WireGuard/wireguard-apple at 2fec12a6e1f6e3460b6ee483aa00ad29cddadab1 (MIT, see COPYING).

Changes: `TunnelConfiguration+WgQuickConfig.swift` and `String+ArrayConversion.swift` are copied in from
`Sources/Shared/Model`; `WireGuardKitGo/go.mod` uses a current wireguard-go. `WireGuardKitC.h` includes
`sys/types.h`, which newer SDKs require.
`WireGuardAdapter.swift` uses the interface macOS made for its own connection (`InterfaceClaims`), not the first one open
in the process. The engine's logger points to an object of its own, not to the adapter. `WireGuardKitGo/api-apple.go` guards its
list of connections and its logger with locks, removes only a connection's own logger (`wgRemoveLogger`), and closes a device
that could not start instead of its descriptor.
