# NetPin

[中文](README.zh-CN.md)

NetPin is a lightweight macOS menu bar app that pins your current network country and live traffic speed to the top of the screen.

![NetPin menu bar status](assets/netpin-menubar.png)

![NetPin dropdown menu](assets/netpin-menu.png)

```text
United States · ↓8.4 ↑1.2
```

It is built for people who switch between Wi-Fi, VPNs, proxies, hotspots, or remote networks and want a quiet way to confirm where their traffic is exiting.

## Design

NetPin keeps the menu bar short on purpose:

```text
Country · ↓Download ↑Upload
```

The full IP address and city are not shown in the menu bar because long status items are often pushed out by macOS when the menu bar is crowded, especially on MacBooks with a notch.

Click the menu bar item to see:

- Public IP
- Country, region, and city
- ISP or organization
- Active network interface
- Last update time
- Live download and upload speed
- Location language switch

## Location Language

NetPin uses English for IP location by default.

You can switch the location language from the menu:

```text
Location Language
  English
  中文
```

In Chinese mode, the menu bar country changes from:

```text
United States · ↓8.4 ↑1.2
```

to:

```text
美国 · ↓8.4 ↑1.2
```

Country names are not maintained by a hard-coded translation table. NetPin prefers ISO region codes such as `US`, `CN`, and `JP`, then uses macOS `Locale` to display localized names. City and region stay in the details menu.

## States

```text
United States · ↓8.4 ↑1.2
Updating · ↓0 ↑0
Offline · ↓0 ↑0
Unknown · ↓8.4 ↑1.2
```

When IP or location lookup fails, NetPin still shows local traffic speed whenever possible. Speed is calculated from local network interface byte counters, not from a speed test server.

## Install

Install the latest release:

```bash
curl -fsSL https://raw.githubusercontent.com/BenGuanRan/NetPin/main/install.sh | bash
```

The installer places the app here by default and does not use `sudo`:

```text
~/Applications/NetPin.app
```

Uninstall:

```bash
curl -fsSL https://raw.githubusercontent.com/BenGuanRan/NetPin/main/install.sh | bash -s -- --uninstall
```

## Features

- Compact macOS menu bar status: country, download speed, upload speed
- Dropdown details for public IP, location, ISP, interface, and update time
- One-click IP copy
- Live traffic sampling every second
- IP and location refresh every 5 minutes
- Configurable location language, default English, optional Chinese
- Multiple public IP service fallbacks
- No API key required
- No Dock icon by default
- Optional launch at login
- One-command install script for open-source distribution

## From Source

Requirements:

- macOS 13 or later
- Xcode Command Line Tools or Xcode
- Swift 5.9 or later

Run locally:

```bash
git clone https://github.com/BenGuanRan/NetPin.git
cd NetPin
swift run NetPin
```

Build the `.app` bundle:

```bash
./scripts/build_app.sh
open dist/NetPin.app
```

The build script creates:

```text
dist/NetPin.app
dist/NetPin-macOS-<arch>.zip
```

## Release

1. Push the repository to GitHub.
2. Create a version tag:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

3. GitHub Actions builds the app archive and uploads it to the release.
4. Users can install with the one-line `curl` command.

## How It Works

NetPin is a native Swift/AppKit menu bar app.

- Menu bar presence is implemented with `NSStatusBar`
- The app runs as an accessory app with `LSUIElement`, so it does not show a Dock icon
- Public IP and location are fetched from public JSON endpoints with fallback
- Country names are localized with macOS `Locale` from ISO region codes
- Traffic speed is calculated from local network interface byte counters
- Launch at login uses `ServiceManagement` on supported macOS versions

## Notes

IP geolocation can be affected by VPNs, proxies, carrier NAT, and the public lookup service being used. The displayed speed is local machine traffic, not maximum available bandwidth.

Unsigned open-source builds may trigger macOS Gatekeeper warnings. For wider distribution, sign and notarize the release with an Apple Developer ID.
