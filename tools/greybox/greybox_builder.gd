extends RefCounted
## 그레이박스 맵 생성 도우미. tools/greybox/gen_*.gd 가 사용한다.
## `-s` 스크립트에서는 오토로드를 쓰는 클래스를 이름으로 참조할 수 없어 전부 load() 로 가져온다.
##
## 주의: 생성된 .tscn 을 에디터에서 손본 뒤 다시 생성하면 덮어쓴다. 실제 스테이지 제작(M5~)에서는
## 생성 스크립트 대신 씬을 직접 편집한다.

const COMMON: String = "res://scenes/stages/common/"

var scene_root: Node3D
var region: NavigationRegion3D
var geometry: Node3D
var phases: Node3D
var _materials: Dictionary = {}
## make_root 에 준 분위기 이름(소품을 고를 때 쓴다 — 눈 덮인 나무 등).
var mood_name: String = ""
var _prop_bounds: Dictionary = {}

const MODELS: String = "res://assets/models/"
## 상자 이름(정규식) → 소품. 위에서부터 처음 맞는 규칙을 쓴다.
##   모형: assets/models/<id>/<id>_1k.gltf, 또는 "pine"(scenes/props 의 나무)
##   방식: "fit" = 상자에 맞춰 늘인다 / "grid" = 상자를 같은 소품 여러 개로 채운다 / "tree" = 높이에 맞춰 키운다
##   max_height: 상자가 이보다 높으면 건드리지 않는다(같은 이름의 높은 벽을 걸러낸다).
const PROP_RULES: Array = [
	["^(Tree|Pine)", "pine", "tree", 99.0],
	["(Wreck|LotCar|PlazaCar|PatrolCar|^Car[A-Z])", "covered_car", "fit", 1.9],
	["(Barrier|RoadBlock|Barricade|^Fence\\d)", "concrete_road_barrier_02", "grid", 1.5],
	["^(Rock|Rubble)", "rock_09", "fit", 3.0],
	["(Crate|SupplyStack)", "wooden_crate_02", "grid", 3.0],
	["^(SupplyTable|RoofSupplyTable|Table_)", "metal_office_desk", "fit", 1.2],
	["(Desk|Reception|Console)", "metal_office_desk", "grid", 1.4],
	["^Bench", "painted_wooden_bench", "grid", 1.2],
	["(Bed|Gurney)", "vintage_day_bed", "fit", 1.2],
	["(Shelf|ServerRack)", "steel_frame_shelves_01", "grid", 3.5],
]


const MATERIALS: String = "res://assets/materials/"

## 표면 이름의 재질. tools/fetch_assets.py 가 만든 실사 재질(assets/materials/<이름>.tres)이 있으면 그것을,
## 없으면 단색 그레이박스 재질을 쓴다.
func material(name: String, color: Color) -> Material:
	if not _materials.has(name):
		var path: String = MATERIALS + name + ".tres"
		if ResourceLoader.exists(path):
			_materials[name] = load(path)
		else:
			var m := StandardMaterial3D.new()
			m.resource_name = name
			m.albedo_color = color
			m.roughness = 0.9
			_materials[name] = m
	return _materials[name]


func ground() -> Material:
	return material("ground", Color(0.42, 0.43, 0.44))


func wall() -> Material:
	return material("wall", Color(0.3, 0.31, 0.33))


func block() -> Material:
	return material("block", Color(0.36, 0.36, 0.38))


func prop() -> Material:
	return material("prop", Color(0.58, 0.58, 0.56))


## 숲·시골의 흙바닥.
func dirt() -> Material:
	return material("dirt", Color(0.33, 0.3, 0.24))


## 3장: 눈 덮인 바닥.
func snow() -> Material:
	return material("snow", Color(0.86, 0.88, 0.9))


## 3장: 연구소 바닥 타일.
func lab() -> Material:
	return material("lab", Color(0.7, 0.72, 0.74))


func marker() -> Material:
	return material("marker", Color(0.75, 0.62, 0.2))


## 지형을 담을 내비게이션 영역을 만든다. 지형을 다 넣은 뒤 bake() 를 부른다.
func begin() -> void:
	region = NavigationRegion3D.new()
	region.name = "Navigation"
	geometry = Node3D.new()
	geometry.name = "Geometry"
	region.add_child(geometry)


func _static_box(name: String, center: Vector3, size: Vector3, m: Material, rot_deg: Vector3, body: StaticBody3D) -> StaticBody3D:
	body.name = name
	body.position = center
	body.rotation_degrees = rot_deg
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
	# 라이트맵 베이크용 두 번째 UV.
	mesh.add_uv2 = true
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	body.add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = shape
	body.add_child(cs)
	return body


func box(name: String, center: Vector3, size: Vector3, m: Material, rot_deg := Vector3.ZERO) -> void:
	geometry.add_child(_static_box(name, center, size, m, rot_deg, StaticBody3D.new()))


## x0~x1, z0~z1 범위를 바닥(y=0)부터 높이 h 까지 채운다.
func rect(name: String, x0: float, x1: float, z0: float, z1: float, h: float, m: Material) -> void:
	box(name, Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), h, absf(z1 - z0)), m)


func floor_slab(x0: float, x1: float, z0: float, z1: float, surface: Material = null) -> void:
	box("Ground", Vector3((x0 + x1) * 0.5, -0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), 1.0, absf(z1 - z0)),
			surface if surface != null else ground())


## z 위치에 x0~x1 을 가로지르는 벽을 세우되, gap_x0~gap_x1 은 비운다(문 자리).
func wall_with_gap(name: String, x0: float, x1: float, z: float, gap_x0: float, gap_x1: float, h: float = 4.0, thickness: float = 1.0) -> void:
	if gap_x0 > x0:
		rect(name + "A", x0, gap_x0, z - thickness * 0.5, z + thickness * 0.5, h, wall())
	if gap_x1 < x1:
		rect(name + "B", gap_x1, x1, z - thickness * 0.5, z + thickness * 0.5, h, wall())


## 천장(또는 위층 바닥) 판. y 는 판의 아랫면 높이.
func ceiling(name: String, x0: float, x1: float, z0: float, z1: float, y: float, thickness: float = 0.4) -> void:
	box(name, Vector3((x0 + x1) * 0.5, y + thickness * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), thickness, absf(z1 - z0)), wall())


## z 방향 경사로: (z_from, y_from) 에서 (z_to, y_to) 로 오른다. 폭은 x0~x1.
func ramp(name: String, x0: float, x1: float, z_from: float, y_from: float, z_to: float, y_to: float) -> void:
	var rise: float = y_to - y_from
	var run: float = z_to - z_from
	var length: float = sqrt(rise * rise + run * run)
	var angle: float = rad_to_deg(atan2(-rise, run))
	box(name, Vector3((x0 + x1) * 0.5, (y_from + y_to) * 0.5 - 0.1, (z_from + z_to) * 0.5),
			Vector3(absf(x1 - x0), 0.2, length), prop(), Vector3(angle, 0, 0))


func bake(tree_root: Node) -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.agent_radius = 0.5
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.25
	nav.agent_max_slope = 40.0
	region.navigation_mesh = nav
	tree_root.add_child(region)
	region.bake_navigation_mesh(false)
	print("navmesh polygons: ", nav.get_polygon_count())
	tree_root.remove_child(region)


## 스테이지 루트(StageController) + 환경·조명 + Phases 를 만든다. bake() 뒤에 부른다.
## mood: "night" = 1장의 밤(달빛·안개), "dark" = 지하(달빛 없음, 거의 암흑), "overcast" = 2장의 흐린 낮,
## "snow" = 3장 설산의 눈보라, "lab" = 3장 연구소 실내, 그 외 = 훈련장용 해질녘.
func make_root(name: String, stage_data: Resource, mood: String = "dusk") -> void:
	mood_name = mood
	scene_root = load("res://scripts/stage/stage_controller.gd").new()
	scene_root.name = name
	scene_root.set("stage_data", stage_data)

	var we: WorldEnvironment = load("res://scripts/graphics/stage_environment.gd").new()
	we.name = "WorldEnvironment"
	if mood == "night":
		we.environment = _night_environment()
	elif mood == "dark":
		we.environment = _dark_environment()
	elif mood == "overcast":
		we.environment = _overcast_environment()
	elif mood == "snow":
		we.environment = _snow_environment()
	elif mood == "lab":
		we.environment = _lab_environment()
	else:
		we.environment = _dusk_environment()
	scene_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	if mood == "dark" or mood == "lab":
		sun.name = "Moon"
		sun.light_energy = 0.0
		sun.shadow_enabled = false
	elif mood == "snow":
		sun.name = "Sun"
		sun.rotation_degrees = Vector3(-40, 55, 0)
		sun.light_color = Color(0.82, 0.88, 0.96)
		sun.light_energy = 0.45
		sun.light_volumetric_fog_energy = 0.6
	elif mood == "overcast":
		sun.name = "Sun"
		sun.rotation_degrees = Vector3(-58, 40, 0)
		sun.light_color = Color(0.86, 0.88, 0.84)
		sun.light_energy = 0.7
		sun.light_volumetric_fog_energy = 0.4
	elif mood == "night":
		sun.name = "Moon"
		sun.rotation_degrees = Vector3(-52, 35, 0)
		sun.light_color = Color(0.62, 0.74, 1.0)
		sun.light_energy = 0.55
		sun.light_volumetric_fog_energy = 0.5
	else:
		sun.name = "Sun"
		sun.rotation_degrees = Vector3(-48, -25, 0)
		sun.light_color = Color(1.0, 0.93, 0.82)
	scene_root.add_child(sun)
	scene_root.add_child(region)

	# 정적 조명 베이크용. 클라우드에서는 구울 수 없으므로 에디터에서 "Bake Lightmaps"를 누른다(PROGRESS 참고).
	var lightmap := LightmapGI.new()
	lightmap.name = "LightmapGI"
	lightmap.quality = LightmapGI.BAKE_QUALITY_MEDIUM
	lightmap.bounces = 3
	lightmap.interior = false
	scene_root.add_child(lightmap)

	phases = Node3D.new()
	phases.name = "Phases"
	scene_root.add_child(phases)
	scene_root.set("phases_root", phases)


func _dusk_environment() -> Environment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.27, 0.38)
	sky_mat.sky_horizon_color = Color(0.62, 0.56, 0.5)
	sky_mat.ground_bottom_color = Color(0.12, 0.12, 0.13)
	sky_mat.ground_horizon_color = Color(0.62, 0.56, 0.5)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	return save_resource(env, "res://data/graphics/env_training_dusk.tres")


## 1장: 무너진 도시의 밤. 차가운 청록 안개 + (맵에 놓는) 화재의 주황.
func _night_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var hdri_path: String = "res://assets/hdri/moonless_golf_2k.hdr"
	if ResourceLoader.exists(hdri_path):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(hdri_path)
		panorama.energy_multiplier = 2.5
		sky.sky_material = panorama
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.02, 0.03, 0.06)
		sky_mat.sky_horizon_color = Color(0.06, 0.09, 0.12)
		sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
		sky_mat.ground_horizon_color = Color(0.06, 0.09, 0.12)
		sky.sky_material = sky_mat
	env.sky = sky
	# 밤하늘 HDRI 는 매우 어두워서 주변광은 색으로 직접 준다.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.4, 0.52)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.18, 0.23)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = Color(0.72, 0.8, 0.9)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 96.0
	# 0 으로 둔다: 밤하늘 HDRI 의 녹색 빛(조명 공해)이 안개에 얼룩으로 번진다.
	env.volumetric_fog_ambient_inject = 0.0
	# 대신 안개 자체가 옅게 빛나게 해서 공기가 보이게 한다.
	env.volumetric_fog_emission = Color(0.05, 0.075, 0.1)
	env.volumetric_fog_emission_energy = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.88
	return save_resource(env, "res://data/graphics/env_ch1_night.tres")


## 2장: 흐린 숲과 시골. 올리브·회색의 낮은 채도, 옅은 안개.
func _overcast_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var hdri_path: String = "res://assets/hdri/overcast_soil_puresky_2k.hdr"
	if ResourceLoader.exists(hdri_path):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(hdri_path)
		panorama.energy_multiplier = 0.55
		sky.sky_material = panorama
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.5, 0.53, 0.55)
		sky_mat.sky_horizon_color = Color(0.62, 0.64, 0.62)
		sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.2)
		sky_mat.ground_horizon_color = Color(0.62, 0.64, 0.62)
		sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.62)
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.54, 0.52)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.3
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.8, 0.84, 0.8)
	env.volumetric_fog_anisotropy = 0.3
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_emission = Color(0.14, 0.16, 0.15)
	env.volumetric_fog_emission_energy = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.72
	return save_resource(env, "res://data/graphics/env_ch2_overcast.tres")


## 3장 설산: 눈보라. 흰 안개가 짙어 멀리 보이지 않는다.
func _snow_environment() -> Environment:
	var env: Environment = _overcast_environment().duplicate()
	env.ambient_light_color = Color(0.72, 0.78, 0.86)
	env.ambient_light_energy = 0.85
	env.fog_light_color = Color(0.74, 0.79, 0.85)
	env.fog_density = 0.045
	env.fog_sky_affect = 0.95
	env.volumetric_fog_density = 0.035
	env.volumetric_fog_albedo = Color(0.9, 0.93, 0.97)
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_emission = Color(0.3, 0.33, 0.37)
	env.adjustment_saturation = 0.6
	return save_resource(env, "res://data/graphics/env_ch3_snow.tres")


## 3장 연구소 실내: 하늘이 없고, 차가운 청백색 주변광이 옅게 깔린다. 비상등의 붉은빛이 섞인다.
func _lab_environment() -> Environment:
	var env: Environment = _night_environment().duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.sky = null
	env.ambient_light_color = Color(0.56, 0.64, 0.72)
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_light_color = Color(0.06, 0.08, 0.1)
	env.fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.8, 0.88, 0.95)
	env.volumetric_fog_emission = Color(0.012, 0.016, 0.02)
	env.adjustment_saturation = 0.8
	return save_resource(env, "res://data/graphics/env_ch3_lab.tres")


## 지하: 하늘이 없고 주변광이 거의 없다. 손전등과 드문 비상등에 의존한다.
func _dark_environment() -> Environment:
	var env: Environment = _night_environment().duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.sky = null
	env.ambient_light_color = Color(0.22, 0.26, 0.32)
	env.ambient_light_energy = 0.26
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_light_color = Color(0.03, 0.04, 0.05)
	env.fog_density = 0.03
	env.volumetric_fog_emission = Color(0.008, 0.01, 0.014)
	return save_resource(env, "res://data/graphics/env_ch1_underground.tres")


func _lights_holder() -> Node3D:
	var holder: Node3D = scene_root.get_node_or_null("Lights")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Lights"
		scene_root.add_child(holder)
	return holder


func _flicker(name: String, pos: Vector3, data_path: String, shadows: bool, volumetric: float = 0.5) -> OmniLight3D:
	var light: OmniLight3D = load("res://scripts/graphics/flicker_light.gd").new()
	light.name = name
	light.position = pos
	light.set("data", load(data_path))
	light.shadow_enabled = shadows
	light.omni_attenuation = 1.4
	light.light_volumetric_fog_energy = volumetric
	_lights_holder().add_child(light)
	return light


func _glow_box(parent: Node3D, size: Vector3, offset: Vector3, color: Color, energy: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = mesh
	mi.position = offset
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## 불타는 잔해: 흔들리는 주황 조명 + 불꽃 모형. pos 는 불꽃 위치(잔해 윗면 근처).
func fire(name: String, pos: Vector3, shadows: bool = false) -> void:
	var light := _flicker(name, pos + Vector3(0, 0.9, 0), "res://data/graphics/flicker_fire.tres", shadows)
	_glow_box(light, Vector3(1.1, 0.7, 0.8), Vector3(0, -0.7, 0), Color(1.0, 0.5, 0.15), 3.0)


## 가로등: 기둥(충돌 없음) + 차가운 흰 조명. 길 안내용.
func lamp(name: String, pos: Vector3, height: float = 4.5) -> void:
	var light := _flicker(name, pos + Vector3(0, height, 0), "res://data/graphics/flicker_lamp.tres", false, 0.35)
	_glow_box(light, Vector3(0.5, 0.12, 0.3), Vector3.ZERO, Color(0.85, 0.92, 1.0), 4.0)
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.14, height, 0.14)
	pole_mesh.material = wall()
	var pole := MeshInstance3D.new()
	pole.name = "Pole"
	pole.mesh = pole_mesh
	pole.position = Vector3(0, -height * 0.5, 0)
	light.add_child(pole)


## 천장등: 기둥 없이 천장에 붙은 조명(실내).
func ceiling_light(name: String, pos: Vector3) -> void:
	var light := _flicker(name, pos, "res://data/graphics/flicker_lamp.tres", false, 0.35)
	_glow_box(light, Vector3(1.2, 0.08, 0.3), Vector3(0, 0.15, 0), Color(0.85, 0.92, 1.0), 4.0)


## 이 국면이 시작될 때 켜지는 천장등(전원 복구 연출).
func phase_light(anchor: Node3D, name: String, pos: Vector3) -> void:
	var holder: Node3D = anchor.get_node_or_null("PhaseLights")
	if holder == null:
		holder = Node3D.new()
		holder.name = "PhaseLights"
		anchor.add_child(holder)
	var light: OmniLight3D = load("res://scripts/graphics/flicker_light.gd").new()
	light.name = name
	light.position = pos
	light.set("data", load("res://data/graphics/flicker_lamp.tres"))
	light.omni_attenuation = 1.4
	light.light_volumetric_fog_energy = 0.35
	holder.add_child(light)
	_glow_box(light, Vector3(1.2, 0.08, 0.3), Vector3(0, 0.15, 0), Color(0.85, 0.92, 1.0), 4.0)


## 붉은 비상등(맥동).
func emergency_light(name: String, pos: Vector3) -> void:
	var light := _flicker(name, pos, "res://data/graphics/flicker_emergency.tres", false)
	_glow_box(light, Vector3(0.3, 0.2, 0.3), Vector3.ZERO, Color(1.0, 0.12, 0.08), 5.0)


func phase(id: String) -> Node3D:
	var anchor: Node3D = load("res://scripts/stage/phase_anchor.gd").new()
	anchor.name = id
	phases.add_child(anchor)
	return anchor


func checkpoint(anchor: Node3D, pos: Vector3, yaw_deg: float = 0.0) -> void:
	var m := Marker3D.new()
	m.name = "Checkpoint"
	m.position = pos + Vector3(0, 0.05, 0)
	m.rotation_degrees.y = yaw_deg
	anchor.add_child(m)


## exclusive: 이 그룹을 지정한 웨이브만 쓰는 자리(지붕·하이브·벽 뒤).
func spawns(anchor: Node3D, group: StringName, points: Array, exclusive: bool = false) -> void:
	var script: Script = load("res://scripts/stage/spawn_point.gd")
	var holder: Node3D = anchor.get_node_or_null("SpawnPoints")
	if holder == null:
		holder = Node3D.new()
		holder.name = "SpawnPoints"
		anchor.add_child(holder)
	var label: String = String(group).capitalize() if group != &"" else "Any"
	var i: int = holder.get_child_count()
	for p: Vector3 in points:
		var sp: Marker3D = script.new()
		sp.name = "%s_%d" % [label, i]
		sp.position = p + Vector3(0, 0.1, 0)
		sp.set("group", group)
		sp.set("exclusive", exclusive)
		holder.add_child(sp)
		i += 1


## 이 국면이 시작되면 열리는 문.
func gate(anchor: Node3D, name: String, x0: float, x1: float, z: float, h: float = 4.0) -> void:
	var body: StaticBody3D = load("res://scripts/stage/phase_gate.gd").new()
	_static_box(name, Vector3((x0 + x1) * 0.5, h * 0.5, z), Vector3(absf(x1 - x0), h, 0.6), marker(), Vector3.ZERO, body)
	body.collision_layer = 32
	body.collision_mask = 0
	anchor.add_child(body)


func _instance(anchor: Node3D, scene_name: String, node_name: String, pos: Vector3) -> Node3D:
	var node: Node3D = load(COMMON + scene_name).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.name = node_name
	node.position = pos
	anchor.add_child(node)
	return node


func goal(anchor: Node3D, pos: Vector3) -> void:
	_instance(anchor, "goal_zone.tscn", "GoalZone", pos)


## 받침대 위에 목표물을 놓는다.
func item(anchor: Node3D, name: String, display_name: String, pos: Vector3) -> void:
	box("Table_" + name, Vector3(pos.x, 0.4, pos.z), Vector3(1.0, 0.8, 0.7), prop())
	var node := _instance(anchor, "search_item.tscn", name, Vector3(pos.x, 0.8, pos.z))
	node.set("item_name", display_name)


## 받침대 위에 보급 상자를 놓는다. bake() 전에 불러야 받침대가 내비메시에 반영된다 → table_only 로 먼저 받침대만.
func crate_table(pos: Vector3) -> void:
	box("SupplyTable_%d_%d" % [int(pos.x), int(pos.z)], Vector3(pos.x, 0.4, pos.z), Vector3(1.4, 0.8, 0.9), prop())


func crate(anchor: Node3D, pos: Vector3, data_path: String, reopen: bool) -> void:
	var node := _instance(anchor, "supply_crate.tscn", "SupplyCrate", Vector3(pos.x, 0.8, pos.z))
	node.set("data", load(data_path))
	node.set("reopen_on_wave_cleared", reopen)


## 병사가 쓸 엄폐 지점. 낮은 벽·차량·나무의 "적 쪽"이 아니라 병사가 설 자리에 찍는다.
func covers(points: Array) -> void:
	var holder: Node3D = scene_root.get_node_or_null("CoverPoints")
	if holder == null:
		holder = Node3D.new()
		holder.name = "CoverPoints"
		scene_root.add_child(holder)
	var script: Script = load("res://scripts/ai/cover_point.gd")
	for p: Vector3 in points:
		var marker_node: Marker3D = script.new()
		marker_node.name = "Cover_%d" % holder.get_child_count()
		marker_node.position = p + Vector3(0, 0.1, 0)
		holder.add_child(marker_node)


## 바닥에 부품 상자를 놓는다(국면과 무관, 한 번만 주울 수 있다).
func parts(name: String, pos: Vector3) -> void:
	var holder: Node3D = scene_root.get_node_or_null("Pickups")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Pickups"
		scene_root.add_child(holder)
	var node: Node3D = load(COMMON + "parts_pickup.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.name = name
	node.position = pos
	holder.add_child(node)


## 환경 위험 구역(증기·누전). pos 는 바닥 중심, size 는 범위(가로·높이·세로), offset 은 주기를 엇갈리게 하는 지연(초).
func hazard(name: String, pos: Vector3, size: Vector3, data_path: String, offset: float = 0.0) -> void:
	var holder: Node3D = scene_root.get_node_or_null("Hazards")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Hazards"
		scene_root.add_child(holder)
	var node: Node3D = load("res://scripts/stage/env_hazard.gd").new()
	node.name = name
	node.position = pos
	node.set("data", load(data_path))
	node.set("size", size)
	node.set("cycle_offset", offset)
	holder.add_child(node)


## 브리처가 뚫고 나오는 약한 벽. 내비메시에 굽지 않으므로 bake() 뒤(_place)에서 부른다.
func breach_wall(anchor: Node3D, name: String, center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = load("res://scripts/stage/breach_wall.gd").new()
	_static_box(name, center, size, prop(), Vector3.ZERO, body)
	anchor.add_child(body)


func sentry(anchor: Node3D, pos: Vector3, yaw_deg: float, scene_path: String) -> void:
	var sp: Marker3D = load("res://scripts/stage/sentry_point.gd").new()
	sp.name = "Sentry_%d" % anchor.get_child_count()
	sp.position = pos + Vector3(0, 0.1, 0)
	sp.rotation_degrees.y = yaw_deg
	sp.set("enemy_scene", load(scene_path))
	anchor.add_child(sp)


func escort(anchor: Node3D, points: Array, scene_name: String = "escort_survivor.tscn") -> void:
	var path := Path3D.new()
	path.name = "EscortPath"
	var curve := Curve3D.new()
	for p: Vector3 in points:
		curve.add_point(p)
	path.curve = curve
	anchor.add_child(path)
	var unit: Node3D = load(COMMON + scene_name).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	unit.name = "Escort"
	unit.position = points[0]
	anchor.add_child(unit)
	unit.set("path", path)


func add_player_and_kit(pos: Vector3) -> void:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.position = pos + Vector3(0, 0.05, 0)
	scene_root.add_child(player)
	scene_root.set("player", player)
	var kit: Node = load(COMMON + "stage_kit.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_root.add_child(kit)
	scene_root.set("kit", kit)


func save(path: String) -> void:
	dress_props()
	_own(scene_root)
	var packed := PackedScene.new()
	var pack_error: int = packed.pack(scene_root)
	print("save %s: pack=%d save=%d" % [path, pack_error, ResourceSaver.save(packed, path)])


# ---------- 소품 ----------

## 지형의 상자 중 이름이 규칙에 맞는 것을 실제 모형으로 바꾼다(충돌·길 찾기는 상자 그대로, 보이는 것만).
func dress_props() -> void:
	var dressed: int = 0
	for child: Node in geometry.get_children():
		var body: StaticBody3D = child as StaticBody3D
		var mesh: MeshInstance3D = body.get_node_or_null("Mesh") as MeshInstance3D if body != null else null
		if mesh == null or not (mesh.mesh is BoxMesh):
			continue
		var size: Vector3 = (mesh.mesh as BoxMesh).size
		for rule: Array in PROP_RULES:
			var pattern := RegEx.new()
			pattern.compile(rule[0])
			if pattern.search(String(body.name)) == null:
				continue
			if size.y <= float(rule[3]) and _dress(body, size, rule[1], rule[2]):
				body.remove_child(mesh)
				mesh.free()
				dressed += 1
			break
	print("props: ", dressed)


func _dress(body: StaticBody3D, size: Vector3, model: String, mode: String) -> bool:
	if mode == "tree":
		var tree: Node3D = load("res://scenes/props/pine_tree%s.tscn" % ("_snow" if mood_name == "snow" else "")).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		tree.name = "Prop"
		# 나무마다 조금씩 다르게: 이름으로 정한 각도와 굵기.
		var seed_value: int = hash(String(body.name))
		var girth: float = size.y * (0.9 + (seed_value % 5) * 0.06)
		tree.transform = Transform3D(Basis(Vector3.UP, (seed_value % 628) * 0.01).scaled(Vector3(girth, size.y, girth)), Vector3(0.0, -size.y * 0.5, 0.0))
		body.add_child(tree)
		return true
	var path: String = "%s%s/%s_1k.gltf" % [MODELS, model, model]
	if not ResourceLoader.exists(path):
		return false
	var scene: PackedScene = load(path)
	var bounds: AABB = _bounds_of(path, scene)
	# 모형의 긴 가로축을 상자의 긴 가로축에 맞춘다(필요하면 90도 돌린다).
	var turn: bool = (bounds.size.x >= bounds.size.z) != (size.x >= size.z)
	var model_size: Vector3 = Vector3(bounds.size.z, bounds.size.y, bounds.size.x) if turn else bounds.size
	var count: Vector3i = Vector3i.ONE
	if mode == "grid":
		# 깊이(짧은 가로축)에 맞춘 배율로 몇 개가 들어가는지 세고, 남는 틈은 조금씩 늘여 메운다.
		var long_is_x: bool = size.x >= size.z
		var unit: float = (size.z / model_size.z) if long_is_x else (size.x / model_size.x)
		var along: int = maxi(1, roundi((size.x if long_is_x else size.z) / ((model_size.x if long_is_x else model_size.z) * unit)))
		var up: int = maxi(1, roundi(size.y / (model_size.y * unit)))
		count = Vector3i(along if long_is_x else 1, up, 1 if long_is_x else along)
	var cell: Vector3 = Vector3(size.x / count.x, size.y / count.y, size.z / count.z)
	var scale: Vector3 = Vector3(cell.x / model_size.x, cell.y / model_size.y, cell.z / model_size.z)
	var rotation: Basis = Basis(Vector3.UP, PI * 0.5) if turn else Basis.IDENTITY
	# 돌린 뒤의 축 기준 배율을 모형 자체 축으로 되돌린다.
	var local_scale: Vector3 = Vector3(scale.z, scale.y, scale.x) if turn else scale
	var basis: Basis = rotation * Basis.from_scale(local_scale)
	var center: Vector3 = bounds.position + bounds.size * 0.5
	var index: int = 0
	for ix: int in count.x:
		for iy: int in count.y:
			for iz: int in count.z:
				var at: Vector3 = Vector3((ix + 0.5) * cell.x, (iy + 0.5) * cell.y, (iz + 0.5) * cell.z) - size * 0.5
				var prop: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
				prop.name = "Prop" if index == 0 else "Prop%d" % index
				prop.transform = Transform3D(basis, at - basis * center)
				body.add_child(prop)
				index += 1
	return true


## 모형 전체를 감싸는 상자(모형 좌표). 한 번만 잰다.
func _bounds_of(path: String, scene: PackedScene) -> AABB:
	if not _prop_bounds.has(path):
		var probe: Node = scene.instantiate()
		var found: Array = [AABB(), false]
		_merge_bounds(probe, Transform3D.IDENTITY, found)
		probe.free()
		_prop_bounds[path] = found[0]
	return _prop_bounds[path]


func _merge_bounds(node: Node, xform: Transform3D, found: Array) -> void:
	if node is Node3D:
		xform = xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var box: AABB = xform * (node as MeshInstance3D).get_aabb()
		found[0] = (found[0] as AABB).merge(box) if found[1] else box
		found[1] = true
	for child: Node in node.get_children():
		_merge_bounds(child, xform, found)


func _own(node: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		if child.scene_file_path == "":
			_own(child)


# ---------- 데이터 도우미 ----------

func line(speaker: String, text: String) -> RadioLine:
	var l := RadioLine.new()
	l.speaker = speaker
	l.text = text
	return l


## rows: [[적 씬, 수, 시작 지연, 간격, 그룹], ...] 의 배열(웨이브별).
func wave_set(table: Array, options: Dictionary) -> Resource:
	var waves: Array[WaveData] = []
	for wave_rows: Array in table:
		var entries: Array[WaveEntry] = []
		for row: Array in wave_rows:
			var e := WaveEntry.new()
			e.enemy_scene = row[0]
			e.count = row[1]
			e.start_delay = row[2]
			e.spawn_interval = row[3]
			e.spawn_group = row[4]
			entries.append(e)
		var w := WaveData.new()
		w.entries = entries
		waves.append(w)
	var ws: Resource = load("res://scripts/stage/wave_set_data.gd").new()
	ws.set("waves", waves)
	ws.set("first_wave_delay", options.get("first_wave_delay", 3.0))
	ws.set("intermission", options.get("intermission", 10.0))
	ws.set("max_active_enemies", options.get("max_active_enemies", 30))
	ws.set("min_spawn_distance", options.get("min_spawn_distance", 14.0))
	ws.set("spawn_retry_interval", options.get("spawn_retry_interval", 0.5))
	return ws


func save_resource(resource: Resource, path: String) -> Resource:
	print("save %s: %d" % [path, ResourceSaver.save(resource, path)])
	return load(path)
