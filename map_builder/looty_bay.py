"""
map_builder/looty_bay.py
Builds Looty Bay Island (X: -175..175, Z: -165..165) for ROB RUN: Looty Bay.
Includes the coastal ocean, 4 iconic urban districts (Downtown, Sunny Beach,
Parkside, Docks), 6 skyline background towers, streetscape, interior robbery
targets, LBPD Police HQ, Docks Safe House, and patrol waypoints.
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
    add_palm_tree,
    add_streetlamp,
    add_street_prop,
    add_robbery_prop,
)


def _add_enterable_building(
    parent: XmlNode,
    name: str,
    cx: float,
    cz: float,
    w: float,
    h: float,
    d: float,
    wall_rgb: tuple[int, int, int],
    wall_mat: str = "SmoothPlastic",
    floor_rgb: tuple[int, int, int] = (205, 210, 218),
    floor_mat: str = "Concrete",
    roof_rgb: tuple[int, int, int] = (64, 70, 82),
    trim_rgb: tuple[int, int, int] | None = None,
    front_dir: str = "+Z",  # "+Z", "-Z", "-X", "+X"
    door_w: float = 9.0,
    door_h: float = 8.5,
    base_y: float = 0.4,
    wall_t: float = 1.2,
) -> XmlNode:
    """Builds a clean, enterable 3D building shell with an open walk-in doorway."""
    b = make_folder(name)
    hy = base_y + h * 0.5

    # Floor & Roof
    b.add(make_part("Floor", (cx, base_y, cz), (w, 0.5, d), floor_rgb, floor_mat))
    b.add(make_part("Roof", (cx, base_y + h, cz), (w + 0.6, 0.9, d + 0.6), roof_rgb, "Concrete"))
    if trim_rgb is not None:
        b.add(make_part("RoofTrim", (cx, base_y + h + 0.65, cz), (w + 1.0, 0.5, d + 1.0), trim_rgb, "SmoothPlastic"))

    if front_dir in ("+Z", "-Z"):
        fz = cz + (d * 0.5 - wall_t * 0.5) if front_dir == "+Z" else cz - (d * 0.5 - wall_t * 0.5)
        bz = cz - (d * 0.5 - wall_t * 0.5) if front_dir == "+Z" else cz + (d * 0.5 - wall_t * 0.5)
        # Back, Left, Right walls
        b.add(make_part("WallBack", (cx, hy, bz), (w, h, wall_t), wall_rgb, wall_mat))
        b.add(make_part("WallLeft", (cx - w * 0.5 + wall_t * 0.5, hy, cz), (wall_t, h, d - wall_t * 2), wall_rgb, wall_mat))
        b.add(make_part("WallRight", (cx + w * 0.5 - wall_t * 0.5, hy, cz), (wall_t, h, d - wall_t * 2), wall_rgb, wall_mat))
        # Front wall split around doorway
        side_w = (w - door_w) * 0.5
        if side_w > 0.2:
            b.add(make_part("WallFrontL", (cx - door_w * 0.5 - side_w * 0.5, hy, fz), (side_w, h, wall_t), wall_rgb, wall_mat))
            b.add(make_part("WallFrontR", (cx + door_w * 0.5 + side_w * 0.5, hy, fz), (side_w, h, wall_t), wall_rgb, wall_mat))
        hdr_h = h - door_h
        if hdr_h > 0.2:
            b.add(make_part("WallFrontHdr", (cx, base_y + door_h + hdr_h * 0.5, fz), (door_w, hdr_h, wall_t), wall_rgb, wall_mat))
    else:
        fx = cx + (w * 0.5 - wall_t * 0.5) if front_dir == "+X" else cx - (w * 0.5 - wall_t * 0.5)
        bx = cx - (w * 0.5 - wall_t * 0.5) if front_dir == "+X" else cx + (w * 0.5 - wall_t * 0.5)
        # Back, North, South walls
        b.add(make_part("WallBack", (bx, hy, cz), (wall_t, h, d), wall_rgb, wall_mat))
        b.add(make_part("WallNorth", (cx, hy, cz - d * 0.5 + wall_t * 0.5), (w - wall_t * 2, h, wall_t), wall_rgb, wall_mat))
        b.add(make_part("WallSouth", (cx, hy, cz + d * 0.5 - wall_t * 0.5), (w - wall_t * 2, h, wall_t), wall_rgb, wall_mat))
        # Front wall split around doorway
        side_d = (d - door_w) * 0.5
        if side_d > 0.2:
            b.add(make_part("WallFrontN", (fx, hy, cz - door_w * 0.5 - side_d * 0.5), (wall_t, h, side_d), wall_rgb, wall_mat))
            b.add(make_part("WallFrontS", (fx, hy, cz + door_w * 0.5 + side_d * 0.5), (wall_t, h, side_d), wall_rgb, wall_mat))
        hdr_h = h - door_h
        if hdr_h > 0.2:
            b.add(make_part("WallFrontHdr", (fx, base_y + door_h + hdr_h * 0.5, cz), (wall_t, hdr_h, door_w), wall_rgb, wall_mat))

    # Warm interior ceiling light (no shadows for 60 FPS)
    b.add(make_part(
        "CeilingLight",
        (cx, base_y + h - 0.55, cz),
        (4.5, 0.25, 2.5),
        (255, 248, 232),
        "Neon",
        can_collide=False,
        children=[make_point_light(255, 244, 224, brightness=1.1, rng=32.0)],
    ))
    parent.add(b)
    return b


def _build_ocean_and_roads(map_folder: XmlNode):
    """Builds the coastal ocean, sandy island base, asphalt road grid, sidewalks, stripes, and crosswalks."""
    env = make_folder("LootyBay_Environment")

    # Coastal turquoise-blue ocean
    env.add(make_part("Ocean", (-100, -5.5, 0), (1600, 4.0, 1400), (14, 145, 205), "SmoothPlastic"))

    # Sandy coastal beach edge + main concrete/grass city island
    env.add(make_part("IslandBeachBase", (0, -2.0, 0), (390, 3.2, 365), (234, 210, 158), "Sand"))
    env.add(make_part("IslandCityBase", (0, -1.0, 0), (355, 2.0, 335), (176, 182, 190), "Concrete"))

    # South Beach sunny sand strip along Z = 152
    env.add(make_part("SouthBeachStrip", (-38, 0.06, 154), (205, 0.35, 32), (242, 220, 168), "Sand"))
    env.add(make_part("BeachBoardwalk", (-38, 0.28, 139), (205, 0.32, 5.5), (156, 114, 72), "WoodPlanks"))

    # Concrete Coastal Seawalls along North, West (split for Bay Highway Bridge), and East (north of Docks Pier)
    seawalls = make_folder("CoastalSeawalls")
    sw_wall_rgb = (146, 152, 160)
    sw_cap_rgb = (188, 194, 202)
    # North edge (Z = -167.5)
    seawalls.add(make_part("Seawall_North", (0.0, -1.2, -167.5), (357.0, 5.6, 2.4), sw_wall_rgb, "Concrete"))
    seawalls.add(make_part("SeawallCap_North", (0.0, 1.8, -167.5), (357.6, 0.45, 3.0), sw_cap_rgb, "Concrete", can_collide=False))
    # West edge split around Bay Highway Bridge (Z: -12..12)
    seawalls.add(make_part("Seawall_WestN", (-177.5, -1.2, -90.5), (2.4, 5.6, 154.0), sw_wall_rgb, "Concrete"))
    seawalls.add(make_part("SeawallCap_WestN", (-177.5, 1.8, -90.5), (3.0, 0.45, 154.6), sw_cap_rgb, "Concrete", can_collide=False))
    seawalls.add(make_part("Seawall_WestS", (-177.5, -1.2, 90.5), (2.4, 5.6, 154.0), sw_wall_rgb, "Concrete"))
    seawalls.add(make_part("SeawallCap_WestS", (-177.5, 1.8, 90.5), (3.0, 0.45, 154.6), sw_cap_rgb, "Concrete", can_collide=False))
    # East edge (north of Docks wooden pier at Z = 122..152)
    seawalls.add(make_part("Seawall_East", (177.5, -1.2, -23.5), (2.4, 5.6, 288.0), sw_wall_rgb, "Concrete"))
    seawalls.add(make_part("SeawallCap_East", (177.5, 1.8, -23.5), (3.0, 0.45, 288.6), sw_cap_rgb, "Concrete", can_collide=False))
    env.add(seawalls)

    roads = make_folder("RoadGrid")
    asphalt = (44, 48, 56)
    curb = (196, 200, 206)
    stripe = (242, 196, 48)
    crosswalk = (238, 240, 244)

    # 6 Main Asphalt Avenues (Y = 0.08)
    roads.add(make_part("MainEW_Blvd", (-5, 0.08, 0), (340, 0.16, 18), asphalt, "Asphalt"))
    roads.add(make_part("NorthBank_Ave", (0, 0.08, -85), (320, 0.16, 18), asphalt, "Asphalt"))
    roads.add(make_part("SouthBeach_Ave", (0, 0.08, 82), (320, 0.16, 18), asphalt, "Asphalt"))
    roads.add(make_part("CenterNS_Blvd", (0, 0.08, 25), (18, 0.16, 238), asphalt, "Asphalt"))
    roads.add(make_part("West_Ave", (-95, 0.08, 0), (18, 0.16, 290), asphalt, "Asphalt"))
    roads.add(make_part("EastParkside_Ave", (90, 0.08, -27), (18, 0.16, 236), asphalt, "Asphalt"))

    # Raised concrete sidewalks framing the main blocks (Y = 0.25)
    sidewalk_blocks = [
        ("SW_DowntownNW", (-47.5, 0.25, -42.5), (76, 0.36, 66)),
        ("SW_DowntownSW", (-47.5, 0.25, 41.0), (76, 0.36, 63)),
        ("SW_JewelryBlock", (45.0, 0.25, -42.5), (71, 0.36, 66)),
        ("SW_ParkBlock", (45.0, 0.25, 41.0), (71, 0.36, 63)),
        ("SW_BankPlaza", (0.0, 0.25, -125.0), (170, 0.36, 60)),
        ("SW_GrandHotel", (-47.5, 0.25, 118.0), (76, 0.36, 52)),
        ("SW_BeachEast", (38.0, 0.25, 118.0), (56, 0.36, 52)),
        ("SW_ParksideEast", (134.0, 0.25, -42.5), (68, 0.36, 66)),
        ("SW_GalleryBlock", (134.0, 0.25, -122.0), (68, 0.36, 54)),
        ("SW_DocksYard", (112.0, 0.25, 118.0), (88, 0.36, 52)),
    ]
    for sname, spos, ssize in sidewalk_blocks:
        roads.add(make_part(sname, spos, ssize, curb, "Concrete"))

    # Yellow lane center stripes (concise segments for low part count)
    ew_stripes = [
        (-138, 0, 56), (-48, 0, 62), (45, 0, 58), (132, 0, 52),
        (-132, -85, 44), (-48, -85, 62), (45, -85, 58), (132, -85, 48),
        (-132, 82, 44), (-48, 82, 62), (45, 82, 58), (132, 82, 48),
    ]
    for idx, (sx, sz, slen) in enumerate(ew_stripes):
        roads.add(make_part(f"StripeEW_{idx}", (sx, 0.17, sz), (slen, 0.04, 0.55), stripe, "SmoothPlastic", can_collide=False))

    ns_stripes = [
        (0, -42, 56), (0, 41, 54), (0, 118, 42),
        (-95, -42, 56), (-95, 41, 54), (-95, -118, 40),
        (90, -42, 56), (90, 41, 54), (90, -118, 40),
    ]
    for idx, (sx, sz, slen) in enumerate(ns_stripes):
        roads.add(make_part(f"StripeNS_{idx}", (sx, 0.17, sz), (0.55, 0.04, slen), stripe, "SmoothPlastic", can_collide=False))

    # White crosswalk bars at core intersections
    for idx, (cx, cz) in enumerate([(0, 0), (-95, 0), (90, 0), (0, -85), (0, 82)]):
        roads.add(make_part(f"XWalkN_{idx}", (cx, 0.17, cz - 10.5), (14, 0.04, 2.2), crosswalk, "SmoothPlastic", can_collide=False))
        roads.add(make_part(f"XWalkS_{idx}", (cx, 0.17, cz + 10.5), (14, 0.04, 2.2), crosswalk, "SmoothPlastic", can_collide=False))

    env.add(roads)
    map_folder.add(env)


def _build_skyline_towers(map_folder: XmlNode):
    """Adds 6 stylized multi-story skyline background towers with glass window rows & roof AC units."""
    sky = make_folder("SkylineTowers")
    towers = [
        # (name, cx, cz, w, h, d, body_rgb, trim_rgb, glass_rgb, win_face_axis, win_face_dir)
        ("Tower_DowntownNW1", -138, -125, 32, 54, 30, (68, 78, 94), (42, 48, 60), (110, 175, 220), "Z", +1),
        ("Tower_DowntownNW2", -138, -46, 30, 44, 32, (194, 176, 152), (110, 96, 82), (120, 170, 200), "Z", +1),
        ("Tower_DowntownSW3", -138, 42, 30, 48, 32, (48, 58, 76), (32, 40, 56), (96, 165, 215), "Z", +1),
        ("Tower_SunnyBeachW4", -132, 120, 32, 38, 28, (238, 212, 192), (218, 148, 126), (130, 195, 225), "X", -1),
        ("Tower_BankEast5", 52, -126, 32, 50, 30, (162, 172, 186), (72, 84, 102), (105, 175, 225), "X", +1),
        ("Tower_BeachCondo6", 36, 120, 28, 36, 26, (232, 238, 244), (45, 168, 196), (110, 205, 232), "X", -1),
    ]
    for name, cx, cz, w, h, d, body_rgb, trim_rgb, glass_rgb, axis, fdir in towers:
        t = make_folder(name)
        t.add(make_part("Body", (cx, h * 0.5, cz), (w, h, d), body_rgb, "Concrete"))
        t.add(make_part("Crown", (cx, h + 1.0, cz), (w + 1.2, 2.0, d + 1.2), trim_rgb, "Metal"))
        t.add(make_part("AC_Unit1", (cx - 5.0, h + 3.2, cz - 3.0), (6.5, 2.6, 5.5), (140, 148, 158), "DiamondPlate"))
        t.add(make_part("AC_Unit2", (cx + 5.5, h + 2.8, cz + 4.0), (5.0, 2.0, 4.5), (126, 134, 144), "DiamondPlate"))

        # 2 clean rows of framed windows facing the city center
        for row_idx, y_frac in enumerate((0.42, 0.74)):
            wy = h * y_frac
            if axis == "Z":
                wx = cx + fdir * (w * 0.5 + 0.08)
                add_window_row(t, f"W{row_idx}", wx, wy, cz, count=3, spacing=8.0, win_w=5.2, win_h=7.5, axis="Z", glass_rgb=glass_rgb)
            else:
                wz = cz + fdir * (d * 0.5 + 0.08)
                add_window_row(t, f"W{row_idx}", cx, wy, wz, count=3, spacing=8.0, win_w=5.2, win_h=7.5, axis="X", glass_rgb=glass_rgb)
        sky.add(t)

    # Rooftop Wooden Water Tower on Downtown skyline tower (Tower_DowntownNW2: cx=-138, cz=-46, roof top Y=46.0)
    wt = make_folder("RooftopWaterTower")
    wx, wy, wz = -132.5, 46.0, -40.5
    for idx, (ox, oz) in enumerate(((-2.4, -2.4), (2.4, -2.4), (-2.4, 2.4), (2.4, 2.4)), start=1):
        wt.add(make_part(f"Stilt_{idx}", (wx + ox, wy + 3.0, wz + oz), (0.65, 6.0, 0.65), (56, 62, 74), "Metal", can_collide=False))
    # Vertical cylindrical wooden barrel (shape=2 cylinder axis is X -> rz_deg=90 stands it upright)
    wt.add(make_part("TankBarrel", (wx, wy + 9.4, wz), (7.2, 7.6, 7.6), (138, 96, 62), "WoodPlanks", shape=2, rz_deg=90, can_collide=False))
    wt.add(make_part("TankHoop1", (wx, wy + 7.6, wz), (0.45, 7.9, 7.9), (42, 46, 54), "Metal", shape=2, rz_deg=90, can_collide=False))
    wt.add(make_part("TankHoop2", (wx, wy + 11.2, wz), (0.45, 7.9, 7.9), (42, 46, 54), "Metal", shape=2, rz_deg=90, can_collide=False))
    wt.add(make_part("TankRoofBase", (wx, wy + 13.7, wz), (1.4, 8.4, 8.4), (66, 72, 82), "Metal", shape=2, rz_deg=90, can_collide=False))
    wt.add(make_part("TankRoofCap", (wx, wy + 15.0, wz), (1.4, 4.4, 4.4), (56, 62, 72), "Metal", shape=2, rz_deg=90, can_collide=False))
    sky.add(wt)

    map_folder.add(sky)


def _build_downtown(ws: XmlNode, map_folder: XmlNode, robbery_folder: XmlNode):
    """District 1 — Downtown: 24/7 Mart, ByteTech Electronics, Looty Bay Central Bank, and 4 Street ATMs."""
    dt = make_folder("District_Downtown")

    # 1. 24/7 Mart (cx=-48, cz=-36)
    mart = _add_enterable_building(
        dt, "Mart_247", cx=-48, cz=-36, w=28, h=12, d=22,
        wall_rgb=(238, 240, 244), wall_mat="SmoothPlastic",
        floor_rgb=(220, 224, 228), roof_rgb=(74, 82, 92), trim_rgb=(22, 163, 74),
        front_dir="+Z", door_w=8.0, door_h=8.5,
    )
    # Green/white striped awning on front (+Z, Z = -25)
    for i in range(5):
        ax = -48 - 10.0 + i * 5.0
        col = (22, 163, 74) if i % 2 == 0 else (245, 248, 250)
        mart.add(make_part(f"Awning_{i}", (ax, 9.2, -23.4), (5.0, 0.6, 3.2), col, "Fabric", rx_deg=14, can_collide=False))
    # Storefront glass windows flanking entrance
    mart.add(make_part("WinL", (-57.0, 5.0, -25.0), (6.5, 5.8, 0.45), (150, 210, 235), "Glass", transparency=0.4, can_collide=False))
    mart.add(make_part("WinR", (-39.0, 5.0, -25.0), (6.5, 5.8, 0.45), (150, 210, 235), "Glass", transparency=0.4, can_collide=False))
    add_facade_sign(mart, "MartSign", (-48, 11.4, -24.3), (15.0, 2.8, 0.6), "24/7 MART", face="Back", bg_rgb=(16, 98, 52), txt_rgb=(255, 255, 255), border_rgb=(74, 222, 128))
    # 2 stocked product aisles, colorful product blocks, glowing back-wall drink coolers & checkout counter
    mart.add(make_part("Aisle_1", (-55.0, 3.0, -37.0), (2.4, 4.8, 12.0), (225, 228, 234), "Metal"))
    mart.add(make_part("Aisle1_Stock", (-55.0, 3.4, -37.0), (2.6, 3.4, 11.2), (239, 108, 54), "Plastic", can_collide=False))
    mart.add(make_part("Aisle_2", (-47.0, 3.0, -37.0), (2.4, 4.8, 12.0), (225, 228, 234), "Metal"))
    mart.add(make_part("Aisle2_Stock", (-47.0, 3.4, -37.0), (2.6, 3.4, 11.2), (56, 152, 236), "Plastic", can_collide=False))
    # Colorful product blocks along the 2 aisles
    aisle_products = [
        ("Prod1_Red", (-55.0, 4.6, -40.5), (2.75, 1.1, 3.0), (220, 48, 56)),
        ("Prod1_Gold", (-55.0, 2.3, -36.8), (2.75, 1.1, 3.2), (245, 196, 38)),
        ("Prod1_Lime", (-55.0, 4.6, -33.2), (2.75, 1.1, 3.0), (52, 198, 92)),
        ("Prod2_Purple", (-47.0, 4.6, -40.5), (2.75, 1.1, 3.0), (168, 85, 247)),
        ("Prod2_Cyan", (-47.0, 2.3, -36.8), (2.75, 1.1, 3.2), (34, 211, 238)),
        ("Prod2_Orange", (-47.0, 4.6, -33.2), (2.75, 1.1, 3.0), (249, 115, 22)),
    ]
    for pname, ppos, psize, prgb in aisle_products:
        mart.add(make_part(pname, ppos, psize, prgb, "SmoothPlastic", can_collide=False))
    # Glowing cold-drink refrigerator cases along back wall (Z = -44.6)
    for idx, cx_fridge in enumerate((-56.0, -49.0, -42.0), start=1):
        mart.add(make_part(f"DrinkCooler_Frame_{idx}", (cx_fridge, 4.35, -44.8), (5.6, 7.4, 1.8), (38, 46, 58), "Metal", can_collide=False))
        mart.add(make_part(f"DrinkCooler_Glow_{idx}", (cx_fridge, 4.5, -44.1), (4.8, 6.0, 0.25), (185, 240, 255), "Neon", can_collide=False))
        mart.add(make_part(f"DrinkCooler_Glass_{idx}", (cx_fridge, 4.5, -43.8), (5.0, 6.2, 0.2), (160, 225, 248), "Glass", transparency=0.45, can_collide=False))
    mart.add(make_part("CheckoutCounter", (-38.5, 2.2, -35.0), (3.2, 3.2, 11.0), (42, 52, 66), "Wood"))
    add_robbery_prop(robbery_folder, "Register_1", "ConvenienceRegister", "24/7 Register #1", (-38.5, 3.8, -32.2), ry_deg=-90)
    add_robbery_prop(robbery_folder, "Register_2", "ConvenienceRegister", "24/7 Register #2", (-38.5, 3.8, -37.8), ry_deg=-90)

    # 2. ByteTech Electronics (cx=-48, cz=38)
    tech = _add_enterable_building(
        dt, "ByteTech_Electronics", cx=-48, cz=38, w=28, h=13, d=22,
        wall_rgb=(36, 42, 56), wall_mat="Slate",
        floor_rgb=(46, 52, 66), roof_rgb=(28, 32, 44), trim_rgb=(168, 85, 247),
        front_dir="-Z", door_w=8.0, door_h=8.5,
    )
    # Purple neon trim & glass storefront facing -Z (Z = 27)
    tech.add(make_part("NeonTrimL", (-61.8, 6.8, 26.8), (0.4, 12.5, 0.4), (168, 85, 247), "Neon", can_collide=False))
    tech.add(make_part("NeonTrimR", (-34.2, 6.8, 26.8), (0.4, 12.5, 0.4), (168, 85, 247), "Neon", can_collide=False))
    tech.add(make_part("TechWinL", (-57.0, 5.2, 27.0), (6.5, 6.0, 0.45), (110, 175, 240), "Glass", transparency=0.38, can_collide=False))
    tech.add(make_part("TechWinR", (-39.0, 5.2, 27.0), (6.5, 6.0, 0.45), (110, 175, 240), "Glass", transparency=0.38, can_collide=False))
    add_facade_sign(tech, "ByteTechSign", (-48, 12.0, 26.3), (15.5, 2.8, 0.6), "BYTETECH", face="Front", bg_rgb=(20, 18, 36), txt_rgb=(216, 180, 254), border_rgb=(168, 85, 247))
    # 2 Server racks + 2 TechCrate targets
    for i, sx in enumerate((-57.5, -38.5)):
        tech.add(make_part(f"ServerRack_{i+1}", (sx, 4.2, 42.5), (3.2, 7.2, 3.0), (22, 26, 36), "Metal"))
        tech.add(make_part(f"ServerLED_{i+1}", (sx, 5.2, 40.9), (2.2, 4.0, 0.2), (56, 189, 248), "Neon", can_collide=False))
    add_robbery_prop(robbery_folder, "TechCrate_1", "TechCrate", "ByteTech Server Crate #1", (-52.5, 0.65, 43.0), ry_deg=180)
    add_robbery_prop(robbery_folder, "TechCrate_2", "TechCrate", "ByteTech Server Crate #2", (-43.5, 0.65, 43.0), ry_deg=180)

    # 3. Looty Bay Central Bank (cx=0, cz=-126, w=58, h=22, d=40)
    bank = _add_enterable_building(
        dt, "LootyBay_CentralBank", cx=0, cz=-126, w=58, h=22, d=40,
        wall_rgb=(236, 232, 224), wall_mat="Marble",
        floor_rgb=(218, 212, 200), floor_mat="Marble",
        roof_rgb=(188, 182, 172), trim_rgb=(217, 165, 32),
        front_dir="+Z", door_w=12.0, door_h=11.0, base_y=1.2, wall_t=1.6,
    )
    # Wide grand marble steps leading up to Z = -106
    bank.add(make_part("Step1", (0, 0.45, -101.5), (46, 0.5, 9.0), (228, 224, 216), "Marble"))
    bank.add(make_part("Step2", (0, 0.90, -103.5), (44, 0.5, 5.0), (234, 230, 222), "Marble"))
    # 6 tall marble front columns along Z = -104.2
    for idx, col_x in enumerate((-23.0, -15.5, -8.0, 8.0, 15.5, 23.0)):
        bank.add(make_part(f"Column_{idx+1}", (col_x, 11.4, -104.2), (2.4, 20.4, 2.4), (242, 238, 230), "Marble", shape=2))
    # Classical pediment & gold facade sign
    bank.add(make_part("Pediment", (0, 24.4, -105.0), (54, 3.2, 3.2), (232, 226, 216), "Marble"))
    add_facade_sign(bank, "BankSign", (0, 19.2, -104.9), (26.0, 3.6, 0.7), "LOOTY BAY BANK", face="Back", bg_rgb=(24, 30, 44), txt_rgb=(250, 204, 21), border_rgb=(250, 204, 21))
    add_window_row(bank, "BankWinL", -19.0, 10.0, -105.9, count=2, spacing=7.0, win_w=4.0, win_h=7.5, axis="X", glass_rgb=(140, 190, 220))
    add_window_row(bank, "BankWinR", 19.0, 10.0, -105.9, count=2, spacing=7.0, win_w=4.0, win_h=7.5, axis="X", glass_rgb=(140, 190, 220))

    # Interior Teller Counter with bulletproof glass dividers
    bank.add(make_part("TellerCounterL", (-18.5, 3.0, -116.0), (14.0, 3.6, 2.4), (112, 74, 44), "Wood"))
    bank.add(make_part("TellerGlassL", (-18.5, 6.4, -116.0), (13.6, 3.2, 0.3), (170, 220, 245), "Glass", transparency=0.45))
    bank.add(make_part("TellerCounterR", (18.5, 3.0, -116.0), (14.0, 3.6, 2.4), (112, 74, 44), "Wood"))
    bank.add(make_part("TellerGlassR", (18.5, 6.4, -116.0), (13.6, 3.2, 0.3), (170, 220, 245), "Glass", transparency=0.45))

    # Checkered marble lobby rug / inlay in center lobby (Z = -114.5)
    bank.add(make_part("LobbyRugBorder", (0.0, 1.48, -114.5), (16.4, 0.08, 9.6), (186, 146, 42), "Marble", can_collide=False))
    for r_i, rz in enumerate((-116.6, -112.4)):
        for c_i, rx in enumerate((-5.0, 0.0, 5.0)):
            tile_rgb = (242, 238, 228) if (r_i + c_i) % 2 == 0 else (38, 44, 56)
            bank.add(make_part(f"LobbyTile_{r_i}_{c_i}", (rx, 1.53, rz), (4.8, 0.06, 4.0), tile_rgb, "Marble", can_collide=False))

    # Red velvet queue stanchions in front of both teller counters
    for side, sx in (("L", -18.5), ("R", 18.5)):
        bank.add(make_part(f"BankStanchion_{side}1", (sx - 4.8, 2.85, -112.4), (0.35, 2.8, 0.35), (217, 165, 32), "Metal", shape=2, can_collide=False))
        bank.add(make_part(f"BankStanchion_{side}2", (sx + 4.8, 2.85, -112.4), (0.35, 2.8, 0.35), (217, 165, 32), "Metal", shape=2, can_collide=False))
        bank.add(make_part(f"BankVelvetRope_{side}", (sx, 3.55, -112.4), (9.6, 0.22, 0.22), (185, 24, 48), "Fabric", can_collide=False))

    # Decorative glowing red security laser beams (non-collidable Neon bars)
    for i, ly in enumerate((3.2, 5.8, 8.4)):
        bank.add(make_part(f"SecurityLaser_{i+1}", (0, ly, -121.0), (14.0, 0.16, 0.16), (239, 68, 68), "Neon", can_collide=False))

    # Reinforced back vault partition wall at Z = -128 (doorway X: -6..6)
    bank.add(make_part("VaultWallL", (-17.5, 11.8, -128.0), (23.0, 21.2, 2.0), (74, 80, 92), "DiamondPlate"))
    bank.add(make_part("VaultWallR", (17.5, 11.8, -128.0), (23.0, 21.2, 2.0), (74, 80, 92), "DiamondPlate"))
    bank.add(make_part("VaultWallHdr", (0.0, 17.0, -128.0), (12.0, 10.8, 2.0), (74, 80, 92), "DiamondPlate"))

    # 2 Stacked Green Cash Carts inside the Vault next to the 4 BankVaultGold pallets
    for idx, cx_cart in enumerate((-4.4, 4.4), start=1):
        cart = make_folder(f"VaultCashCart_{idx}")
        cart.add(make_part("CartDeck", (cx_cart, 1.95, -140.5), (4.2, 0.4, 2.6), (176, 184, 194), "Metal", can_collide=False))
        cart.add(make_part("CartHandle", (cx_cart + (2.0 if idx == 2 else -2.0), 3.1, -140.5), (0.28, 2.4, 2.5), (150, 158, 168), "Metal", can_collide=False))
        cart.add(make_part("CashStackLow", (cx_cart, 2.75, -140.5), (3.5, 1.2, 2.1), (34, 156, 72), "SmoothPlastic", can_collide=False))
        cart.add(make_part("CashStackTop", (cx_cart, 3.80, -140.5), (2.7, 0.9, 1.7), (52, 188, 92), "SmoothPlastic", can_collide=False))
        bank.add(cart)

    # Workspace-level BankVaultDoor & BankVaultTerminal (referenced directly by RobberySystem)
    vault_door = make_part(
        "BankVaultDoor", (0, 5.8, -128.0), (12.0, 10.4, 1.8), (88, 96, 110), "DiamondPlate",
        children=[
            make_part("VaultWheel", (0, 5.8, -126.9), (3.4, 3.4, 0.5), (217, 165, 32), "Metal", shape=2, rx_deg=90, can_collide=False),
        ],
    )
    ws.add(vault_door)

    vault_terminal = make_part(
        "BankVaultTerminal", (-9.0, 4.0, -126.2), (2.4, 4.2, 1.4), (24, 30, 40), "Metal",
        children=[
            make_surface_sign("TerminalGui", "VAULT HACK\n[E] BREACH", face="Back", bg_rgb=(10, 46, 32), txt_rgb=(74, 222, 128)),
            make_point_light(74, 222, 128, brightness=1.2, rng=14.0),
        ],
    )
    ws.add(vault_terminal)

    # 4 Gleaming 3D Gold Bar Pallets inside the Vault (Z: -144..-130)
    add_robbery_prop(robbery_folder, "BankGold_1", "BankVaultGold", "Central Bank Gold #1", (-12.0, 1.45, -135.0))
    add_robbery_prop(robbery_folder, "BankGold_2", "BankVaultGold", "Central Bank Gold #2", (12.0, 1.45, -135.0))
    add_robbery_prop(robbery_folder, "BankGold_3", "BankVaultGold", "Central Bank Gold #3", (-12.0, 1.45, -141.5))
    add_robbery_prop(robbery_folder, "BankGold_4", "BankVaultGold", "Central Bank Gold #4", (12.0, 1.45, -141.5))

    # 4 Realistic Street ATMs along Downtown sidewalks
    add_robbery_prop(robbery_folder, "ATM_1", "ATM", "Downtown Main Blvd ATM", (-24.0, 0.43, -13.0), ry_deg=0)
    add_robbery_prop(robbery_folder, "ATM_2", "ATM", "ByteTech Sidewalk ATM", (-70.0, 0.43, 13.0), ry_deg=180)
    add_robbery_prop(robbery_folder, "ATM_3", "ATM", "Central Avenue ATM", (-12.5, 0.43, -58.0), ry_deg=90)
    add_robbery_prop(robbery_folder, "ATM_4", "ATM", "West Ave Corner ATM", (-82.5, 0.43, -20.0), ry_deg=-90)

    map_folder.add(dt)


def _build_sunny_beach(map_folder: XmlNode, robbery_folder: XmlNode):
    """District 2 — Sunny Beach: Looty Jewelry, The Grand Hotel, and South Coast Beach Umbrellas."""
    sb = make_folder("District_SunnyBeach")

    # 1. Looty Jewelry (cx=46, cz=-36)
    jewel = _add_enterable_building(
        sb, "Looty_Jewelry", cx=46, cz=-36, w=28, h=13, d=22,
        wall_rgb=(26, 38, 62), wall_mat="Marble",
        floor_rgb=(234, 236, 240), floor_mat="Marble",
        roof_rgb=(20, 28, 46), trim_rgb=(56, 189, 248),
        front_dir="+Z", door_w=8.0, door_h=8.5,
    )
    jewel.add(make_part("JewelWinL", (37.0, 5.2, -25.0), (6.5, 6.2, 0.45), (125, 220, 250), "Glass", transparency=0.35, can_collide=False))
    jewel.add(make_part("JewelWinR", (55.0, 5.2, -25.0), (6.5, 6.2, 0.45), (125, 220, 250), "Glass", transparency=0.35, can_collide=False))
    add_facade_sign(jewel, "JewelrySign", (46, 12.0, -24.3), (17.0, 2.8, 0.6), "LOOTY JEWELRY", face="Back", bg_rgb=(15, 23, 42), txt_rgb=(125, 211, 252), border_rgb=(56, 189, 248))
    jewel.add(make_part("VelvetCarpet", (46, 0.68, -36), (18, 0.08, 14), (153, 27, 46), "Fabric", can_collide=False))
    add_robbery_prop(robbery_folder, "Jewelry_1", "JewelryCase", "Diamond Showcase #1", (38.5, 0.65, -39.5))
    add_robbery_prop(robbery_folder, "Jewelry_2", "JewelryCase", "Diamond Showcase #2", (46.0, 0.65, -41.0))
    add_robbery_prop(robbery_folder, "Jewelry_3", "JewelryCase", "Diamond Showcase #3", (53.5, 0.65, -39.5))

    # 2. The Grand Hotel (cx=-42, cz=122, w=46, h=28, d=30)
    hotel = _add_enterable_building(
        sb, "The_Grand_Hotel", cx=-42, cz=122, w=46, h=28, d=30,
        wall_rgb=(246, 232, 206), wall_mat="SmoothPlastic",
        floor_rgb=(236, 226, 210), floor_mat="Marble",
        roof_rgb=(196, 114, 86), trim_rgb=(234, 179, 8),
        front_dir="-Z", door_w=10.0, door_h=9.0,
    )
    # Warm palm-lined portico canopy facing -Z (Z = 107)
    hotel.add(make_part("PorticoRoof", (-42, 9.6, 102.5), (16.0, 0.9, 8.5), (238, 224, 198), "Marble"))
    hotel.add(make_part("PorticoPillarL", (-48.5, 5.0, 99.0), (1.4, 9.2, 1.4), (242, 234, 218), "Marble"))
    hotel.add(make_part("PorticoPillarR", (-35.5, 5.0, 99.0), (1.4, 9.2, 1.4), (242, 234, 218), "Marble"))
    add_facade_sign(hotel, "GrandHotelSign", (-42, 25.4, 106.3), (24.0, 3.4, 0.7), "THE GRAND HOTEL", face="Front", bg_rgb=(36, 24, 20), txt_rgb=(250, 204, 21), border_rgb=(250, 204, 21))

    # Exterior glass balconies on 2nd & 3rd stories (front -Z face)
    for fl_idx, fy in enumerate((13.0, 20.5)):
        for bx in (-55.0, -29.0):
            hotel.add(make_part(f"BalcFloor_{fl_idx}_{int(bx)}", (bx, fy - 1.6, 105.6), (11.0, 0.5, 2.8), (236, 224, 200), "Concrete"))
            hotel.add(make_part(f"BalcRail_{fl_idx}_{int(bx)}", (bx, fy - 0.2, 104.4), (11.0, 2.2, 0.25), (140, 205, 235), "Glass", transparency=0.45, can_collide=False))
        add_window_row(hotel, f"HotelWin_{fl_idx}", -42.0, fy + 0.5, 106.9, count=4, spacing=10.5, win_w=5.2, win_h=4.6, axis="X", glass_rgb=(135, 195, 225))

    # Marble lobby reception & 2 HotelSafe targets
    hotel.add(make_part("ReceptionDesk", (-42, 2.2, 125.0), (14.0, 3.2, 2.8), (124, 78, 44), "Wood"))
    hotel.add(make_part("ReceptionTop", (-42, 3.9, 125.0), (14.4, 0.35, 3.2), (240, 236, 228), "Marble"))
    add_robbery_prop(robbery_folder, "HotelSafe_1", "HotelSafe", "Grand Hotel VIP Safe #1", (-55.0, 0.65, 131.0), ry_deg=180)
    add_robbery_prop(robbery_folder, "HotelSafe_2", "HotelSafe", "Grand Hotel VIP Safe #2", (-29.0, 0.65, 131.0), ry_deg=180)

    # Beach umbrellas along South Coast (Z = 152)
    umbrella_colors = [(239, 68, 68), (56, 189, 248), (250, 204, 21), (34, 197, 94)]
    for i, ux in enumerate((-86, -54, -22, 18)):
        sb.add(make_part(f"UmbrellaPole_{i+1}", (ux, 3.2, 152), (0.35, 6.2, 0.35), (235, 238, 242), "Metal"))
        sb.add(make_part(f"UmbrellaTop_{i+1}", (ux, 6.2, 152), (6.4, 0.5, 6.4), umbrella_colors[i], "Fabric", ry_deg=15 * i, rz_deg=6, can_collide=False))

    map_folder.add(sb)


def _build_parkside(map_folder: XmlNode, robbery_folder: XmlNode, interact_folder: XmlNode, spawns_folder: XmlNode):
    """District 3 — Parkside: Parkside Plaza, LBPD Police HQ, and Looty Art Gallery."""
    ps = make_folder("District_Parkside")

    # 1. Parkside Plaza (cx=46, cz=38)
    plaza = make_folder("Parkside_Plaza")
    plaza.add(make_part("ParkLawn", (46, 0.46, 38), (62, 0.16, 54), (72, 156, 68), "Grass"))
    plaza.add(make_part("PathEW", (46, 0.56, 38), (62, 0.12, 7.5), (204, 198, 186), "Pavement"))
    plaza.add(make_part("PathNS", (46, 0.56, 38), (7.5, 0.12, 54), (204, 198, 186), "Pavement"))
    # Central tiered water fountain
    plaza.add(make_part("FountainBase", (46, 1.3, 38), (11.0, 1.5, 11.0), (214, 218, 224), "Marble", shape=2))
    plaza.add(make_part("FountainWater", (46, 1.9, 38), (9.4, 0.45, 9.4), (34, 211, 238), "Neon", shape=2, can_collide=False))
    plaza.add(make_part("FountainSpire", (46, 3.6, 38), (2.4, 3.6, 2.4), (222, 226, 232), "Marble", shape=2))
    plaza.add(make_part("FountainTopWater", (46, 5.5, 38), (4.2, 0.4, 4.2), (56, 228, 248), "Neon", shape=2, can_collide=False))
    # Park benches
    add_street_prop(plaza, "bench", 101, 34, 28, ry_deg=0)
    add_street_prop(plaza, "bench", 102, 58, 28, ry_deg=0)
    add_street_prop(plaza, "bench", 103, 34, 48, ry_deg=180)
    add_street_prop(plaza, "bench", 104, 58, 48, ry_deg=180)
    ps.add(plaza)

    # 2. LBPD Police HQ (cx=134, cz=-28 — clear of Main Blvd Z=-9..9, parking lot at X=104, Z=-46)
    lbpd = _add_enterable_building(
        ps, "LBPD_PoliceHQ", cx=134, cz=-28, w=42, h=18, d=32,
        wall_rgb=(198, 204, 212), wall_mat="Concrete",
        floor_rgb=(176, 182, 192), roof_rgb=(74, 82, 96), trim_rgb=(28, 68, 148),
        front_dir="-X", door_w=9.0, door_h=8.5,
    )
    # Navy lower accent band & windows on front (-X) wall
    lbpd.add(make_part("NavyBandN", (112.9, 2.4, -38.5), (0.35, 4.0, 11.0), (24, 58, 128), "SmoothPlastic", can_collide=False))
    lbpd.add(make_part("NavyBandS", (112.9, 2.4, -17.5), (0.35, 4.0, 11.0), (24, 58, 128), "SmoothPlastic", can_collide=False))
    add_window_row(lbpd, "LBPDWin", 112.9, 13.0, -28.0, count=4, spacing=7.5, win_w=4.4, win_h=4.0, axis="Z", glass_rgb=(120, 175, 225))
    add_facade_sign(lbpd, "LBPDSign", (112.3, 16.4, -28.0), (0.7, 3.0, 22.0), "LBPD HEADQUARTERS", face="Left", bg_rgb=(18, 48, 112), txt_rgb=(255, 255, 255), border_rgb=(59, 130, 246))

    # Reception desk PoliceDutyDesk (in interact_folder)
    interact_folder.add(make_part(
        "PoliceDutyDesk", (124.0, 2.2, -28.0), (3.0, 3.2, 9.0), (30, 58, 120), "SmoothPlastic",
        children=[
            make_surface_sign("DutyGui", "POLICE DUTY\n[E] JOIN LBPD", face="Left", bg_rgb=(18, 42, 96), txt_rgb=(255, 255, 255)),
            make_point_light(59, 130, 246, brightness=1.1, rng=14.0),
        ],
    ))

    # Blocky LBPD Desk Officer NPC standing behind PoliceDutyDesk (facing -X toward entrance)
    officer = make_folder("NPC_DeskOfficer")
    ox, oy, oz = 127.0, 0.65, -28.0
    officer.add(make_part("Legs", (ox, oy + 1.1, oz), (1.1, 2.2, 1.9), (18, 32, 68), "SmoothPlastic", can_collide=False))
    officer.add(make_part("Torso", (ox, oy + 3.3, oz), (1.2, 2.2, 2.1), (24, 56, 124), "SmoothPlastic", can_collide=False))
    officer.add(make_part("GoldBadge", (ox - 0.62, oy + 3.75, oz - 0.45), (0.16, 0.52, 0.48), (250, 204, 21), "Metal", can_collide=False))
    officer.add(make_part("ArmL", (ox, oy + 3.25, oz - 1.45), (0.95, 2.0, 0.75), (24, 56, 124), "SmoothPlastic", can_collide=False))
    officer.add(make_part("ArmR", (ox, oy + 3.25, oz + 1.45), (0.95, 2.0, 0.75), (24, 56, 124), "SmoothPlastic", can_collide=False))
    officer.add(make_part("Head", (ox, oy + 5.1, oz), (1.35, 1.35, 1.35), (244, 202, 164), "SmoothPlastic", can_collide=False))
    officer.add(make_part("PoliceCap", (ox, oy + 5.95, oz), (1.55, 0.6, 1.55), (18, 36, 78), "SmoothPlastic", can_collide=False))
    officer.add(make_part("CapVisor", (ox - 0.85, oy + 5.72, oz), (0.55, 0.16, 1.4), (16, 20, 28), "SmoothPlastic", can_collide=False))
    lbpd.add(officer)

    # "MOST WANTED" Corkboard mounted on the South lobby wall (Z = -13.2, facing -Z)
    board = make_folder("MostWantedBoard")
    board.add(make_part("BoardFrame", (126.0, 6.2, -13.1), (8.6, 5.2, 0.3), (108, 72, 42), "Wood", can_collide=False))
    board.add(make_part(
        "BoardCork", (126.0, 6.2, -13.28), (7.8, 4.4, 0.16), (176, 132, 86), "WoodPlanks", can_collide=False,
        children=[
            make_surface_sign("WantedGui", "MOST WANTED\nLOOTY BAY PD", face="Front", bg_rgb=(156, 114, 72), txt_rgb=(255, 245, 225)),
        ],
    ))
    for idx, px in enumerate((123.4, 126.0, 128.6), start=1):
        board.add(make_part(f"WantedPoster_{idx}", (px, 5.05, -13.38), (1.6, 1.8, 0.08), (244, 238, 224), "SmoothPlastic", can_collide=False))
    lbpd.add(board)

    # Real vertical iron-barred Jail Cell inside back-north corner (X: 140..153, Z: -42..-31)
    lbpd.add(make_part("JailWallS", (146.5, 5.2, -31.0), (13.0, 9.6, 0.8), (110, 116, 126), "Concrete"))
    for i in range(6):
        bz = -41.5 + i * 1.9
        lbpd.add(make_part(f"JailBar_{i+1}", (140.2, 5.2, bz), (0.32, 9.6, 0.32), (56, 62, 72), "Metal", shape=2))
    lbpd.add(make_part("JailBench", (150.5, 1.85, -36.5), (2.2, 0.4, 6.4), (130, 136, 146), "Metal"))
    lbpd.add(make_part("JailBenchBack", (151.5, 2.85, -36.5), (0.3, 1.6, 6.4), (116, 122, 132), "Metal", can_collide=False))
    lbpd.add(make_part("JailBenchLegN", (150.5, 1.2, -39.2), (1.8, 1.1, 0.35), (86, 92, 102), "Metal", can_collide=False))
    lbpd.add(make_part("JailBenchLegS", (150.5, 1.2, -33.8), (1.8, 1.1, 0.35), (86, 92, 102), "Metal", can_collide=False))

    # Spawns in spawns_folder
    spawns_folder.add(make_part("JailSpawn", (146.5, 1.2, -36.5), (4.0, 0.4, 4.0), (220, 60, 60), "SmoothPlastic", can_collide=False, transparency=1.0))
    spawns_folder.add(make_part("PoliceSpawn", (118.5, 1.2, -28.0), (4.0, 0.4, 4.0), (59, 130, 246), "SmoothPlastic", can_collide=False, transparency=1.0))

    # PoliceVehiclePad in front parking lot (X=104, Z=-46)
    interact_folder.add(make_part(
        "PoliceVehiclePad", (104.0, 0.48, -46.0), (10.0, 0.3, 14.0), (24, 58, 128), "SmoothPlastic",
        children=[
            make_string_value("PadType", "Police"),
            make_surface_sign("PolPadGui", "LBPD CRUISER\n[E] SPAWN", face="Top", bg_rgb=(18, 46, 108), txt_rgb=(255, 255, 255)),
        ],
    ))

    # Rooftop 'H' Helipad (Y = 18.9)
    lbpd.add(make_part("HelipadDeck", (134, 18.95, -28), (18.0, 0.25, 18.0), (44, 50, 60), "Asphalt"))
    lbpd.add(make_part("HeliH_L", (130.5, 19.12, -28), (1.4, 0.08, 9.0), (250, 204, 21), "SmoothPlastic", can_collide=False))
    lbpd.add(make_part("HeliH_R", (137.5, 19.12, -28), (1.4, 0.08, 9.0), (250, 204, 21), "SmoothPlastic", can_collide=False))
    lbpd.add(make_part("HeliH_Mid", (134.0, 19.12, -28), (6.0, 0.08, 1.4), (250, 204, 21), "SmoothPlastic", can_collide=False))

    # 3. Looty Art Gallery (cx=132, cz=-108, w=34, h=15, d=24)
    art = _add_enterable_building(
        ps, "Looty_ArtGallery", cx=132, cz=-108, w=34, h=15, d=24,
        wall_rgb=(244, 244, 246), wall_mat="Marble",
        floor_rgb=(230, 232, 236), floor_mat="Marble",
        roof_rgb=(220, 224, 230), trim_rgb=(244, 63, 94),
        front_dir="+Z", door_w=9.0, door_h=9.0,
    )
    # Glass skylight roof panel
    art.add(make_part("SkylightGlass", (132, 15.5, -108), (18.0, 0.4, 12.0), (170, 220, 248), "Glass", transparency=0.45))
    add_facade_sign(art, "ArtGallerySign", (132, 13.8, -95.3), (18.0, 2.8, 0.6), "ART GALLERY", face="Back", bg_rgb=(24, 24, 30), txt_rgb=(255, 255, 255), border_rgb=(244, 63, 94))
    # Red velvet rope stanchions
    for i, rx in enumerate((123.0, 141.0)):
        art.add(make_part(f"StanchionL_{i}", (rx - 3.2, 1.9, -109.5), (0.35, 2.8, 0.35), (217, 165, 32), "Metal", shape=2))
        art.add(make_part(f"StanchionR_{i}", (rx + 3.2, 1.9, -109.5), (0.35, 2.8, 0.35), (217, 165, 32), "Metal", shape=2))
        art.add(make_part(f"VelvetRope_{i}", (rx, 2.6, -109.5), (6.4, 0.22, 0.22), (190, 24, 52), "Fabric", can_collide=False))
    # 2 ArtArtifact targets
    add_robbery_prop(robbery_folder, "Art_1", "ArtArtifact", "Crimson Dynasty Canvas", (123.0, 0.65, -114.5))
    add_robbery_prop(robbery_folder, "Art_2", "ArtArtifact", "Golden Bay Sculpture", (141.0, 0.65, -114.5))

    map_folder.add(ps)


def _build_docks(map_folder: XmlNode, interact_folder: XmlNode, spawns_folder: XmlNode):
    """District 4 — Docks: Wooden Pier, Shipping Containers, Speedboat, DocksFence, and Docks Safe House."""
    dk = make_folder("District_Docks")

    # Wooden pier on pilings extending over the southeast bay (X: 118..178, Z: 122..152)
    dk.add(make_part("WoodenPierDeck", (148, 0.35, 136), (62, 0.7, 28), (138, 98, 62), "WoodPlanks"))
    for px in (124, 148, 174):
        for pz in (124, 148):
            dk.add(make_part(f"Piling_{px}_{pz}", (px, -2.5, pz), (1.8, 6.2, 1.8), (92, 66, 44), "Wood", shape=2))

    # Colorful shipping containers (red, blue, orange) + stacked crates
    containers = [
        ("Container_Red", (124, 4.4, 104), (16, 8.0, 7.2), (185, 42, 42), 0),
        ("Container_Blue", (144, 4.4, 104), (16, 8.0, 7.2), (34, 92, 168), 0),
        ("Container_Orange", (134, 12.4, 104), (16, 8.0, 7.2), (218, 108, 32), 6),
    ]
    for cname, cpos, csize, crgb, cry in containers:
        dk.add(make_part(cname, cpos, csize, crgb, "CorrodedMetal", ry_deg=cry))

    dk.add(make_part("DockCrate_1", (156, 2.2, 128), (4.2, 3.6, 4.2), (162, 118, 70), "WoodPlanks"))
    dk.add(make_part("DockCrate_2", (161, 2.2, 128), (4.2, 3.6, 4.2), (148, 106, 62), "WoodPlanks", ry_deg=12))
    dk.add(make_part("DockCrate_3", (158.5, 5.8, 128), (3.8, 3.4, 3.8), (170, 124, 74), "WoodPlanks", ry_deg=-8))

    # Moored stylized 3D speedboat prop floating alongside the pier
    boat = make_folder("MooredSpeedboat")
    boat.add(make_part("Hull", (184, -3.1, 136), (7.0, 2.6, 18.0), (242, 246, 250), "SmoothPlastic"))
    boat.add(make_part("Stripe", (184, -2.5, 136), (7.2, 0.7, 17.6), (220, 38, 38), "SmoothPlastic", can_collide=False))
    boat.add(make_part("Deck", (184, -1.6, 135), (5.8, 0.5, 14.0), (36, 46, 62), "SmoothPlastic"))
    boat.add(make_part("Windshield", (184, -0.5, 132.5), (5.4, 1.8, 2.6), (96, 185, 235), "Glass", transparency=0.35, rx_deg=-24))
    boat.add(make_part("Outboard", (184, -1.8, 145.2), (2.2, 2.4, 1.8), (34, 38, 46), "Metal"))
    dk.add(boat)

    # DocksFence (in interact_folder at (134, 2.5, 136)) — shady green-lit extraction crate
    interact_folder.add(make_part(
        "DocksFence", (134.0, 2.5, 136.0), (5.0, 3.6, 4.0), (32, 48, 38), "WoodPlanks",
        children=[
            make_surface_sign("FenceGui", "DOCKS FENCE (+15%)\n[E] SELL LOOT", face="Front", bg_rgb=(12, 54, 32), txt_rgb=(74, 222, 128)),
            make_point_light(74, 222, 128, brightness=1.5, rng=18.0),
        ],
    ))

    # Shady Fence NPC standing right next to DocksFence (dark hoodie, sunglasses, facing -Z)
    fence_npc = make_folder("NPC_ShadyFence")
    fx, fy, fz = 138.2, 0.70, 135.2
    fence_npc.add(make_part("Legs", (fx, fy + 1.1, fz), (1.9, 2.2, 1.1), (26, 30, 38), "SmoothPlastic", can_collide=False))
    fence_npc.add(make_part("Torso", (fx, fy + 3.3, fz), (2.1, 2.2, 1.2), (38, 42, 52), "Fabric", can_collide=False))
    fence_npc.add(make_part("ArmL", (fx - 1.45, fy + 3.25, fz), (0.75, 2.0, 1.0), (38, 42, 52), "Fabric", can_collide=False))
    fence_npc.add(make_part("ArmR", (fx + 1.45, fy + 3.25, fz), (0.75, 2.0, 1.0), (38, 42, 52), "Fabric", can_collide=False))
    fence_npc.add(make_part("Head", (fx, fy + 5.05, fz), (1.3, 1.3, 1.3), (228, 186, 150), "SmoothPlastic", can_collide=False))
    fence_npc.add(make_part("Hood", (fx, fy + 5.25, fz + 0.18), (1.65, 1.55, 1.45), (30, 34, 44), "Fabric", can_collide=False))
    fence_npc.add(make_part("Sunglasses", (fx, fy + 5.15, fz - 0.66), (1.2, 0.34, 0.18), (10, 12, 16), "Glass", can_collide=False))
    dk.add(fence_npc)

    # Buyable Hideout #2 — Docks Safe House (cx=86, cz=130)
    sh = _add_enterable_building(
        dk, "Docks_SafeHouse", cx=86, cz=130, w=28, h=12, d=22,
        wall_rgb=(138, 72, 56), wall_mat="Brick",
        floor_rgb=(122, 128, 136), roof_rgb=(62, 68, 78), trim_rgb=(245, 158, 11),
        front_dir="-Z", door_w=8.0, door_h=8.5,
    )
    add_facade_sign(sh, "SafeHouseSign", (86, 11.4, 118.3), (20.0, 2.8, 0.6), "DOCKS SAFE HOUSE ($6,000)", face="Front", bg_rgb=(28, 24, 22), txt_rgb=(251, 191, 36), border_rgb=(245, 158, 11))
    # Interior workbench
    sh.add(make_part("Workbench", (86, 2.2, 137.0), (10.0, 3.2, 3.0), (118, 82, 52), "WoodPlanks"))

    # DocksWarehouseSign (interact_folder) & DocksWarehouseSpawn (spawns_folder)
    interact_folder.add(make_part(
        "DocksWarehouseSign", (79.0, 3.2, 118.2), (3.4, 4.4, 0.8), (34, 40, 50), "Metal",
        children=[
            make_string_value("HideoutId", "DocksWarehouse"),
            make_surface_sign("HideoutGui", "DOCKS SAFE HOUSE\n$6,000 [E] BUY", face="Front", bg_rgb=(24, 30, 42), txt_rgb=(251, 191, 36)),
        ],
    ))
    spawns_folder.add(make_part("DocksWarehouseSpawn", (86.0, 1.2, 129.0), (4.0, 0.4, 4.0), (245, 158, 11), "SmoothPlastic", can_collide=False, transparency=1.0))

    map_folder.add(dk)


def _add_traffic_light(parent: XmlNode, idx: int, x: float, z: float, arm_dir_x: float = 1.0):
    """Intersection traffic light: black metal pole + overhead arm + glowing red/yellow/green Neon lamps."""
    tl = make_folder(f"TrafficLight_{idx}")
    pole_rgb = (28, 32, 38)
    tl.add(make_part("Pole", (x, 7.25, z), (0.65, 14.5, 0.65), pole_rgb, "Metal", can_collide=False))
    tl.add(make_part("Arm", (x + arm_dir_x * 4.0, 14.2, z), (8.2, 0.45, 0.45), pole_rgb, "Metal", can_collide=False))
    hx = x + arm_dir_x * 7.2
    tl.add(make_part("SignalBox", (hx, 12.7, z), (1.3, 3.5, 1.15), (22, 26, 32), "Metal", can_collide=False))
    tl.add(make_part("LampRed", (hx, 13.7, z), (0.72, 0.72, 1.3), (239, 68, 68), "Neon", can_collide=False))
    tl.add(make_part("LampYellow", (hx, 12.7, z), (0.72, 0.72, 1.3), (250, 204, 21), "Neon", can_collide=False))
    tl.add(make_part("LampGreen", (hx, 11.7, z), (0.72, 0.72, 1.3), (34, 197, 94), "Neon", can_collide=False))
    parent.add(tl)


def _add_parked_car(parent: XmlNode, idx: int, x: float, z: float, body_rgb: tuple[int, int, int], facing: str = "+X"):
    """Stylized 4-part low-poly parked car (body, tinted cabin, headlights, taillights; can_collide=False)."""
    car = make_folder(f"ParkedCar_{idx}")
    y = 0.25
    if facing in ("+X", "-X"):
        sign = 1.0 if facing == "+X" else -1.0
        car.add(make_part("Body", (x, y + 1.05, z), (8.4, 1.7, 4.4), body_rgb, "SmoothPlastic", can_collide=False))
        car.add(make_part("Cabin", (x - sign * 0.5, y + 2.45, z), (4.4, 1.3, 3.8), (28, 38, 54), "Glass", transparency=0.25, can_collide=False))
        car.add(make_part("Headlights", (x + sign * 4.25, y + 1.15, z), (0.22, 0.52, 3.5), (255, 248, 210), "Neon", can_collide=False))
        car.add(make_part("Taillights", (x - sign * 4.25, y + 1.15, z), (0.22, 0.52, 3.5), (239, 68, 68), "Neon", can_collide=False))
    else:
        sign = 1.0 if facing == "+Z" else -1.0
        car.add(make_part("Body", (x, y + 1.05, z), (4.4, 1.7, 8.4), body_rgb, "SmoothPlastic", can_collide=False))
        car.add(make_part("Cabin", (x, y + 2.45, z - sign * 0.5), (3.8, 1.3, 4.4), (28, 38, 54), "Glass", transparency=0.25, can_collide=False))
        car.add(make_part("Headlights", (x, y + 1.15, z + sign * 4.25), (3.5, 0.52, 0.22), (255, 248, 210), "Neon", can_collide=False))
        car.add(make_part("Taillights", (x, y + 1.15, z - sign * 4.25), (3.5, 0.52, 0.22), (239, 68, 68), "Neon", can_collide=False))
    parent.add(car)


def _build_streetscape_and_waypoints(map_folder: XmlNode, waypoints_folder: XmlNode):
    """Adds streetlamps, traffic lights, parked cars, urban props, curved palm trees, and patrol waypoints WP1..WP10."""
    props = make_folder("LootyBay_Streetscape")

    # 10 Streetlamps along main avenues
    lamps = [
        (-135, -11.5, 0.0), (-65, -11.5, 0.0), (-20, 11.5, 0.0), (30, -11.5, 0.0), (72, 11.5, 0.0),
        (-11.5, -55, 1.0), (11.5, 45, -1.0), (-83.5, -45, -1.0), (78.5, -45, 1.0), (101.5, 45, -1.0),
    ]
    for idx, (lx, lz, arm_x) in enumerate(lamps, start=1):
        add_streetlamp(props, idx, lx, lz, arm_dir_x=arm_x if arm_x != 0.0 else 1.0)

    # 4 Intersection Traffic Lights at the 4 main Downtown/Parkside intersections
    traffic_lights = [
        (-10.5, -10.5, 1.0),   # Central Blvd & Main EW Blvd
        (-84.5, -10.5, -1.0),  # West Ave & Main EW Blvd
        (79.5, -10.5, 1.0),    # East Parkside Ave & Main EW Blvd
        (-10.5, -74.5, 1.0),   # Central Blvd & North Bank Ave
    ]
    for idx, (tx, tz, tdir) in enumerate(traffic_lights, start=1):
        _add_traffic_light(props, idx, tx, tz, arm_dir_x=tdir)

    # 6 Stylized Parked Background Vehicles neatly along curbs (Downtown, Sunny Beach, Parkside)
    parked_cars = [
        (-38.0, -7.0, (210, 42, 48), "+X"),    # Downtown Main Blvd (Crimson Sedan)
        (-62.0, 7.0, (245, 192, 32), "-X"),    # Downtown ByteTech Curb (City Taxi)
        (-28.0, 75.0, (42, 148, 224), "+X"),   # Sunny Beach Grand Hotel Curb (Coastal Blue)
        (34.0, -7.0, (212, 218, 226), "+X"),   # Sunny Beach Jewelry Curb (Pearl Silver)
        (7.0, 32.0, (34, 156, 88), "-Z"),      # Parkside Plaza Curb (Emerald Coupe)
        (83.0, -62.0, (48, 54, 68), "+Z"),     # Parkside / LBPD Ave Curb (Midnight Charcoal)
    ]
    for idx, (cx, cz, crgb, cfacing) in enumerate(parked_cars, start=1):
        _add_parked_car(props, idx, cx, cz, crgb, facing=cfacing)

    # 10 Curved coastal palm trees along Sunny Beach, Main Blvd, and Parkside
    palms = [
        (-102, 146, 1.05), (-68, 148, 1.15), (-34, 148, 1.0), (4, 148, 1.1), (40, 148, 1.0),
        (-15, 96, 0.95), (-68, 96, 0.95), (24, 18, 0.9), (68, 18, 0.9), (24, 58, 0.95),
    ]
    for idx, (px, pz, sc) in enumerate(palms, start=1):
        add_palm_tree(props, idx, px, pz, scale=sc)

    # Urban street props: dumpsters, benches, fire hydrants
    add_street_prop(props, "dumpster", 1, -66.0, -45.0, ry_deg=90)
    add_street_prop(props, "dumpster", 2, -66.0, 45.0, ry_deg=90)
    add_street_prop(props, "dumpster", 3, 64.0, -45.0, ry_deg=90)
    add_street_prop(props, "dumpster", 4, 104.0, 134.0, ry_deg=0)
    add_street_prop(props, "bench", 1, -30.0, -13.0, ry_deg=180)
    add_street_prop(props, "bench", 2, 26.0, -13.0, ry_deg=180)
    add_street_prop(props, "bench", 3, -24.0, 95.0, ry_deg=0)
    add_street_prop(props, "hydrant", 1, -12.0, -12.0)
    add_street_prop(props, "hydrant", 2, 12.0, 12.0)
    add_street_prop(props, "hydrant", 3, -82.0, 12.0)
    add_street_prop(props, "hydrant", 4, 78.0, -72.0)

    # Street-Corner Trash Bins (6) & Cargo Crates (6) scattered cleanly on sidewalks (all can_collide=False)
    trash_coords = [
        (-14.0, -14.0), (14.0, -14.0), (-14.0, 14.0),
        (14.0, 14.0), (-14.0, 94.0), (76.0, -14.0),
    ]
    for idx, (tx, tz) in enumerate(trash_coords, start=1):
        props.add(make_part(f"TrashBin_{idx}", (tx, 1.55, tz), (1.4, 2.2, 1.4), (36, 78, 54), "Metal", can_collide=False))
        props.add(make_part(f"TrashLid_{idx}", (tx, 2.75, tz), (1.55, 0.3, 1.55), (28, 32, 38), "Metal", can_collide=False))

    crate_specs = [
        (-64.5, 1.65, -24.0, 2.4, 8),
        (-67.4, 1.65, -24.3, 2.4, -12),
        (-68.0, 1.65, 108.0, 2.5, 4),
        (-68.0, 4.05, 108.0, 2.2, 18),
        (76.0, 1.65, 96.0, 2.4, -6),
        (78.9, 1.65, 96.4, 2.4, 14),
    ]
    for idx, (cx, cy, cz, csz, cry) in enumerate(crate_specs, start=1):
        props.add(make_part(f"StreetCrate_{idx}", (cx, cy, cz), (csz, csz, csz), (158, 114, 68), "WoodPlanks", ry_deg=cry, can_collide=False))

    map_folder.add(props)

    # Patrol Waypoints WP1..WP10 (all X >= -110, safely outside Desert Safe Zone)
    wps = [
        ("WP1", (-95.0, 1.5, 0.0)),
        ("WP2", (0.0, 1.5, 0.0)),
        ("WP3", (90.0, 1.5, 0.0)),
        ("WP4", (90.0, 1.5, -85.0)),
        ("WP5", (0.0, 1.5, -85.0)),
        ("WP6", (-95.0, 1.5, -85.0)),
        ("WP7", (-95.0, 1.5, 82.0)),
        ("WP8", (0.0, 1.5, 82.0)),
        ("WP9", (90.0, 1.5, 82.0)),
        ("WP10", (104.0, 1.5, -28.0)),
    ]
    for wname, wpos in wps:
        waypoints_folder.add(make_part(wname, wpos, (2.0, 2.0, 2.0), (59, 130, 246), "SmoothPlastic", can_collide=False, transparency=1.0))


def build_looty_bay(ws, map_folder, robbery_folder, interact_folder, spawns_folder, waypoints_folder):
    """Builds the entire 4-district Looty Bay Island, ocean, skyline, robbery targets, and waypoints."""
    _build_ocean_and_roads(map_folder)
    _build_skyline_towers(map_folder)
    _build_downtown(ws, map_folder, robbery_folder)
    _build_sunny_beach(map_folder, robbery_folder)
    _build_parkside(map_folder, robbery_folder, interact_folder, spawns_folder)
    _build_docks(map_folder, interact_folder, spawns_folder)
    _build_streetscape_and_waypoints(map_folder, waypoints_folder)
