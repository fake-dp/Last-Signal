extends GutTest
## 다듬기 ③: 맵의 상자를 실제 소품 모형(차 · 방호벽 · 바위 · 상자 · 책상 · 나무)으로 바꾼 결과.


func _open(path: String) -> StageController:
	var stage: StageController = (load(path) as PackedScene).instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(3)
	return stage


func _props_named(stage: Node, prefix: String) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for body: Node in stage.get_node("Navigation/Geometry").get_children():
		if String(body.name).begins_with(prefix) and body.has_node("Prop"):
			found.append(body.get_node("Prop"))
	return found


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


func test_forest_is_full_of_trees_and_rocks() -> void:
	var forest: StageController = await _open("res://scenes/stages/ch2_1/ch2_1.tscn")
	var trees: Array[Node3D] = _props_named(forest, "Tree")
	assert_gt(trees.size(), 80)
	assert_eq(trees[0].scene_file_path, "res://scenes/props/pine_tree.tscn")
	var heights: Dictionary = {}
	for tree: Node3D in trees:
		heights[snappedf(tree.transform.basis.x.length(), 0.01)] = true
	assert_gt(heights.size(), 2, "나무마다 굵기가 조금씩 다르다")
	var rocks: Array[Node3D] = _props_named(forest, "Rock")
	assert_gt(rocks.size(), 10)
	assert_string_contains(rocks[0].scene_file_path, "rock_09")


func test_dressed_boxes_keep_collision_but_lose_the_box_mesh() -> void:
	var city: StageController = await _open("res://scenes/stages/ch1_1/ch1_1.tscn")
	var car: Node = city.get_node("Navigation/Geometry/PlazaCarWest")
	assert_not_null(car.get_node_or_null("CollisionShape3D"), "충돌은 그대로")
	assert_null(car.get_node_or_null("Mesh"), "상자 모형은 없앤다")
	assert_string_contains((car.get_node("Prop") as Node3D).scene_file_path, "covered_car")
	# 벽 · 바닥 · 건물은 그대로 상자다.
	for name: String in ["Ground", "WallWest", "ApartmentSW", "Fountain"]:
		var body: Node = city.get_node("Navigation/Geometry/" + name)
		assert_not_null(body.get_node_or_null("Mesh"), name)
		assert_null(body.get_node_or_null("Prop"), name)


func test_props_fill_their_box() -> void:
	var arena: StageController = await _open("res://scenes/stages/ch2_b/ch2_b.tscn")
	var barrier: StaticBody3D = arena.get_node("Navigation/Geometry/ArenaBarrier0")
	var box: Vector3 = ((barrier.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
	var pieces: int = 0
	var total: AABB = AABB()
	for child: Node in barrier.get_children():
		if not String(child.name).begins_with("Prop"):
			continue
		for mesh: Node in child.find_children("*", "MeshInstance3D", true, false):
			var bounds: AABB = (child as Node3D).transform * ((mesh as MeshInstance3D).transform * (mesh as MeshInstance3D).get_aabb())
			total = bounds if pieces == 0 else total.merge(bounds)
			pieces += 1
	assert_gt(pieces, 1, "긴 방호벽은 여러 개를 이어 놓는다")
	for axis: int in 3:
		assert_almost_eq(total.size[axis], box[axis], 0.12, "소품이 충돌 상자와 같은 크기 (축 %d)" % axis)
		assert_almost_eq(total.get_center()[axis], 0.0, 0.08, "가운데 정렬 (축 %d)" % axis)


func test_tall_walls_with_matching_names_are_left_alone() -> void:
	var outskirts: StageController = await _open("res://scenes/stages/ch3_1/ch3_1.tscn")
	# "FenceAB…" 는 4m 높이의 벽이다 — 낮은 방호벽 규칙에 걸리면 안 된다.
	var wall: Node = outskirts.get_node("Navigation/Geometry/FenceABA")
	assert_not_null(wall.get_node_or_null("Mesh"))
	assert_null(wall.get_node_or_null("Prop"))
	var pines: Array[Node3D] = _props_named(outskirts, "Pine")
	assert_eq(pines.size(), 6)
	assert_eq(pines[0].scene_file_path, "res://scenes/props/pine_tree_snow.tscn", "설산의 나무는 눈 덮인 것")


func test_prop_models_are_recorded_in_the_license_file() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/assets_manifest.json"))
	var licenses: String = FileAccess.get_file_as_string("res://ASSETS_LICENSE.md")
	var models: int = 0
	for asset: Dictionary in manifest["assets"]:
		if asset["type"] != "model":
			continue
		models += 1
		var id: String = asset["id"]
		assert_true(ResourceLoader.exists("res://assets/models/%s/%s_1k.gltf" % [id, id]), id)
		assert_string_contains(licenses, "`%s`" % id)
	assert_gte(models, 9)


# ---------- 코드로 만든 건물 · 차량 · 컨테이너 · 탱크 ----------

func test_buildings_get_windows_doors_and_a_roof_edge() -> void:
	var city: StageController = await _open("res://scenes/stages/ch1_1/ch1_1.tscn")
	var block: Node = city.get_node("Navigation/Geometry/ApartmentSW")
	assert_not_null(block.get_node_or_null("Mesh"), "건물은 상자를 그대로 두고 덧붙인다")
	assert_not_null(block.get_node_or_null("Roof"))
	var dark: InstancedMesh = block.get_node("Windows")
	var lit: InstancedMesh = block.get_node("WindowsLit")
	assert_gt(dark.transforms.size(), 10)
	assert_gt(lit.transforms.size(), 0, "몇몇 창은 불이 켜져 있다")
	assert_lt(lit.transforms.size(), dark.transforms.size(), "대부분은 꺼져 있다")
	assert_eq(dark.multimesh.instance_count, dark.transforms.size(), "시작할 때 한 번에 그리는 묶음으로 만든다")
	var floors: Dictionary = {}
	for xform: Transform3D in dark.transforms:
		floors[snappedf(xform.origin.y, 0.1)] = true
	assert_gt(floors.size(), 1, "7m 건물은 두 층 이상")
	var has_door: bool = false
	for child: Node in block.get_children():
		has_door = has_door or String(child.name).begins_with("Door")
	assert_true(has_door)


func test_trucks_have_a_cab_cargo_and_wheels() -> void:
	var outskirts: StageController = await _open("res://scenes/stages/ch3_1/ch3_1.tscn")
	var truck: Node = outskirts.get_node("Navigation/Geometry/ConvoyTruckA")
	assert_null(truck.get_node_or_null("Mesh"))
	assert_not_null(truck.get_node_or_null("CollisionShape3D"))
	for part: String in ["Chassis", "Cab", "Cargo", "Windshield", "Wheel0", "Wheel5"]:
		assert_not_null(truck.get_node_or_null(part), part)
	# 바퀴는 바닥에 닿고, 차 전체는 충돌 상자 안에 있다.
	var box: Vector3 = ((truck.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
	var wheel: MeshInstance3D = truck.get_node("Wheel0")
	assert_almost_eq(wheel.position.y - (wheel.mesh as CylinderMesh).bottom_radius, -box.y * 0.5, 0.01)
	var cargo: MeshInstance3D = truck.get_node("Cargo")
	assert_almost_eq(cargo.position.y + (cargo.mesh as BoxMesh).size.y * 0.5, box.y * 0.5, 0.01, "짐칸 윗면 = 상자 윗면")
	var city: StageController = await _open("res://scenes/stages/ch1_1/ch1_1.tscn")
	assert_not_null(city.get_node_or_null("Navigation/Geometry/BusWreck/Cabin"), "버스는 객실 하나")


func test_containers_are_tinted_and_ribbed_and_tanks_are_round() -> void:
	var port: StageController = await _open("res://scenes/stages/ch1_5/ch1_5.tscn")
	var colors: Dictionary = {}
	for body: Node in port.get_node("Navigation/Geometry").get_children():
		if not String(body.name).begins_with("Container"):
			continue
		var mesh: MeshInstance3D = body.get_node("Mesh")
		assert_not_null(mesh.material_override, String(body.name))
		colors[mesh.material_override.get("albedo_color")] = true
		assert_gt((body.get_node("Ribs") as InstancedMesh).transforms.size(), 10)
	assert_gt(colors.size(), 2, "컨테이너 색이 여러 가지")
	var depths: StageController = await _open("res://scenes/stages/ch3_5/ch3_5.tscn")
	var tank: Node = depths.get_node("Navigation/Geometry/SpecimenTank0")
	assert_null(tank.get_node_or_null("Mesh"))
	assert_true((tank.get_node("Glass") as MeshInstance3D).mesh is CylinderMesh)
	assert_not_null(tank.get_node_or_null("Specimen"), "안에 무언가 떠 있다")


func test_leftover_boxes_become_models() -> void:
	# [스테이지, 상자 이름, 있어야 하는 조각, 상자(Mesh)가 남는가]
	var cases: Array = [
		["ch2_5/ch2_5", "Tent0", "Roof", false],
		["ch2_3/ch2_3", "Generator", "Housing", false],
		["ch2_3/ch2_3", "DishWest", "Dish", false],
		["ch2_3/ch2_3", "AntennaMast", "Beacon", false],
		["ch2_1/ch2_1", "HeliBody", "Cockpit", false],
		["ch2_1/ch2_1", "FallenLog", "Trunk", false],
		["ch2_2/ch2_2", "Well", "Ring", false],
		["ch2_2/ch2_2", "CartA", "Wheel00", false],
		["ch1_1/ch1_1", "Fountain", "Column", true],
		["ch1_1/ch1_1", "MainGate", "Slats", true],
		["ch1_4/ch1_4", "Turnstile0", "Bar0", false],
		["ch3_1/ch3_1", "DriftA0", "Mound", false],
		["ch3_4/ch3_4", "Chiller0", "FanRing", false],
		["ch3_4/ch3_4", "PipeValveA", "Wheel", false],
		["ch3_f/ch3_f", "ContainmentWest", "Window0", false],
	]
	var opened: Dictionary = {}
	for case: Array in cases:
		if not opened.has(case[0]):
			opened[case[0]] = await _open("res://scenes/stages/%s.tscn" % case[0])
		var body: Node = (opened[case[0]] as Node).get_node_or_null("Navigation/Geometry/%s" % case[1])
		assert_not_null(body, case[1])
		if body == null:
			continue
		assert_not_null(body.get_node_or_null(case[2]), "%s/%s" % [case[1], case[2]])
		assert_eq(body.get_node_or_null("Mesh") != null, case[3], "%s: 상자" % case[1])
		assert_not_null(body.get_node_or_null("CollisionShape3D"), "%s: 충돌은 상자 그대로" % case[1])
