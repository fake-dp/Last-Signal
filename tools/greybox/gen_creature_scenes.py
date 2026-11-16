#!/usr/bin/env python3
"""3장 실험체·최종 보스의 그레이박스 모형 씬을 만든다:  python3 tools/greybox/gen_creature_scenes.py

상자 조각마다 같은 크기의 Hitbox 가 붙는다. 이름이 Armor / Tumor 로 시작하는 조각은 강조색(EnemyData.accent_color).
앞은 -Z. 실제 모델이 들어오면 Visual 아래만 바꾸면 된다(Hitbox 이름은 유지).
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HEAD, BODY, LIMB = 0, 1, 2


def scene(path, node, script, data, radius, height, parts, extra_resources="", extra_nodes=""):
    out = ["[gd_scene format=3]", "",
           f'[ext_resource type="Script" path="res://scripts/ai/{script}" id="1_enemy"]',
           f'[ext_resource type="Resource" path="res://data/enemies/{data}" id="2_data"]',
           '[ext_resource type="Script" path="res://scripts/combat/hitbox.gd" id="3_hitbox"]',
           '[ext_resource type="Script" path="res://scripts/combat/health_component.gd" id="4_health"]', "",
           '[sub_resource type="CapsuleShape3D" id="Shape_body"]', f"radius = {radius}", f"height = {height}", ""]
    if extra_resources:
        out += [extra_resources.strip(), ""]
    for name, size, _pos, _zone, _mult, hitbox in parts:
        vec = "Vector3(%s, %s, %s)" % size
        out += [f'[sub_resource type="BoxMesh" id="Mesh_{name}"]', f"size = {vec}", ""]
        if hitbox:
            out += [f'[sub_resource type="BoxShape3D" id="Shape_{name}"]', f"size = {vec}", ""]
    out += [f'[node name="{node}" type="CharacterBody3D"]', "collision_layer = 4", "collision_mask = 39",
            'script = ExtResource("1_enemy")', 'data = ExtResource("2_data")', "",
            '[node name="CollisionShape3D" type="CollisionShape3D" parent="."]',
            f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {height / 2}, 0)",
            'shape = SubResource("Shape_body")', "",
            '[node name="NavigationAgent3D" type="NavigationAgent3D" parent="."]', "path_desired_distance = 0.6",
            "target_desired_distance = 0.5", "path_height_offset = 0.1", f"radius = {radius}", f"height = {height}", "",
            '[node name="HealthComponent" type="Node" parent="."]', 'script = ExtResource("4_health")', "",
            '[node name="Visual" type="Node3D" parent="."]', ""]
    for name, _size, pos, zone, mult, hitbox in parts:
        xform = "Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)" % pos
        out += [f'[node name="{name}" type="MeshInstance3D" parent="Visual"]', f"transform = {xform}",
                f'mesh = SubResource("Mesh_{name}")', ""]
        if hitbox:
            out += [f'[node name="{name}Hitbox" type="Area3D" parent="Visual" node_paths=PackedStringArray("health")]',
                    f"transform = {xform}", "collision_layer = 8", "collision_mask = 0", "monitoring = false",
                    'script = ExtResource("3_hitbox")', f"zone = {zone}", f"damage_multiplier = {mult}",
                    'health = NodePath("../../HealthComponent")', "",
                    f'[node name="CollisionShape3D" type="CollisionShape3D" parent="Visual/{name}Hitbox"]',
                    f'shape = SubResource("Shape_{name}")', ""]
    if extra_nodes:
        out += [extra_nodes.strip(), ""]
    target = ROOT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("\n".join(out), encoding="utf-8")
    print("wrote", path)


C = "scenes/enemies/creatures/"

# 하운드: 낮은 네발 짐승.
scene(C + "hound.tscn", "Hound", "creatures/hound.gd", "creature_hound.tres", 0.35, 0.9, [
    ("Head", (0.28, 0.26, 0.4), (0, 0.72, -0.72), HEAD, 1.0, True),
    ("Torso", (0.38, 0.4, 1.1), (0, 0.62, 0), BODY, 1.0, True),
    ("LegFrontLeft", (0.1, 0.45, 0.12), (-0.18, 0.22, -0.4), LIMB, 1.0, True),
    ("LegFrontRight", (0.1, 0.45, 0.12), (0.18, 0.22, -0.4), LIMB, 1.0, True),
    ("LegBackLeft", (0.1, 0.45, 0.12), (-0.18, 0.22, 0.42), LIMB, 1.0, True),
    ("LegBackRight", (0.1, 0.45, 0.12), (0.18, 0.22, 0.42), LIMB, 1.0, True),
])

# 스토커: 길고 마른 인간형.
scene(C + "stalker.tscn", "Stalker", "creatures/stalker.gd", "creature_stalker.tres", 0.35, 2.0, [
    ("Head", (0.2, 0.3, 0.22), (0, 1.88, -0.05), HEAD, 1.0, True),
    ("Torso", (0.34, 0.8, 0.22), (0, 1.3, 0), BODY, 1.0, True),
    ("ArmLeft", (0.09, 1.1, 0.09), (-0.28, 1.1, -0.1), LIMB, 1.0, True),
    ("ArmRight", (0.09, 1.1, 0.09), (0.28, 1.1, -0.1), LIMB, 1.0, True),
    ("LegLeft", (0.12, 0.9, 0.12), (-0.11, 0.45, 0), LIMB, 1.0, True),
    ("LegRight", (0.12, 0.9, 0.12), (0.11, 0.45, 0), LIMB, 1.0, True),
])

# 스피터: 웅크린 몸 + 부푸는 목주머니(Tumor).
scene(C + "spitter.tscn", "Spitter", "creatures/spitter.gd", "creature_spitter.tres", 0.45, 1.6, [
    ("Head", (0.3, 0.28, 0.34), (0, 1.5, -0.3), HEAD, 1.0, True),
    ("TumorThroat", (0.34, 0.3, 0.3), (0, 1.18, -0.42), HEAD, 1.5, True),
    ("Torso", (0.7, 0.8, 0.6), (0, 0.95, 0), BODY, 1.0, True),
    ("ArmLeft", (0.14, 0.7, 0.14), (-0.45, 0.85, -0.1), LIMB, 1.0, True),
    ("ArmRight", (0.14, 0.7, 0.14), (0.45, 0.85, -0.1), LIMB, 1.0, True),
    ("LegLeft", (0.2, 0.55, 0.22), (-0.2, 0.28, 0), LIMB, 1.0, True),
    ("LegRight", (0.2, 0.55, 0.22), (0.2, 0.28, 0), LIMB, 1.0, True),
])

# 브리처: 넓고 큰 몸, 앞은 뼈판(Armor), 등에 약점(Tumor).
scene(C + "breacher.tscn", "Breacher", "creatures/breacher.gd", "creature_breacher.tres", 0.7, 2.3, [
    ("Head", (0.4, 0.4, 0.4), (0, 2.05, -0.35), HEAD, 1.0, True),
    ("ArmorPlate", (1.1, 0.9, 0.2), (0, 1.45, -0.55), BODY, 0.25, True),
    ("Torso", (1.2, 1.1, 0.85), (0, 1.4, 0), BODY, 0.7, True),
    ("ArmLeft", (0.32, 1.2, 0.32), (-0.8, 1.2, -0.1), LIMB, 0.7, True),
    ("ArmRight", (0.32, 1.2, 0.32), (0.8, 1.2, -0.1), LIMB, 0.7, True),
    ("LegLeft", (0.36, 0.85, 0.4), (-0.32, 0.43, 0), LIMB, 0.7, True),
    ("LegRight", (0.36, 0.85, 0.4), (0.32, 0.43, 0), LIMB, 0.7, True),
    ("TumorBack", (0.6, 0.6, 0.3), (0, 1.55, 0.55), HEAD, 1.5, True),
])

# 하이브: 움직이지 않는 덩어리. 껍질(Armor)은 총알을 거의 막고, 위의 주머니(Tumor)만 제대로 박힌다.
scene(C + "hive.tscn", "Hive", "creatures/hive.gd", "creature_hive.tres", 1.0, 1.6, [
    ("ArmorShell", (2.0, 1.3, 2.0), (0, 0.65, 0), BODY, 0.25, True),
    ("TumorSac", (0.8, 0.7, 0.8), (0, 1.65, 0), BODY, 1.0, True),
])

# 최종 실험체 알파: 브루트보다 큰 몸, 어깨와 등에 산성 주머니(Tumor = 약점).
scene("scenes/enemies/bosses/alpha.tscn", "Alpha", "alpha.gd", "alpha.tres", 1.0, 3.5, [
    ("Head", (0.55, 0.55, 0.55), (0, 3.3, -0.35), HEAD, 0.6, True),
    ("Torso", (1.7, 1.6, 1.1), (0, 2.25, 0), BODY, 0.25, True),
    ("ArmLeft", (0.46, 1.7, 0.46), (-1.15, 1.95, -0.1), LIMB, 0.25, True),
    ("ArmRight", (0.46, 1.7, 0.46), (1.15, 1.95, -0.1), LIMB, 0.25, True),
    ("LegLeft", (0.55, 1.45, 0.6), (-0.45, 0.73, 0), LIMB, 0.25, True),
    ("LegRight", (0.55, 1.45, 0.6), (0.45, 0.73, 0), LIMB, 0.25, True),
    ("TumorShoulderLeft", (0.6, 0.6, 0.6), (-1.0, 3.1, 0.1), HEAD, 1.2, True),
    ("TumorShoulderRight", (0.6, 0.6, 0.6), (1.0, 3.1, 0.1), HEAD, 1.2, True),
    ("TumorBack", (0.9, 0.9, 0.5), (0, 2.4, 0.8), HEAD, 1.5, True),
])

# 크로우: 사람 + 방호 캡슐(ArmorShield = 피해 0). 캡슐은 Crow.expose() 로 사라진다.
FLASH = """
[sub_resource type="StandardMaterial3D" id="Mat_flash"]
shading_mode = 0
albedo_color = Color(1, 0.8, 0.45, 1)

[sub_resource type="BoxMesh" id="Mesh_flash"]
material = SubResource("Mat_flash")
size = Vector3(0.1, 0.1, 0.16)
"""
MUZZLE = """
[node name="Muzzle" type="MeshInstance3D" parent="Visual"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.2, 1.35, -0.55)
visible = false
cast_shadow = 0
mesh = SubResource("Mesh_flash")
"""
scene("scenes/enemies/bosses/crow.tscn", "Crow", "crow.gd", "crow.tres", 0.35, 1.8, [
    ("Head", (0.24, 0.26, 0.24), (0, 1.66, 0), HEAD, 1.0, True),
    ("Torso", (0.46, 0.65, 0.26), (0, 1.2, 0), BODY, 1.0, True),
    ("ArmLeft", (0.13, 0.62, 0.13), (-0.32, 1.2, 0), LIMB, 1.0, True),
    ("ArmRight", (0.13, 0.62, 0.13), (0.32, 1.2, 0), LIMB, 1.0, True),
    ("LegLeft", (0.17, 0.85, 0.19), (-0.12, 0.43, 0), LIMB, 1.0, True),
    ("LegRight", (0.17, 0.85, 0.19), (0.12, 0.43, 0), LIMB, 1.0, True),
    ("ArmorShield", (1.5, 2.3, 1.5), (0, 1.15, 0), BODY, 0.0, True),
], FLASH, MUZZLE)
