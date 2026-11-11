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


func material(name: String, color: Color) -> StandardMaterial3D:
	if not _materials.has(name):
		var m := StandardMaterial3D.new()
		m.resource_name = name
		m.albedo_color = color
		m.roughness = 0.9
		_materials[name] = m
	return _materials[name]


func ground() -> StandardMaterial3D:
	return material("ground", Color(0.42, 0.43, 0.44))


func wall() -> StandardMaterial3D:
	return material("wall", Color(0.3, 0.31, 0.33))


func block() -> StandardMaterial3D:
	return material("block", Color(0.36, 0.36, 0.38))


func prop() -> StandardMaterial3D:
	return material("prop", Color(0.58, 0.58, 0.56))


func marker() -> StandardMaterial3D:
	return material("marker", Color(0.75, 0.62, 0.2))


## 지형을 담을 내비게이션 영역을 만든다. 지형을 다 넣은 뒤 bake() 를 부른다.
func begin() -> void:
	region = NavigationRegion3D.new()
	region.name = "Navigation"
	geometry = Node3D.new()
	geometry.name = "Geometry"
	region.add_child(geometry)


func _static_box(name: String, center: Vector3, size: Vector3, m: StandardMaterial3D, rot_deg: Vector3, body: StaticBody3D) -> StaticBody3D:
	body.name = name
	body.position = center
	body.rotation_degrees = rot_deg
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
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


func box(name: String, center: Vector3, size: Vector3, m: StandardMaterial3D, rot_deg := Vector3.ZERO) -> void:
	geometry.add_child(_static_box(name, center, size, m, rot_deg, StaticBody3D.new()))


## x0~x1, z0~z1 범위를 바닥(y=0)부터 높이 h 까지 채운다.
func rect(name: String, x0: float, x1: float, z0: float, z1: float, h: float, m: StandardMaterial3D) -> void:
	box(name, Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), h, absf(z1 - z0)), m)


func floor_slab(x0: float, x1: float, z0: float, z1: float) -> void:
	box("Ground", Vector3((x0 + x1) * 0.5, -0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), 1.0, absf(z1 - z0)), ground())


## z 위치에 x0~x1 을 가로지르는 벽을 세우되, gap_x0~gap_x1 은 비운다(문 자리).
func wall_with_gap(name: String, x0: float, x1: float, z: float, gap_x0: float, gap_x1: float, h: float = 4.0, thickness: float = 1.0) -> void:
	if gap_x0 > x0:
		rect(name + "A", x0, gap_x0, z - thickness * 0.5, z + thickness * 0.5, h, wall())
	if gap_x1 < x1:
		rect(name + "B", gap_x1, x1, z - thickness * 0.5, z + thickness * 0.5, h, wall())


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


## 스테이지 루트(StageController) + 조명 + Phases 를 만든다. bake() 뒤에 부른다.
func make_root(name: String, stage_data: Resource, sun_rotation := Vector3(-48, -25, 0)) -> void:
	scene_root = load("res://scripts/stage/stage_controller.gd").new()
	scene_root.name = name
	scene_root.set("stage_data", stage_data)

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
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	scene_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = sun_rotation
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	scene_root.add_child(sun)
	scene_root.add_child(region)

	phases = Node3D.new()
	phases.name = "Phases"
	scene_root.add_child(phases)
	scene_root.set("phases_root", phases)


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


func spawns(anchor: Node3D, group: StringName, points: Array) -> void:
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


func sentry(anchor: Node3D, pos: Vector3, yaw_deg: float, scene_path: String) -> void:
	var sp: Marker3D = load("res://scripts/stage/sentry_point.gd").new()
	sp.name = "Sentry_%d" % anchor.get_child_count()
	sp.position = pos + Vector3(0, 0.1, 0)
	sp.rotation_degrees.y = yaw_deg
	sp.set("enemy_scene", load(scene_path))
	anchor.add_child(sp)


func escort(anchor: Node3D, points: Array) -> void:
	var path := Path3D.new()
	path.name = "EscortPath"
	var curve := Curve3D.new()
	for p: Vector3 in points:
		curve.add_point(p)
	path.curve = curve
	anchor.add_child(path)
	var unit: Node3D = load(COMMON + "escort_survivor.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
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
	_own(scene_root)
	var packed := PackedScene.new()
	var pack_error: int = packed.pack(scene_root)
	print("save %s: pack=%d save=%d" % [path, pack_error, ResourceSaver.save(packed, path)])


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
