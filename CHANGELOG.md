<!--
  .github/scripts/generate_release_notes.py automatically reads the matching
  `## [vX.Y.Z-...]` section below when publishing a GitHub release.
  If a tag has no matching section, it falls back to generic file-category notes.
-->

# Changelog

## [v0.2.4-pre-alpha]
- **Classic Flashlight & Hurricane Lantern Overhaul**: Rebuilt all 5 lighting tools (Normal, Heavy-Duty Battery, Hand-Crank Dynamo, UV Blacklight, and Hurricane Kerosene Lantern) with realistic classic silhouettes, recessed reflectors/bulbs, flush floor placement, and a live animated flickering kerosene flame inside the lantern.
- **Mobile Performance & Shadow Optimizations**: Enabled structural occlusion culling, chunked static mesh batching, parked-car distance culling, idle container gating, and Dual Paraboloid lantern shadows, cutting gameplay shadow casters by ~66% and draw calls by ~48% while preventing lantern self-shadows and keeping dynamic teammate flashlight shadows intact.
- **Kerosene Lantern Depth & Polish**: Added two-phase placement preview (hold to quick-place or tap/click to confirm), split Held vs. Placed Sanity Ward tiers, Pontianak bait curiosity around placed lanterns, Safe-Haven downed/revive support, and immediate mobile icon sync on placement.
- **Refined Controls & Mobile UI**: Bound PC flashlight secondary actions to Right-Click (with `[C]`/`[R]` fallback), unified mobile onto Tap/Hold `LIGHT` with free thumb-aiming while holding, decluttered the mobile main menu with borderless typography, and slimmed down export packages by excluding dev files.
- **Real CC0 Ambience & Footstep Recordings**: Replaced noisy synthetic wind/starter loops with real outdoor night, indoor room tone, wood creak, and 5-surface footstep recordings rebalanced for mobile and PC.

## [v0.2.3-pre-alpha]
- **4 Distinct Flashlight Roles**: Each lighting tool now has its own behavior and secondary ability (including battery refills, hand-crank stabilization, placeable lantern light, and UV scanning/pulses) with updated HUD and mobile controls.
- **Horror Audio Overhaul**: Added a 6-bus audio mix, 4-zone dynamic ambient soundscapes (outdoor, indoor, cellar, attic), 5 surface-specific footstep types (tile, wood, concrete, gravel, grass), spatial horror one-shots, dynamic hiding and cellar audio effects, and distinct enemy audio cues, rebalanced for clarity on phone speakers and PC alike.
- **Seamless Android Updates**: Android APKs are now signed with a permanent release key. *(Note: uninstall any older pre-v0.2.3 debug APK once before installing this build; all future updates will install in place.)*
- **Mobile UI Polish**: Scaled the in-game update prompt modal and action buttons for comfortable readability and touch targets on mobile screens.
- **Under-the-Hood Refactoring & Stability**: Split core player and menu systems into cleaner modular scripts and expanded automated CI verification.

## [v0.2.2-pre-alpha]
- **Hiding & Exploration Updates**: Added manual wardrobes with interactive drawers, 2-stage under-bed hiding, and an attic layout overhaul.
- **Physics & Stealth Tuning**: Improved item drop physics and reduced crouched drop noise for quieter play.
- **Voice Chat Upgrades**: Improved microphone capture reliability and added automated voice, LAN, and online WebRTC verification checks.
- **Enemy Pathfinding & Pacing**: Upgraded indoor enemy navigation, spawn placement, and encounter pacing.
- **PC Launcher Polish**: Refined the launcher into a matte-black interface with hover tooltips and a persisted close-on-launch option.
- **Automated CI/CD & Stability**: Added GitHub Actions verification workflows and resolved a temporary builder exit leak.

## [v0.2.1-pre-alpha]
- **Display & VSync Persistence**: Saved desktop display mode and VSync settings across game sessions and shared video config with the PC launcher.
- **Launcher Update Flow**: Improved SHA-256 verified update checks and cleaned up launcher metadata and GitHub update links.
