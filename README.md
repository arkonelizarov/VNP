# VNP

A very, very light and very, very simple WireGuard client for the Mac. It does one simple thing: takes your config file
and keeps you connected.

<img src="docs/screenshot.png" width="420" alt="The VNP window: connected to a server, with traffic, a list of two servers and the Auto-launch checkbox">

- **Import** a `.conf` file
- **Auto-launch**: VNP opens when you log in
- **Auto-connect**: your VPN connects when VNP opens

That's all. One small window in the menu bar, and no other settings at all.

Requires macOS 14 or later on Apple silicon. Tested on macOS 27.

## Install

1. Download `VNP.zip` from [Releases](https://github.com/arkonelizarov/VNP/releases/latest) and open it.
2. Move VNP to the Applications folder and open it there.
3. macOS asks you to allow VNP's network extension, once: System Settings → General → Login Items & Extensions →
   Network Extensions.
4. Click **Add** and choose your `.conf` file. macOS asks once more, to add a VPN.

## Build

You need Xcode, a paid Apple Developer account (for the VPN permission), and:

```bash
brew install go xcodegen
```

Create `Config/Local.xcconfig` with your team and your own bundle ID:

```
DEVELOPMENT_TEAM = ABCDE12345
VNP_BUNDLE_ID = com.example.vnp
```

Then run `scripts/build.sh --install`. Xcode signs the app and registers your Mac with your developer account. Run the
tests with `scripts/build.sh --test`. `scripts/build.sh --release` makes a notarized `VNP.zip` that runs on any Mac.

## How it works

VNP uses the VPN support built into macOS (Network Extension) and WireGuard's own engine. macOS asks once to allow the
VPN; no administrator password is needed.

- macOS manages routes, DNS and auto-connect, so the VPN also works while VNP is closed.
- Configs contain private keys, so VNP's system extension keeps them in its own folder, readable by the system only.
- `PreUp`, `PostUp`, `PreDown` and `PostDown` scripts are never run.
- AmneziaWG configs are not supported.

## License

MIT, see [LICENSE](LICENSE). Third-party code:

- `Vendor/WireGuard`: [wireguard-apple](https://github.com/WireGuard/wireguard-apple), MIT
- The logo uses letter outlines from [Merchant](https://www.behance.net/rajputrajesh) by Rajesh Rajput, free for personal and commercial use

WireGuard is a registered trademark of Jason A. Donenfeld. VNP is not affiliated with or endorsed by the WireGuard project.
