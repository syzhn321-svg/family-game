# Family Audio Manifest & Drop-In Replacement Guide

All game audio is loaded via `scripts/audio_bank.gd` (`AudioBank.load_sound(base_name, loop)`).

## How to Replace Any Sound (Zero Code Changes)
Drop a replacement file in `res://assets/audio/` using the exact **Base Name** below.
`AudioBank` automatically picks the highest-priority format present:
1. `.ogg` (recommended for loops & long SFX — smallest APK footprint)
2. `.mp3`
3. `.wav` (starter synthesized banks — best for very short mono clicks)

If you keep the old `.wav` while adding a `.ogg` with the same base name, the `.ogg` takes priority automatically. Remove the unused `.wav` afterward to save APK size.

## Audio Buses (`default_bus_layout.tres`)
- `Ambience` — crossfading zone loops & spatial house/night one-shots (dynamic cellar reverb + hiding low-pass)
- `SFX` — player footsteps, clicks, cranking, crouch, hiding heartbeat, scream (dynamic cellar reverb + hiding low-pass)
- `Enemies` — Pontianak, Pocong, dread loop, breach stingers (dynamic hiding low-pass)
- `Voice` — proximity VoIP (clean, zero FX)
- `Music` — reserved for music / UI toggle

## Sound Bank Inventory

### Zone Ambience Loops (loop = `true`, bus = `Ambience`)
| Base Name | Zone | File & Source |
| :--- | :--- | :--- |
| `ambience_outdoor_night` | Yard, driveway, road | `ambience_outdoor_night.mp3` (CC0 OpenGameArt: Crickets Ambient Noise) |
| `ambience_indoor_house` | Ground-floor rooms | `ambience_indoor_house.ogg` (CC0 OpenGameArt: Ambient Horror) |
| `ambience_cellar_tunnel` | Basement cellar & underground tunnel | `ambience_cellar_tunnel.wav` (quiet zero-wind stillness + distant drip) |
| `ambience_attic` | House attic | `ambience_attic.wav` (quiet zero-wind stillness + dry wood ticks) |

### Spatial Ambient One-Shots (loop = `false`, bus = `Ambience`)
| Base Name | Trigger Zone | File & Source |
| :--- | :--- | :--- |
| `sfx_amb_wood_creak` | `indoor`, `attic` | `sfx_amb_wood_creak.ogg` (CC0 OpenGameArt: Tree Creaking) |
| `sfx_amb_water_drip` | `cellar` | `sfx_amb_water_drip.wav` (synthesized echoing drop) |
| `sfx_amb_night_animal` | `outdoor` | `sfx_amb_night_animal.wav` (synthesized night call) |

### Surface Footsteps (loop = `false`, bus = `SFX`)
| Base Names | Surface / Area | Files & Source (All CC0) |
| :--- | :--- | :--- |
| `sfx_footstep_tile_1`, `sfx_footstep_tile_2` | Ground-floor heritage tiles | `.ogg` (CC0 OpenGameArt: `01/02-footstep.ogg`) |
| `sfx_footstep_wood_1`, `sfx_footstep_wood_2` | Attic, attic stairs, raised animal barn | `.ogg` (CC0 Kenney.nl RPG Audio: `footstep00/01.ogg`) |
| `sfx_footstep_concrete_1`, `sfx_footstep_concrete_2` | Cellar, tunnel, garage, back shack | `.ogg` (CC0 OpenGameArt: Fantozzi `StoneL1/R1.ogg`) |
| `sfx_footstep_grass_1`, `sfx_footstep_grass_2` | Compound yard grass | `.ogg` (CC0 Kenney.nl RPG Audio: `footstep08/09.ogg`) |
| `sfx_footstep_gravel_1`, `sfx_footstep_gravel_2` | Driveway & main road | `.ogg` (CC0 OpenGameArt: Fantozzi `SandL1/R1.ogg`) |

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

## CC0 Credits (Optional Attribution)
- Crickets Ambient Noise (Loopable) by *Wolfgang_* / Ted Kerr (CC0, OpenGameArt)
- Ambient Horror (CC0, OpenGameArt)
- Tree Creaking (CC0, OpenGameArt)
- Fantozzi's Footsteps (CC0, OpenGameArt)
- Footsteps (`01/02-footstep.ogg`, CC0, OpenGameArt)
- RPG Audio Pack by *Kenney.nl* (CC0)
