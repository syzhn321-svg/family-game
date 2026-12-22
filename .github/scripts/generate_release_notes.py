#!/usr/bin/env python3
"""Generate generic, spoiler-free Markdown release notes for Family.

Categorizes changed file paths since the previous v* tag so raw commit
messages (which may mention spoilers) are never exposed publicly.
"""

import argparse
import os
import re
import subprocess
import sys
from typing import List, Tuple

CATEGORIES: List[Tuple[str, str, Tuple[str, ...]]] = [
    (
        "Gameplay & Survival Interactions",
        "Updates to player movement, item handling, lighting tools, and world interactions.",
        (
            "scripts/player.gd",
            "scripts/player/",
            "scripts/flashlight_profiles.gd",
            "scripts/battery_pickup.gd",
            "scripts/placed_lantern.gd",
            "scripts/hiding_spot.gd",
            "scripts/dropped_item_physics.gd",
            "scripts/world_item_pickup.gd",
            "scripts/flashlight_pickup.gd",
            "scripts/item_models.gd",
            "scripts/searchable_container.gd",
            "scripts/sanity_pills_pickup.gd",
            "scripts/sketchy_battery_icon.gd",
            "scenes/player.tscn",
        ),
    ),
    (
        "Environment & World Polish",
        "Visual, layout, texture, and interactive fixture improvements across the map.",
        (
            "scripts/house_environment.gd",
            "scripts/house_interior_furnishings.gd",
            "scripts/house_decorations.gd",
            "scripts/house_door.gd",
            "scripts/attic_door.gd",
            "scripts/cellar_door.gd",
            "scripts/compound_gate.gd",
            "scripts/stone_well.gd",
            "scripts/tunnel_hatch.gd",
            "scenes/home.tscn",
            "scenes/house_furniture.tscn",
            "scenes/main.tscn",
            "scenes/door.tscn",
            "scenes/window.tscn",
            "assets/textures/house/",
        ),
    ),
    (
        "Audio & Atmosphere",
        "Expanded ambient soundscape, surface footsteps, spatial effects, and audio mix improvements.",
        (
            "assets/audio/",
            "default_bus_layout.tres",
            "scripts/audio_bank.gd",
            "scripts/horror_ambience_controller.gd",
            "scripts/player/player_audio.gd",
        ),
    ),
    (
        "Escape Objective Updates",
        "Refinements to escape progression, related interactions, and visual polish.",
        (
            "scripts/garage_car.gd",
        ),
    ),
    (
        "Enemy & Threat Tuning",
        "Adjustments to encounter behavior, pacing, and visual presentation.",
        (
            "scripts/pocong.gd",
            "scripts/pontianak.gd",
            "scripts/mindscape_realm.gd",
            "scenes/pocong.tscn",
            "scenes/pontianak.tscn",
        ),
    ),
    (
        "Intro Sequence Polish",
        "Timing, camera framing, and visual refinements for the opening sequence.",
        (
            "scripts/intro_cutscene.gd",
        ),
    ),
    (
        "Menu, Lobby & Customization",
        "Updates to menus, lobby presentation, character customization, and mobile UI layout.",
        (
            "scripts/main_menu.gd",
            "scripts/menu/",
            "scripts/lobby_stage_3d.gd",
            "scripts/retro_skeleton.gd",
            "scripts/mobile_controls.gd",
            "scripts/save_manager.gd",
            "scenes/main_menu.tscn",
            "scenes/mobile_controls.tscn",
        ),
    ),
    (
        "Multiplayer & Voice Chat",
        "Networking and voice communication stability updates.",
        (
            "scripts/network_manager.gd",
            "scripts/voip_transmitter.gd",
            "scripts/webrtc_signaling.gd",
            "addons/twovoip/",
            "addons/webrtc_native/",
        ),
    ),
    (
        "Match Flow & Stability",
        "General match setup, synchronization, and stability improvements.",
        (
            "scripts/main.gd",
        ),
    ),
    (
        "PC Launcher Updates",
        "Updates and fixes for the standalone Windows launcher.",
        (
            "launcher/",
        ),
    ),
]


def _run_git(repo_dir: str, args: List[str]) -> str:
    res = subprocess.run(
        ["git"] + args,
        cwd=repo_dir,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    if res.returncode != 0:
        return ""
    return res.stdout


def _find_previous_tag(repo_dir: str, current_tag: str) -> str:
    out = _run_git(repo_dir, ["tag", "--list", "v*", "--sort=-creatordate"])
    for raw in out.splitlines():
        tag = raw.strip()
        if tag and tag != current_tag:
            return tag
    return ""


def _get_changed_files(repo_dir: str, prev_tag: str) -> List[str]:
    if prev_tag:
        out = _run_git(repo_dir, ["diff", "--name-only", f"{prev_tag}..HEAD"])
    else:
        out = _run_git(repo_dir, ["log", "-n", "10", "--name-only", "--pretty=format:"])

    seen = set()
    files: List[str] = []
    for raw in out.splitlines():
        norm = raw.strip().replace("\\", "/")
        if norm and norm not in seen:
            seen.add(norm)
            files.append(norm)
    return files


def _matches_pattern(path: str, pattern: str) -> bool:
    if pattern.endswith("/"):
        return path.startswith(pattern)
    return path == pattern


def _extract_changelog_section(repo_dir: str, tag: str) -> str:
    changelog_path = os.path.join(repo_dir, "CHANGELOG.md")
    if not os.path.isfile(changelog_path):
        return ""

    norm_tag = tag.strip().lstrip("vV").lower()
    if not norm_tag:
        return ""

    heading_re = re.compile(r"^##\s+\[?v?([^\]\s]+)\]?(?:\s|$)", re.IGNORECASE)
    any_h2_re = re.compile(r"^##\s+")

    with open(changelog_path, "r", encoding="utf-8", errors="replace") as fh:
        lines = fh.read().splitlines()

    capturing = False
    collected: List[str] = []
    for line in lines:
        if not capturing:
            m = heading_re.match(line.strip())
            if m and m.group(1).lower() == norm_tag:
                capturing = True
        else:
            if any_h2_re.match(line.strip()):
                break
            collected.append(line)

    while collected and not collected[0].strip():
        collected.pop(0)
    while collected and not collected[-1].strip():
        collected.pop()

    return "\n".join(collected)


def _build_notes(tag: str, changed_files: List[str], custom_section: str = "") -> str:
    lines: List[str] = []
    tag_lower = tag.lower()
    if any(k in tag_lower for k in ("alpha", "dev")):
        lines.extend([
            "> [!NOTE]",
            "> **Early Development Pre-Alpha**: There is still no full story or game progression implemented yet. This build focuses on core multiplayer systems where players can explore together and encounter early enemy tests.",
            "",
        ])

    lines.append(f"### What's New in {tag}")
    if custom_section:
        lines.append(custom_section)
    else:
        bullets: List[str] = []
        for title, summary, patterns in CATEGORIES:
            if any(_matches_pattern(f, p) for f in changed_files for p in patterns):
                bullets.append(f"- **{title}**: {summary}")

        if not bullets:
            bullets.append(
                "- **Build & Packaging Updates**: Maintenance updates to project configuration and release packaging."
            )
        lines.extend(bullets)
    lines.extend([
        "",
        "### Windows Installation",
        f"- **Launcher (`FamilyLauncher.exe`)**: Download and run `FamilyLauncher.exe` to automatically download **`Family-Windows-{tag}.zip`** and keep future game updates synced.",
        f"- **Direct Zip**: Download **`Family-Windows-{tag}.zip`**, extract all files (`Family.exe` and both `.dll` files) into a folder, and run **`Family.exe`**.",
        "",
        "### Android Installation",
        f"1. Download **`family-{tag}.apk`** below.",
        "2. Open and install on your Android device (allow *Install from Unknown Sources* if prompted).",
        "3. Join friends across PC and Android using room codes or LAN discovery.",
        "",
    ])
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate spoiler-free release notes.")
    parser.add_argument("--tag", required=True, help="Release tag name (e.g. v0.2.2-pre-alpha)")
    parser.add_argument("--out", required=True, help="Output Markdown file path")
    parser.add_argument("--repo-dir", default=".", help="Repository root directory")
    args = parser.parse_args()

    repo_dir = os.path.abspath(args.repo_dir)
    prev_tag = _find_previous_tag(repo_dir, args.tag)
    changed_files = _get_changed_files(repo_dir, prev_tag)
    custom_section = _extract_changelog_section(repo_dir, args.tag)
    notes = _build_notes(args.tag, changed_files, custom_section)

    out_dir = os.path.dirname(os.path.abspath(args.out))
    if out_dir and not os.path.exists(out_dir):
        os.makedirs(out_dir, exist_ok=True)

    with open(args.out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(notes)

    if custom_section:
        print(f"Generated {args.out} for {args.tag} from CHANGELOG.md.")
    else:
        print(f"::warning::No matching section for {args.tag} found in CHANGELOG.md; falling back to generic file-category notes.")
        ref_info = f"since {prev_tag}" if prev_tag else "from recent commits"
        print(f"Generated {args.out} for {args.tag} ({len(changed_files)} changed file(s) {ref_info}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
