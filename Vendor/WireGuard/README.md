WireGuardKit from https://github.com/WireGuard/wireguard-apple at 2fec12a6e1f6e3460b6ee483aa00ad29cddadab1 (MIT, see COPYING).

Changes: `TunnelConfiguration+WgQuickConfig.swift` and `String+ArrayConversion.swift` are copied in from
`Sources/Shared/Model`; `WireGuardKitGo/go.mod` uses a current wireguard-go. `WireGuardKitC.h` includes
`sys/types.h`, which newer SDKs require.
`WireGuardAdapter.swift` uses the interface macOS made for its own connection (`InterfaceClaims`), not the first one open
in the process. `WireGuardKitGo/api-apple.go` guards its list of connections with a lock.
