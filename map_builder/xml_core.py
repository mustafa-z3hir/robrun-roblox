"""
map_builder/xml_core.py
High-craft Roblox .rbxlx XML builder primitives:
Parts, Wedges, Cylinders, SurfaceGui architectural signs, windows, doors,
awnings, palm trees, streetlamps, urban props, and atmospheric lighting.
"""

import math
import xml.sax.saxutils as saxutils

MAT = {
    "Plastic": 256,
    "SmoothPlastic": 272,
    "Neon": 288,
    "Wood": 512,
    "WoodPlanks": 528,
    "Marble": 784,
    "Slate": 800,
    "Concrete": 816,
    "Granite": 832,
    "Brick": 848,
    "Pebble": 864,
    "Cobblestone": 880,
    "Rock": 896,
    "Sandstone": 912,
    "DiamondPlate": 1040,
    "CorrodedMetal": 1072,
    "Metal": 1088,
    "Grass": 1280,
    "Sand": 1296,
    "Fabric": 1312,
    "Asphalt": 1376,
    "Pavement": 1392,
    "Glass": 1568,
}

# NormalId enum tokens for SurfaceGui Face
FACE = {
    "Right": 0,   # +X
    "Top": 1,     # +Y
    "Back": 2,    # +Z
    "Left": 3,    # -X
    "Bottom": 4,  # -Y
    "Front": 5,   # -Z
}

_ref_counter = 0


def reset_refs():
    global _ref_counter
    _ref_counter = 0


def get_ref_count() -> int:
    return _ref_counter


def next_ref() -> str:
    global _ref_counter
    _ref_counter += 1
    return f"RBX{_ref_counter:06X}"


def esc(text: str) -> str:
    return saxutils.escape(str(text))


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def color3_uint8(r: int, g: int, b: int) -> int:
    return (0xFF << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)


def cframe_xml(x: float, y: float, z: float, rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> str:
    """Euler XYZ rotation matrix to Roblox CoordinateFrame."""
    ax, ay, az = math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)
    cx, sx = math.cos(ax), math.sin(ax)
    cy, sy = math.cos(ay), math.sin(ay)
    cz, sz = math.cos(az), math.sin(az)

    # R = Ry * Rx * Rz (standard yaw-pitch-roll)
    r00 = cy * cz + sy * sx * sz
    r01 = -cy * sz + sy * sx * cz
    r02 = sy * cx
    r10 = cx * sz
    r11 = cx * cz
    r12 = -sx
    r20 = -sy * cz + cy * sx * sz
    r21 = sy * sz + cy * sx * cz
    r22 = cy * cx

    return (
        f'<CoordinateFrame name="CFrame">'
        f"<X>{x:.3f}</X><Y>{y:.3f}</Y><Z>{z:.3f}</Z>"
        f"<R00>{r00:.5f}</R00><R01>{r01:.5f}</R01><R02>{r02:.5f}</R02>"
        f"<R10>{r10:.5f}</R10><R11>{r11:.5f}</R11><R12>{r12:.5f}</R12>"
        f"<R20>{r20:.5f}</R20><R21>{r21:.5f}</R21><R22>{r22:.5f}</R22>"
        f"</CoordinateFrame>"
    )


def vector3_xml(name: str, x: float, y: float, z: float) -> str:
    return f'<Vector3 name="{name}"><X>{x:.3f}</X><Y>{y:.3f}</Y><Z>{z:.3f}</Z></Vector3>'


def color3_xml(name: str, r: int, g: int, b: int) -> str:
    return f'<Color3 name="{name}"><R>{r/255.0:.4f}</R><G>{g/255.0:.4f}</G><B>{b/255.0:.4f}</B></Color3>'


class XmlNode:
    def __init__(self, class_name: str, name: str, props: list[str] | None = None, children: list["XmlNode"] | None = None):
        self.class_name = class_name
        self.name = name
        self.ref = next_ref()
        self.props = props or []
        self.children = children or []

    def add(self, child: "XmlNode") -> "XmlNode":
        self.children.append(child)
        return child

    def render(self, indent: int = 1) -> str:
        pad = "  " * indent
        lines = [f'{pad}<Item class="{self.class_name}" referent="{self.ref}">']
        lines.append(f"{pad}  <Properties>")
        lines.append(f'{pad}    <string name="Name">{esc(self.name)}</string>')
        for p in self.props:
            lines.append(f"{pad}    {p}")
        lines.append(f"{pad}  </Properties>")
        for ch in self.children:
            lines.append(ch.render(indent + 1))
        lines.append(f"{pad}</Item>")
        return "\n".join(lines)


def make_folder(name: str, children: list[XmlNode] | None = None) -> XmlNode:
    return XmlNode("Folder", name, [], children or [])


def make_string_value(name: str, value: str) -> XmlNode:
    return XmlNode("StringValue", name, [f'<string name="Value">{esc(value)}</string>'])


def make_script(class_name: str, name: str, file_path: str) -> XmlNode:
    with open(file_path, "r", encoding="utf-8") as f:
        source = f.read()
    return XmlNode(class_name, name, [
        f'<ProtectedString name="Source">{cdata(source)}</ProtectedString>'
    ])


def make_team(name: str, brick_color_id: int, auto_assignable: bool = False) -> XmlNode:
    return XmlNode("Team", name, [
        f'<bool name="AutoAssignable">{"true" if auto_assignable else "false"}</bool>',
        f'<int name="TeamColor">{brick_color_id}</int>',
    ])


def make_point_light(r: int, g: int, b: int, brightness: float = 1.6, rng: float = 24.0) -> XmlNode:
    return XmlNode("PointLight", "Light", [
        color3_xml("Color", r, g, b),
        f'<float name="Brightness">{brightness:.2f}</float>',
        f'<float name="Range">{rng:.1f}</float>',
        '<bool name="Shadows">false</bool>',
    ])


def make_surface_sign(
    name: str,
    text: str,
    face: str = "Front",
    bg_rgb=(15, 23, 42),
    txt_rgb=(255, 255, 255),
    bg_trans: float = 0.0,
) -> XmlNode:
    """Crisp architectural SurfaceGui sign mounted flush on a Part face (no ugly floating billboards!)."""
    lbl = XmlNode("TextLabel", "Label", [
        '<UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>',
        color3_xml("BackgroundColor3", *bg_rgb),
        f'<float name="BackgroundTransparency">{bg_trans:.2f}</float>',
        color3_xml("TextColor3", *txt_rgb),
        '<token name="Font">19</token>',  # GothamBold
        '<bool name="TextScaled">true</bool>',
        f'<string name="Text">{esc(text)}</string>',
    ])
    return XmlNode("SurfaceGui", name, [
        f'<token name="Face">{FACE.get(face, 5)}</token>',
        '<float name="LightInfluence">0.2</float>',
        '<float name="Brightness">1.4</float>',
        '<Vector2 name="CanvasSize"><X>600</X><Y>140</Y></Vector2>',
        '<bool name="SizingMode">false</bool>',
    ], [lbl])


def make_part(
    name: str,
    pos: tuple[float, float, float],
    size: tuple[float, float, float],
    rgb: tuple[int, int, int],
    material: str = "SmoothPlastic",
    anchored: bool = True,
    can_collide: bool = True,
    transparency: float = 0.0,
    ry_deg: float = 0.0,
    rx_deg: float = 0.0,
    rz_deg: float = 0.0,
    shape: int | None = None,  # 0=Ball, 1=Block, 2=Cylinder
    class_name: str = "Part",
    cast_shadow: bool | None = None,
    can_touch: bool = False,
    extra_props: list[str] | None = None,
    children: list[XmlNode] | None = None,
) -> XmlNode:
    # Auto-optimize: non-collidable decorative parts don't cast expensive shadows
    shadow = can_collide if cast_shadow is None else cast_shadow
    props = [
        f'<bool name="Anchored">{"true" if anchored else "false"}</bool>',
        f'<bool name="CanCollide">{"true" if can_collide else "false"}</bool>',
        f'<bool name="CanTouch">{"true" if can_touch else "false"}</bool>',
        f'<bool name="CastShadow">{"true" if shadow else "false"}</bool>',
        cframe_xml(pos[0], pos[1], pos[2], rx_deg, ry_deg, rz_deg),
        vector3_xml("size", size[0], size[1], size[2]),
        f'<Color3uint8 name="Color3uint8">{color3_uint8(*rgb)}</Color3uint8>',
        f'<token name="Material">{MAT.get(material, 272)}</token>',
        f'<float name="Transparency">{transparency:.2f}</float>',
        '<token name="TopSurface">0</token>',
        '<token name="BottomSurface">0</token>',
    ]
    if shape is not None and class_name == "Part":
        props.append(f'<token name="shape">{shape}</token>')
    if extra_props:
        props.extend(extra_props)
    return XmlNode(class_name, name, props, children or [])


def add_facade_sign(
    parent: XmlNode,
    name: str,
    pos: tuple[float, float, float],
    size: tuple[float, float, float],
    text: str,
    face: str = "Back",
    bg_rgb=(18, 22, 32),
    txt_rgb=(250, 204, 21),
    border_rgb: tuple[int, int, int] | None = None,
    ry_deg: float = 0.0,
):
    """Creates a realistic 3D framed storefront sign mounted on a building."""
    children = [make_surface_sign("SignGui", text, face=face, bg_rgb=bg_rgb, txt_rgb=txt_rgb)]
    if border_rgb:
        children.append(make_point_light(*border_rgb, brightness=0.8, rng=16.0))
    parent.add(make_part(name, pos, size, bg_rgb, "Metal", ry_deg=ry_deg, children=children))
    if border_rgb:
        # Subtle neon underline bar
        parent.add(make_part(
            f"{name}_Bar",
            (pos[0], pos[1] - size[1] * 0.5 - 0.18, pos[2]),
            (size[0] + 0.4, 0.28, size[2] + 0.2),
            border_rgb,
            "Neon",
            ry_deg=ry_deg,
            can_collide=False,
        ))


def add_window_row(
    parent: XmlNode,
    prefix: str,
    cx: float,
    cy: float,
    cz: float,
    count: int,
    spacing: float,
    win_w: float,
    win_h: float,
    axis: str = "X",  # "X" means wall runs along X (windows spread along X); "Z" spreads along Z
    glass_rgb=(120, 175, 210),
    frame_rgb=(30, 36, 46),
):
    """Adds a clean row of framed glass windows flush onto a wall."""
    start = -((count - 1) * spacing) / 2.0
    for i in range(count):
        off = start + i * spacing
        if axis == "X":
            wx, wz = cx + off, cz
            g_size = (win_w, win_h, 0.35)
            f_size = (win_w + 0.45, win_h + 0.45, 0.22)
        else:
            wx, wz = cx, cz + off
            g_size = (0.35, win_h, win_w)
            f_size = (0.22, win_h + 0.45, win_w + 0.45)
        parent.add(make_part(f"{prefix}_F{i}", (wx, cy, wz), f_size, frame_rgb, "Metal", can_collide=False))
        parent.add(make_part(f"{prefix}_G{i}", (wx, cy, wz), g_size, glass_rgb, "Glass", transparency=0.35, can_collide=False))


def add_palm_tree(parent: XmlNode, idx: int, x: float, z: float, scale: float = 1.0):
    """Stylized multi-segment curved coastal palm tree."""
    t = make_folder(f"Palm_{idx}")
    h = 15.0 * scale
    t.add(make_part("Trunk1", (x, h * 0.25, z), (1.4 * scale, h * 0.52, 1.4 * scale), (124, 86, 52), "Wood", rz_deg=4))
    t.add(make_part("Trunk2", (x - 0.5 * scale, h * 0.72, z), (1.1 * scale, h * 0.50, 1.1 * scale), (138, 96, 58), "Wood", rz_deg=9))
    top_x, top_y, top_z = x - 1.1 * scale, h * 0.96, z
    for ang in (0, 60, 120, 180, 240, 300):
        rad = math.radians(ang)
        fx = top_x + math.cos(rad) * 3.8 * scale
        fz = top_z + math.sin(rad) * 3.8 * scale
        t.add(make_part(
            f"Frond_{ang}",
            (fx, top_y, fz),
            (7.2 * scale, 0.45 * scale, 2.1 * scale),
            (42, 148, 62),
            "Grass",
            can_collide=False,
            ry_deg=-ang,
            rz_deg=-14,
        ))
    parent.add(t)


def add_streetlamp(parent: XmlNode, idx: int, x: float, z: float, arm_dir_x: float = 1.0):
    """Sleek urban streetlamp with warm glowing bulb (no expensive shadows)."""
    s = make_folder(f"Lamp_{idx}")
    s.add(make_part("Pole", (x, 7.0, z), (0.55, 14.0, 0.55), (45, 52, 64), "Metal"))
    s.add(make_part("Arm", (x + arm_dir_x * 1.8, 13.8, z), (3.8, 0.35, 0.4), (45, 52, 64), "Metal", can_collide=False))
    s.add(make_part("Bulb", (x + arm_dir_x * 3.3, 13.4, z), (1.2, 0.35, 0.7), (255, 232, 165), "Neon", can_collide=False))
    parent.add(s)


def add_street_prop(parent: XmlNode, kind: str, idx: int, x: float, z: float, ry_deg: float = 0.0):
    """Adds low-poly urban detail: dumpster, bench, fire hydrant, cactus, or rock."""
    if kind == "dumpster":
        d = make_folder(f"Dumpster_{idx}")
        d.add(make_part("Body", (x, 2.0, z), (5.0, 3.4, 3.2), (32, 92, 58), "Metal", ry_deg=ry_deg))
        d.add(make_part("Lid", (x, 3.85, z), (5.2, 0.35, 3.4), (24, 28, 34), "Plastic", ry_deg=ry_deg))
        parent.add(d)
    elif kind == "bench":
        b = make_folder(f"Bench_{idx}")
        b.add(make_part("Seat", (x, 1.5, z), (5.4, 0.35, 1.6), (130, 82, 46), "Wood", ry_deg=ry_deg))
        b.add(make_part("Back", (x, 2.4, z - 0.65), (5.4, 1.2, 0.3), (130, 82, 46), "Wood", ry_deg=ry_deg))
        parent.add(b)
    elif kind == "hydrant":
        parent.add(make_part(f"Hydrant_{idx}", (x, 1.4, z), (1.0, 2.4, 1.0), (200, 36, 36), "Metal", shape=2))
    elif kind == "cactus":
        c = make_folder(f"Cactus_{idx}")
        c.add(make_part("Stem", (x, 3.8, z), (1.2, 7.6, 1.2), (62, 128, 66), "SmoothPlastic"))
        c.add(make_part("ArmL", (x - 1.3, 4.4, z), (1.6, 0.9, 0.9), (62, 128, 66), "SmoothPlastic"))
        c.add(make_part("ArmLUp", (x - 1.9, 5.6, z), (0.9, 2.4, 0.9), (62, 128, 66), "SmoothPlastic"))
        c.add(make_part("ArmR", (x + 1.3, 3.4, z), (1.5, 0.9, 0.9), (62, 128, 66), "SmoothPlastic"))
        c.add(make_part("ArmRUp", (x + 1.8, 4.5, z), (0.9, 2.0, 0.9), (62, 128, 66), "SmoothPlastic"))
        parent.add(c)
    elif kind == "rock":
        parent.add(make_part(f"Rock_{idx}", (x, 1.8, z), (6.5, 3.8, 5.2), (168, 134, 102), "Sandstone", ry_deg=ry_deg))


def add_robbery_prop(
    parent: XmlNode,
    name: str,
    rob_type: str,
    display_name: str,
    pos: tuple[float, float, float],
    ry_deg: float = 0.0,
):
    """Creates a realistic multi-part 3D robbable object (ATM, Register, Jewelry Case, Tech Crate, Gold Pallet, Safe, Art Pedestal)."""
    x, y, z = pos
    if rob_type == "ATM":
        base = make_part(
            name, (x, y + 2.8, z), (2.4, 5.6, 2.0), (28, 38, 52), "Metal", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_surface_sign("ATMScreen", "LOOTY ATM\n[E] ROB", face="Back", bg_rgb=(12, 82, 58), txt_rgb=(110, 231, 183)),
            ]
        )
        parent.add(base)
        return base

    elif rob_type == "ConvenienceRegister":
        base = make_part(
            name, (x, y + 0.7, z), (2.2, 1.3, 1.8), (48, 56, 68), "Metal", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_surface_sign("RegScreen", "$ CASH $", face="Back", bg_rgb=(15, 23, 42), txt_rgb=(74, 222, 128)),
            ]
        )
        parent.add(base)
        return base

    elif rob_type == "JewelryCase":
        # Glass pedestal with glowing 3D diamond inside
        base = make_part(
            name, (x, y + 2.0, z), (3.6, 3.6, 3.6), (175, 225, 250), "Glass", transparency=0.45, ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_part("Pedestal", (x, y + 0.9, z), (3.4, 1.8, 3.4), (24, 30, 42), "Marble", can_collide=False),
                make_part("Diamond", (x, y + 2.5, z), (1.1, 1.1, 1.1), (56, 189, 248), "Neon", rx_deg=45, ry_deg=45, can_collide=False),
            ]
        )
        parent.add(base)
        return base

    elif rob_type == "TechCrate":
        base = make_part(
            name, (x, y + 1.5, z), (3.8, 2.8, 2.8), (30, 34, 46), "Metal", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_part("LedStrip", (x, y + 2.6, z), (3.9, 0.25, 2.9), (168, 85, 247), "Neon", can_collide=False),
            ]
        )
        parent.add(base)
        return base

    elif rob_type == "BankVaultGold":
        # Wooden pallet + stacked gleaming 24K gold bars!
        base = make_part(
            name, (x, y + 1.4, z), (4.6, 2.4, 3.4), (245, 194, 32), "Metal", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_part("Pallet", (x, y + 0.2, z), (5.0, 0.4, 3.8), (130, 92, 52), "WoodPlanks", can_collide=False),
                make_part("GoldTop", (x, y + 2.75, z), (3.4, 0.7, 2.2), (255, 215, 45), "Neon", can_collide=False),
            ]
        )
        parent.add(base)
        return base

    elif rob_type == "HotelSafe":
        base = make_part(
            name, (x, y + 1.8, z), (2.8, 3.6, 2.6), (52, 60, 74), "DiamondPlate", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_surface_sign("SafeDial", "SAFE", face="Back", bg_rgb=(30, 36, 46), txt_rgb=(250, 204, 21)),
            ]
        )
        parent.add(base)
        return base

    else:  # ArtArtifact
        base = make_part(
            name, (x, y + 2.4, z), (3.8, 4.4, 2.6), (225, 232, 240), "Marble", ry_deg=ry_deg,
            children=[
                make_string_value("RobberyType", rob_type),
                make_string_value("DisplayName", display_name),
                make_part("GoldFrame", (x, y + 3.4, z), (2.8, 2.2, 0.4), (217, 165, 32), "Metal", can_collide=False),
                make_part("Artifact", (x, y + 3.4, z), (2.2, 1.6, 0.5), (244, 63, 94), "Neon", can_collide=False),
            ]
        )
        parent.add(base)
        return base
