#!/usr/bin/env python3
"""1인칭 총기 모형 씬(scenes/weapons/*.tscn) 8종을 만든다:  python3 tools/greybox/gen_weapon_scenes.py

코드로 만든 임시 모델이다 — 상자·원통 조각으로 총열·총몸·손잡이·탄창·개머리판·조준기를 나누고, 양팔을 붙인다.
총은 -Z 를 향하고, 총열 축은 y = 0.05. 조준선 높이(가늠자 윗면)는 data/weapons/*.tres 의 viewmodel_ads_position.y 와 맞춘다
(조준하면 조준선이 화면 한가운데에 온다). 실제 모델이 들어오면 Viewmodel 아래의 조각만 바꾸면 된다
— Muzzle / MuzzleFlash / Eject 노드는 유지한다.

개머리판은 실제보다 짧다: 조준하면 총이 카메라 쪽으로 당겨지므로(viewmodel_ads_position.z), 뒤끝이
카메라에서 15cm 안으로 들어오면 화면 아래를 크게 가린다. 뒤끝 z 는 (-ads z) - 0.15 를 넘기지 않는다.
"""
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BARREL_Y = 0.05

MATERIALS = {
    "metal": ("Color(0.13, 0.135, 0.145, 1)", 0.7, 0.42),
    "polymer": ("Color(0.085, 0.09, 0.095, 1)", 0.0, 0.85),
    "tan": ("Color(0.36, 0.3, 0.2, 1)", 0.0, 0.8),
    "wood": ("Color(0.3, 0.19, 0.11, 1)", 0.0, 0.7),
    "olive": ("Color(0.2, 0.23, 0.16, 1)", 0.0, 0.85),
    "sleeve": ("Color(0.22, 0.25, 0.19, 1)", 0.0, 0.95),
    "glove": ("Color(0.46, 0.39, 0.27, 1)", 0.0, 0.85),
    "glove_pad": ("Color(0.2, 0.19, 0.17, 1)", 0.0, 0.8),
    "red": ("Color(0.55, 0.1, 0.08, 1)", 0.0, 0.7),
}


def fmt(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if abs(v) > 1e-9 else "0"


def xform(rows, origin):
    return "Transform3D(%s)" % ", ".join(fmt(v) for v in [*rows[0], *rows[1], *rows[2], *origin])


IDENTITY = ((1, 0, 0), (0, 1, 0), (0, 0, 1))
# 원통(기본 Y 축)을 Z 축으로 눕힌다.
ALONG_Z = ((1, 0, 0), (0, 0, -1), (0, 1, 0))


def pitch(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def aligned(a, b):
    """Y 축이 a→b 를 향하는 회전(캡슐·원통용)과 길이."""
    d = [b[i] - a[i] for i in range(3)]
    length = math.sqrt(sum(v * v for v in d))
    y = [v / length for v in d]
    ref = (1, 0, 0) if abs(y[0]) < 0.9 else (0, 0, 1)
    z = [y[1] * ref[2] - y[2] * ref[1], y[2] * ref[0] - y[0] * ref[2], y[0] * ref[1] - y[1] * ref[0]]
    zl = math.sqrt(sum(v * v for v in z))
    z = [v / zl for v in z]
    x = [y[1] * z[2] - y[2] * z[1], y[2] * z[0] - y[0] * z[2], y[0] * z[1] - y[1] * z[0]]
    return ((x[0], y[0], z[0]), (x[1], y[1], z[1]), (x[2], y[2], z[2])), length


class Gun:
    def __init__(self, file, node, data):
        self.file, self.node, self.data = file, node, data
        self.subs, self.nodes, self.count = [], [], 0

    def _mesh(self, text):
        self.count += 1
        mid = f"Mesh_{self.count}"
        self.subs.append(f'[sub_resource type="{text[0]}" id="{mid}"]\n' + "\n".join(text[1:]) + "\n")
        return mid

    def _node(self, name, mid, transform):
        self.nodes.append(f'[node name="{name}" type="MeshInstance3D" parent="Viewmodel"]\ntransform = {transform}\n'
                          f'cast_shadow = 0\nmesh = SubResource("{mid}")\n')

    def box(self, name, size, pos, mat="metal", tilt=0.0):
        mid = self._mesh(["BoxMesh", f'material = SubResource("Mat_{mat}")', "size = Vector3(%s, %s, %s)" % tuple(fmt(v) for v in size)])
        self._node(name, mid, xform(pitch(tilt) if tilt else IDENTITY, pos))

    def tube(self, name, radius, z0, z1, y=BARREL_Y, x=0.0, mat="metal", hollow=False, radius_front=None):
        """z0(뒤) ~ z1(앞) 사이에 놓인 원통. radius 는 뒤쪽, radius_front 는 앞쪽 반지름(눕힌 원통의 윗면이 뒤를 본다)."""
        lines = ["CylinderMesh", f'material = SubResource("Mat_{mat}{"_open" if hollow else ""}")',
                 f"top_radius = {fmt(radius)}", f"bottom_radius = {fmt(radius_front if radius_front is not None else radius)}",
                 f"height = {fmt(abs(z1 - z0))}", "radial_segments = 12", "rings = 1"]
        if hollow:
            lines += ["cap_top = false", "cap_bottom = false"]
        self._node(name, self._mesh(lines), xform(ALONG_Z, (x, y, (z0 + z1) * 0.5)))

    def limb(self, name, a, b, radius, mat):
        rows, length = aligned(a, b)
        mid = self._mesh(["CapsuleMesh", f'material = SubResource("Mat_{mat}")', f"radius = {fmt(radius)}",
                          f"height = {fmt(length + radius * 2)}", "radial_segments = 10", "rings = 4"])
        self._node(name, mid, xform(rows, [(a[i] + b[i]) * 0.5 for i in range(3)]))

    def ball(self, name, radius, pos, mat):
        mid = self._mesh(["SphereMesh", f'material = SubResource("Mat_{mat}")', f"radius = {fmt(radius)}",
                          f"height = {fmt(radius * 2)}", "radial_segments = 10", "rings = 5"])
        self._node(name, mid, xform(IDENTITY, pos))

    def right_hand(self, grip):
        """손잡이를 쥔 오른손: 손바닥은 손잡이 뒤, 세 손가락은 앞을 감고, 검지는 방아쇠 쪽으로 뻗고, 엄지는 왼쪽에 걸친다."""
        x, y, z = grip
        self.box("HandRightPalm", (0.052, 0.082, 0.034), (x + 0.004, y - 0.004, z + 0.03), "glove")
        self.box("HandRightKnuckles", (0.056, 0.03, 0.03), (x + 0.004, y + 0.03, z + 0.022), "glove_pad")
        for i in range(3):
            self.box(f"HandRightFinger{i}", (0.058, 0.019, 0.022), (x + 0.002, y + 0.008 - i * 0.023, z - 0.026), "glove")
        self.box("HandRightIndex", (0.017, 0.017, 0.066), (x + 0.024, y + 0.036, z - 0.03), "glove")
        self.box("HandRightThumb", (0.018, 0.02, 0.052), (x - 0.026, y + 0.03, z - 0.004), "glove")
        wrist = (x + 0.01, y - 0.02, z + 0.06)
        self.limb("WristRight", (wrist[0], wrist[1], wrist[2] - 0.01), (wrist[0] + 0.012, wrist[1] - 0.018, wrist[2] + 0.03), 0.036, "glove_pad")
        self.limb("ArmRight", (wrist[0] + 0.012, wrist[1] - 0.02, wrist[2] + 0.035), (x + 0.13, y - 0.2, z + 0.4), 0.043, "sleeve")

    def support_hand(self, support):
        """총열덮개를 아래에서 받친 왼손: 손바닥이 밑을 받치고 네 손가락이 오른쪽으로 감아 올라온다."""
        x, y, z = support
        self.box("HandLeftPalm", (0.062, 0.03, 0.088), (x - 0.004, y - 0.04, z), "glove")
        for i in range(4):
            self.box(f"HandLeftFinger{i}", (0.02, 0.056, 0.019), (x + 0.03, y - 0.014, z - 0.033 + i * 0.022), "glove")
        self.box("HandLeftSide", (0.022, 0.052, 0.086), (x - 0.036, y - 0.02, z), "glove")
        self.box("HandLeftThumb", (0.02, 0.022, 0.07), (x - 0.036, y + 0.014, z - 0.022), "glove")
        wrist = (x - 0.02, y - 0.05, z + 0.05)
        self.limb("WristLeft", wrist, (wrist[0] - 0.02, wrist[1] - 0.012, wrist[2] + 0.035), 0.036, "glove_pad")
        self.limb("ArmLeft", (wrist[0] - 0.024, wrist[1] - 0.016, wrist[2] + 0.04), (x - 0.27, y - 0.21, z + 0.52), 0.043, "sleeve")

    def wrap_hand(self, grip):
        """권총: 왼손이 오른손을 감싸 쥔다."""
        x, y, z = grip
        self.box("HandLeftPalm", (0.03, 0.08, 0.05), (x - 0.04, y - 0.012, z + 0.012), "glove")
        for i in range(3):
            self.box(f"HandLeftFinger{i}", (0.07, 0.018, 0.02), (x - 0.004, y + 0.002 - i * 0.023, z - 0.044), "glove")
        self.box("HandLeftThumb", (0.018, 0.02, 0.06), (x - 0.03, y + 0.046, z - 0.02), "glove")
        wrist = (x - 0.05, y - 0.03, z + 0.05)
        self.limb("WristLeft", wrist, (wrist[0] - 0.02, wrist[1] - 0.014, wrist[2] + 0.03), 0.036, "glove_pad")
        self.limb("ArmLeft", (wrist[0] - 0.024, wrist[1] - 0.018, wrist[2] + 0.035), (x - 0.26, y - 0.21, z + 0.46), 0.043, "sleeve")

    def arms(self, grip, support):
        """오른손은 손잡이, 왼손은 총열덮개를 쥔다(권총은 support 없이 두 손으로 감싼다). 팔뚝은 화면 아래 바깥으로 뻗는다."""
        self.right_hand(grip)
        if support is not None:
            self.support_hand(support)
        else:
            self.wrap_hand(grip)

    def iron_sights(self, sight_y, rear_z, front_z, base_y):
        """가늠자(두 기둥)와 가늠쇠. 윗면이 sight_y 에 온다."""
        h_rear = sight_y - base_y
        for side, x in (("Left", -0.009), ("Right", 0.009)):
            self.box(f"RearSight{side}", (0.006, h_rear, 0.012), (x, base_y + h_rear * 0.5, rear_z))
        self.box("FrontSight", (0.004, h_rear, 0.008), (0, base_y + h_rear * 0.5 - 0.001, front_z))

    def scope(self, sight_y, z_back, z_front, radius):
        """속이 빈 통 — 조준하면 통 안으로 본다."""
        self.tube("ScopeTube", radius, z_back, z_front, y=sight_y, hollow=True)
        self.tube("ScopeBellFront", radius, z_front, z_front - 0.05, y=sight_y, hollow=True, radius_front=radius * 1.35)
        self.tube("ScopeBellRear", radius * 1.2, z_back + 0.03, z_back, y=sight_y, hollow=True, radius_front=radius)
        for i, z in enumerate((z_back * 0.5 + z_front * 0.5 + 0.05, z_back * 0.5 + z_front * 0.5 - 0.05)):
            self.box(f"ScopeMount{i}", (0.014, sight_y - radius - 0.085, 0.02), (0, (sight_y - radius + 0.085) * 0.5, z))

    def write(self, muzzle_z, eject, flash_scale):
        mats = []
        for key, (color, metallic, rough) in MATERIALS.items():
            mats.append(f'[sub_resource type="StandardMaterial3D" id="Mat_{key}"]\nalbedo_color = {color}\nmetallic = {metallic}\nroughness = {rough}\n')
        mats.append('[sub_resource type="StandardMaterial3D" id="Mat_metal_open"]\ncull_mode = 2\nalbedo_color = Color(0.1, 0.105, 0.115, 1)\nmetallic = 0.7\nroughness = 0.4\n')
        flash = '''[sub_resource type="Gradient" id="Grad_flash"]
offsets = PackedFloat32Array(0, 0.35, 1)
colors = PackedColorArray(1, 0.97, 0.85, 1, 1, 0.7, 0.3, 0.7, 1, 0.45, 0.1, 0)

[sub_resource type="GradientTexture2D" id="Tex_flash"]
gradient = SubResource("Grad_flash")
width = 64
height = 64
fill = 1
fill_from = Vector2(0.5, 0.5)
fill_to = Vector2(1, 0.5)

[sub_resource type="StandardMaterial3D" id="Mat_flash"]
transparency = 1
blend_mode = 1
cull_mode = 2
shading_mode = 0
albedo_texture = SubResource("Tex_flash")

[sub_resource type="QuadMesh" id="Mesh_flash_front"]
material = SubResource("Mat_flash")
size = Vector2(0.2, 0.2)

[sub_resource type="QuadMesh" id="Mesh_flash_side"]
material = SubResource("Mat_flash")
size = Vector2(0.11, 0.3)
'''
        out = ["[gd_scene format=3]", "",
               '[ext_resource type="Script" path="res://scripts/weapons/weapon.gd" id="1_weapon"]',
               f'[ext_resource type="Resource" path="res://data/weapons/{self.data}.tres" id="2_data"]',
               '[ext_resource type="Script" path="res://scripts/weapons/weapon_viewmodel.gd" id="3_view"]', "",
               "\n".join(mats), flash, "\n".join(self.subs),
               f'[node name="{self.node}" type="Node3D"]', 'script = ExtResource("1_weapon")', 'data = ExtResource("2_data")', "",
               '[node name="Viewmodel" type="Node3D" parent="." node_paths=PackedStringArray("weapon", "muzzle_flash", "eject_point")]',
               'script = ExtResource("3_view")', 'weapon = NodePath("..")', 'muzzle_flash = NodePath("Muzzle/MuzzleFlash")',
               'eject_point = NodePath("Eject")', "", "\n".join(self.nodes),
               '[node name="Eject" type="Marker3D" parent="Viewmodel"]', f"transform = {xform(IDENTITY, eject)}", "",
               '[node name="Muzzle" type="Marker3D" parent="Viewmodel"]', f"transform = {xform(IDENTITY, (0, BARREL_Y, muzzle_z))}", "",
               '[node name="MuzzleFlash" type="Node3D" parent="Viewmodel/Muzzle"]', "visible = false", "",
               '[node name="Front" type="MeshInstance3D" parent="Viewmodel/Muzzle/MuzzleFlash"]',
               f"transform = {xform(((flash_scale, 0, 0), (0, flash_scale, 0), (0, 0, 1)), (0, 0, -0.03))}", "cast_shadow = 0",
               'mesh = SubResource("Mesh_flash_front")', ""]
        # 총열 방향으로 뻗는 불꽃 두 장(십자).
        for i, rows in enumerate((((flash_scale, 0, 0), (0, 0, -flash_scale), (0, 1, 0)), ((0, 0, flash_scale), (flash_scale, 0, 0), (0, 1, 0)))):
            out += [f'[node name="Side{i}" type="MeshInstance3D" parent="Viewmodel/Muzzle/MuzzleFlash"]',
                    f"transform = {xform(rows, (0, 0, -0.13 * flash_scale))}", "cast_shadow = 0", 'mesh = SubResource("Mesh_flash_side")', ""]
        out += ['[node name="Light" type="OmniLight3D" parent="Viewmodel/Muzzle/MuzzleFlash"]', "light_color = Color(1, 0.75, 0.4, 1)",
                f"light_energy = {fmt(1.6 + flash_scale)}", "omni_range = 7.0", ""]
        (ROOT / "scenes/weapons" / self.file).write_text("\n".join(out), encoding="utf-8")
        print("wrote", self.file)


def pistol():
    g = Gun("k7_pistol.tscn", "K7Pistol", "k7_pistol")
    sy = 0.085
    g.box("Slide", (0.03, 0.036, 0.2), (0, 0.056, -0.03))
    g.box("Frame", (0.028, 0.022, 0.15), (0, 0.03, -0.02), "polymer")
    g.tube("Barrel", 0.007, -0.1, -0.14)
    g.box("Grip", (0.03, 0.11, 0.05), (0, -0.03, 0.055), "polymer", tilt=-14)
    g.box("Magazine", (0.022, 0.108, 0.034), (0, -0.034, 0.056), tilt=-14)
    g.box("TriggerGuard", (0.008, 0.008, 0.06), (0, 0.0, -0.01), "polymer")
    g.box("EjectPort", (0.004, 0.016, 0.04), (0.0155, 0.062, -0.02), "polymer")
    g.iron_sights(sy, 0.06, -0.12, 0.074)
    g.arms((0, -0.02, 0.06), None)
    g.write(-0.14, (0.03, 0.062, -0.02), 0.7)


def smg():
    g = Gun("vs5_smg.tscn", "VS5Smg", "vs5_smg")
    sy = 0.108
    g.box("Receiver", (0.044, 0.075, 0.3), (0, 0.045, -0.03))
    g.box("Handguard", (0.04, 0.05, 0.12), (0, 0.045, -0.22), "polymer")
    g.tube("Barrel", 0.01, -0.26, -0.31)
    g.box("Magazine", (0.026, 0.19, 0.036), (0, -0.08, -0.1), tilt=6)
    g.box("Grip", (0.03, 0.09, 0.04), (0, -0.04, 0.06), "polymer", tilt=-18)
    g.box("StockArm", (0.012, 0.014, 0.13), (0, 0.06, 0.175))
    g.box("StockPad", (0.03, 0.08, 0.016), (0, 0.035, 0.242), "polymer")
    g.box("Rail", (0.016, 0.01, 0.2), (0, 0.088, -0.03))
    g.box("EjectPort", (0.004, 0.02, 0.05), (0.0225, 0.062, -0.02), "polymer")
    g.iron_sights(sy, 0.1, -0.16, 0.093)
    g.arms((0, -0.02, 0.065), (0, -0.0, -0.21))
    g.write(-0.31, (0.035, 0.062, -0.02), 0.8)


def shotgun(file="r12_shotgun.tscn", node="R12Shotgun", data="r12_shotgun"):
    g = Gun(file, node, data)
    sy = 0.098
    g.box("Receiver", (0.046, 0.068, 0.26), (0, 0.045, 0.0))
    g.tube("Barrel", 0.013, -0.13, -0.63)
    g.tube("MagTube", 0.012, -0.13, -0.5, y=0.022)
    g.tube("Pump", 0.024, -0.26, -0.42, y=0.024, mat="wood")
    g.box("Grip", (0.034, 0.07, 0.11), (0, 0.0, 0.17), "wood", tilt=-28)
    g.box("Stock", (0.036, 0.08, 0.12), (0, 0.01, 0.24), "wood", tilt=-8)
    g.box("EjectPort", (0.004, 0.022, 0.07), (0.0235, 0.055, -0.02), "polymer")
    g.tube("Shell", 0.011, 0.03, -0.03, y=0.0, mat="red")
    g.box("Bead", (0.006, sy - 0.063 - 0.028, 0.006), (0, 0.063 + (sy - 0.063 - 0.028) * 0.5, -0.6))
    for side, x in (("Left", -0.009), ("Right", 0.009)):
        g.box(f"RearSight{side}", (0.006, sy - 0.079, 0.012), (x, 0.079 + (sy - 0.079) * 0.5, 0.1))
    g.arms((0, -0.01, 0.16), (0, -0.01, -0.34))
    g.write(-0.63, (0.036, 0.055, -0.02), 1.3)


def launcher():
    g = Gun("gl3_launcher.tscn", "GL3Launcher", "gl3_launcher")
    sy = 0.098
    g.box("Receiver", (0.05, 0.07, 0.2), (0, 0.04, 0.03))
    g.tube("Barrel", 0.034, -0.07, -0.63, mat="olive")
    g.tube("BarrelBand", 0.037, -0.56, -0.63)
    g.box("Foregrip", (0.03, 0.08, 0.035), (0, -0.03, -0.3), "polymer")
    g.box("Grip", (0.032, 0.09, 0.04), (0, -0.04, 0.09), "polymer", tilt=-18)
    g.box("Stock", (0.03, 0.06, 0.15), (0, 0.02, 0.21), "polymer", tilt=-5)
    g.box("StockPad", (0.036, 0.09, 0.016), (0, 0.012, 0.292), "polymer")
    g.tube("Shell", 0.03, -0.02, -0.12, y=-0.03, mat="olive")
    g.box("Bead", (0.006, sy - 0.084, 0.006), (0, 0.084 + (sy - 0.084) * 0.5, -0.6))
    for side, x in (("Left", -0.009), ("Right", 0.009)):
        g.box(f"RearSight{side}", (0.006, sy - 0.075, 0.012), (x, 0.075 + (sy - 0.075) * 0.5, 0.1))
    g.arms((0, -0.02, 0.09), (0, -0.04, -0.3))
    g.write(-0.63, (0.036, 0.055, 0.0), 1.0)


def rifle():
    g = Gun("vk4_rifle.tscn", "VK4Rifle", "vk4_rifle")
    sy = 0.108
    g.box("Receiver", (0.046, 0.08, 0.3), (0, 0.045, 0.02))
    g.box("Handguard", (0.042, 0.052, 0.26), (0, 0.05, -0.27), "polymer")
    g.tube("Barrel", 0.01, -0.4, -0.54)
    g.tube("FlashHider", 0.014, -0.52, -0.58)
    g.box("Rail", (0.018, 0.01, 0.5), (0, 0.089, -0.12))
    g.box("Magazine", (0.03, 0.16, 0.058), (0, -0.065, -0.07), tilt=10)
    g.box("Grip", (0.03, 0.09, 0.04), (0, -0.04, 0.1), "polymer", tilt=-20)
    g.tube("StockTube", 0.014, 0.265, 0.17, y=0.05)
    g.box("StockBody", (0.036, 0.085, 0.07), (0, 0.03, 0.235), "polymer")
    g.box("EjectPort", (0.004, 0.02, 0.06), (0.0235, 0.062, 0.0), "polymer")
    g.iron_sights(sy, 0.12, -0.24, 0.094)
    g.arms((0, -0.02, 0.105), (0, 0.0, -0.27))
    g.write(-0.58, (0.036, 0.062, 0.0), 1.0)


def dmr():
    g = Gun("dr7_dmr.tscn", "DR7Dmr", "dr7_dmr")
    sy = 0.108
    g.box("Receiver", (0.046, 0.075, 0.32), (0, 0.045, 0.02))
    g.box("Handguard", (0.04, 0.05, 0.3), (0, 0.05, -0.29), "tan")
    g.tube("Barrel", 0.011, -0.44, -0.66)
    g.tube("MuzzleBrake", 0.016, -0.63, -0.7)
    g.box("Magazine", (0.03, 0.12, 0.07), (0, -0.045, -0.06), tilt=4)
    g.box("Grip", (0.03, 0.09, 0.04), (0, -0.04, 0.1), "tan", tilt=-20)
    g.box("Stock", (0.034, 0.08, 0.13), (0, 0.025, 0.245), "tan")
    g.box("CheekRest", (0.03, 0.014, 0.1), (0, 0.068, 0.24), "polymer")
    g.box("EjectPort", (0.004, 0.02, 0.07), (0.0235, 0.06, 0.0), "polymer")
    g.scope(sy, 0.1, -0.12, 0.02)
    g.arms((0, -0.02, 0.105), (0, 0.0, -0.3))
    g.write(-0.7, (0.036, 0.06, 0.0), 1.1)


def sniper():
    g = Gun("sv9_sniper.tscn", "SV9Sniper", "sv9_sniper")
    sy = 0.108
    g.box("Receiver", (0.042, 0.06, 0.3), (0, 0.048, 0.02))
    g.box("Forestock", (0.044, 0.045, 0.36), (0, 0.03, -0.3), "wood")
    g.tube("Barrel", 0.012, -0.13, -0.84, radius_front=0.009)
    g.tube("MuzzleBrake", 0.016, -0.8, -0.87)
    g.box("Magazine", (0.028, 0.06, 0.07), (0, -0.01, -0.04))
    g.tube("BoltHandle", 0.006, 0.07, 0.1, y=0.06, x=0.034)
    g.ball("BoltKnob", 0.011, (0.034, 0.06, 0.11), "polymer")
    g.box("Grip", (0.034, 0.08, 0.1), (0, 0.0, 0.16), "wood", tilt=-30)
    g.box("Stock", (0.038, 0.09, 0.12), (0, 0.012, 0.268), "wood", tilt=-4)
    g.box("CheekRest", (0.032, 0.014, 0.1), (0, 0.066, 0.262), "polymer")
    g.scope(sy, 0.12, -0.16, 0.022)
    g.box("BipodLeft", (0.008, 0.008, 0.16), (-0.02, 0.0, -0.4), "polymer")
    g.box("BipodRight", (0.008, 0.008, 0.16), (0.02, 0.0, -0.4), "polymer")
    g.arms((0, -0.01, 0.16), (0, -0.01, -0.28))
    g.write(-0.87, (0.034, 0.06, 0.02), 1.4)


def lmg():
    g = Gun("lm6_lmg.tscn", "LM6Lmg", "lm6_lmg")
    sy = 0.108
    g.box("Receiver", (0.054, 0.085, 0.36), (0, 0.045, 0.02))
    g.box("TopCover", (0.05, 0.016, 0.24), (0, 0.086, 0.0), "polymer")
    g.box("Handguard", (0.046, 0.05, 0.2), (0, 0.04, -0.27), "polymer")
    g.tube("Barrel", 0.014, -0.16, -0.6)
    g.tube("FlashHider", 0.018, -0.58, -0.65)
    g.box("CarryHandle", (0.012, 0.012, 0.12), (0.0, 0.1, -0.24))
    g.box("AmmoBox", (0.075, 0.1, 0.12), (-0.02, -0.055, -0.04), "olive")
    g.box("Belt", (0.03, 0.012, 0.05), (-0.035, 0.07, -0.02), "tan")
    g.box("Grip", (0.032, 0.09, 0.04), (0, -0.04, 0.12), "polymer", tilt=-20)
    g.box("Stock", (0.034, 0.075, 0.07), (0, 0.035, 0.235), "polymer")
    g.box("StockPad", (0.04, 0.095, 0.016), (0, 0.028, 0.28), "polymer")
    g.box("BipodLeft", (0.008, 0.008, 0.2), (-0.024, 0.0, -0.42))
    g.box("BipodRight", (0.008, 0.008, 0.2), (0.024, 0.0, -0.42))
    g.box("EjectPort", (0.004, 0.02, 0.07), (0.0275, 0.05, 0.0), "polymer")
    g.iron_sights(sy, 0.12, -0.3, 0.094)
    g.arms((0, -0.02, 0.125), (0, -0.01, -0.27))
    g.write(-0.65, (0.04, 0.05, 0.0), 1.2)


if __name__ == "__main__":
    pistol(); smg(); shotgun(); launcher(); rifle(); dmr(); sniper(); lmg()
