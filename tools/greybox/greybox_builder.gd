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
	scatter_grime()
	add_air_particles()
	_own(scene_root)
	var packed := PackedScene.new()
	var pack_error: int = packed.pack(scene_root)
	print("save %s: pack=%d save=%d" % [path, pack_error, ResourceSaver.save(packed, path)])


# ---------- 분위기: 바닥의 흔적과 공중의 입자 ----------

## 분위기별 바닥 흔적의 밀도(100㎡당 개수): [얼룩, 물웅덩이, 잔해 조각, 종이].
const GRIME_DENSITY: Dictionary = {
	"night": [1.4, 0.5, 1.2, 0.9], "dark": [1.6, 1.0, 1.2, 0.5], "overcast": [1.1, 0.6, 0.9, 0.3],
	"lab": [0.5, 0.25, 0.2, 0.6], "snow": [0.0, 0.0, 0.3, 0.0], "dusk": [0.8, 0.3, 0.6, 0.3],
}
## 한 종류가 한 맵에 놓이는 최대 개수.
const GRIME_LIMIT: int = 500
## 분위기별 공중 입자: [개수, 수명(초), 크기(m), 색, 중력, 처음 속도(m/s)].
const AIR_PARTICLES: Dictionary = {
	"night": [140, 9.0, 0.014, Color(0.8, 0.78, 0.7, 0.5), Vector3(0.02, -0.01, 0.0), 0.12],
	"dark": [180, 9.0, 0.014, Color(0.8, 0.78, 0.7, 0.55), Vector3(0.0, -0.01, 0.0), 0.08],
	"overcast": [110, 9.0, 0.014, Color(0.75, 0.75, 0.7, 0.4), Vector3(0.08, -0.01, 0.03), 0.2],
	"lab": [70, 9.0, 0.011, Color(0.8, 0.85, 0.9, 0.4), Vector3(0.0, -0.005, 0.0), 0.05],
	"snow": [900, 5.0, 0.04, Color(0.95, 0.96, 1.0, 0.9), Vector3(1.2, -2.2, 0.4), 0.6],
	"dusk": [90, 9.0, 0.014, Color(0.85, 0.75, 0.6, 0.4), Vector3(0.03, -0.01, 0.0), 0.12],
}


func _stain_material(key: String, tint: Color, roughness: float, noise_scale: float) -> ShaderMaterial:
	if not _shared.has("stain_" + key):
		var m := ShaderMaterial.new()
		m.resource_name = key
		m.shader = load("res://shaders/stain.gdshader")
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("roughness", roughness)
		m.set_shader_parameter("noise_scale", noise_scale)
		_shared["stain_" + key] = m
	return _shared["stain_" + key]


func _plane_mesh(m: Material) -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	mesh.material = m
	return mesh


## 땅(이름이 Ground 로 시작하는 상자) 위에 얼룩 · 물웅덩이 · 잔해 조각 · 종이를 흩뿌린다. 다른 상자가 서 있는 자리는 피한다.
## 보이기만 하고 충돌은 없다. 자리는 스테이지 이름으로 정해져서 다시 생성해도 같다.
func scatter_grime() -> void:
	var density: Array = GRIME_DENSITY.get(mood_name, GRIME_DENSITY["dusk"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(scene_root.name))
	var grounds: Array[Rect2] = []
	var tops: Array[float] = []
	var blocked: Array[Rect2] = []
	for child: Node in geometry.get_children():
		var body: StaticBody3D = child as StaticBody3D
		var shape: CollisionShape3D = body.get_node_or_null("CollisionShape3D") as CollisionShape3D if body != null else null
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		if String(body.name).begins_with("Ground"):
			grounds.append(Rect2(body.position.x - size.x * 0.5, body.position.z - size.z * 0.5, size.x, size.z))
			tops.append(body.position.y + size.y * 0.5)
		elif body.position.y - size.y * 0.5 < 2.0:
			# 돌려 놓은 상자는 넉넉하게 정사각형으로 본다.
			var half: Vector2 = Vector2(size.x, size.z) * 0.5 if body.rotation.is_zero_approx() else Vector2.ONE * maxf(size.x, size.z) * 0.5
			blocked.append(Rect2(body.position.x - half.x, body.position.z - half.y, half.x * 2.0, half.y * 2.0).grow(0.3))
	var stains: Array = []
	var puddles: Array = []
	var debris: Array = []
	var litter: Array = []
	var lists: Array = [stains, puddles, debris, litter]
	for g: int in grounds.size():
		var area: float = grounds[g].get_area()
		for kind: int in 4:
			for i: int in mini(int(area / 100.0 * float(density[kind])), GRIME_LIMIT - (lists[kind] as Array).size()):
				var at := Vector2(rng.randf_range(grounds[g].position.x, grounds[g].end.x), rng.randf_range(grounds[g].position.y, grounds[g].end.y))
				var free: bool = true
				for rect: Rect2 in blocked:
					if rect.has_point(at):
						free = false
						break
				if not free:
					continue
				var yaw := Basis(Vector3.UP, rng.randf() * TAU)
				match kind:
					0:
						stains.append(Transform3D(yaw.scaled_local(Vector3(rng.randf_range(1.5, 5.0), 1.0, rng.randf_range(1.5, 4.0))), Vector3(at.x, tops[g] + rng.randf_range(0.012, 0.02), at.y)))
					1:
						puddles.append(Transform3D(yaw.scaled_local(Vector3(rng.randf_range(1.0, 3.2), 1.0, rng.randf_range(0.8, 2.4))), Vector3(at.x, tops[g] + rng.randf_range(0.022, 0.03), at.y)))
					2:
						var s: float = rng.randf_range(0.4, 1.6)
						var tumble := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
						debris.append(Transform3D(tumble.scaled_local(Vector3(s, s * rng.randf_range(0.4, 1.0), s * rng.randf_range(0.6, 1.3))), Vector3(at.x, tops[g] + 0.07 * s, at.y)))
					3:
						litter.append(Transform3D(yaw, Vector3(at.x, tops[g] + rng.randf_range(0.032, 0.04), at.y)))
	var holder := Node3D.new()
	holder.name = "Grime"
	scene_root.add_child(holder)
	_many(holder, "Stains", _plane_mesh(_stain_material("grime", Color(0.025, 0.022, 0.02, 0.6), 0.95, 0.9)), stains)
	_many(holder, "Puddles", _plane_mesh(_stain_material("puddle", Color(0.012, 0.016, 0.02, 0.8), 0.04, 1.6)), puddles)
	_many(holder, "Debris", _box_mesh(Vector3(0.25, 0.14, 0.2), _paint("rubble", Color(0.2, 0.2, 0.19), 0.95)), debris)
	var paper := PlaneMesh.new()
	paper.size = Vector2(0.3, 0.21)
	paper.material = _paint("paper", Color(0.5, 0.48, 0.42), 0.9)
	_many(holder, "Litter", paper, litter)
	print("grime: %d stains, %d puddles, %d debris, %d litter" % [stains.size(), puddles.size(), debris.size(), litter.size()])


## 카메라 주변에 떠다니는 먼지(3장 설산은 눈). 손전등 · 조명을 받아 빛난다.
func add_air_particles() -> void:
	var spec: Array = AIR_PARTICLES.get(mood_name, AIR_PARTICLES["dusk"])
	var particles: GPUParticles3D = load("res://scripts/graphics/air_particles.gd").new()
	particles.name = "AirParticles"
	particles.amount = spec[0]
	particles.lifetime = spec[1]
	particles.preprocess = spec[1]
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-16, -8, -16), Vector3(32, 16, 32))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(11, 4.5, 11)
	process.direction = Vector3(1, 0.2, 0.3)
	process.spread = 180.0
	process.initial_velocity_min = float(spec[5]) * 0.3
	process.initial_velocity_max = spec[5]
	process.gravity = spec[4]
	process.scale_min = 0.6
	process.scale_max = 1.5
	particles.process_material = process
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * float(spec[2])
	var look := StandardMaterial3D.new()
	look.albedo_color = spec[3]
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.roughness = 1.0
	speck.material = look
	particles.draw_pass_1 = speck
	scene_root.add_child(particles)


# ---------- 소품 ----------

## 상자 이름(정규식) → 코드로 만드는 모형. PROP_RULES 보다 먼저 본다.
##   building = 창문·문·지붕 테두리를 덧붙인다 / truck · bus = 운전석·짐칸·바퀴로 바꾼다
##   container = 색을 입히고 골·문을 덧붙인다 / tank · tower · specimen = 원통으로 바꾼다
const CODE_RULES: Array = [
	["^(Apartment|House|PlazaBlock|Office|Warehouse|Barracks|ServerHall|GuardRoom|WatchPost|GateHouse|Chapel|SquareHouse|CommandPost|Hangar$|Booth|GuardBooth|GuardPost|RestStop$|SignalHut|ControlRoom|ArchiveOffice)", "building"],
	["(TruckWreck|ConvoyTruck|GuardTruck|^Truck$|^Vehicle|SnowCat|Forklift)", "truck"],
	["^BusWreck", "bus"],
	["^(Container|FreightCar|TrainCar)", "container"],
	["^WaterTower", "tower"],
	["(FuelTank|^Tank(West|East)|^CoolantTank)", "tank"],
	["^SpecimenTank", "specimen"],
	["^(Block|LabBlock|EscortBlock|RestStopAwning)", "building"],
	["^Wreck", "truck"],
	["Pillar", "pillar"],
	["(ExitShutter|LiftDoor|VaultDoor|ShaftDoor|HangarDoor|FreightLift|LabGate|MainGate)", "door"],
	["^Tent", "tent"],
	["^Generator", "generator"],
	["^(Chiller|RoofUnit)", "hvac"],
	["^Dish", "dish"],
	["Mast$", "mast"],
	["^HeliBody", "heli"],
	["^HeliTail", "heli_tail"],
	["^Turnstile", "turnstile"],
	["^Fountain", "fountain"],
	["^Well", "well"],
	["^Planter", "planter"],
	["^Containment", "containment"],
	["^PipeValve", "valve"],
	["^FallenLog", "log"],
	["^Drift", "drift"],
	["Cart", "cart"],
	["Table$", "table"],
	["^LoadingDock", "dock"],
]
var _shared: Dictionary = {}

## 지형의 상자 중 이름이 규칙에 맞는 것을 실제 모형으로 바꾼다(충돌·길 찾기는 상자 그대로, 보이는 것만).
func dress_props() -> void:
	var dressed: int = 0
	for child: Node in geometry.get_children():
		var body: StaticBody3D = child as StaticBody3D
		var mesh: MeshInstance3D = body.get_node_or_null("Mesh") as MeshInstance3D if body != null else null
		if mesh == null or not (mesh.mesh is BoxMesh):
			continue
		var size: Vector3 = (mesh.mesh as BoxMesh).size
		if _dress_with_code(body, mesh, size):
			dressed += 1
			continue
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


func _dress_with_code(body: StaticBody3D, mesh: MeshInstance3D, size: Vector3) -> bool:
	for rule: Array in CODE_RULES:
		var pattern := RegEx.new()
		pattern.compile(rule[0])
		if pattern.search(String(body.name)) == null:
			continue
		match rule[1]:
			"building":
				_building(body, size)
			"truck":
				_truck(body, size, false)
				_drop(body, mesh)
			"bus":
				_truck(body, size, true)
				_drop(body, mesh)
			"container":
				_container(body, mesh, size)
			"tower":
				_tank(body, size, true)
				_drop(body, mesh)
			"tank":
				_tank(body, size, false)
				_drop(body, mesh)
			"specimen":
				_specimen(body, size)
				_drop(body, mesh)
			"pillar":
				_pillar(body, size)
			"door":
				_door(body, size)
			"fountain":
				_fountain(body, size)
			"planter":
				_planter(body, size)
			"dock":
				_dock(body, size)
			_:
				call("_" + String(rule[1]), body, size)
				_drop(body, mesh)
		return true
	return false


func _drop(body: Node, mesh: Node) -> void:
	body.remove_child(mesh)
	mesh.free()


## 색·질감만 정한 단색 재질(같은 것은 한 번만 만든다).
func _paint(key: String, color: Color, roughness: float = 0.8, metallic: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	if not _shared.has("mat_" + key):
		var m := StandardMaterial3D.new()
		m.resource_name = key
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared["mat_" + key] = m
	return _shared["mat_" + key]


func _box_mesh(size: Vector3, m: Material) -> BoxMesh:
	var key: String = "box_%s_%s" % [size, m.resource_name]
	if not _shared.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = m
		_shared[key] = mesh
	return _shared[key]


func _cyl_mesh(radius: float, height: float, m: Material, top_radius: float = -1.0) -> CylinderMesh:
	var key: String = "cyl_%.3f_%.3f_%.3f_%s" % [radius, height, top_radius, m.resource_name]
	if not _shared.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = radius
		mesh.top_radius = radius if top_radius < 0.0 else top_radius
		mesh.height = height
		mesh.radial_segments = 16
		mesh.rings = 1
		mesh.material = m
		_shared[key] = mesh
	return _shared[key]


func _part(body: Node3D, name: String, mesh: Mesh, xform: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.transform = xform
	body.add_child(mi)
	return mi


## 같은 조각 여러 개를 한 번에 그린다(창문·컨테이너의 골).
func _many(body: Node3D, name: String, mesh: Mesh, xforms: Array) -> void:
	if xforms.is_empty():
		return
	var node: MultiMeshInstance3D = load("res://scripts/graphics/instanced_mesh.gd").new()
	node.name = name
	node.set("mesh", mesh)
	var list: Array[Transform3D] = []
	for xform: Transform3D in xforms:
		list.append(xform)
	node.set("transforms", list)
	body.add_child(node)


## 건물: 상자는 그대로 두고 지붕 테두리, 층마다 창문(일부는 불이 켜져 있다), 문을 덧붙인다.
func _building(body: StaticBody3D, size: Vector3) -> void:
	var seed_value: int = hash(String(body.name))
	var indoor: bool = mood_name == "lab" or mood_name == "dark"
	var glass: Material = _paint("glass", Color(0.04, 0.06, 0.08), 0.15, 0.5)
	var lit: Material = _paint("window_cool", Color(0.75, 0.9, 1.0), 0.5, 0.0, 1.4) if indoor \
			else _paint("window_warm", Color(1.0, 0.78, 0.45), 0.5, 0.0, 1.6)
	var trim: Material = _paint("trim", Color(0.12, 0.125, 0.135), 0.9)
	_part(body, "Roof", _box_mesh(Vector3(size.x + 0.4, 0.3, size.z + 0.4), trim), Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5 + 0.15, 0)))
	var window := Vector3(1.2, 1.3, 0.1)
	var dark_list: Array = []
	var lit_list: Array = []
	for face: int in 4:
		var along_z: bool = face < 2
		var width: float = size.z if along_z else size.x
		var depth: float = (size.x if along_z else size.z) * 0.5 + 0.02
		var sign_value: float = 1.0 if face % 2 == 0 else -1.0
		var turn: Basis = Basis(Vector3.UP, PI * 0.5) if along_z else Basis.IDENTITY
		var columns: int = int((width - 1.2) / 2.8)
		var rows: int = maxi(1, int((size.y - 0.6) / 2.6))
		for column: int in columns:
			var u: float = -width * 0.5 + width / columns * (column + 0.5)
			for row: int in rows:
				var y: float = -size.y * 0.5 + 1.65 + row * 2.6
				if y + window.y * 0.5 > size.y * 0.5 - 0.3:
					continue
				var at: Vector3 = Vector3(depth * sign_value, y, u) if along_z else Vector3(u, y, depth * sign_value)
				if hash([seed_value, face, row, column]) % 6 == 0:
					lit_list.append(Transform3D(turn, at))
				else:
					dark_list.append(Transform3D(turn, at))
		# 문: 넓은 면의 가운데 아래.
		if width >= 6.0 and (along_z == (size.z >= size.x)):
			var door_at: Vector3 = Vector3(depth * sign_value, -size.y * 0.5 + 1.1, 0.0) if along_z else Vector3(0.0, -size.y * 0.5 + 1.1, depth * sign_value)
			_part(body, "Door%d" % face, _box_mesh(Vector3(1.4, 2.2, 0.14), trim), Transform3D(turn, door_at))
	_many(body, "Windows", _box_mesh(window, glass), dark_list)
	_many(body, "WindowsLit", _box_mesh(window, lit), lit_list)


## 트럭·버스: 긴 축을 앞뒤로 삼아 운전석 · 짐칸(또는 객실) · 바퀴를 놓는다. 어느 쪽이 앞인지는 이름으로 정한다.
func _truck(body: StaticBody3D, size: Vector3, is_bus: bool) -> void:
	var seed_value: int = hash(String(body.name))
	var length: float = maxf(size.x, size.z)
	var width: float = minf(size.x, size.z)
	var height: float = size.y
	var frame: Basis = Basis.IDENTITY if size.z >= size.x else Basis(Vector3.UP, PI * 0.5)
	if seed_value % 2 == 0:
		frame = frame * Basis(Vector3.UP, PI)
	var name: String = String(body.name)
	var body_color: Color = Color(0.2, 0.24, 0.17)
	if name.contains("Wreck"):
		body_color = Color(0.3, 0.2, 0.15)
	elif name.contains("SnowCat"):
		body_color = Color(0.78, 0.42, 0.14)
	elif name.contains("Forklift"):
		body_color = Color(0.72, 0.58, 0.12)
	var paint: Material = _paint("paint_%s" % body_color.to_html(false), body_color, 0.7, 0.2)
	var canvas: Material = _paint("canvas_%s" % body_color.to_html(false), body_color.darkened(0.25), 0.95)
	var dark: Material = _paint("trim", Color(0.12, 0.125, 0.135), 0.9)
	var glass: Material = _paint("glass", Color(0.04, 0.06, 0.08), 0.15, 0.5)
	var tyre: Material = _paint("tyre", Color(0.05, 0.05, 0.055), 0.95)
	var wheel_r: float = height * 0.18
	var floor_y: float = -height * 0.5
	var deck_y: float = floor_y + wheel_r * 1.5
	var place := func(part_name: String, mesh: Mesh, at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
		_part(body, part_name, mesh, Transform3D(frame * turn, frame * at))
	place.call("Chassis", _box_mesh(Vector3(width * 0.8, height * 0.1, length * 0.96), dark), Vector3(0, deck_y - height * 0.05, 0))
	if is_bus:
		var cabin_h: float = height * 0.5 - deck_y
		place.call("Cabin", _box_mesh(Vector3(width, cabin_h, length), paint), Vector3(0, deck_y + cabin_h * 0.5, 0))
		for side: float in [-1.0, 1.0]:
			place.call("Windows%d" % int(side), _box_mesh(Vector3(0.06, cabin_h * 0.32, length * 0.86), glass), Vector3(side * width * 0.5, deck_y + cabin_h * 0.66, 0))
		place.call("Windshield", _box_mesh(Vector3(width * 0.84, cabin_h * 0.4, 0.06), glass), Vector3(0, deck_y + cabin_h * 0.62, -length * 0.5))
	else:
		var cab_len: float = length * 0.26
		var cab_h: float = (height * 0.5 - deck_y) * 0.8
		place.call("Cab", _box_mesh(Vector3(width * 0.94, cab_h, cab_len), paint), Vector3(0, deck_y + cab_h * 0.5, -length * 0.5 + cab_len * 0.5))
		place.call("Windshield", _box_mesh(Vector3(width * 0.8, cab_h * 0.36, 0.06), glass), Vector3(0, deck_y + cab_h * 0.7, -length * 0.5))
		for side: float in [-1.0, 1.0]:
			place.call("SideGlass%d" % int(side), _box_mesh(Vector3(0.06, cab_h * 0.34, cab_len * 0.5), glass), Vector3(side * width * 0.47, deck_y + cab_h * 0.7, -length * 0.5 + cab_len * 0.45))
		var cargo_len: float = length - cab_len - length * 0.04
		var cargo_h: float = height * 0.5 - deck_y
		place.call("Cargo", _box_mesh(Vector3(width, cargo_h, cargo_len), canvas), Vector3(0, deck_y + cargo_h * 0.5, length * 0.5 - cargo_len * 0.5))
	var wheel: Mesh = _cyl_mesh(wheel_r, width * 0.16, tyre)
	var axles: Array = [-length * 0.36, length * 0.36] if length < 5.0 else [-length * 0.36, length * 0.16, length * 0.36]
	var index: int = 0
	for z: float in axles:
		for side: float in [-1.0, 1.0]:
			place.call("Wheel%d" % index, wheel, Vector3(side * width * 0.42, floor_y + wheel_r, z), Basis(Vector3.BACK, PI * 0.5))
			index += 1


## 컨테이너 · 화차 · 전동차: 상자는 그대로 두고 색을 입히고, 옆면의 골과 끝의 문 빗장을 덧붙인다.
func _container(body: StaticBody3D, mesh: MeshInstance3D, size: Vector3) -> void:
	var seed_value: int = hash(String(body.name))
	var name: String = String(body.name)
	var palette: Array = [Color(0.5, 0.2, 0.15), Color(0.18, 0.3, 0.46), Color(0.2, 0.36, 0.27), Color(0.48, 0.47, 0.44), Color(0.55, 0.4, 0.14)]
	var color: Color = palette[seed_value % palette.size()]
	if name.begins_with("FreightCar"):
		color = [Color(0.36, 0.2, 0.15), Color(0.25, 0.27, 0.25), Color(0.3, 0.24, 0.17)][seed_value % 3]
	elif name.begins_with("TrainCar"):
		color = Color(0.6, 0.62, 0.64)
	var key: String = "tint_%s" % color.to_html(false)
	if not _shared.has(key):
		var tinted: Material = marker().duplicate()
		tinted.resource_name = key
		tinted.set("albedo_color", color)
		_shared[key] = tinted
	mesh.material_override = _shared[key]
	var rib_paint: Material = _paint("rib_%s" % color.to_html(false), color.darkened(0.2), 0.75, 0.3)
	var dark: Material = _paint("trim", Color(0.12, 0.125, 0.135), 0.9)
	var long_z: bool = size.z >= size.x
	var length: float = size.z if long_z else size.x
	var width: float = size.x if long_z else size.z
	var frame: Basis = Basis.IDENTITY if long_z else Basis(Vector3.UP, PI * 0.5)
	var ribs: Array = []
	var count: int = int(length / 0.5)
	for i: int in count:
		var z: float = -length * 0.5 + length / count * (i + 0.5)
		for side: float in [-1.0, 1.0]:
			ribs.append(Transform3D(frame, frame * Vector3(side * (width * 0.5 + 0.02), 0.0, z)))
	_many(body, "Ribs", _box_mesh(Vector3(0.06, size.y * 0.9, 0.1), rib_paint), ribs)
	if name.begins_with("TrainCar"):
		var glass: Material = _paint("glass", Color(0.04, 0.06, 0.08), 0.15, 0.5)
		for side: float in [-1.0, 1.0]:
			_part(body, "Windows%d" % int(side), _box_mesh(Vector3(0.1, size.y * 0.26, length * 0.84), glass), Transform3D(frame, frame * Vector3(side * (width * 0.5 + 0.03), size.y * 0.16, 0)))
	else:
		# 문 쪽 끝: 세로 빗장 넷.
		var bars: Array = []
		for x: float in [-0.36, -0.12, 0.12, 0.36]:
			bars.append(Transform3D(frame, frame * Vector3(x * width, 0.0, length * 0.5 + 0.03)))
		_many(body, "DoorBars", _box_mesh(Vector3(0.06, size.y * 0.9, 0.06), dark), bars)
	if not name.begins_with("Container"):
		for end: float in [-1.0, 1.0]:
			_part(body, "Bogie%d" % int(end), _box_mesh(Vector3(width * 0.86, 0.55, 2.4), dark), Transform3D(frame, frame * Vector3(0, -size.y * 0.5 + 0.275, end * length * 0.34)))


## 탱크: 세운 원통 + 띠. tower 면 다리 위에 올린 물탱크.
func _tank(body: StaticBody3D, size: Vector3, tower: bool) -> void:
	var radius: float = minf(size.x, size.z) * 0.49
	var steel: Material = _paint("steel", Color(0.5, 0.52, 0.53), 0.45, 0.6)
	var dark: Material = _paint("trim", Color(0.12, 0.125, 0.135), 0.9)
	var tank_h: float = size.y * (0.42 if tower else 1.0)
	var tank_y: float = size.y * 0.5 - tank_h * 0.5
	_part(body, "Tank", _cyl_mesh(radius, tank_h, steel), Transform3D(Basis.IDENTITY, Vector3(0, tank_y, 0)))
	for i: int in 2:
		_part(body, "Band%d" % i, _cyl_mesh(radius * 1.03, 0.14, dark), Transform3D(Basis.IDENTITY, Vector3(0, tank_y - tank_h * 0.3 + i * tank_h * 0.6, 0)))
	_part(body, "Cap", _cyl_mesh(radius * 0.96, 0.3, steel, radius * 0.5), Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5 + 0.15, 0)))
	if tower:
		var leg_h: float = size.y - tank_h
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_part(body, "Leg%d%d" % [int(corner.x) + 1, int(corner.y) + 1], _box_mesh(Vector3(0.22, leg_h, 0.22), dark),
					Transform3D(Basis.IDENTITY, Vector3(corner.x * radius * 0.7, -size.y * 0.5 + leg_h * 0.5, corner.y * radius * 0.7)))


## 표본 탱크: 받침 · 뚜껑 사이의 유리 원통 안에 무언가 떠 있다. 희미하게 빛난다.
func _specimen(body: StaticBody3D, size: Vector3) -> void:
	var radius: float = minf(size.x, size.z) * 0.46
	var dark: Material = _paint("trim", Color(0.12, 0.125, 0.135), 0.9)
	var fluid: Material = _paint("fluid", Color(0.25, 0.85, 0.6, 0.3), 0.1, 0.0, 0.7)
	var shape: Material = _paint("specimen", Color(0.05, 0.09, 0.08), 0.9)
	_part(body, "Base", _cyl_mesh(radius * 1.08, 0.4, dark), Transform3D(Basis.IDENTITY, Vector3(0, -size.y * 0.5 + 0.2, 0)))
	_part(body, "Lid", _cyl_mesh(radius * 1.08, 0.3, dark), Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5 - 0.15, 0)))
	_part(body, "Glass", _cyl_mesh(radius, size.y - 0.7, fluid), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	var inside := CapsuleMesh.new()
	inside.radius = radius * 0.3
	inside.height = (size.y - 0.7) * 0.6
	inside.material = shape
	var seed_value: int = hash(String(body.name))
	_part(body, "Specimen", inside, Transform3D(Basis(Vector3.BACK, ((seed_value % 5) - 2) * 0.08), Vector3(0, 0.0, 0)))

# ---- 남은 상자들: 기둥·문·천막·기계·잔해 ----

func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## 긴 쪽(w)과 짧은 쪽(d)으로 적은 치수를 상자의 방향에 맞춘다.
func _wd(wide_x: bool, w: float, y: float, d: float) -> Vector3:
	return Vector3(w, y, d) if wide_x else Vector3(d, y, w)


## 긴 쪽을 따라 눕힌 원통의 방향.
func _lying(wide_x: bool) -> Basis:
	return Basis(Vector3.BACK, PI * 0.5) if wide_x else Basis(Vector3.RIGHT, PI * 0.5)


func _ball_mesh(radius: float, m: Material, half: bool = false) -> SphereMesh:
	var key: String = "ball_%.3f_%s_%s" % [radius, half, m.resource_name]
	if not _shared.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius if half else radius * 2.0
		mesh.is_hemisphere = half
		mesh.radial_segments = 16
		mesh.rings = 8
		mesh.material = m
		_shared[key] = mesh
	return _shared[key]


func _prism(size: Vector3, m: Material) -> PrismMesh:
	var mesh := PrismMesh.new()
	mesh.size = size
	mesh.material = m
	return mesh


func _dark() -> Material:
	return _paint("trim", Color(0.12, 0.125, 0.135), 0.9)


func _steel() -> Material:
	return _paint("steel", Color(0.5, 0.52, 0.53), 0.45, 0.6)


func _hazard() -> Material:
	return _paint("hazard", Color(0.78, 0.6, 0.1), 0.7)


## 기둥: 상자는 그대로, 받침·머리·경고 띠를 두른다.
func _pillar(body: StaticBody3D, size: Vector3) -> void:
	var ring := Vector3(size.x + 0.3, 0.4, size.z + 0.3)
	_part(body, "Base", _box_mesh(ring, _dark()), _at(0, -size.y * 0.5 + 0.2, 0))
	_part(body, "Capital", _box_mesh(ring, _dark()), _at(0, size.y * 0.5 - 0.2, 0))
	_part(body, "Stripe", _box_mesh(Vector3(size.x + 0.04, 0.22, size.z + 0.04), _hazard()), _at(0, -size.y * 0.5 + 1.3, 0))


## 문·셔터: 상자는 그대로, 문틀 · 가로 골 · 바닥 경고 띠 · 위쪽 표시등.
func _door(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	_part(body, "Lintel", _box_mesh(_wd(wide_x, w + 0.4, 0.35, d + 0.3), _dark()), _at(0, size.y * 0.5 - 0.1, 0))
	for side: int in [-1, 1]:
		var at: Vector3 = _wd(wide_x, side * (w * 0.5 + 0.05), 0, 0)
		_part(body, "Post%d" % (side + 1), _box_mesh(_wd(wide_x, 0.3, size.y, d + 0.3), _dark()), Transform3D(Basis.IDENTITY, at))
	var slats: Array = []
	var lights: Array = []
	var count: int = int((size.y - 0.9) / 0.4)
	for face: int in [-1, 1]:
		for i: int in count:
			slats.append(Transform3D(Basis.IDENTITY, _wd(wide_x, 0, -size.y * 0.5 + 0.6 + i * 0.4, face * (d * 0.5 + 0.015))))
		lights.append(Transform3D(Basis.IDENTITY, _wd(wide_x, 0, size.y * 0.5 - 0.1, face * (d * 0.5 + 0.16))))
		_part(body, "Hazard%d" % (face + 1), _box_mesh(_wd(wide_x, w - 0.3, 0.3, 0.04), _hazard()),
				Transform3D(Basis.IDENTITY, _wd(wide_x, 0, -size.y * 0.5 + 0.2, face * (d * 0.5 + 0.02))))
	_many(body, "Slats", _box_mesh(_wd(wide_x, w - 0.3, 0.07, 0.05), _dark()), slats)
	_many(body, "Lights", _box_mesh(_wd(wide_x, 0.5, 0.12, 0.06), _paint("lamp_red", Color(0.9, 0.12, 0.08), 0.4, 0.0, 2.0)), lights)


## 천막: 천 벽 + 박공 지붕 + 어두운 입구.
func _tent(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	var canvas: Material = _paint("canvas_" + mood_name, Color(0.62, 0.64, 0.62) if mood_name == "snow" else Color(0.3, 0.33, 0.22), 0.95)
	var wall_h: float = size.y * 0.58
	_part(body, "Walls", _box_mesh(_wd(wide_x, w * 0.97, wall_h, d * 0.97), canvas), _at(0, -size.y * 0.5 + wall_h * 0.5, 0))
	# 프리즘의 용마루는 z 방향이다 → 긴 쪽이 x 면 돌린다.
	var roof_basis: Basis = Basis(Vector3.UP, PI * 0.5) if wide_x else Basis.IDENTITY
	_part(body, "Roof", _prism(Vector3(d * 1.06, size.y - wall_h, w * 1.02), canvas), Transform3D(roof_basis, Vector3(0, size.y * 0.5 - (size.y - wall_h) * 0.5, 0)))
	for side: int in [-1, 1]:
		_part(body, "Flap%d" % (side + 1), _box_mesh(_wd(wide_x, 0.05, wall_h * 0.85, d * 0.3), _dark()),
				Transform3D(Basis.IDENTITY, _wd(wide_x, side * (w * 0.485 + 0.01), -size.y * 0.5 + wall_h * 0.43, 0)))
	_part(body, "Ridge", _box_mesh(_wd(wide_x, w * 1.04, 0.08, 0.08), _dark()), _at(0, size.y * 0.5, 0))


## 발전기: 받침대 위의 몸통, 옆면 통풍구, 배기관, 조작반.
func _generator(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	var paint: Material = _paint("machine", Color(0.5, 0.43, 0.15), 0.7, 0.2)
	_part(body, "Skid", _box_mesh(_wd(wide_x, w, 0.3, d), _dark()), _at(0, -size.y * 0.5 + 0.15, 0))
	var body_h: float = size.y * 0.74
	_part(body, "Housing", _box_mesh(_wd(wide_x, w * 0.94, body_h, d * 0.9), paint), _at(0, -size.y * 0.5 + 0.3 + body_h * 0.5, 0))
	var vents: Array = []
	for face: int in [-1, 1]:
		for i: int in int(w * 0.94 / 1.5):
			vents.append(Transform3D(Basis.IDENTITY, _wd(wide_x, -w * 0.47 + 0.9 + i * 1.5, -size.y * 0.5 + 0.3 + body_h * 0.55, face * (d * 0.45 + 0.01))))
	_many(body, "Vents", _box_mesh(_wd(wide_x, 1.0, body_h * 0.5, 0.05), _dark()), vents)
	for i: int in 2:
		var at: Vector3 = _wd(wide_x, -w * 0.3 + i * 0.7, size.y * 0.5 - 0.15, d * 0.2)
		_part(body, "Exhaust%d" % i, _cyl_mesh(0.14, size.y * 0.3, _dark()), Transform3D(Basis.IDENTITY, at))
	_part(body, "Panel", _box_mesh(_wd(wide_x, 0.08, 0.9, 1.2), _dark()), Transform3D(Basis.IDENTITY, _wd(wide_x, w * 0.47 + 0.03, 0.1, 0)))
	_part(body, "PanelLight", _box_mesh(_wd(wide_x, 0.05, 0.1, 0.3), _paint("lamp_green", Color(0.2, 0.9, 0.35), 0.4, 0.0, 2.0)),
			Transform3D(Basis.IDENTITY, _wd(wide_x, w * 0.47 + 0.08, 0.35, 0)))
	_part(body, "FuelTank", _cyl_mesh(d * 0.2, w * 0.3, _steel()), Transform3D(_lying(wide_x), _wd(wide_x, w * 0.25, size.y * 0.5 - d * 0.1, -d * 0.15)))


## 냉각기·옥상 실외기: 몸통 + 위쪽 팬 + 옆 그릴.
func _hvac(body: StaticBody3D, size: Vector3) -> void:
	var shell: Material = _paint("hvac", Color(0.62, 0.64, 0.64), 0.6, 0.3)
	_part(body, "Feet", _box_mesh(Vector3(size.x * 0.9, 0.2, size.z * 0.9), _dark()), _at(0, -size.y * 0.5 + 0.1, 0))
	_part(body, "Shell", _box_mesh(Vector3(size.x * 0.96, size.y - 0.3, size.z * 0.96), shell), _at(0, 0.05, 0))
	var fan_r: float = minf(size.x, size.z) * 0.36
	_part(body, "FanRing", _cyl_mesh(fan_r, 0.16, _dark()), _at(0, size.y * 0.5 - 0.06, 0))
	_part(body, "FanHub", _cyl_mesh(fan_r * 0.25, 0.2, _steel()), _at(0, size.y * 0.5 - 0.03, 0))
	var grills: Array = []
	for i: int in int((size.y - 0.8) / 0.22):
		for face: int in [-1, 1]:
			grills.append(_at(0, -size.y * 0.5 + 0.5 + i * 0.22, face * (size.z * 0.48 + 0.01)))
	_many(body, "Grills", _box_mesh(Vector3(size.x * 0.8, 0.08, 0.04), _dark()), grills)


## 위성 접시: 받침 + 기둥 + 기울어진 접시 + 급전부.
func _dish(body: StaticBody3D, size: Vector3) -> void:
	var r: float = minf(size.x, size.z) * 0.48
	var white: Material = _paint("dish", Color(0.72, 0.73, 0.72), 0.6, 0.2)
	_part(body, "Pedestal", _box_mesh(Vector3(size.x * 0.4, size.y * 0.3, size.z * 0.4), _dark()), _at(0, -size.y * 0.35, 0))
	_part(body, "Mast", _cyl_mesh(0.16, size.y * 0.4, _steel()), _at(0, -size.y * 0.05, 0))
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(42.0))
	var center := Vector3(0, size.y * 0.5 - r * 0.62, 0)
	_part(body, "Dish", _cyl_mesh(r * 0.18, r * 0.42, white, r), Transform3D(tilt, center))
	_part(body, "Feed", _cyl_mesh(0.04, r * 0.9, _dark()), Transform3D(tilt, center + tilt * Vector3(0, r * 0.5, 0)))
	_part(body, "FeedHorn", _box_mesh(Vector3(0.18, 0.18, 0.18), _dark()), Transform3D(tilt, center + tilt * Vector3(0, r * 0.95, 0)))


## 안테나·송신탑 기둥: 장대 + 가로대 + 꼭대기 경고등.
func _mast(body: StaticBody3D, size: Vector3) -> void:
	var thick: float = minf(size.x, size.z)
	_part(body, "Pole", _cyl_mesh(thick * 0.22, size.y, _steel(), thick * 0.12), _at(0, 0, 0))
	var bars: Array = []
	for i: int in 3:
		var y: float = size.y * (0.1 + i * 0.16)
		bars.append(_at(0, y, 0))
		bars.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, y + 0.3, 0)))
	_many(body, "Bars", _box_mesh(Vector3(thick * (2.6), 0.07, 0.07), _steel()), bars)
	_part(body, "Beacon", _ball_mesh(0.14, _paint("lamp_red", Color(0.9, 0.12, 0.08), 0.4, 0.0, 2.0)), _at(0, size.y * 0.5 + 0.1, 0))


## 추락한 헬기 동체: 몸통 · 조종석 유리 · 엔진 덮개 · 처진 날개 · 착륙대.
func _heli(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	var hull: Material = _paint("heli", Color(0.2, 0.24, 0.19), 0.75, 0.2)
	var glass: Material = _paint("glass_dark", Color(0.05, 0.07, 0.09), 0.15, 0.4)
	_part(body, "Fuselage", _box_mesh(_wd(wide_x, w * 0.62, size.y * 0.62, d * 0.82), hull), Transform3D(Basis.IDENTITY, _wd(wide_x, w * 0.08, 0.0, 0)))
	_part(body, "Cockpit", _box_mesh(_wd(wide_x, w * 0.2, size.y * 0.5, d * 0.74), glass), Transform3D(Basis.IDENTITY, _wd(wide_x, -w * 0.32, -size.y * 0.05, 0)))
	_part(body, "Nose", _box_mesh(_wd(wide_x, w * 0.08, size.y * 0.3, d * 0.6), hull), Transform3D(Basis.IDENTITY, _wd(wide_x, -w * 0.45, -size.y * 0.14, 0)))
	_part(body, "Engine", _box_mesh(_wd(wide_x, w * 0.36, size.y * 0.2, d * 0.5), hull), Transform3D(Basis.IDENTITY, _wd(wide_x, w * 0.1, size.y * 0.38, 0)))
	_part(body, "RotorMast", _cyl_mesh(0.12, 0.4, _dark()), Transform3D(Basis.IDENTITY, _wd(wide_x, w * 0.05, size.y * 0.5 + 0.1, 0)))
	var hub: Vector3 = _wd(wide_x, w * 0.05, size.y * 0.5 + 0.28, 0)
	for i: int in 2:
		var turn := Basis(Vector3.UP, 0.5 + i * 1.7) * Basis(Vector3.BACK, 0.12 + i * 0.1)
		_part(body, "Blade%d" % i, _box_mesh(Vector3(w * 0.5, 0.05, 0.32), _dark()), Transform3D(turn, hub + turn * Vector3(w * 0.25, 0, 0)))
	for side: int in [-1, 1]:
		_part(body, "Skid%d" % (side + 1), _cyl_mesh(0.06, w * 0.6, _dark()), Transform3D(_lying(wide_x), _wd(wide_x, 0, -size.y * 0.5 + 0.06, side * d * 0.4)))
		for k: int in [-1, 1]:
			_part(body, "Strut%d%d" % [side + 1, k + 1], _box_mesh(Vector3(0.07, size.y * 0.2, 0.07), _dark()),
					Transform3D(Basis.IDENTITY, _wd(wide_x, k * w * 0.18, -size.y * 0.5 + size.y * 0.1, side * d * 0.4)))


## 헬기 꼬리: 가늘어지는 붐 + 수직 꼬리날개.
func _heli_tail(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	var hull: Material = _paint("heli", Color(0.2, 0.24, 0.19), 0.75, 0.2)
	_part(body, "Boom", _cyl_mesh(d * 0.42, w, hull, d * 0.2), Transform3D(_lying(wide_x), Vector3.ZERO))
	_part(body, "Fin", _box_mesh(_wd(wide_x, w * 0.16, size.y * 1.3, 0.1), hull), Transform3D(Basis.IDENTITY, _wd(wide_x, -w * 0.42, size.y * 0.35, 0)))
	_part(body, "TailRotor", _cyl_mesh(size.y * 0.42, 0.04, _dark()), Transform3D(_lying(not wide_x), _wd(wide_x, -w * 0.42, size.y * 0.6, 0.1)))


## 개찰구: 양쪽 함 + 가로 막대.
func _turnstile(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	for side: int in [-1, 1]:
		_part(body, "Cabinet%d" % (side + 1), _box_mesh(_wd(wide_x, 0.3, size.y, d), _steel()), Transform3D(Basis.IDENTITY, _wd(wide_x, side * (w * 0.5 - 0.15), 0, 0)))
		_part(body, "Reader%d" % (side + 1), _box_mesh(_wd(wide_x, 0.2, 0.04, d * 0.5), _paint("lamp_red", Color(0.9, 0.12, 0.08), 0.4, 0.0, 2.0)),
				Transform3D(Basis.IDENTITY, _wd(wide_x, side * (w * 0.5 - 0.15), size.y * 0.5 + 0.02, 0)))
	for i: int in 3:
		_part(body, "Bar%d" % i, _cyl_mesh(0.03, w - 0.6, _steel()), Transform3D(_lying(wide_x), Vector3(0, -size.y * 0.5 + 0.35 + i * 0.3, 0)))


## 분수: 상자는 수조로 두고 테두리 · 물 · 가운데 기둥과 그릇을 올린다.
func _fountain(body: StaticBody3D, size: Vector3) -> void:
	var stone: Material = _paint("stone", Color(0.42, 0.42, 0.4), 0.9)
	_part(body, "Rim", _box_mesh(Vector3(size.x + 0.25, 0.16, size.z + 0.25), stone), _at(0, size.y * 0.5 - 0.02, 0))
	_part(body, "Water", _box_mesh(Vector3(size.x - 0.5, 0.05, size.z - 0.5), _paint("water", Color(0.12, 0.2, 0.24), 0.08, 0.3)), _at(0, size.y * 0.5 + 0.065, 0))
	_part(body, "Column", _cyl_mesh(0.24, 1.3, stone, 0.16), _at(0, size.y * 0.5 + 0.65, 0))
	_part(body, "Bowl", _cyl_mesh(0.2, 0.28, stone, minf(size.x, size.z) * 0.26), _at(0, size.y * 0.5 + 1.4, 0))


## 우물: 돌 테두리 + 기둥 두 개 + 작은 지붕.
func _well(body: StaticBody3D, size: Vector3) -> void:
	var r: float = minf(size.x, size.z) * 0.48
	var stone: Material = _paint("stone", Color(0.42, 0.42, 0.4), 0.9)
	var wood: Material = _paint("wood", Color(0.3, 0.2, 0.12), 0.9)
	_part(body, "Ring", _cyl_mesh(r, size.y, stone), _at(0, 0, 0))
	_part(body, "Hole", _cyl_mesh(r * 0.76, 0.04, _paint("void", Color(0.02, 0.02, 0.025), 1.0)), _at(0, size.y * 0.5 + 0.01, 0))
	for side: int in [-1, 1]:
		_part(body, "Post%d" % (side + 1), _box_mesh(Vector3(0.14, 1.7, 0.14), wood), _at(side * r * 0.86, size.y * 0.5 + 0.85, 0))
	_part(body, "Beam", _cyl_mesh(0.06, r * 1.8, wood), Transform3D(_lying(true), Vector3(0, size.y * 0.5 + 1.35, 0)))
	_part(body, "Roof", _prism(Vector3(r * 1.7, 0.6, r * 2.3), wood), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, size.y * 0.5 + 2.0, 0)))


## 화단: 상자는 그대로, 흙과 덤불을 올린다.
func _planter(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	_part(body, "Soil", _box_mesh(_wd(wide_x, w - 0.2, 0.06, d - 0.2), _paint("soil", Color(0.13, 0.1, 0.07), 1.0)), _at(0, size.y * 0.5 + 0.03, 0))
	var leaf: Material = _paint("shrub_" + mood_name, Color(0.75, 0.78, 0.8) if mood_name == "snow" else Color(0.1, 0.19, 0.08), 0.95)
	var shrubs: Array = []
	var count: int = maxi(2, int(w / (d * 0.9)))
	var seed_value: int = hash(String(body.name))
	for i: int in count:
		var scale: float = 0.8 + ((seed_value >> i) % 4) * 0.12
		shrubs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(scale, scale * 0.85, scale)), _wd(wide_x, -w * 0.5 + (i + 0.5) * w / count, size.y * 0.5 + d * 0.3, 0)))
	_many(body, "Shrubs", _ball_mesh(d * 0.5, leaf), shrubs)


## 격리 캡슐: 어두운 받침 · 뚜껑 사이의 철 몸통, 긴 면에 빛나는 관찰창.
func _containment(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	_part(body, "Base", _box_mesh(_wd(wide_x, w, 0.3, d), _dark()), _at(0, -size.y * 0.5 + 0.15, 0))
	_part(body, "Lid", _box_mesh(_wd(wide_x, w, 0.3, d), _dark()), _at(0, size.y * 0.5 - 0.15, 0))
	_part(body, "Shell", _box_mesh(_wd(wide_x, w * 0.94, size.y - 0.6, d * 0.92), _steel()), _at(0, 0, 0))
	var glow: Material = _paint("fluid_window", Color(0.25, 0.85, 0.6), 0.2, 0.0, 1.4)
	for face: int in [-1, 1]:
		_part(body, "Window%d" % (face + 1), _box_mesh(_wd(wide_x, w * 0.6, size.y * 0.3, 0.04), glow),
				Transform3D(Basis.IDENTITY, _wd(wide_x, 0, size.y * 0.08, face * (d * 0.46 + 0.01))))
		_part(body, "Hazard%d" % (face + 1), _box_mesh(_wd(wide_x, w * 0.94, 0.16, 0.03), _hazard()),
				Transform3D(Basis.IDENTITY, _wd(wide_x, 0, -size.y * 0.5 + 0.5, face * (d * 0.46 + 0.01))))


## 배관 밸브: 굵은 관 + 세운 관 + 빨간 손잡이 바퀴.
func _valve(body: StaticBody3D, size: Vector3) -> void:
	var red: Material = _paint("valve_red", Color(0.6, 0.1, 0.08), 0.6, 0.3)
	_part(body, "Pipe", _cyl_mesh(size.y * 0.24, size.x, _steel()), Transform3D(_lying(true), Vector3(0, -size.y * 0.2, 0)))
	_part(body, "Stem", _cyl_mesh(0.07, size.y * 0.7, _dark()), _at(0, size.y * 0.15, 0))
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.2
	wheel.outer_radius = 0.28
	wheel.rings = 16
	wheel.ring_segments = 8
	wheel.material = red
	_part(body, "Wheel", wheel, _at(0, size.y * 0.5 - 0.05, 0))
	_part(body, "Spoke", _box_mesh(Vector3(0.44, 0.04, 0.05), red), _at(0, size.y * 0.5 - 0.05, 0))
	for side: int in [-1, 1]:
		_part(body, "Flange%d" % (side + 1), _cyl_mesh(size.y * 0.32, 0.08, _dark()), Transform3D(_lying(true), Vector3(side * size.x * 0.42, -size.y * 0.2, 0)))


## 쓰러진 통나무: 누운 원통 + 밝은 단면 + 부러진 가지.
func _log(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var r: float = minf(minf(size.x, size.z), size.y) * 0.5
	var bark: Material = _paint("bark", Color(0.16, 0.11, 0.07), 0.95)
	_part(body, "Trunk", _cyl_mesh(r, w, bark, r * 0.8), Transform3D(_lying(wide_x), Vector3.ZERO))
	_part(body, "Cut", _cyl_mesh(r * 0.86, w + 0.02, _paint("heartwood", Color(0.5, 0.38, 0.22), 0.9), r * 0.68), Transform3D(_lying(wide_x), Vector3.ZERO))
	_part(body, "Branch", _cyl_mesh(r * 0.25, r * 1.6, bark, r * 0.12), Transform3D(Basis(Vector3.BACK if not wide_x else Vector3.RIGHT, 0.6), _wd(wide_x, w * 0.15, r * 0.9, 0)))


## 눈 더미: 납작한 반구.
func _drift(body: StaticBody3D, size: Vector3) -> void:
	var snow: Material = _paint("snow", Color(0.82, 0.85, 0.88), 0.85)
	_part(body, "Mound", _ball_mesh(0.5, snow, true), Transform3D(Basis.IDENTITY.scaled(Vector3(size.x * 1.08, size.y * 2.0, size.z * 1.08)), Vector3(0, -size.y * 0.5, 0)))


## 수레: 짐칸 · 바퀴 네 개 · 손잡이.
func _cart(body: StaticBody3D, size: Vector3) -> void:
	var wide_x: bool = size.x >= size.z
	var w: float = maxf(size.x, size.z)
	var d: float = minf(size.x, size.z)
	var metal_cart: bool = String(body.name).begins_with("Feed")
	var frame: Material = _steel() if metal_cart else _paint("wood", Color(0.3, 0.2, 0.12), 0.9)
	var wheel_r: float = size.y * 0.24
	_part(body, "Bed", _box_mesh(_wd(wide_x, w * 0.82, 0.1, d * 0.86), frame), _at(0, -size.y * 0.5 + wheel_r * 1.7, 0))
	for face: int in [-1, 1]:
		_part(body, "Side%d" % (face + 1), _box_mesh(_wd(wide_x, w * 0.82, size.y * 0.42, 0.06), frame),
				Transform3D(Basis.IDENTITY, _wd(wide_x, 0, size.y * 0.16, face * d * 0.42)))
		_part(body, "End%d" % (face + 1), _box_mesh(_wd(wide_x, 0.06, size.y * 0.42, d * 0.86), frame),
				Transform3D(Basis.IDENTITY, _wd(wide_x, face * w * 0.4, size.y * 0.16, 0)))
		_part(body, "Handle%d" % (face + 1), _cyl_mesh(0.03, w * 0.2, _dark()), Transform3D(_lying(wide_x), _wd(wide_x, w * 0.5 - w * 0.02, size.y * 0.25, face * d * 0.3)))
		for k: int in [-1, 1]:
			_part(body, "Wheel%d%d" % [face + 1, k + 1], _cyl_mesh(wheel_r, 0.1, _dark()),
					Transform3D(_lying(not wide_x), _wd(wide_x, k * w * 0.28, -size.y * 0.5 + wheel_r, face * (d * 0.5 - 0.05))))
	_part(body, "Load", _box_mesh(_wd(wide_x, w * 0.5, size.y * 0.3, d * 0.6), _paint("sack", Color(0.4, 0.36, 0.27), 0.95)), Transform3D(Basis.IDENTITY, _wd(wide_x, -w * 0.08, size.y * 0.1, 0)))


## 작업대: 상판 + 다리 + 선반.
func _table(body: StaticBody3D, size: Vector3) -> void:
	_part(body, "Top", _box_mesh(Vector3(size.x, 0.08, size.z), _steel()), _at(0, size.y * 0.5 - 0.04, 0))
	_part(body, "Shelf", _box_mesh(Vector3(size.x * 0.92, 0.05, size.z * 0.86), _steel()), _at(0, -size.y * 0.2, 0))
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_part(body, "Leg%d%d" % [sx + 1, sz + 1], _box_mesh(Vector3(0.08, size.y, 0.08), _dark()), _at(sx * (size.x * 0.5 - 0.06), 0, sz * (size.z * 0.5 - 0.06)))
	_part(body, "Tray", _box_mesh(Vector3(size.x * 0.3, 0.06, size.z * 0.6), _dark()), _at(-size.x * 0.2, size.y * 0.5 + 0.03, 0))


## 하역장: 상자는 그대로, 가장자리 경고 띠와 고무 범퍼.
func _dock(body: StaticBody3D, size: Vector3) -> void:
	_part(body, "Edge", _box_mesh(Vector3(size.x + 0.04, 0.14, size.z + 0.04), _hazard()), _at(0, size.y * 0.5 - 0.07, 0))
	var bumpers: Array = []
	for i: int in int(size.x / 2.0):
		for face: int in [-1, 1]:
			bumpers.append(_at(-size.x * 0.5 + 1.0 + i * 2.0, 0.0, face * (size.z * 0.5 + 0.05)))
	_many(body, "Bumpers", _box_mesh(Vector3(0.4, size.y * 0.5, 0.1), _dark()), bumpers)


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
