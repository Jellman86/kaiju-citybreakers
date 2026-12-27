#!/usr/bin/env python3
"""Scan src/**/*.luau for player-facing English strings missing from src/localization/*.csv.

Usage:
    python3 scripts/list-strings.py
    python3 scripts/list-strings.py --check   # exit 1 if any unmatched strings are found

What this script CANNOT detect reliably:
- Runtime case changes (string.upper / string.lower) applied far from where a string is defined.
- Sentences assembled across helper calls or loops (for example HudController's controls summary,
  multi-line results cards, or QueueController's player-name lists).
- Format strings whose template and arguments are separated across variables (such as tierAdds).
- Text stored inside Studio model/terrain files (src/world/*.rbxmx, *.rbxm) or baked into 3D textures.
- Dynamic strings built solely from server attributes whose values originate outside the scanned patterns.
"""

from __future__ import annotations

import argparse
import csv
import glob
import os
import re
import sys
from pathlib import Path

# Strings players never see (or that must never be translated).
IGNORED_EXACT: set[str] = {
    "",
    " ",
    "X",
    "⚙",
    "▲",
    "▼",
    "◀",
    "▶",
    "●",
    "■",
    "◆",
    "✚",
    "○",
    "▣",
    "⌂",
    "?",
    "--:--",
    "...",
    "KAIJU",
    "CITYBREAKERS",
    "Brontide",
    "Tecton",
    "Maelgrim",
    "BRONTIDE",
    "TECTON",
    "MAELGRIM",
    # Internal-only fields in EconomyContract / CityCoreContract never shown in UI:
    "T1 Base",
    "T2 Reinforced",
    "T3 Overcharged",
    "Grid Reactor Core",
    "Command Spire",
    "Aero-Naval Hangar",
    "Aegis Shield Pylon",
    "Pearl Light",
    "Heat Engine",
    "Lantern Dock",
    "Pressure Shield",
    # ActionPad internal labels on quiet=true menu pads (never drawn on screen):
    "left",
    "right",
    "choose",
    "back",
    "next",
    "swap",
    "close",
    # Raw key/gamepad symbols in Buttons.luau (must never be translated):
    "CLICK",
    "RIGHT CLICK",
    "CTRL",
    "SHIFT",
    "ENTER",
    "SPACE",
    "A",
    "B",
    "Y",
    "LB",
    "RB",
    "LT",
    "RT",
    "LS",
    "RS",
    "CROSS",
    "CIRCLE",
    "SQUARE",
    "TRIANGLE",
    "L1",
    "R1",
    "L2",
    "R2",
    "L3",
    "R3",
    "D-PAD UP",
    "D-PAD DOWN",
    "D-PAD LEFT",
    "D-PAD RIGHT",
    "LEFT STICK",
    "RIGHT STICK",
    "START",
    "SELECT",
    # Prototype-only feel lab zone labels (Config.World.LivingIsland = false):
    "TITAN PARK",
    "MOUNT BRONTIDE",
    "AZURE LAKE",
    # Internal BroodService / CombatService error codes:
    "invalid_character",
    "cooldown",
    # Format specifiers, instance names, and internal team/action IDs:
    "%.1f",
    "%02d",
    "%d:%02d",
    "%s*%b()$",
    "(%l)(%u)",
    "Defenders",
    "Kaiju",
    "Bird",
    "Mast",
    "Crate",
    "Chevron",
    "Floor",
    "Fuselage",
    "Rotor",
    "Warehouse",
    "Northwest Pass",
    "Coast Road",
    "Rivergate Highway",
    "Ember Trail",
    "Highfold Road",
    "Kelp Road",
    "Hot Water Road",
    "Wreckers' Way",
    "Cold Current Road",
    "Dusty Road",
    "Star Road",
    "Far Road",
    "Footprint Way",
}

IGNORED_PATHS: tuple[str, ...] = (
    "/Tests/",
    "src/client/ActionPad.luau",
    "src/client/Buttons.luau",
    "src/client/MarkerLayer.luau",
    "src/client/Controllers/FlockController.luau",
    "src/shared/StudioTestProtocol.luau",
    "src/shared/DestructibleContract.luau",
    "src/shared/ModularDestructibleContract.luau",
    "src/shared/LocalizedDamage.luau",
    "src/shared/TurretContract.luau",
    "src/shared/FactoryContract.luau",
    "src/shared/VehicleContract.luau",
    "src/shared/PlayerRole.luau",
    "src/shared/Config.luau",
    "src/server/Builders/DistrictDressingBuilder.luau",
)

# Regexes matching lines that define or assign player-facing text.
PLAYER_TEXT_LINE_RE = re.compile(
    r"""
    (?:\.Text\s*=)
    |(?:\.ActionText\s*=)
    |(?:\.ObjectText\s*=)
    |(?:\.PlaceholderText\s*=)
    |(?:SetText\s*\()
    |(?:SetLabel\s*\()
    |(?:_say\s*\()
    |(?:floatText\s*\()
    |(?:EndRoundEarly\s*\()
    |(?:makeToggle\s*\()
    |(?:UiKit\.KeyButton\s*\()
    |(?:sign\s*\()
    |(?:prompt\s*\()
    |(?:stand\s*\()
    |(?:\b(?:title|detail|short|text|summary|role|label|deepLabel|displayName|badge|foot|body|note|button|targetName|description|specialLabel|powerLabel|broodLabel)\s*=)
    """,
    re.VERBOSE,
)

# Files whose standalone string tables (arrays/dicts of strings) hold player-facing copy.
COPY_TABLE_FILES: set[str] = {
    "src/shared/GuideRules.luau",
    "src/shared/TutorialRules.luau",
    "src/shared/KaijuRoster.luau",
    "src/shared/MapRoster.luau",
    "src/shared/CityCoreContract.luau",
    "src/shared/EconomyContract.luau",
    "src/shared/UnitContract.luau",
    "src/shared/WeaponContract.luau",
    "src/shared/BroodContract.luau",
    "src/shared/SoloTuning.luau",
    "src/shared/TurretPlacementRules.luau",
    "src/shared/World/WorldPlan.luau",
    "src/client/Controllers/TitleController.luau",
    "src/client/Controllers/DownedController.luau",
    "src/client/Controllers/ChooserController.luau",
    "src/client/Controllers/CaptureMarkerController.luau",
    "src/client/Controllers/TurretStatusController.luau",
    "src/client/Controllers/VitalsController.luau",
    "src/client/Controllers/HealthPlateController.luau",
    "src/client/Controllers/AirstrikeController.luau",
    "src/client/Controllers/KaijuIntelController.luau",
    "src/client/Controllers/UnitShopController.luau",
    "src/client/Controllers/QueueController.luau",
    "src/client/Controllers/HudController.luau",
    "src/client/Controllers/BuildController.luau",
    "src/client/Controllers/EvacuationController.luau",
    "src/client/Controllers/EvolutionController.luau",
    "src/client/Controllers/BattleScreenController.luau",
    "src/client/Controllers/LobbyController.luau",
    "src/client/Controllers/PresenceController.luau",
    "src/client/Controllers/SpectateController.luau",
    "src/client/Controllers/TacticalMapController.luau",
    "src/client/Controllers/TutorialController.luau",
    "src/client/Controllers/GuideController.luau",
    "src/client/Controllers/TurretTierController.luau",
    "src/client/Controllers/SupplyDropController.luau",
    "src/client/Controllers/WeakSpotController.luau",
    "src/client/Controllers/CombatController.luau",
    "src/client/Controllers/JetpackController.luau",
    "src/client/Controllers/MobilityVehicleController.luau",
    "src/client/Controllers/TurretPilotController.luau",
    "src/client/Controllers/VehicleController.luau",
    "src/server/World/LobbyDeck.luau",
    "src/server/World/FactoryConsole.luau",
    "src/server/World/VehicleKit.luau",
    "src/server/World/WeakSpotRig.luau",
    "src/server/Services/TurretService.luau",
    "src/server/Services/TransportService.luau",
    "src/server/Services/RoundService.luau",
    "src/server/init.server.luau",
}

NON_COPY_LINE_RE = re.compile(
    r"""
    ^\s*--
    |\b(?:print|warn|error|assert|require|GetService|FindFirstChild|WaitForChild|GetAttribute|SetAttribute|GetAttributeChangedSignal|IsA|HasTag|AddTag|GetTagged|Instance\.new|FireServer|FireAllClients|FireClient|getOrCreateRemoteEvent|Sfx\.Play|Sfx\.Loop|Sfx\.Roar|PropPieces\.|PropKit\.|PanelState\.|ActionPad\.Open|MarkerLayer\.Hide|MarkerLayer\.Show\s*\(\s*"|RegisterTargetProvider|UnregisterTargetProvider)\b
    |\b(?:id|cityId|coreId|fallbackStructureId|lair|style|region|kind|archetype|move|action|abilityId|Name|Image|Texture|Font|CollisionGroup|RemoteName|Tag|Attribute|FolderName|IdPrefix|BodiesName|ShellName|ShopsName|ConsoleTag|ConsolePage|VoteAttribute|OrderAttribute|PlayerAttribute|EquippedAttribute|OwnedPrefix|PromptName|PadTag|ButtonTag|ScopeTag|ScreenTag|WatchRemote)\s*=
    |rbxassetid://
    |rbxasset://
    |^\s*export\s+type\b
    |^\s*type\s+\w+\s*=
    """,
    re.VERBOSE,
)

# Extract double-quoted or backtick strings on a line.
LITERAL_RE = re.compile(r'"((?:\\.|[^"\\])*)"|`((?:\\.|[^`\\])*)`')
PARAM_RE = re.compile(r"\{([^{}]+)\}")


def unescape_luau(raw: str) -> str:
    return raw.replace(r"\n", "\n").replace(r"\t", "\t").replace(r"\"", '"').replace(r"\\", "\\")


def source_to_regex(source: str) -> re.Pattern[str]:
    """Turn a Roblox LocalizationTable Source string into a full-string regex."""
    parts: list[str] = []
    pos = 0
    for match in PARAM_RE.finditer(source):
        parts.append(re.escape(source[pos : match.start()]))
        spec = match.group(1)
        if ":" in spec:
            _, fmt = spec.split(":", 1)
        else:
            fmt = ""
        if fmt == "int":
            parts.append(r"-?\d+")
        elif fmt in ("fixed", "num"):
            parts.append(r"-?[\d,.]+")
        else:
            parts.append(r".+?")
        pos = match.end()
    parts.append(re.escape(source[pos:]))
    return re.compile("^" + "".join(parts) + "$", re.DOTALL)


def load_sources(loc_dir: Path) -> tuple[set[str], list[re.Pattern[str]]]:
    exact: set[str] = set()
    patterns: list[re.Pattern[str]] = []
    if not loc_dir.exists():
        return exact, patterns
    for csv_path in sorted(loc_dir.glob("*.csv")):
        with csv_path.open("r", encoding="utf-8", newline="") as fh:
            reader = csv.DictReader(fh)
            for row in reader:
                src = row.get("Source")
                if not src:
                    continue
                exact.add(src)
                if "{" in src and "}" in src:
                    patterns.append(source_to_regex(src))
    return exact, patterns


def synth_interpolated(template: str) -> list[str]:
    """Replace Luau `{expr}` holes with plausible sample values to test against CSV patterns."""
    # Expand simple `if ... then "A" else "B"` ternaries inside `{...}` where possible.
    variants = [template]
    for match in PARAM_RE.finditer(template):
        expr = match.group(1)
        token = match.group(0)
        branches = re.findall(r'"([^"\\]*)"', expr)
        if "if " in expr and " then " in expr and " else " in expr and len(branches) >= 2:
            repls = branches[:2]
        elif re.search(
            r"\b(?:math\.|count|left|seconds|rem|cost|tier|nextTier|share|pct|points|pts|eVal|lVal|nextThresh|units|index|votes|standing|broken|free|short|ago|max|limit|ready|here|goal|cities|energy|Cost|Capacity|FirstSeconds|MaximumPlacedPerPlayer|GunGoal|DepotCost|Wait)\b|#",
            expr,
        ):
            repls = ["5"]
        elif "string.upper" in expr:
            repls = ["ARC POWER PLANT"]
        elif "Buttons.Name" in expr:
            repls = ["E"]
        elif "controls." in expr:
            repls = ["Press E"]
        else:
            repls = ["Brontide"]
        next_variants: list[str] = []
        for v in variants:
            for r in repls:
                next_variants.append(v.replace(token, r, 1))
        variants = next_variants[:8]
    return variants


def is_matched(candidate: str, is_backtick: bool, exact: set[str], patterns: list[re.Pattern[str]]) -> bool:
    if candidate in IGNORED_EXACT:
        return True
    if not is_backtick:
        if candidate in exact:
            return True
        if candidate.upper() in exact and candidate.isupper():
            return True
        return any(p.match(candidate) for p in patterns)
    # Backtick interpolated string: test synthesised sample expansions.
    samples = synth_interpolated(candidate)
    return all(
        (s in exact or any(p.match(s) for p in patterns))
        for s in samples
    )


def looks_like_player_text(s: str, is_backtick: bool) -> bool:
    if not s or s in IGNORED_EXACT:
        return False
    # Pure punctuation, numbers, or format codes.
    stripped = PARAM_RE.sub("", s) if is_backtick else s
    if not re.search(r"[A-Za-z]", stripped):
        return False
    # Skip internal snake_case / PascalCase identifiers with no spaces unless ALL CAPS word.
    if " " not in stripped and "\n" not in stripped:
        if "_" in stripped or "|" in stripped or "/" in stripped:
            return False
        if re.match(r"^[a-z]+[A-Z]", stripped):  # camelCase
            return False
        if re.match(r"^[A-Z][a-z]+[A-Z]", stripped):  # PascalCase identifier
            return False
        if re.match(r"^[a-z]+$", stripped) and len(stripped) <= 2:
            return False
    return True


def scan_file(path: Path, rel: str) -> list[tuple[int, str, bool]]:
    lines = path.read_text(encoding="utf-8").splitlines()
    in_copy_file = rel in COPY_TABLE_FILES
    results: list[tuple[int, str, bool]] = []

    for lineno, line in enumerate(lines, 1):
        if NON_COPY_LINE_RE.search(line):
            continue
        # Only inspect lines that either explicitly target UI/copy fields or live in copy-table files.
        is_explicit = bool(PLAYER_TEXT_LINE_RE.search(line))
        if not is_explicit and not in_copy_file:
            continue
        # Skip table keys like `MachineGun = ...` or comparisons `== "Active"`
        code = line.split("--", 1)[0]
        for match in LITERAL_RE.finditer(code):
            is_backtick = match.group(2) is not None
            raw = match.group(2) if is_backtick else match.group(1)
            text = unescape_luau(raw)
            # Ignore strings immediately used in comparisons (`== "..."`, `~= "..."`),
            # `GetAttribute("...")`, `FindFirstChild("...")`, first argument of SetLabel/EndRoundEarly, etc.
            before = code[: match.start()].rstrip()
            if before.endswith(("==", "~=", "GetAttribute(", "SetAttribute(", "FindFirstChild(", "WaitForChild(", "HasTag(", "AddTag(", "GetTagged(", "GetAttributeChangedSignal(", "Play(", "Loop(", "Roar(", "Open(", "Hide(", "Show(", "Get(", "GetMob(", "GetDefinition(", "GetEvolutionDef(", "HasEvolution(", "IsPerkActive(", "IsA(", "Place(", "PlaceLit(", "Clone(", "New(", "Name =", "SetLabel(", "EndRoundEarly(", "part(build,", "disc(build,")):
                continue
            # Skip `prompt(..., run)` 4th argument ("Tutorial", "Watch")
            if 'prompt(' in code and before.endswith(', "Tutorial",') or before.endswith(', "Watch",'):
                continue
            # Also skip single-word non-player literals on non-explicit lines (like state enums "Active", "Waiting", "Destroyed").
            if not is_explicit and " " not in text and "\n" not in text and not text.isupper():
                if not re.search(r"^\s*(?:\"|return\s+\"|\[.+\]\s*=\s*\")", code):
                    continue
                # Skip known state/role/branch single-word enum values
                if text in {
                    "Active", "Waiting", "Countdown", "Results", "Mobilization", "Siege",
                    "Kaiju", "Defenders", "Commander", "Human", "Spectator", "None",
                    "OnFoot", "Tank", "Mobility", "Turret", "Map", "Side", "City",
                    "Units", "Drive", "Gear", "Defend", "Strike", "Ready", "Inbound",
                    "Coming", "Dropped", "Spoiled", "Open", "Collected", "Crushed",
                    "Expired", "Intact", "Damaged", "Destroyed", "Collapsed", "Capturing",
                    "Beam", "Barrage", "Clap", "Quake", "Whirlpool", "Hitscan", "Rocket",
                    "Laser", "Blaster", "Longshot", "Launcher", "Designator", "Scout",
                    "Gunship", "SiegeTank", "MachineGun", "Minigun", "Cannon", "Touch",
                    "Keyboard", "Gamepad", "PlayStation", "Walk", "Roll", "Fly", "Press",
                    "Axis", "Stick", "Buggy", "Copter", "Recon", "ArcadeHeli", "ScoutBuggy",
                    "Juggernaut", "Industrial", "Downtown", "Harbour", "Fortress", "Reef",
                    "Foundry", "Town", "Outpost", "Sand", "Grass", "Wood", "Rock", "Peak",
                    "Lava", "Volcano", "Quarry", "QuarryFloor", "Cliff", "SeaBed", "Weed",
                    "Shelf", "Rift", "RiftWall", "island", "deep", "brontide", "tecton",
                    "maelgrim", "kaiju", "player", "city", "basic", "charge", "beam",
                    "barrage", "quake", "power", "brood", "smash", "special", "fire",
                    "aim", "weapon", "orders", "map", "settings", "repair", "place",
                    "cancel", "build", "jet", "up", "down", "go", "exit", "drive",
                    "missile", "buy", "upgrade", "order", "depot", "ride", "evacuate",
                    "returnTo", "repairCore", "pilotFire", "pilotAim", "pilotExit",
                    "humanFire", "guide", "beamAim", "beamStart", "beamEnd", "barrageEnd",
                    "barrageLift", "chargeImpact", "pulse", "boulder", "clap", "whirlpool",
                    "shoot", "manGun", "fight", "factory", "guns", "help", "scout", "army",
                    "ready", "evolve", "rest", "core", "leave", "walk", "buyTank", "Watch",
                    "Tutorial", "Scope", "Factory", "Computer", "Evolved", "Shop", "Play",
                    "Menu", "Goal", "Site", "Core", "Supplies", "Panel", "Card", "Bar",
                    "Tray", "Holder", "Side", "Canvas", "Ring", "Key", "Title", "Detail",
                    "Body", "Footer", "Notice", "Status", "Message", "Words", "Range",
                    "Arrow", "Text", "Points", "Reason", "Picture", "Close", "Next", "Back",
                    "Stack", "Interact", "Buttons", "Controls", "Minimap", "TacticalMap",
                    "UnitShop", "UnitOrders", "GuideCard", "StrikeMeter", "AbilityBar",
                    "TopBar", "Timer", "Label", "StagePill", "CoreGauge", "KaijuGauge",
                    "ResultsCard", "PlayAgain", "ReturnCity", "NextView", "StopWatching",
                    "Change", "Leave", "Shade", "Screen", "Small", "Big", "Cap", "Solid",
                    "Attack", "Cooldown", "DPad", "BioEnergyBar", "EvolutionPicker",
                    "CardTitle", "CardDesc", "EvacuationPanel", "RepairCoreButton",
                    "SettingsButton", "SettingsDrawer", "ControlsSummary", "AimReticle",
                    "HitMarker", "WeakSpotReticle", "GuideBeacon", "TurretPlacementGhost",
                    "TurretPlacementRange", "GunUpgrade", "UpgradeWord", "SupplyCrate",
                    "LocalSupplies", "LocalAirstrikes", "LocalHorizon", "CaptureMarkers",
                    "EvolveName", "EvolveGlow", "BombMark", "LaserDot", "PlayPad",
                    "PlaySign", "ScopeSign", "BattleScreen", "TutorialButton", "ViewScope",
                    "Stars", "Star", "Trophy", "Power", "Boom", "Drop", "Paint", "Plate", "Person",
                    "ConsolePrompt", "PromptAnchor", "ZoneName", "HealthPlate",
                }:
                    continue
            if looks_like_player_text(text, is_backtick):
                results.append((lineno, text, is_backtick))
    return results


def main() -> int:
    parser = argparse.ArgumentParser(
        description="List player-facing strings in src/**/*.luau not covered by src/localization/*.csv."
    )
    parser.add_argument("--src", default="src", help="Luau source directory (default: src)")
    parser.add_argument(
        "--csv-dir",
        default="src/localization",
        help="Directory containing LocalizationTable CSV files (default: src/localization)",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Exit with code 1 if any uncovered strings are found.",
    )
    args = parser.parse_args()

    exact, patterns = load_sources(Path(args.csv_dir))
    missing: list[tuple[str, int, str]] = []
    scanned = 0

    for filepath in sorted(glob.glob(os.path.join(args.src, "**", "*.luau"), recursive=True)):
        rel = Path(filepath).as_posix()
        if any(skip in rel for skip in IGNORED_PATHS):
            continue
        scanned += 1
        for lineno, text, is_backtick in scan_file(Path(filepath), rel):
            if not is_matched(text, is_backtick, exact, patterns):
                missing.append((rel, lineno, text))

    for rel, lineno, text in missing:
        display = text.replace("\n", r"\n")
        print(f"{rel}:{lineno}: {display}")

    print(
        f"\nScanned {scanned} Luau files against {len(exact)} CSV rows "
        f"({len(patterns)} parameterised). Unmatched candidates: {len(missing)}."
    )
    print(
        "Note: static scanning cannot catch runtime string.upper()/lower() across files, "
        "multi-helper concatenations, indirect string.format() templates, or text inside "
        "Studio .rbxm/.rbxmx assets and 3D textures."
    )
    if args.check and missing:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
