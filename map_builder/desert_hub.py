"""
map_builder/desert_hub.py
Desert State Safe Zone (X: -395..-215, Z: -115..115) & Bay Highway Bridge (X: -215..-175).
Includes Desert Highway, Lenny's 2-Story Motel (enterable lobby, NPC Lenny, 2nd-floor balcony
with walkable exterior staircase, vertical neon marquee), motel interactables, Buyable Hideout #1
(Lenny's Desert Garage), default SpawnLocation, and the Bay Highway Bridge into Looty Bay.
"""

from .xml_core import (
    XmlNode,
    make_folder,
    make_part,
    make_string_value,
    make_point_light,
    make_surface_sign,
    add_facade_sign,
    add_window_row,
    add_streetlamp,
    add_street_prop,
)

# Color palette
DESERT_SAND = (218, 178, 128)
MESA_BASE = (164, 92, 56)
MESA_MID = (186, 112, 68)
MESA_CAP = (206, 136, 86)
ASPHALT = (42, 44, 50)
STRIPE_YELLOW = (245, 200, 45)
STRIPE_WHITE = (232, 236, 242)
STUCCO = (235, 206, 168)
TERRACOTTA = (154, 52, 18)
CONCRETE = (176, 170, 160)
WOOD_DECK = (156, 108, 68)
WOOD_DARK = (108, 66, 38)
STEEL_DARK = (46, 52, 62)
BRIDGE_STEEL = (64, 78, 96)
CORRUGATED = (122, 128, 136)


def _add_horizon_mesa(
    parent: XmlNode,
    name: str,
    x: float,
    z: float,
    base_size: tuple[float, float, float],
    ry_deg: float = 0.0,
):
    """Layered 3-tier reddish-ochre sandstone mesa/butte (non-collidable backdrop)."""
    bw, bh, bd = base_size
    m = make_folder(name)
    m.add(make_part("Base", (x, bh * 0.5 - 1.5, z), (bw, bh, bd), MESA_BASE, "Sandstone", can_collide=False, ry_deg=ry_deg))
    mh = bh * 0.72
    m.add(make_part("Mid", (x, bh - 1.5 + mh * 0.5, z), (bw * 0.72, mh, bd * 0.72), MESA_MID, "Sandstone", can_collide=False, ry_deg=ry_deg))
    ch = bh * 0.42
    m.add(make_part("Cap", (x, bh + mh - 1.5 + ch * 0.5, z), (bw * 0.48, ch, bd * 0.48), MESA_CAP, "Sandstone", can_collide=False, ry_deg=ry_deg))
    parent.add(m)


def _add_parked_car(
    parent: XmlNode,
    name: str,
    x: float,
    z: float,
    body_rgb: tuple[int, int, int],
    is_pickup: bool = False,
    ry_deg: float = 0.0,
):
    """Low-poly decorative parked background pickup or sedan (can_collide=False)."""
    import math
    rad = math.radians(ry_deg)
    c, s = math.cos(rad), math.sin(rad)

    def _off(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        return (x + lx * c + lz * s, ly, z - lx * s + lz * c)

    car = make_folder(name)
    # Lower body chassis
    car.add(make_part("Body", _off(0.0, 2.0, 0.0), (5.8, 1.8, 12.2), body_rgb, "SmoothPlastic", can_collide=False, ry_deg=ry_deg))
    # Cabin (shifted slightly forward on pickup, centered on sedan)
    cab_z = -1.6 if is_pickup else 0.4
    cab_len = 4.6 if is_pickup else 6.2
    car.add(make_part("Cabin", _off(0.0, 3.65, cab_z), (5.2, 1.7, cab_len), body_rgb, "SmoothPlastic", can_collide=False, ry_deg=ry_deg))
    # Tinted glass strip around cabin
    car.add(make_part("Windows", _off(0.0, 3.7, cab_z), (5.35, 1.1, cab_len - 0.5), (36, 48, 62), "Glass", transparency=0.3, can_collide=False, ry_deg=ry_deg))
    # 4 Wheels (cylinders rotated so flat faces point along X)
    for wname, wx, wz in (("FL", -2.95, -3.7), ("FR", 2.95, -3.7), ("RL", -2.95, 3.7), ("RR", 2.95, 3.7)):
        car.add(make_part(wname, _off(wx, 1.15, wz), (0.8, 2.1, 2.1), (26, 28, 32), "Plastic", shape=2, can_collide=False, ry_deg=ry_deg))
    parent.add(car)


def _build_terrain_and_highway(hub: XmlNode):
    """Sun-baked desert plateau, horizon mesas, Desert Highway with markings, billboard, cacti & rocks."""
    terrain = make_folder("DesertTerrain")

    # Sun-baked desert plateau (top at Y = 0.0)
    terrain.add(make_part(
        "DesertPlateau",
        (-305.0, -1.5, 0.0),
        (190.0, 3.0, 240.0),
        DESERT_SAND,
        "Sand",
    ))

    # 5 Layered Reddish-Ochre Sandstone Horizon Mesas / Buttes (West, North, South edges)
    mesas = make_folder("HorizonMesas")
    _add_horizon_mesa(mesas, "MesaWestNorth", -410.0, -72.0, (40.0, 24.0, 68.0), ry_deg=8.0)
    _add_horizon_mesa(mesas, "MesaWestSouth", -408.0, 64.0, (38.0, 28.0, 60.0), ry_deg=-10.0)
    _add_horizon_mesa(mesas, "ButteNorthWest", -338.0, -130.0, (76.0, 26.0, 36.0), ry_deg=4.0)
    _add_horizon_mesa(mesas, "MesaNorthEast", -248.0, -126.0, (54.0, 20.0, 32.0), ry_deg=-7.0)
    _add_horizon_mesa(mesas, "MesaSouth", -285.0, 128.0, (82.0, 24.0, 36.0), ry_deg=5.0)
    terrain.add(mesas)

    # Desert Highway asphalt (top at Y = 0.18, spans X: -390..-210, Z: -12..12)
    terrain.add(make_part(
        "DesertHighway",
        (-300.0, 0.08, 0.0),
        (180.0, 0.2, 24.0),
        ASPHALT,
        "Asphalt",
    ))

    # Yellow dashed center stripes (X: -378..-228)
    for i, dx in enumerate((-378, -348, -318, -288, -258, -228)):
        terrain.add(make_part(
            f"CenterDash_{i}",
            (float(dx), 0.19, 0.0),
            (12.0, 0.04, 0.65),
            STRIPE_YELLOW,
            "SmoothPlastic",
            can_collide=False,
        ))

    # White shoulder lines
    for side, sz in (("N", -10.8), ("S", 10.8)):
        terrain.add(make_part(
            f"ShoulderLine_{side}",
            (-305.0, 0.19, sz),
            (168.0, 0.04, 0.5),
            STRIPE_WHITE,
            "SmoothPlastic",
            can_collide=False,
        ))

    # Roadside Highway Billboard: "LOOTY BAY -> 200m"
    # Angled slightly (-22 deg Y) toward eastbound traffic on the highway
    bb = make_folder("HighwayBillboard")
    bb.add(make_part("PostL", (-243.5, 5.0, -17.5), (0.8, 10.0, 0.8), WOOD_DARK, "Wood"))
    bb.add(make_part("PostR", (-234.5, 5.0, -21.2), (0.8, 10.0, 0.8), WOOD_DARK, "Wood"))
    add_facade_sign(
        bb,
        "LootyBayBillboard",
        (-239.0, 10.2, -19.3),
        (14.5, 4.8, 0.8),
        "LOOTY BAY -> 200m",
        face="Back",
        bg_rgb=(18, 92, 62),
        txt_rgb=(250, 250, 245),
        border_rgb=(250, 204, 21),
        ry_deg=-22.0,
    )
    terrain.add(bb)

    # 5 Cacti scattered around the desert perimeter
    cactus_coords = [
        (-382, -88), (-366, -24), (-384, 34),
        (-285, 86), (-232, -82),
    ]
    for idx, (cx, cz) in enumerate(cactus_coords):
        add_street_prop(terrain, "cactus", idx, float(cx), float(cz))

    # 5 Sandstone rocks around the perimeter
    rock_coords = [
        (-386, -54, 18), (-368, 104, 42), (-302, 98, -25),
        (-248, 42, 65), (-228, -56, -15),
    ]
    for idx, (rx, rz, rot) in enumerate(rock_coords):
        add_street_prop(terrain, "rock", idx, float(rx), float(rz), ry_deg=float(rot))

    hub.add(terrain)


def _build_lennys_motel(hub: XmlNode, interact_folder: XmlNode):
    """2-Story L-Shaped Desert Motel at X: -320, Z: -55 with enterable lobby, NPC Lenny,
    walkable 2nd-floor balcony + staircase, marquee tower, and motel interactables."""
    motel = make_folder("LennysMotel")

    # Concrete courtyard foundation (spans X: -351..-279, Z: -73..-17, top at Y = 0.30)
    motel.add(make_part(
        "CourtyardPad",
        (-315.0, 0.15, -45.0),
        (72.0, 0.3, 56.0),
        CONCRETE,
        "Concrete",
    ))

    # --- Ground Floor Main Wing (X: -348..-292, Z: -72..-52, Y: 0.3..11.3) ---
    # Tiled interior floor
    motel.add(make_part(
        "LobbyFloor",
        (-320.0, 0.36, -62.0),
        (54.0, 0.12, 18.5),
        (224, 212, 194),
        "Marble",
    ))
    # Back wall (North, Z = -71.5)
    motel.add(make_part("MainBackWall", (-320.0, 5.8, -71.5), (56.0, 11.0, 1.0), STUCCO, "SmoothPlastic"))
    # West wall (X = -347.5)
    motel.add(make_part("MainWestWall", (-347.5, 5.8, -62.0), (1.0, 11.0, 20.0), STUCCO, "SmoothPlastic"))
    # East wall (X = -292.5)
    motel.add(make_part("MainEastWall", (-292.5, 5.8, -62.0), (1.0, 11.0, 20.0), STUCCO, "SmoothPlastic"))
    # Front wall (South, Z = -52.5) with wide 16-stud open lobby entrance (X: -314..-298)
    motel.add(make_part("MainFrontWallL", (-331.0, 5.8, -52.5), (34.0, 11.0, 1.0), STUCCO, "SmoothPlastic"))
    motel.add(make_part("MainFrontWallR", (-295.0, 5.8, -52.5), (6.0, 11.0, 1.0), STUCCO, "SmoothPlastic"))
    motel.add(make_part(
        "LobbyArchHeader",
        (-306.0, 10.3, -52.5),
        (16.0, 2.0, 1.0),
        TERRACOTTA,
        "Concrete",
        children=[make_point_light(255, 226, 175, brightness=1.4, rng=28.0)],
    ))

    # Ground-floor framed windows on the open courtyard facade (X: -326..-317)
    add_window_row(motel, "LobbyWin", -322.0, 5.6, -51.9, count=2, spacing=6.5, win_w=4.4, win_h=4.6, axis="X")

    # --- Lenny's Saloon & Motel Bar (East/North-East side of lobby) ---
    bar = make_folder("LennysSaloonBar")
    # Warm wood-plank bar counter & polished wood overhang
    bar.add(make_part("BarCounterBase", (-304.5, 2.0, -63.0), (13.0, 3.4, 1.8), WOOD_DARK, "WoodPlanks"))
    bar.add(make_part("BarCounterTop", (-304.5, 3.85, -63.0), (13.6, 0.3, 2.4), (146, 92, 48), "Wood"))
    bar.add(make_part("BarFootrail", (-304.5, 0.75, -61.85), (12.6, 0.18, 0.18), (212, 175, 55), "Metal", can_collide=False))

    # 4 Bar Stools in front of the bar counter
    for idx, sx in enumerate((-309.0, -306.0, -303.0, -300.0)):
        bar.add(make_part(f"BarStoolPost_{idx}", (sx, 1.35, -60.6), (0.35, 1.85, 0.35), STEEL_DARK, "Metal", shape=2, can_collide=False))
        bar.add(make_part(f"BarStoolSeat_{idx}", (sx, 2.4, -60.6), (1.35, 0.35, 1.35), (148, 38, 36), "Fabric", shape=2, can_collide=False))

    # Colorful Bottle Shelf mounted on back wall behind Lenny
    bar.add(make_part("BottleShelfLow", (-305.0, 5.2, -70.55), (11.0, 0.25, 0.9), WOOD_DARK, "Wood", can_collide=False))
    bar.add(make_part("BottleShelfHigh", (-305.0, 6.8, -70.55), (11.0, 0.25, 0.9), WOOD_DARK, "Wood", can_collide=False))
    bottle_specs = [
        (-308.6, 5.95, (217, 119, 6)),   # amber whiskey
        (-305.2, 5.95, (34, 197, 94)),   # emerald absinthe
        (-301.8, 5.95, (190, 24, 93)),   # ruby wine
        (-307.6, 7.55, (56, 189, 248)),  # cyan liqueur
        (-304.2, 7.55, (250, 204, 21)),  # gold tequila
        (-301.0, 7.55, (168, 85, 247)),  # violet cordial
    ]
    for idx, (bx, by, brgb) in enumerate(bottle_specs):
        bar.add(make_part(f"Bottle_{idx}", (bx, by, -70.55), (0.5, 1.2, 0.5), brgb, "Glass", transparency=0.15, shape=2, can_collide=False))

    # Warm neon "LENNY'S BAR" sign mounted on back wall above bottle shelf
    add_facade_sign(
        bar,
        "LennysBarNeonSign",
        (-305.0, 9.1, -70.65),
        (10.8, 2.0, 0.4),
        "LENNY'S BAR",
        face="Back",
        bg_rgb=(36, 16, 14),
        txt_rgb=(255, 210, 110),
        border_rgb=(251, 146, 60),
    )
    motel.add(bar)

    # Stylized NPC Lenny behind the saloon bar (X: -305.0, Z: -65.8, facing +Z)
    lenny = make_folder("NPC_Lenny")
    lenny.add(make_part("Legs", (-305.0, 1.55, -65.8), (1.6, 2.4, 1.0), (192, 168, 126), "Fabric"))
    lenny.add(make_part("HawaiianShirt", (-305.0, 3.8, -65.8), (2.1, 2.2, 1.15), (20, 168, 162), "Fabric"))
    lenny.add(make_part("LeftArm", (-306.4, 3.7, -65.8), (0.7, 2.0, 0.85), (232, 184, 146), "SmoothPlastic"))
    lenny.add(make_part("RightArm", (-303.6, 3.7, -65.8), (0.7, 2.0, 0.85), (232, 184, 146), "SmoothPlastic"))
    lenny.add(make_part("Head", (-305.0, 5.6, -65.8), (1.45, 1.45, 1.45), (232, 184, 146), "SmoothPlastic"))
    lenny.add(make_part(
        "Sunglasses",
        (-305.0, 5.75, -65.02),
        (1.38, 0.42, 0.22),
        (16, 18, 24),
        "SmoothPlastic",
        can_collide=False,
    ))
    motel.add(lenny)

    # --- Cozy Lounge Corner (West side of lobby, next to Roulette Table) ---
    lounge = make_folder("LobbyLounge")
    # Warm woven rug
    lounge.add(make_part("LoungeRug", (-341.0, 0.45, -62.0), (9.0, 0.06, 11.0), (132, 44, 40), "Fabric", can_collide=False))
    # Chestnut leather sofa along West wall (facing +X)
    lounge.add(make_part("SofaSeat", (-344.6, 1.35, -62.0), (3.0, 1.4, 8.4), (108, 42, 34), "Fabric", can_collide=False))
    lounge.add(make_part("SofaBack", (-345.8, 2.75, -62.0), (0.9, 2.2, 8.4), (92, 34, 28), "Fabric", can_collide=False))
    lounge.add(make_part("SofaArmN", (-344.6, 2.15, -66.1), (3.0, 1.4, 0.8), (92, 34, 28), "Fabric", can_collide=False))
    lounge.add(make_part("SofaArmS", (-344.6, 2.15, -57.9), (3.0, 1.4, 0.8), (92, 34, 28), "Fabric", can_collide=False))
    # Coffee table in front of sofa
    lounge.add(make_part("CoffeeTableTop", (-339.6, 1.75, -62.0), (2.6, 0.28, 5.2), WOOD_DARK, "Wood", can_collide=False))
    lounge.add(make_part("CoffeeTableBase", (-339.6, 1.0, -62.0), (1.8, 1.2, 3.8), (82, 48, 28), "Wood", can_collide=False))
    # 4 Casino Stools around the Roulette Table (centered at X: -324, Z: -62)
    for idx, (cx, cz) in enumerate(((-325.8, -65.2), (-322.2, -65.2), (-325.8, -58.8), (-322.2, -58.8))):
        lounge.add(make_part(f"CasinoStoolPost_{idx}", (cx, 1.2, cz), (0.35, 1.55, 0.35), (186, 152, 48), "Metal", shape=2, can_collide=False))
        lounge.add(make_part(f"CasinoStoolSeat_{idx}", (cx, 2.1, cz), (1.35, 0.35, 1.35), (22, 102, 58), "Fabric", shape=2, can_collide=False))
    motel.add(lounge)

    # --- L-Shape West Guest Wing (X: -348..-330, Z: -52..-32, 2 stories) ---
    motel.add(make_part("WestWingBlock", (-339.0, 11.3, -42.0), (18.0, 22.0, 20.0), STUCCO, "SmoothPlastic"))
    add_window_row(motel, "WestWin1F", -329.9, 5.6, -42.0, count=2, spacing=8.5, win_w=4.4, win_h=4.6, axis="Z")
    add_window_row(motel, "WestWin2F", -329.9, 16.6, -42.0, count=2, spacing=8.5, win_w=4.4, win_h=4.6, axis="Z")

    # --- 2nd Floor Main Wing (Y: 11.3..22.3) with Open Furnished Motel Room #101 (East side) ---
    motel.add(make_part("SecondFloorSlab", (-320.0, 11.3, -62.0), (56.0, 0.7, 20.0), CONCRETE, "Concrete"))
    # Closed guest rooms on West section (X: -348..-310)
    motel.add(make_part("SecondFloorRoomsWest", (-329.0, 16.8, -62.5), (38.0, 10.4, 19.0), STUCCO, "SmoothPlastic"))
    add_window_row(motel, "MainWin2F", -325.0, 16.6, -52.9, count=2, spacing=12.0, win_w=4.6, win_h=4.6, axis="X")

    # Open Walkable Motel Room #101 (X: -310..-292, Z: -72..-53, doorway at X: -302..-296)
    room101 = make_folder("MotelRoom101")
    room101.add(make_part("Room101BackWall", (-301.0, 16.8, -71.5), (18.0, 10.4, 1.0), STUCCO, "SmoothPlastic"))
    room101.add(make_part("Room101EastWall", (-292.5, 16.8, -62.5), (1.0, 10.4, 19.0), STUCCO, "SmoothPlastic"))
    room101.add(make_part("Room101FrontWallL", (-306.0, 16.8, -53.5), (8.0, 10.4, 1.0), STUCCO, "SmoothPlastic"))
    room101.add(make_part("Room101FrontWallR", (-294.0, 16.8, -53.5), (4.0, 10.4, 1.0), STUCCO, "SmoothPlastic"))
    room101.add(make_part("Room101DoorHeader", (-299.0, 20.8, -53.5), (6.0, 2.4, 1.0), STUCCO, "SmoothPlastic"))
    room101.add(make_part(
        "Room101DoorSign",
        (-299.0, 20.6, -52.9),
        (3.2, 0.9, 0.15),
        (36, 28, 22),
        "Metal",
        can_collide=False,
        children=[make_surface_sign("Room101Gui", "ROOM 101", face="Back", bg_rgb=(36, 28, 22), txt_rgb=(250, 204, 21))],
    ))
    add_window_row(room101, "Room101Win", -306.0, 16.6, -52.9, count=1, spacing=1.0, win_w=4.4, win_h=4.6, axis="X")
    # Carpet & Room #101 Furnishings (bed with pillow, nightstand with warm lamp, flat-screen TV)
    room101.add(make_part("Room101Carpet", (-301.0, 11.72, -62.5), (16.5, 0.12, 17.5), (142, 112, 86), "Fabric", can_collide=False))
    room101.add(make_part("BedFrame", (-305.2, 12.25, -66.5), (6.4, 1.0, 8.6), WOOD_DARK, "Wood", can_collide=False))
    room101.add(make_part("BedMattress", (-305.2, 13.05, -66.5), (6.0, 0.75, 8.2), (242, 240, 234), "Fabric", can_collide=False))
    room101.add(make_part("BedBlanket", (-305.2, 13.18, -65.0), (6.1, 0.6, 5.2), (168, 56, 44), "Fabric", can_collide=False))
    room101.add(make_part("BedPillow", (-305.2, 13.6, -69.5), (4.6, 0.45, 1.6), (250, 248, 244), "Fabric", can_collide=False))
    # Nightstand & warm glowing lamp
    room101.add(make_part("Nightstand", (-300.2, 12.8, -69.6), (2.4, 2.2, 2.2), WOOD_DARK, "Wood", can_collide=False))
    room101.add(make_part("LampBase", (-300.2, 14.3, -69.6), (0.6, 0.85, 0.6), (192, 158, 62), "Metal", shape=2, can_collide=False))
    room101.add(make_part(
        "LampShade",
        (-300.2, 15.1, -69.6),
        (1.3, 1.0, 1.3),
        (255, 224, 148),
        "Neon",
        shape=2,
        can_collide=False,
        children=[make_point_light(255, 214, 138, brightness=1.4, rng=22.0)],
    ))
    # Flat-screen TV mounted on East wall
    room101.add(make_part("TVBezel", (-293.2, 16.4, -63.5), (0.3, 3.4, 6.2), (20, 24, 30), "Plastic", can_collide=False))
    room101.add(make_part("TVScreen", (-293.4, 16.4, -63.5), (0.12, 2.9, 5.6), (42, 92, 136), "Neon", can_collide=False))
    motel.add(room101)

    # Terracotta roof overhangs & trim
    motel.add(make_part("MainRoof", (-320.0, 22.4, -59.5), (58.0, 1.0, 26.0), TERRACOTTA, "Concrete"))
    motel.add(make_part("WestWingRoof", (-339.0, 22.4, -41.0), (20.0, 1.0, 22.0), TERRACOTTA, "Concrete"))

    # --- Raised 2nd-Floor Balcony Deck & Wooden Railing ---
    # Main balcony walkway (X: -330..-292, Z: -52..-47)
    motel.add(make_part("MainBalconyDeck", (-311.0, 11.3, -49.5), (38.0, 0.6, 5.0), WOOD_DECK, "WoodPlanks"))
    # West wing balcony walkway (X: -330..-325, Z: -47..-33)
    motel.add(make_part("WestBalconyDeck", (-327.5, 11.3, -40.0), (5.0, 0.6, 14.0), WOOD_DECK, "WoodPlanks"))
    # Wooden top railings
    motel.add(make_part("MainBalconyRail", (-308.5, 14.2, -47.2), (33.0, 0.35, 0.35), WOOD_DARK, "Wood"))
    motel.add(make_part("WestBalconyRail", (-325.2, 14.2, -40.0), (0.35, 0.35, 14.4), WOOD_DARK, "Wood"))
    # Balcony support columns & railing posts
    for idx, px in enumerate((-325.2, -314.0, -303.0, -292.2)):
        motel.add(make_part(f"BalconyCol_{idx}", (px, 7.25, -47.2), (0.55, 13.9, 0.55), WOOD_DARK, "Wood"))
    motel.add(make_part("WestBalconyCol", (-325.2, 7.25, -33.2), (0.55, 13.9, 0.55), WOOD_DARK, "Wood"))

    # --- Exterior Diagonal Staircase (East side, walkable up to 2nd floor!) ---
    # WedgePart with ry_deg=180 slopes UP from +Z (Z=-32, Y=0.3) toward -Z (Z=-47, Y=11.3)
    motel.add(make_part(
        "ExteriorStairs",
        (-289.75, 5.8, -39.5),
        (4.5, 11.0, 15.0),
        CONCRETE,
        "Concrete",
        ry_deg=180.0,
        class_name="WedgePart",
    ))
    # Top stair landing flush with MainBalconyDeck
    motel.add(make_part("StairLanding", (-289.75, 11.3, -49.5), (4.5, 0.6, 5.0), WOOD_DECK, "WoodPlanks"))
    # Outer stair handrail
    motel.add(make_part(
        "StairHandrail",
        (-287.6, 8.2, -39.5),
        (0.3, 0.35, 18.6),
        WOOD_DARK,
        "Wood",
        rx_deg=36.2,
    ))

    # --- Iconic Vertical Neon Marquee Sign Tower ---
    marquee = make_folder("MotelMarquee")
    marquee.add(make_part("MarqueePylon", (-284.0, 12.0, -20.0), (1.6, 24.0, 1.6), STEEL_DARK, "Metal"))
    add_facade_sign(
        marquee,
        "LennysMarqueeSign",
        (-284.0, 18.2, -20.0),
        (12.5, 7.8, 1.8),
        "LENNY'S MOTEL\nSAFE ZONE",
        face="Back",
        bg_rgb=(36, 14, 28),
        txt_rgb=(255, 212, 122),
        border_rgb=(244, 63, 94),
    )
    marquee.add(make_part(
        "MarqueeTopAccent",
        (-284.0, 22.35, -20.0),
        (13.0, 0.35, 2.0),
        (250, 204, 21),
        "Neon",
        can_collide=False,
    ))
    motel.add(marquee)

    # --- 2 Parked Decorative Background Cars near the motel parking edge (can_collide=False) ---
    _add_parked_car(motel, "ParkedDesertPickup", -342.0, -22.5, (186, 84, 52), is_pickup=True, ry_deg=14.0)
    _add_parked_car(motel, "ParkedDesertSedan", -277.0, -56.0, (74, 112, 134), is_pickup=False, ry_deg=-16.0)

    hub.add(motel)

    # --- Interactables inside & around Lenny's Motel (added to interact_folder) ---

    # 1. BlackMarketLaptop on Lenny's saloon bar counter
    laptop_screen = make_part(
        "LaptopScreen",
        (-300.0, 4.75, -63.4),
        (1.8, 1.2, 0.14),
        (22, 197, 94),
        "Neon",
        rx_deg=-14.0,
        can_collide=False,
        children=[
            make_surface_sign(
                "LaptopGui",
                "BLACK MARKET [B]",
                face="Back",
                bg_rgb=(8, 32, 18),
                txt_rgb=(74, 222, 128),
            )
        ],
    )
    interact_folder.add(make_part(
        "BlackMarketLaptop",
        (-300.0, 4.1, -62.8),
        (1.9, 0.16, 1.3),
        (24, 28, 36),
        "Metal",
        children=[laptop_screen],
    ))

    # 2. RouletteTable in the motel lounge (center-west of lobby, ringed by 4 casino stools)
    roulette_children = [
        make_part("WoodRim", (-324.0, 2.15, -62.0), (8.2, 0.5, 4.8), WOOD_DARK, "Wood", can_collide=False),
        make_part("Pedestal", (-324.0, 1.15, -62.0), (3.4, 1.6, 2.2), WOOD_DARK, "Wood", can_collide=False),
        make_part("WheelBowl", (-326.2, 2.55, -62.0), (2.4, 0.35, 2.4), (118, 68, 34), "Wood", shape=2, can_collide=False),
        make_part("WheelRedBlack", (-326.2, 2.75, -62.0), (1.8, 0.18, 1.8), (195, 32, 42), "SmoothPlastic", shape=2, can_collide=False),
        make_part("WheelGreenHub", (-326.2, 2.88, -62.0), (0.75, 0.22, 0.75), (34, 197, 94), "Neon", shape=2, can_collide=False),
    ]
    interact_folder.add(make_part(
        "RouletteTable",
        (-324.0, 2.25, -62.0),
        (7.4, 0.45, 4.0),
        (22, 118, 62),
        "Fabric",
        children=roulette_children,
    ))

    # 3. SuspiciousDoor right next to Lenny's bar counter on the right (authentic ROB RUN position)
    interact_folder.add(make_part(
        "SuspiciousDoor",
        (-295.3, 4.4, -70.75),
        (3.8, 8.0, 0.55),
        (54, 60, 68),
        "CorrodedMetal",
        children=[
            make_surface_sign(
                "SuspiciousSign",
                "BARTER / SUSPICIOUS DOOR",
                face="Back",
                bg_rgb=(24, 24, 28),
                txt_rgb=(250, 204, 21),
            ),
            make_part(
                "PeepSlit",
                (-295.3, 5.8, -70.42),
                (1.45, 0.42, 0.14),
                (250, 204, 21),
                "Neon",
                can_collide=False,
            ),
            make_part(
                "PeepBarL",
                (-295.65, 5.8, -70.34),
                (0.1, 0.46, 0.1),
                (22, 24, 28),
                "Metal",
                can_collide=False,
            ),
            make_part(
                "PeepBarR",
                (-294.95, 5.8, -70.34),
                (0.1, 0.46, 0.1),
                (22, 24, 28),
                "Metal",
                can_collide=False,
            ),
        ],
    ))

    # 4. BankDepositATM mounted beside the lobby entrance
    interact_folder.add(make_part(
        "BankDepositATM",
        (-295.4, 3.1, -51.2),
        (2.4, 5.6, 1.6),
        (26, 46, 78),
        "Metal",
        children=[
            make_surface_sign(
                "ATMGui",
                "BANK ATM",
                face="Back",
                bg_rgb=(14, 48, 102),
                txt_rgb=(125, 211, 252),
            ),
            make_part(
                "ATMBlueTrim",
                (-295.4, 5.95, -51.2),
                (2.55, 0.25, 1.7),
                (56, 189, 248),
                "Neon",
                can_collide=False,
            ),
        ],
    ))

    # 5. MotelVehiclePad (marked asphalt parking bay)
    interact_folder.add(make_part(
        "MotelVehiclePad",
        (-262.0, 0.18, -38.0),
        (16.0, 0.2, 24.0),
        (48, 52, 60),
        "Asphalt",
        children=[
            make_string_value("PadType", "Civilian"),
            make_surface_sign(
                "RentalPadSign",
                "RENTAL / GETAWAY",
                face="Top",
                bg_rgb=(48, 52, 60),
                txt_rgb=(250, 204, 21),
                bg_trans=0.15,
            ),
            make_part("PadStripeL", (-269.6, 0.3, -38.0), (0.5, 0.04, 23.2), STRIPE_YELLOW, "SmoothPlastic", can_collide=False),
            make_part("PadStripeR", (-254.4, 0.3, -38.0), (0.5, 0.04, 23.2), STRIPE_YELLOW, "SmoothPlastic", can_collide=False),
        ],
    ))


def _build_desert_garage(hub: XmlNode, interact_folder: XmlNode, spawns_folder: XmlNode):
    """Buyable Hideout #1 — Lenny's Desert Garage at X: -340, Z: 55."""
    garage = make_folder("LennysDesertGarage")

    # Concrete floor slab (top at Y = 0.30)
    garage.add(make_part("GarageFloor", (-340.0, 0.15, 55.0), (26.0, 0.3, 22.0), (148, 146, 142), "Concrete"))

    # Corrugated metal walls (open wide doorway facing +X)
    garage.add(make_part("BackWall", (-352.5, 6.3, 55.0), (1.0, 12.0, 22.0), CORRUGATED, "CorrodedMetal"))
    garage.add(make_part("NorthWall", (-340.0, 6.3, 44.5), (26.0, 12.0, 1.0), CORRUGATED, "CorrodedMetal"))
    garage.add(make_part("SouthWall", (-340.0, 6.3, 65.5), (26.0, 12.0, 1.0), CORRUGATED, "CorrodedMetal"))
    # East front frame around open 13-stud bay (Z: 48.5..61.5, Y: 0.3..9.3)
    garage.add(make_part("EastHeader", (-327.5, 10.8, 55.0), (1.0, 3.0, 22.0), CORRUGATED, "CorrodedMetal"))
    garage.add(make_part("EastPillarN", (-327.5, 4.8, 46.5), (1.0, 9.0, 4.0), CORRUGATED, "CorrodedMetal"))
    garage.add(make_part("EastPillarS", (-327.5, 4.8, 63.5), (1.0, 9.0, 4.0), CORRUGATED, "CorrodedMetal"))
    # Metal roof
    garage.add(make_part("GarageRoof", (-340.0, 12.6, 55.0), (28.0, 0.8, 24.0), (86, 92, 102), "Metal"))

    # Workbench prop inside
    garage.add(make_part("WorkbenchTable", (-347.5, 2.0, 47.5), (8.0, 3.4, 3.0), WOOD_DARK, "Wood"))
    garage.add(make_part("WorkbenchToolBoard", (-347.5, 5.2, 46.2), (7.6, 2.6, 0.35), (72, 78, 88), "Metal", can_collide=False))

    # Driveway connecting garage to Desert Highway
    garage.add(make_part("GarageDriveway", (-318.0, 0.08, 36.0), (18.0, 0.2, 48.0), (54, 56, 62), "Asphalt"))

    # Facade sign above garage door facing +X
    add_facade_sign(
        garage,
        "DesertGarageFacadeSign",
        (-326.7, 11.0, 55.0),
        (0.6, 2.4, 15.0),
        "DESERT GARAGE ($2,500)",
        face="Right",
        bg_rgb=(28, 32, 40),
        txt_rgb=(251, 191, 36),
        border_rgb=(245, 158, 11),
    )

    hub.add(garage)

    # MotelGarageSign in interact_folder
    interact_folder.add(make_part(
        "MotelGarageSign",
        (-325.2, 3.8, 45.2),
        (0.5, 3.0, 4.4),
        (30, 36, 46),
        "Metal",
        children=[
            make_string_value("HideoutId", "MotelGarage"),
            make_surface_sign(
                "HideoutSignGui",
                "DESERT GARAGE\nBUY $2,500",
                face="Right",
                bg_rgb=(24, 32, 48),
                txt_rgb=(74, 222, 128),
            ),
            make_part("SignPost", (-325.2, 1.5, 45.2), (0.4, 3.0, 0.4), STEEL_DARK, "Metal", can_collide=False),
        ],
    ))

    # MotelGarageSpawn inside the garage
    spawns_folder.add(make_part(
        "MotelGarageSpawn",
        (-340.0, 0.4, 55.0),
        (6.0, 0.2, 6.0),
        (132, 136, 142),
        "Concrete",
        class_name="SpawnLocation",
        extra_props=[
            '<bool name="Neutral">false</bool>',
            '<int name="Duration">0</int>',
            '<bool name="AllowTeamChangeOnTouch">false</bool>',
        ],
    ))


def _build_bay_highway_bridge(hub: XmlNode):
    """Bay Highway Bridge (X: -215..-175, Z: 0) connecting Desert Highway to Looty Bay."""
    bridge = make_folder("BayHighwayBridge")

    # Main bridge road deck (top at Y = 0.50, spans X: -219..-171, Z: -13..13)
    bridge.add(make_part(
        "BridgeDeck",
        (-195.0, 0.2, 0.0),
        (48.0, 0.6, 26.0),
        ASPHALT,
        "Asphalt",
    ))

    # Smooth low-angle transition wedges at west (-221) and east (-169) ends so cars never snag
    bridge.add(make_part(
        "BridgeRampWest",
        (-221.0, 0.34, 0.0),
        (24.0, 0.32, 4.0),
        ASPHALT,
        "Asphalt",
        ry_deg=90.0,
        class_name="WedgePart",
    ))
    bridge.add(make_part(
        "BridgeRampEast",
        (-169.0, 0.34, 0.0),
        (24.0, 0.32, 4.0),
        ASPHALT,
        "Asphalt",
        ry_deg=-90.0,
        class_name="WedgePart",
    ))

    # Bridge center dashes
    for i, bx in enumerate((-205.0, -185.0)):
        bridge.add(make_part(
            f"BridgeDash_{i}",
            (bx, 0.52, 0.0),
            (10.0, 0.04, 0.65),
            STRIPE_YELLOW,
            "SmoothPlastic",
            can_collide=False,
        ))

    # Steel guardrails & concrete curbs on North (Z = -12.5) and South (Z = 12.5) edges
    for side, gz in (("N", -12.5), ("S", 12.5)):
        bridge.add(make_part(f"BridgeCurb_{side}", (-195.0, 1.0, gz), (48.0, 1.0, 1.1), CONCRETE, "Concrete"))
        bridge.add(make_part(f"BridgeRail_{side}", (-195.0, 2.8, gz), (48.0, 0.5, 0.5), STEEL_DARK, "Metal"))

    # 4 Concrete support piers reaching down into the ocean (Y = -11..0, well below Y = -4)
    for idx, (px, pz) in enumerate(((-208, -10), (-208, 10), (-182, -10), (-182, 10))):
        bridge.add(make_part(
            f"BridgePier_{idx}",
            (float(px), -5.5, float(pz)),
            (4.2, 11.0, 4.2),
            (138, 136, 132),
            "Concrete",
        ))

    # 4 Bridge streetlamps
    lamp_specs = [
        (0, -207.0, -12.2, 0.0),
        (1, -183.0, -12.2, 0.0),
        (2, -207.0, 12.2, 0.0),
        (3, -183.0, 12.2, 0.0),
    ]
    for idx, lx, lz, arm_dir in lamp_specs:
        add_streetlamp(bridge, idx, lx, lz, arm_dir_x=arm_dir)

    # Iconic Steel Arch Trusses & Overhead Gantry (all non-collidable, high clearance Y = 12.6)
    truss = make_folder("BridgeArchTrusses")
    for side, gz in (("N", -12.5), ("S", 12.5)):
        # Rising West arch chord, flat crown, descending East arch chord
        truss.add(make_part(f"ArchWest_{side}", (-209.0, 8.0, gz), (17.5, 1.1, 1.0), BRIDGE_STEEL, "Metal", rz_deg=32.0, can_collide=False))
        truss.add(make_part(f"ArchCrown_{side}", (-195.0, 12.6, gz), (15.5, 1.1, 1.0), BRIDGE_STEEL, "Metal", can_collide=False))
        truss.add(make_part(f"ArchEast_{side}", (-181.0, 8.0, gz), (17.5, 1.1, 1.0), BRIDGE_STEEL, "Metal", rz_deg=-32.0, can_collide=False))
        # Vertical truss hanger posts
        truss.add(make_part(f"ArchPostW_{side}", (-202.5, 7.2, gz), (0.8, 10.8, 0.8), STEEL_DARK, "Metal", can_collide=False))
        truss.add(make_part(f"ArchPostE_{side}", (-187.5, 7.2, gz), (0.8, 10.8, 0.8), STEEL_DARK, "Metal", can_collide=False))

    # Overhead gantry cross-beams spanning the highway
    truss.add(make_part("OverheadGantryW", (-202.5, 12.6, 0.0), (0.9, 0.9, 25.6), BRIDGE_STEEL, "Metal", can_collide=False))
    truss.add(make_part("OverheadGantryE", (-187.5, 12.6, 0.0), (0.9, 0.9, 25.6), BRIDGE_STEEL, "Metal", can_collide=False))

    # "ENTERING LOOTY BAY" Overhead Highway Sign facing eastbound traffic (-X / Left face)
    truss.add(make_part(
        "EnteringLootyBaySign",
        (-202.9, 12.7, 0.0),
        (0.5, 3.2, 16.5),
        (16, 102, 64),
        "Metal",
        can_collide=False,
        children=[
            make_surface_sign(
                "EnteringBayGui",
                "ENTERING LOOTY BAY",
                face="Left",
                bg_rgb=(16, 102, 64),
                txt_rgb=(255, 255, 255),
            ),
            make_surface_sign(
                "LeavingBayGui",
                "ENTERING DESERT STATE",
                face="Right",
                bg_rgb=(16, 102, 64),
                txt_rgb=(255, 255, 255),
            ),
        ],
    ))
    truss.add(make_part(
        "EnteringBayTrim",
        (-202.9, 10.95, 0.0),
        (0.6, 0.25, 16.8),
        (250, 204, 21),
        "Neon",
        can_collide=False,
    ))
    bridge.add(truss)

    hub.add(bridge)


def build_desert_hub(map_folder: XmlNode, interact_folder: XmlNode, spawns_folder: XmlNode):
    """Builds the entire Desert State Safe Zone & Bay Highway Bridge."""
    hub = make_folder("DesertHub")

    _build_terrain_and_highway(hub)
    _build_lennys_motel(hub, interact_folder)
    _build_desert_garage(hub, interact_folder, spawns_folder)
    _build_bay_highway_bridge(hub)

    # Default Spawn: MotelSpawn right in front of Lenny's Motel lobby
    spawns_folder.add(make_part(
        "MotelSpawn",
        (-305.0, 0.35, -22.0),
        (8.0, 0.2, 8.0),
        (168, 162, 152),
        "Concrete",
        class_name="SpawnLocation",
        extra_props=[
            '<bool name="Neutral">true</bool>',
            '<int name="Duration">0</int>',
        ],
    ))

    map_folder.add(hub)
