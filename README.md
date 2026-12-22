# Family

[![Release](https://img.shields.io/github/v/release/syzhn321-svg/family-game?include_prereleases&label=Release)](https://github.com/syzhn321-svg/family-game/releases)
[![CI](https://github.com/syzhn321-svg/family-game/actions/workflows/ci.yml/badge.svg)](https://github.com/syzhn321-svg/family-game/actions/workflows/ci.yml)
[![Godot 4.7](https://img.shields.io/badge/Godot-4.7.2%20Mobile-478cbf)](https://godotengine.org/)

A cross-platform co-op psychological survival horror game built with Godot 4.7, featuring PC & Android multiplayer, proximity voice chat, stealth-driven audio mechanics, and multi-tool exploration.

> [!NOTE]
> **Early Development Pre-Alpha**: There is still no full story campaign or final progression implemented yet. Current builds focus on core multiplayer systems, exploration, and early encounter tests. See [CHANGELOG.md](CHANGELOG.md) for per-version patch notes.

## Download & Play

Grab the newest build from [GitHub Releases](https://github.com/syzhn321-svg/family-game/releases).

### Windows
- **Launcher (Recommended):** Download and run `FamilyLauncher.exe` to automatically download the matching Windows build and keep future updates synced.
- **Direct Zip:** Download `Family-Windows-*.zip`, extract all files (`Family.exe` and both `.dll` files) into a folder, and run `Family.exe`.

### Android (`arm64-v8a`)
1. Download `family-*.apk` from [GitHub Releases](https://github.com/syzhn321-svg/family-game/releases).
2. Open and install on your Android device (allow *Install from Unknown Sources* if prompted).
3. Join friends on PC or Android using Room Codes or LAN discovery.

Release APKs are signed with a persistent release key so future versions update in place without clearing your saved settings.

## Core Features
- **Cross-Platform Co-op (PC & Android):** Room-code online matchmaking (WebRTC P2P) and automatic LAN discovery (ENet), plus character customization and dedicated mobile touch UI.
- **Proximity Voice Chat & Stealth Audio:** Real-time 3D voice chat powered by `twovoip` (Opus + RNNoise + AGC), built-in mic calibration, and adaptive noise detection for movement, voice, and dropped items.
- **Four Distinct Lighting Tools:** Battery Flashlight (boost burst + map battery packs), Hand-Crank Flashlight (manual recharge), Lantern (warm glow + placeable ward), and UV Flashlight (pulse + hidden clues).
- **Dynamic Horror Audio:** 6-bus mixer (`Master`, `Ambience`, `SFX`, `Enemies`, `Voice`, `Music`), 4-zone crossfading ambience, 5 surface-specific footstep types, spatial one-shots, dynamic hiding muffling and cellar reverb, and drop-in sound replacement via [assets/audio/AUDIO_MANIFEST.md](assets/audio/AUDIO_MANIFEST.md).
- **Hiding & Survival Exploration:** Manual wardrobes, under-bed hiding, searchable containers, and multi-route escape objectives.

## Architecture & Tech Stack
- **Engine:** Godot Engine 4.7.2 (GDScript, Mobile renderer)
- **Voice & Networking:** `twovoip` (Opus/RNNoise), `webrtc_native`, ENet LAN broadcast, and Node.js WebSocket signaling server ([family-server](https://github.com/syzhn321-svg/family-server))
- **Windows Launcher:** Standalone C# WinForms updater ([launcher/FamilyLauncher.cs](launcher/FamilyLauncher.cs))
- **Modular Layout:** `scripts/player/`, `scripts/menu/`, `scripts/audio_bank.gd`, `scripts/horror_ambience_controller.gd`, and `scripts/flashlight_profiles.gd`

## Building & Testing Locally
- **Godot Version:** Godot 4.7.2 (Mobile renderer)
- **Main Scene:** `res://scenes/main_menu.tscn`
- **Export Presets:** Configured in `export_presets.cfg` (Android `arm64-v8a` and Windows Desktop)

Run headless import and automated verification locally:

```powershell
$env:GODOT_MCP_RUNTIME = "0"
godot --headless --path . --import
godot --headless --path . --script res://tests/ci_verify.gd
```

Per-version release history lives in [CHANGELOG.md](CHANGELOG.md) and automatically populates GitHub Release notes when new version tags are pushed.
