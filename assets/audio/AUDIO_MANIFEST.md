# Family Audio Manifest & Drop-In Replacement Guide

All game audio is loaded via `scripts/audio_bank.gd` (`AudioBank.load_sound(base_name, loop)`).

## How to Replace Any Sound (Zero Code Changes)
Drop a replacement file in `res://assets/audio/` using the exact **Base Name** below.
`AudioBank` automatically picks the highest-priority format present:
1. `.ogg` (recommended for loops & long SFX — smallest APK footprint)
2. `.mp3`
3. `.wav` (starter synthesized banks — best for very short mono clicks/footsteps)

If you keep the old `.wav` while adding a `.ogg` with the same base name, the `.ogg` takes priority automatically. Remove the unused `.wav` afterward to save APK size.

## Audio Buses (`default_bus_layout.tres`)
- `Ambience` — crossfading zone loops & spatial house/night one-shots (dynamic cellar reverb + hiding low-pass)
- `SFX` — player footsteps, clicks, cranking, crouch, hiding heartbeat, scream (dynamic cellar reverb + hiding low-pass)
- `Enemies` — Pontianak, Pocong, dread loop, breach stingers (dynamic hiding low-pass)
- `Voice` — proximity VoIP (clean, zero FX)
- `Music` — reserved for music / UI toggle

## Sound Bank Inventory

### Zone Ambience Loops (loop = `true`, bus = `Ambience`)
| Base Name | Zone | Starter File |
| :--- | :--- | :--- |
| `ambience_outdoor_night` | Yard, driveway, road | `ambience_outdoor_night.wav` (6.0s) |
| `ambience_indoor_house` | Ground-floor rooms | `ambience_indoor_house.wav` (6.0s) |
| `ambience_cellar_tunnel` | Basement cellar & underground tunnel | `ambience_cellar_tunnel.wav` (6.0s) |
| `ambience_attic` | House attic | `ambience_attic.wav` (6.0s) |

### Spatial Ambient One-Shots (loop = `false`, bus = `Ambience`)
| Base Name | Trigger Zone | Starter File |
| :--- | :--- | :--- |
| `sfx_amb_wood_creak` | `indoor`, `attic` | `sfx_amb_wood_creak.wav` (1.25s) |
| `sfx_amb_water_drip` | `cellar` | `sfx_amb_water_drip.wav` (0.75s) |
| `sfx_amb_night_animal` | `outdoor` | `sfx_amb_night_animal.wav` (1.35s) |

### Surface Footsteps (loop = `false`, bus = `SFX`)
| Base Names | Surface / Area | Starter Files |
| :--- | :--- | :--- |
| `sfx_footstep_tile_1`, `sfx_footstep_tile_2` | Ground-floor heritage tiles | `.wav` (0.16s each) |
| `sfx_footstep_wood_1`, `sfx_footstep_wood_2` | Attic, attic stairs, raised animal barn | `.wav` (existing) |
| `sfx_footstep_concrete_1`, `sfx_footstep_concrete_2` | Cellar, tunnel, garage, back shack | `.wav` (0.18s each) |
| `sfx_footstep_grass_1`, `sfx_footstep_grass_2` | Compound yard grass | `.wav` (0.20s each) |
| `sfx_footstep_gravel_1`, `sfx_footstep_gravel_2` | Driveway & main road | `.wav` (0.20s each) |

### Player Interactions (loop = `false`, bus = `SFX`)
| Base Name | Trigger | Starter File |
| :--- | :--- | :--- |
| `sfx_click_switch` | Flashlight / slot toggle | `sfx_click_switch.wav` (existing) |
| `sfx_crouch` | Crouch / stand rustle | `sfx_crouch.wav` (existing) |
| `sfx_crank_tick` | Crank flashlight ratchet | `sfx_crank_tick.wav` (existing) |

### Ghost Audio & Stingers (bus = `Enemies`)
| Base Name | Loop | Owner / Purpose |
| :--- | :---: | :--- |
| `sfx_pontianak_hum` | `true` | Pontianak roaming hum (existing) |
| `sfx_pontianak_chase` | `true` | Pontianak chase shriek (existing) |
| `sfx_pocong_lurk` | `true` | Pocong lurk shroud rustle & hollow exhale |
| `sfx_pocong_stare` | `true` | Pocong gaze-lock / chase sub-throb & rattle |
| `sfx_pocong_hop` | `false` | Pocong heavy bound-body hop thud |
| `sfx_pocong_jumpscare` | `false` | Pocong jumpscare sting (existing) |
| `sfx_stinger_breach` | `false` | Pontianak house breach / wardrobe rip stinger |
