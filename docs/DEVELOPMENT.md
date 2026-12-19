# Development

## Build

You need Xcode, a paid Apple Developer account (for the VPN permission), and:

```bash
brew install go xcodegen
```

Create `Config/Local.xcconfig` with your team and your own bundle ID:

```
DEVELOPMENT_TEAM = ABCDE12345
VNP_BUNDLE_ID = com.example.vnp
VNP_UPDATE_REPOSITORY = your-name/your-repo
```

Leave `VNP_UPDATE_REPOSITORY` out to build without updates.

| Command | What it does |
| --- | --- |
| `scripts/build.sh --install` | Builds VNP and copies it to Applications. Xcode registers your Mac with your developer account. |
| `scripts/build.sh --test` | Runs the tests. |
| `scripts/build.sh --release` | Makes `build/VNP.zip`, signed and notarized, for any Mac. |

## How it works

VNP uses the VPN support built into macOS (Network Extension) and WireGuard's own engine.

- macOS manages routes, DNS and auto-connect, so the VPN also works while VNP is closed.
- Configs contain private keys, so VNP's system extension keeps them in its own folder, readable by the system only.
- While a server that carries all traffic is on, macOS keeps other traffic from going around it. Name lookups are blocked
  too, so VNP looks the server up before connecting and remembers its last address. If the address changes while the server is
  on, turning it off and on finds the new one.
- `PreUp`, `PostUp`, `PreDown` and `PostDown` scripts are never run.
- A config opened with VNP from Finder is added only after a question. One chosen in VNP itself is added at once.
- AmneziaWG configs are not supported.

## Updates

A minute after it opens, then every hour, and whenever auto-update is turned on, VNP asks GitHub for the latest release of
`VNP_UPDATE_REPOSITORY`. If it is newer, VNP downloads `VNP.zip`, unpacks it within limits of size and time and checks that the app is signed by the same team's
Developer ID, notarized by Apple and has the promised version. Anything else is ignored. VNP then waits until nothing is
connecting and its window is closed or has not been touched for five minutes, checks the download again, swaps itself in
place, reopens without a window and makes sure that the new copy runs. To ship an update, publish a release with a tag such as `v0.5.0` and attach the
`VNP.zip` from `scripts/build.sh --release`.

## Third-party work

- `Vendor/WireGuard`: [wireguard-apple](https://github.com/WireGuard/wireguard-apple), MIT
- `Sources/VNP/FooterIcons.swift`: icons from [Lucide](https://lucide.dev), ISC, license in `Sources/VNP/Lucide-LICENSE.txt`
