"""
build_rbxlx.py (v2 — Authentic ROB RUN: Looty Bay)
Assembles the complete two-zone world (Desert State Lenny's Motel Safe Zone +
Bay Highway Bridge + 4-District Looty Bay City), cinematic coastal lighting,
teams, remotes, and all 7 Luau scripts into RobRun.rbxlx.
"""

import os
import sys

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(BASE_DIR, "src")
OUT_PATH = os.path.join(BASE_DIR, "RobRun.rbxlx")

if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

from map_builder.xml_core import (
    XmlNode,
    reset_refs,
    get_ref_count,
    cframe_xml,
    color3_xml,
    make_folder,
    make_script,
    make_team,
)
from map_builder.desert_hub import build_desert_hub
from map_builder.looty_bay import build_looty_bay


def build_lighting() -> XmlNode:
    """Golden-hour coastal desert-to-city atmosphere (all post-FX toggleable via [P] Low-PC Mode)."""
    atmosphere = XmlNode("Atmosphere", "Atmosphere", [
        '<float name="Density">0.26</float>',
        '<float name="Offset">0.15</float>',
        color3_xml("Color", 232, 198, 168),
        color3_xml("Decay", 168, 128, 112),
        '<float name="Glare">0.25</float>',
        '<float name="Haze">1.1</float>',
    ])
    bloom = XmlNode("BloomEffect", "Bloom", [
        '<bool name="Enabled">true</bool>',
        '<float name="Intensity">0.35</float>',
        '<float name="Size">18</float>',
        '<float name="Threshold">1.35</float>',
    ])
    cc = XmlNode("ColorCorrectionEffect", "ColorCorrection", [
        '<bool name="Enabled">true</bool>',
        '<float name="Brightness">0.03</float>',
        '<float name="Contrast">0.10</float>',
        '<float name="Saturation">0.12</float>',
        color3_xml("TintColor", 255, 248, 240),
    ])
    sunrays = XmlNode("SunRaysEffect", "SunRays", [
        '<bool name="Enabled">true</bool>',
        '<float name="Intensity">0.08</float>',
        '<float name="Spread">0.65</float>',
    ])

    return XmlNode("Lighting", "Lighting", [
        '<float name="ClockTime">16.6</float>',
        '<float name="Brightness">2.35</float>',
        '<bool name="GlobalShadows">true</bool>',
        '<float name="EnvironmentDiffuseScale">0.65</float>',
        '<float name="EnvironmentSpecularScale">0.55</float>',
        color3_xml("Ambient", 82, 86, 102),
        color3_xml("OutdoorAmbient", 128, 124, 134),
        '<float name="FogEnd">1800</float>',
        '<float name="FogStart">600</float>',
    ], [atmosphere, bloom, cc, sunrays])


def build_workspace() -> XmlNode:
    ws = XmlNode("Workspace", "Workspace", [
        '<float name="Gravity">196.2</float>',
        '<bool name="StreamingEnabled">false</bool>',
    ])

    # Default Studio Camera facing Lenny's Motel & the Highway Bridge to Looty Bay
    ws.add(XmlNode("Camera", "Camera", [
        cframe_xml(-285, 22, 30, rx_deg=-12, ry_deg=25, rz_deg=0),
    ]))

    map_folder = make_folder("Map")
    robbery_folder = make_folder("RobberyTargets")
    interact_folder = make_folder("Interactables")
    spawns_folder = make_folder("Spawns")
    waypoints_folder = make_folder("PatrolWaypoints")

    ws.add(map_folder)
    ws.add(robbery_folder)
    ws.add(interact_folder)
    ws.add(spawns_folder)
    ws.add(waypoints_folder)
    ws.add(make_folder("Vehicles"))
    ws.add(make_folder("DroppedLoot"))
    ws.add(make_folder("AIPolice"))

    # Build Zone 1: Desert State — Lenny's Motel Safe Zone & Bay Highway Bridge
    build_desert_hub(map_folder, interact_folder, spawns_folder)

    # Build Zone 2: Looty Bay City (Downtown, Sunny Beach, Parkside, Docks)
    build_looty_bay(ws, map_folder, robbery_folder, interact_folder, spawns_folder, waypoints_folder)

    return ws


def build_place():
    reset_refs()

    root_items: list[XmlNode] = [
        build_workspace(),
        build_lighting(),
        XmlNode("Teams", "Teams", [], [
            make_team("Citizen", 194, True),
            make_team("Criminal", 21, False),
            make_team("Police", 23, False),
        ]),
        XmlNode("ReplicatedStorage", "ReplicatedStorage", [], [
            make_script("ModuleScript", "GameConfig", os.path.join(SRC_DIR, "ReplicatedStorage", "GameConfig.luau")),
            make_folder("Remotes"),
        ]),
    ]

    sss_dir = os.path.join(SRC_DIR, "ServerScriptService")
    root_items.append(XmlNode("ServerScriptService", "ServerScriptService", [], [
        make_script("ModuleScript", "PlayerStore", os.path.join(sss_dir, "PlayerStore.luau")),
        make_script("ModuleScript", "AntiCheat", os.path.join(sss_dir, "AntiCheat.luau")),
        make_script("Script", "AntiCheatRunner", os.path.join(sss_dir, "AntiCheatRunner.server.luau")),
        make_script("Script", "DataAndEconomy", os.path.join(sss_dir, "DataAndEconomy.server.luau")),
        make_script("Script", "RobberySystem", os.path.join(sss_dir, "RobberySystem.server.luau")),
        make_script("Script", "RoleAndPoliceSystem", os.path.join(sss_dir, "RoleAndPoliceSystem.server.luau")),
        make_script("Script", "VehicleSystem", os.path.join(sss_dir, "VehicleSystem.server.luau")),
    ]))

    client_path = os.path.join(SRC_DIR, "StarterPlayer", "StarterPlayerScripts", "RobRunClient.client.luau")
    root_items.append(XmlNode("StarterPlayer", "StarterPlayer", [
        '<float name="CharacterWalkSpeed">16</float>',
        '<float name="CharacterJumpPower">50</float>',
    ], [
        XmlNode("StarterPlayerScripts", "StarterPlayerScripts", [], [
            make_script("LocalScript", "RobRunClient", client_path),
        ]),
        XmlNode("StarterCharacterScripts", "StarterCharacterScripts"),
    ]))

    root_items.append(XmlNode("StarterGui", "StarterGui"))
    root_items.append(XmlNode("SoundService", "SoundService"))

    xml_parts = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        "  <External>null</External>",
        "  <External>nil</External>",
    ]
    for item in root_items:
        xml_parts.append(item.render(1))
    xml_parts.append("</roblox>\n")

    with open(OUT_PATH, "w", encoding="utf-8") as f:
        f.write("\n".join(xml_parts))

    print(f"Generated {OUT_PATH} successfully ({get_ref_count()} total instances).")


if __name__ == "__main__":
    build_place()
