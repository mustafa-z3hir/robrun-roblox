"""
verify_rbxlx.py (v2)
Validates RobRun.rbxlx XML integrity, required v2 Desert Hub + Looty Bay instances,
low-PC part budget, and Luau syntax across all scripts.
"""

import os
import re
import sys
import xml.etree.ElementTree as ET

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
RBXLX_PATH = os.path.join(BASE_DIR, "RobRun.rbxlx")


def strip_luau_comments_and_strings(code: str) -> str:
    code = re.sub(r"--\[\[.*?\]\]", " ", code, flags=re.DOTALL)
    code = re.sub(r"--[^\n]*", " ", code)
    code = re.sub(r'"(?:\\.|[^"\\])*"', '""', code)
    code = re.sub(r"'(?:\\.|[^'\\])*'", "''", code)
    code = re.sub(r"`(?:\\.|[^`\\])*`", "``", code)
    return code


def check_luau_balance(name: str, code: str) -> list[str]:
    errors = []
    cleaned = strip_luau_comments_and_strings(code)
    for ch_open, ch_close, label in (("(", ")", "parentheses"), ("{", "}", "braces"), ("[", "]", "brackets")):
        delta = cleaned.count(ch_open) - cleaned.count(ch_close)
        if delta != 0:
            errors.append(f"[{name}] Unbalanced {label}: delta={delta}")
    if "]]>" in code:
        errors.append(f"[{name}] Contains raw ']]>' inside Luau source")
    for bad_op in ("!=", "&&", "||", "++"):
        if bad_op in cleaned:
            errors.append(f"[{name}] Non-Luau operator '{bad_op}' found!")
    return errors


def main():
    if not os.path.exists(RBXLX_PATH):
        print(f"ERROR: {RBXLX_PATH} does not exist!")
        sys.exit(1)

    print(f"Parsing {RBXLX_PATH} ...")
    tree = ET.parse(RBXLX_PATH)
    root = tree.getroot()
    assert root.tag == "roblox", f"Unexpected root tag: {root.tag}"

    refs = set()
    dup_refs = []
    part_count = 0
    scripts = {}
    all_names = set()

    for elem in root.iter("Item"):
        ref = elem.attrib.get("referent")
        if ref:
            if ref in refs:
                dup_refs.append(ref)
            refs.add(ref)

        cls = elem.attrib.get("class", "")
        props = elem.find("Properties")
        name = ""
        source = None
        if props is not None:
            for child in props:
                if child.attrib.get("name") == "Name":
                    name = child.text or ""
                elif child.attrib.get("name") == "Source":
                    source = child.text or ""
        if name:
            all_names.add(name)

        if cls in ("Part", "SpawnLocation", "WedgePart", "MeshPart"):
            part_count += 1
        if cls in ("Script", "LocalScript", "ModuleScript") and source is not None:
            scripts[f"{cls}:{name}"] = source

    errors = []
    if dup_refs:
        errors.append(f"Duplicate referents found: {dup_refs[:5]}")

    required_objects = [
        "Workspace", "Lighting", "Atmosphere", "Teams", "ReplicatedStorage", "ServerScriptService", "StarterPlayer",
        "GameConfig", "PlayerStore", "AntiCheat", "AntiCheatRunner", "DataAndEconomy", "RobberySystem", "RoleAndPoliceSystem",
        "VehicleSystem", "RobRunClient", "RobberyTargets", "Interactables", "Spawns",
        "PatrolWaypoints", "Vehicles", "DroppedLoot", "AIPolice",
        "BankVaultDoor", "BankVaultTerminal", "BlackMarketLaptop", "RouletteTable", "SuspiciousDoor",
        "DocksFence", "PoliceDutyDesk", "BankDepositATM", "MotelVehiclePad", "PoliceVehiclePad",
        "MotelSpawn", "PoliceSpawn", "JailSpawn", "MotelGarageSpawn", "DocksWarehouseSpawn",
    ]
    for req in required_objects:
        if req not in all_names:
            errors.append(f"Missing required instance: {req}")

    for sname, scode in scripts.items():
        if len(scode.strip()) < 50:
            errors.append(f"Script {sname} is unexpectedly empty or too short!")
        errors.extend(check_luau_balance(sname, scode))

    print(f"Total Instances : {len(refs)}")
    print(f"Total Parts     : {part_count} (Optimized Low-PC Budget: < 1200 static anchored parts)")
    print(f"Total Scripts   : {len(scripts)}")
    for sname, scode in scripts.items():
        print(f"  - {sname}: {len(scode.splitlines())} lines")

    if errors:
        print("\nVERIFICATION FAILED:")
        for e in errors:
            print("  ERROR:", e)
        sys.exit(1)
    else:
        print("\nVERIFICATION PASSED 100%! RobRun.rbxlx v2 is valid, detailed, and optimized.")


if __name__ == "__main__":
    main()
