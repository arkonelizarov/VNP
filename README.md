# VNP

A very, very light and very, very simple WireGuard client for the Mac. It does one simple thing: takes your config file
and keeps you connected.

- **Import** a `.conf` file
- **Auto-launch**: VNP opens when you log in
- **Auto-connect**: your VPN connects when VNP opens

That's all. One small window in the menu bar, and no other settings at all.

Requires macOS 14 or later on Apple silicon. Tested on macOS 27.

## Build

You need the Xcode Command Line Tools and the WireGuard tools from [Homebrew](https://brew.sh):

```bash
brew install wireguard-go wireguard-tools
scripts/build.sh --install
```

This puts `VNP.app` into `/Applications`. Run the tests with `scripts/test.sh`.

## How it works

VNP runs `wireguard-go` and `wg-quick`, which need root. On first use it asks for your password once and installs a
small helper into `/Library/PrivilegedHelperTools/local.vnp.client`, together with its own copies of the tools, and a
`sudo` rule that covers only that helper.

- The helper parses every config again and keeps known settings only. `PreUp`, `PostUp`, `PreDown` and `PostDown`
  scripts are never run.
- Any program running as your user can ask the helper to connect or disconnect a tunnel, but not to run its own code as root.
- Configs are stored in `~/Library/Application Support/VNP/Tunnels`, readable only by you. They contain private keys.
- AmneziaWG configs are not supported.

To remove the helper, disconnect and run `scripts/uninstall.sh`.

A version built on Apple's Network Extension, with no helper and no password, is in progress: see
`Sources/VNPTunnel` and `Sources/VNPCore/SystemTunnel.swift`. The app does not use it yet.

## License

MIT, see [LICENSE](LICENSE). Third-party code:

- `Vendor/WireGuard`: [wireguard-apple](https://github.com/WireGuard/wireguard-apple), MIT
- The logo uses letter outlines from [Oswald](https://github.com/google/fonts/tree/main/ofl/oswald), SIL Open Font License 1.1

WireGuard is a registered trademark of Jason A. Donenfeld. VNP is not affiliated with or endorsed by the WireGuard project.
