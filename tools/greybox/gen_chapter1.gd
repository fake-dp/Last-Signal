extends SceneTree
## 1장의 나머지 스테이지(1-2 ~ 1-5, 보스 1-B) 그레이박스 생성:
##   godot --headless --path . -s tools/greybox/gen_chapter1.gd [-- 1-3 1-B]   (인자가 없으면 전부)
## 각 스테이지는 남(+Z)에서 북(-Z)으로 진행한다. 1-1은 gen_ch1_1.gd.

const Builder: Script = preload("res://tools/greybox/greybox_builder.gd")
const I: String = "res://scenes/enemies/infected/"
const SIGNAL: String = "시그널"
const SUPPLY_FULL: String = "res://data/stages/supply_full.tres"

var _done: bool = false
var b: RefCounted
var walker: PackedScene
var runner: PackedScene
var bloater: PackedScene
var screamer: PackedScene
var crawler: PackedScene
var armored: PackedScene


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		walker = load(I + "walker.tscn")
		runner = load(I + "runner.tscn")
		bloater = load(I + "bloater.tscn")
		screamer = load(I + "screamer.tscn")
		crawler = load(I + "crawler.tscn")
		armored = load(I + "armored.tscn")
		var wanted: PackedStringArray = OS.get_cmdline_user_args()
		var stages: Dictionary = {"1-2": _highway, "1-3": _hospital, "1-4": _subway, "1-5": _harbor, "1-B": _boss}
		for id: String in stages:
			if wanted.is_empty() or wanted.has(id):
				b = Builder.new()
				(stages[id] as Callable).call()
		quit()
	return false


# ---------- 공통 도우미 ----------

func _lines(texts: Array) -> Array[RadioLine]:
	var lines: Array[RadioLine] = []
	for text: String in texts:
		lines.append(b.line(SIGNAL, text))
	return lines


func _phase(id: String, kind: PhaseData.Kind, objective: String, delay: float, start: Array, done: Array) -> PhaseData:
	var phase := PhaseData.new()
	phase.id = StringName(id)
	phase.kind = kind
	phase.objective = objective
	phase.start_delay = delay
	phase.radio_on_start = _lines(start)
	phase.radio_on_complete = _lines(done)
	return phase


func _waves(phase: PhaseData, slug: String, table: Array, options: Dictionary, loop: bool) -> void:
	phase.wave_set = b.save_resource(b.wave_set(table, options), "res://data/stages/%s_%s_waves.tres" % [slug, phase.id])
	phase.loop_waves = loop


func _stage(id: String, slug: String, title: String, location: String, briefing: String, phases: Array[PhaseData],
		credits: int, parts: int) -> StageData:
	var stage := StageData.new()
	stage.id = id
	stage.chapter = 1
	stage.title = title
	stage.location = location
	stage.briefing = briefing
	stage.phases = phases
	stage.scene_path = "res://scenes/stages/%s/%s.tscn" % [slug, slug]
	stage.clear_credits = credits
	stage.clear_parts = parts
	stage.parts_per_pickup = 1
	return stage


func _finish(slug: String, node_name: String, stage: StageData, mood: String, start: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/stages/" + slug)
	var saved: Resource = b.save_resource(stage, "res://data/stages/%s.tres" % slug)
	b.make_root(node_name, saved, mood)
	_place.call()
	b.add_player_and_kit(start)
	b.save("res://scenes/stages/%s/%s.tscn" % [slug, slug])


var _place: Callable


func _shell(x: float, z_south: float, z_north: float, h: float = 6.0) -> void:
	b.floor_slab(-x - 1, x + 1, z_north - 1, z_south + 1)
	b.rect("WallWest", -x - 1, -x, z_north, z_south, h, b.wall())
	b.rect("WallEast", x, x + 1, z_north, z_south, h, b.wall())
	b.rect("WallSouth", -x - 1, x + 1, z_south, z_south + 1, h, b.wall())
	b.rect("WallNorth", -x - 1, x + 1, z_north - 1, z_north, h, b.wall())


func _car(name: String, at: Vector3, along_x: bool, yaw: float = 0.0, truck: bool = false) -> void:
	var size: Vector3 = Vector3(7.0, 2.6, 2.5) if truck else Vector3(4.2, 1.4, 1.9)
	if not along_x:
		size = Vector3(size.z, size.y, size.x)
	b.box(name, at + Vector3(0, size.y * 0.5, 0), size, b.prop(), Vector3(0, yaw, 0))


# ---------- 1-2 정체된 고속도로 ----------

func _highway() -> void:
	b.begin()
	_shell(16, 12, -212, 3.5)
	var wrecks: Array = [
		[-9, -4, false], [3, -10, true], [10, -18, false], [-5, -24, true], [-12, -34, false], [7, -38, false],
		[0, -46, true], [-10, -54, false], [11, -52, true],
		[5, -72, false], [-3, -90, true], [9, -96, false], [3, -112, false],
		[-11, -130, false], [11, -134, false], [-8, -152, true], [9, -156, false],
		[-11, -172, false], [11, -180, false], [-11, -192, false], [11, -200, false],
	]
	for i: int in wrecks.size():
		var w: Array = wrecks[i]
		_car("Wreck%d" % i, Vector3(w[0], 0, w[1]), w[2], (i * 23) % 24 - 12, i % 5 == 1)
	b.wall_with_gap("DividerAB", -16, 16, -62, -5, 5, 3.5)
	b.rect("RestStop", -16, -7, -104, -84, 4.5, b.block())
	b.rect("RestStopAwning", 8, 15, -92, -78, 3.0, b.block())
	b.wall_with_gap("DividerBC", -16, 16, -122, -4, 4, 3.5)
	b.wall_with_gap("DividerCD", -16, 16, -162, -4, 4, 3.5)
	b.box("BarrierHoldA", Vector3(-7, 0.5, -146), Vector3(4, 1.0, 0.5), b.prop())
	b.box("BarrierHoldB", Vector3(7, 0.5, -136), Vector3(4, 1.0, 0.5), b.prop())
	b.crate_table(Vector3(6, 0, -125))
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "멈춰 선 차들 사이로 북쪽 휴게소까지 가라", 4.0,
		["도심은 끝났다. 고속도로를 타고 북쪽으로 빠져나가야 한다.", "부풀어 오른 놈이 보이면 가까이 두지 마라. 터지면서 독을 뿌린다."],
		["휴게소다. 근처에 버스 한 대가 서 있다 — 연료만 있으면 움직인다."])
	_waves(push, "ch1_2", [
		[[walker, 5, 0.0, 2.5, &""], [bloater, 1, 6.0, 1.0, &""]],
		[[walker, 4, 0.0, 2.0, &""], [runner, 2, 3.0, 2.0, &""], [bloater, 1, 8.0, 1.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 8.0, "max_active_enemies": 12}, true)
	var search := _phase("search", PhaseData.Kind.SEARCH, "버스에 넣을 연료통을 찾아라", 5.0,
		["연료통 세 개. 휴게소 건물 뒤와 트럭 주변을 뒤져라."], ["연료 확보. 버스로 가라."])
	_waves(search, "ch1_2", [
		[[walker, 4, 0.0, 3.0, &""], [bloater, 2, 5.0, 4.0, &""]],
		[[runner, 3, 0.0, 2.0, &""], [walker, 3, 2.0, 3.0, &""]],
	], {"first_wave_delay": 8.0, "intermission": 10.0, "max_active_enemies": 10}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "연료를 넣는 동안 버스를 지켜라", 15.0,
		["급유에 시간이 걸린다. 그동안 버스 주변을 지켜라.", "상자에서 보급을 챙겨라."], ["급유 완료. 시동이 걸렸다."])
	_waves(hold, "ch1_2", [
		[[walker, 7, 0.0, 1.8, &"north"], [bloater, 2, 6.0, 4.0, &"south"]],
		[[walker, 6, 0.0, 1.6, &"south"], [runner, 4, 4.0, 2.0, &"north"], [bloater, 2, 8.0, 3.0, &"north"]],
		[[walker, 8, 0.0, 1.4, &"north"], [runner, 5, 3.0, 1.8, &"south"], [bloater, 3, 6.0, 3.0, &""]],
		[[walker, 10, 0.0, 1.2, &""], [runner, 6, 4.0, 1.6, &""], [bloater, 4, 8.0, 2.5, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 28}, false)
	var escort := _phase("escort", PhaseData.Kind.ESCORT, "버스가 차단선을 빠져나갈 때까지 호위하라", 8.0,
		["버스는 느리다. 곁에 붙어서 앞길을 치워라. 놈들이 붙으면 버스가 멈춘다."],
		["차단선 통과. 생존자들은 무사하다. 넌 다음 목적지로 간다 — 병원이다."])
	escort.escort_target_ratio = 0.5
	_waves(escort, "ch1_2", [
		[[walker, 5, 0.0, 2.0, &""], [runner, 3, 3.0, 2.0, &""]],
		[[walker, 4, 0.0, 2.0, &""], [runner, 4, 2.0, 1.8, &""], [bloater, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 7.0, "max_active_enemies": 12}, true)
	var stage := _stage("1-2", "ch1_2", "정체된 고속도로", "노스게이트 북부 순환도로",
		"도심을 빠져나가는 길은 멈춰 선 차들로 막혀 있다.\n\n시그널이 찾은 유일한 탈출 수단은 휴게소에 버려진 버스 한 대. 연료를 구해 생존자들을 태우고 차단선을 넘겨라.\n\n새 위협: 블로터 — 가까이서 터지며 독가스를 남긴다. 멀리서 처치하라.",
		[push, search, hold, escort] as Array[PhaseData], 350, 3)

	_place = func() -> void:
		var a: Node3D = b.phase("push")
		b.checkpoint(a, Vector3(0, 0, 8))
		b.goal(a, Vector3(0, 0, -58))
		b.spawns(a, &"", [Vector3(-14, 0, -8), Vector3(14, 0, -20), Vector3(-14, 0, -30), Vector3(14, 0, -42), Vector3(-14, 0, -50), Vector3(14, 0, -58), Vector3(-14, 0, 10), Vector3(14, 0, 10)])
		var s: Node3D = b.phase("search")
		b.checkpoint(s, Vector3(0, 0, -64))
		b.item(s, "FuelA", "연료통", Vector3(-14, 0, -108))
		b.item(s, "FuelB", "연료통", Vector3(13.5, 0, -74))
		b.item(s, "FuelC", "연료통", Vector3(14, 0, -116))
		b.spawns(s, &"", [Vector3(-14, 0, -66), Vector3(14, 0, -66), Vector3(-14, 0, -80), Vector3(14, 0, -100), Vector3(-4, 0, -119), Vector3(4, 0, -119), Vector3(-14, 0, -119)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateToBus", -4, 4, -122, 3.5)
		b.checkpoint(h, Vector3(0, 0, -125))
		b.crate(h, Vector3(6, 0, -125), SUPPLY_FULL, true)
		b.spawns(h, &"north", [Vector3(-14, 0, -159), Vector3(0, 0, -160), Vector3(14, 0, -159), Vector3(-14, 0, -150)])
		b.spawns(h, &"south", [Vector3(-14, 0, -124), Vector3(14, 0, -124), Vector3(14, 0, -132)])
		var e: Node3D = b.phase("escort")
		b.gate(e, "GateToRoad", -4, 4, -162, 3.5)
		b.checkpoint(e, Vector3(3, 0, -138))
		b.escort(e, [Vector3(0, 0, -142), Vector3(0, 0, -160), Vector3(0, 0, -176), Vector3(0, 0, -206)], "escort_bus.tscn")
		b.spawns(e, &"", [Vector3(-14, 0, -166), Vector3(14, 0, -170), Vector3(-14, 0, -186), Vector3(14, 0, -190), Vector3(-14, 0, -208), Vector3(14, 0, -208), Vector3(0, 0, -210), Vector3(14, 0, -126)])
		for i: int in 7:
			b.lamp("LampRoad%d" % i, Vector3(15.2 if i % 2 == 0 else -15.2, 0, -20.0 - i * 30.0))
		b.fire("FireA", Vector3(3, 2.6, -10))
		b.fire("FireB", Vector3(0, 2.6, -46), true)
		b.fire("FireC", Vector3(-3, 2.6, -90))
		b.fire("FireD", Vector3(-8, 2.6, -152))
		b.emergency_light("ExitLight", Vector3(0, 3.0, -211.5))
		b.parts("PartsRest", Vector3(-14.5, 0, -82))
		b.parts("PartsRoad", Vector3(14.5, 0, -30))
	_finish("ch1_2", "Ch1_2", stage, "night", Vector3(0, 0, 8))


# ---------- 1-3 병원 탈출 ----------

func _hospital() -> void:
	b.begin()
	_shell(22, 2, -62, 8.2)
	# 1층: 로비(가운데) · 동서 병동 · 북쪽 복도 · 북동쪽 계단실
	b.rect("LobbyWallWestA", -10.4, -10, -24, -15, 3.8, b.wall())
	b.rect("LobbyWallWestB", -10.4, -10, -9, 2, 3.8, b.wall())
	b.rect("LobbyWallEastA", 10, 10.4, -24, -15, 3.8, b.wall())
	b.rect("LobbyWallEastB", 10, 10.4, -9, 2, 3.8, b.wall())
	b.rect("LobbyNorthA", -10.4, -7, -24.4, -24, 3.8, b.wall())
	b.rect("LobbyNorthB", -4, 4, -24.4, -24, 3.8, b.wall())
	b.rect("LobbyNorthC", 7, 10.4, -24.4, -24, 3.8, b.wall())
	b.rect("CorridorNorthA", -22, 12, -34.4, -34, 3.8, b.wall())
	b.rect("WardWestDivider", -22, -14, -12.2, -11.8, 3.8, b.wall())
	b.rect("WardEastDivider", 14, 22, -12.2, -11.8, 3.8, b.wall())
	b.box("Reception", Vector3(0, 0.55, -14), Vector3(6, 1.1, 1.0), b.prop())
	b.box("BenchA", Vector3(-6, 0.3, -6), Vector3(3, 0.6, 0.8), b.prop())
	b.box("BenchB", Vector3(6, 0.3, -6), Vector3(3, 0.6, 0.8), b.prop())
	b.box("BedWestA", Vector3(-17, 0.4, -4), Vector3(1.0, 0.8, 2.2), b.prop())
	b.box("BedWestB", Vector3(-17, 0.4, -19), Vector3(1.0, 0.8, 2.2), b.prop())
	b.box("BedEastA", Vector3(17, 0.4, -5), Vector3(1.0, 0.8, 2.2), b.prop())
	b.box("BedEastB", Vector3(17, 0.4, -19), Vector3(1.0, 0.8, 2.2), b.prop())
	b.crate_table(Vector3(-8, 0, -2))
	# 1층 천장 = 2층 바닥 (계단실 x 12~22, z -60~-34 는 뚫려 있다)
	b.ceiling("Floor2South", -22, 22, -34, 2, 3.8)
	b.ceiling("Floor2North", -22, 12, -62, -34, 3.8)
	# 계단실: 1층 → 2층 (y 4.2)
	b.rect("StairWallWest", 11.6, 12, -60, -34.4, 3.8, b.wall())
	b.ramp("StairA", 13, 21, -37, 0.0, -50, 4.2)
	b.box("StairLandingA", Vector3(17, 4.0, -56), Vector3(10, 0.4, 12), b.prop())
	# 2층: 북쪽 홀. 서쪽 끝에서 옥상(y 8.2)으로 오르는 경사로
	b.rect("Floor2Wall", -22, 12, -34.4, -34, 4.0, b.wall())
	b.get("geometry").get_node("Floor2Wall").position.y = 6.2
	b.box("Floor2CoverA", Vector3(2, 4.7, -48), Vector3(4, 1.0, 0.6), b.prop())
	b.box("Floor2CoverB", Vector3(-8, 4.7, -54), Vector3(0.6, 1.0, 4), b.prop())
	b.ramp("StairB", -21, -14, -58, 4.2, -42, 8.6)
	# 경사로 옆면을 막는다: 적이 옆의 낮은 턱으로 올라타려다 걸려 서지 않고 아래 끝으로 돌아 들어오게.
	b.rect("StairBSideWall", -14, -13.6, -58, -42, 4.0, b.wall())
	b.get("geometry").get_node("StairBSideWall").position.y = 6.2
	# 옥상 (y 8.6): 계단 구멍(x -22~-13, z -60~-42)만 빼고 덮는다
	b.ceiling("RoofSouth", -22, 22, -42, 2, 8.2)
	b.ceiling("RoofNorthEast", -13, 22, -62, -42, 8.2)
	b.rect("ParapetSouth", -22, 22, 1.6, 2, 1.2, b.wall())
	b.rect("ParapetNorth", -22, 22, -62, -61.6, 1.2, b.wall())
	b.rect("ParapetWest", -22, -21.6, -62, 2, 1.2, b.wall())
	b.rect("ParapetEast", 21.6, 22, -62, 2, 1.2, b.wall())
	for parapet: String in ["ParapetSouth", "ParapetNorth", "ParapetWest", "ParapetEast"]:
		b.get("geometry").get_node(parapet).position.y = 9.2
	b.box("RoofUnitA", Vector3(-10, 9.6, -12), Vector3(4, 2.0, 3), b.prop())
	b.box("RoofUnitB", Vector3(12, 9.6, -28), Vector3(3, 2.0, 5), b.prop())
	b.box("RoofUnitC", Vector3(8, 9.4, -6), Vector3(5, 1.6, 2), b.prop())
	b.box("RoofSupplyTable", Vector3(-16, 9.0, -36), Vector3(1.4, 0.8, 0.9), b.prop())
	b.bake(root)

	var hold := _phase("hold", PhaseData.Kind.HOLD, "병원 로비를 지켜라", 12.0,
		["병원 옥상으로 헬기를 부르겠다. 하지만 먼저 로비가 뚫리면 끝이다.", "비명을 지르는 놈이 있다. 그놈이 부르면 계속 몰려온다 — 먼저 잡아라."],
		["로비는 조용해졌다. 헬기 조종사가 조건을 걸었다 — 의약품이다."])
	_waves(hold, "ch1_3", [
		[[walker, 6, 0.0, 2.0, &""], [screamer, 1, 8.0, 1.0, &""]],
		[[walker, 6, 0.0, 1.8, &""], [runner, 3, 4.0, 2.0, &""], [screamer, 1, 6.0, 1.0, &""]],
		[[walker, 8, 0.0, 1.5, &""], [runner, 4, 3.0, 1.8, &""], [bloater, 2, 6.0, 4.0, &""], [screamer, 1, 10.0, 1.0, &""]],
		[[walker, 9, 0.0, 1.3, &""], [runner, 6, 3.0, 1.6, &""], [screamer, 2, 5.0, 6.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 26, "min_spawn_distance": 10.0}, false)
	var search := _phase("search", PhaseData.Kind.SEARCH, "병동에서 의약품을 찾아라", 8.0,
		["양쪽 병동 문을 열었다. 의약품 상자 세 개를 챙겨라."], ["충분하다. 계단실로 가라 — 옥상까지 올라가야 한다."])
	_waves(search, "ch1_3", [
		[[walker, 4, 0.0, 3.0, &""], [screamer, 1, 6.0, 1.0, &""]],
		[[runner, 3, 0.0, 2.5, &""], [walker, 3, 2.0, 3.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 12.0, "max_active_enemies": 10, "min_spawn_distance": 9.0}, true)
	var push := _phase("push", PhaseData.Kind.PUSH, "계단을 올라 옥상으로 가라", 5.0,
		["계단실 문이 열렸다. 2층을 지나 서쪽 계단으로 옥상까지."], ["옥상이다. 헬기 도착까지 구십 초."])
	_waves(push, "ch1_3", [
		[[walker, 4, 0.0, 2.0, &""], [runner, 3, 2.0, 2.0, &""]],
		[[runner, 4, 0.0, 1.8, &""], [screamer, 1, 4.0, 1.0, &""]],
	], {"first_wave_delay": 2.0, "intermission": 7.0, "max_active_enemies": 10, "min_spawn_distance": 9.0}, true)
	var extract := _phase("extract", PhaseData.Kind.EXTRACT, "헬기가 올 때까지 옥상에서 버텨라", 6.0,
		["계단으로 계속 올라온다. 옥상 문을 지켜라."],
		["탑승 확인. …에코, 조종사가 그러더군. 이 사태가 시작되기 전날 밤 지하철 터널로 뭔가 실려 나갔다고."])
	extract.duration = 90.0
	extract.radio_on_event = _lines(["헬기 도착. 착륙 지점으로 뛰어라!"])
	_waves(extract, "ch1_3", [
		[[walker, 6, 0.0, 1.5, &""], [runner, 4, 3.0, 1.8, &""]],
		[[runner, 5, 0.0, 1.5, &""], [screamer, 1, 4.0, 1.0, &""], [bloater, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 6.0, "max_active_enemies": 16, "min_spawn_distance": 9.0}, true)
	var stage := _stage("1-3", "ch1_3", "병원 탈출", "노스게이트 시립병원",
		"시립병원은 감염 첫날 밤부터 봉쇄됐다. 옥상 헬기장이 아직 쓸 만하다.\n\n로비를 지키고, 조종사가 요구한 의약품을 챙겨, 계단으로 옥상까지 올라가라.\n\n새 위협: 스크리머 — 멀리서 비명으로 감염자를 불러들인다. 보이면 가장 먼저 처치하라.",
		[hold, search, push, extract] as Array[PhaseData], 400, 4)

	_place = func() -> void:
		var h: Node3D = b.phase("hold")
		b.checkpoint(h, Vector3(0, 0, -4))
		b.crate(h, Vector3(-8, 0, -2), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-20, 0, -29), Vector3(20, 0, -29), Vector3(-12, 0, -32), Vector3(0, 0, -32), Vector3(9, 0, -32), Vector3(17, 0, -36)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateWardWest", -10.4, -10, -12, 3.8)
		s.get_node("GateWardWest").rotation_degrees.y = 90.0
		s.get_node("GateWardWest").scale = Vector3(1, 1, 1)
		b.gate(s, "GateWardEast", 10, 10.4, -12, 3.8)
		s.get_node("GateWardEast").rotation_degrees.y = 90.0
		b.checkpoint(s, Vector3(0, 0, -8))
		b.item(s, "MedsA", "의약품 상자", Vector3(-20.5, 0, -2))
		b.item(s, "MedsB", "의약품 상자", Vector3(-20.5, 0, -22))
		b.item(s, "MedsC", "의약품 상자", Vector3(20.5, 0, -22))
		b.spawns(s, &"", [Vector3(-20, 0, -29), Vector3(20, 0, -29), Vector3(0, 0, -32), Vector3(-20, 0, 0), Vector3(20, 0, 0), Vector3(-12, 0, -22), Vector3(12, 0, -2)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateStairwell", 12, 22, -34.2, 3.8)
		b.checkpoint(p, Vector3(8, 0, -29))
		b.goal(p, Vector3(-17, 8.6, -39))
		b.spawns(p, &"", [Vector3(-18, 4.3, -38), Vector3(-2, 4.3, -58), Vector3(8, 4.3, -38), Vector3(-20, 0, -29), Vector3(0, 0, -30), Vector3(17, 4.3, -58)])
		var x: Node3D = b.phase("extract")
		b.checkpoint(x, Vector3(-16, 8.6, -34))
		b.goal(x, Vector3(4, 8.6, -18))
		b.crate(x, Vector3(-16, 9.4, -36), SUPPLY_FULL, false)
		x.get_node("SupplyCrate").position.y = 9.4
		b.spawns(x, &"", [Vector3(-17, 4.3, -56), Vector3(-2, 4.3, -56), Vector3(8, 4.3, -40), Vector3(19, 8.7, -58), Vector3(19, 8.7, 0), Vector3(-19, 8.7, 0)])
		for i: int in 3:
			b.ceiling_light("LobbyLight%d" % i, Vector3(-6.0 + i * 6.0, 3.4, -12))
		b.ceiling_light("CorridorLightWest", Vector3(-12, 3.4, -29))
		b.ceiling_light("CorridorLightEast", Vector3(6, 3.4, -29))
		b.ceiling_light("WardLightWest", Vector3(-16, 3.4, -18))
		b.ceiling_light("WardLightEast", Vector3(16, 3.4, -6))
		b.ceiling_light("Floor2Light", Vector3(-4, 7.8, -48))
		b.emergency_light("StairLight", Vector3(17, 3.4, -44))
		b.emergency_light("StairLight2", Vector3(-18, 7.6, -50))
		b.emergency_light("HelipadWest", Vector3(1, 8.8, -18))
		b.emergency_light("HelipadEast", Vector3(7, 8.8, -18))
		b.fire("RoofFire", Vector3(12, 10.6, -28))
		b.parts("PartsWard", Vector3(20.5, 0, -2))
		b.parts("PartsFloor2", Vector3(10, 4.2, -59))
	_finish("ch1_3", "Ch1_3", stage, "night", Vector3(0, 0, -4))


# ---------- 1-4 지하철역 ----------

func _subway() -> void:
	b.begin()
	_shell(14, 4, -190, 4.4)
	b.ceiling("Ceiling", -15, 15, -191, 5, 4.4)
	# A: 대합실 (어둠). 엇갈린 벽과 개찰구
	b.rect("ConcourseWallA", -14, 4, -13, -12, 4.4, b.wall())
	b.rect("ConcourseWallB", -4, 14, -27, -26, 4.4, b.wall())
	b.rect("ConcourseWallC", -14, 4, -41, -40, 4.4, b.wall())
	for i: int in 5:
		b.box("Turnstile%d" % i, Vector3(-8.0 + i * 3.0, 0.55, -20), Vector3(0.5, 1.1, 1.6), b.prop())
	for i: int in 4:
		b.rect("PillarA%d" % i, -7.0 + i * 5.0 - 0.4, -7.0 + i * 5.0 + 0.4, -34.4, -33.6, 4.4, b.block())
	b.wall_with_gap("DividerAB", -14, 14, -52, -3, 3, 4.4)
	# B: 승강장 홀 + 역무실 (전원 복구)
	for i: int in 6:
		b.rect("PillarB%d" % i, (-9.0 if i % 2 == 0 else 9.0) - 0.5, (-9.0 if i % 2 == 0 else 9.0) + 0.5,
				-60.0 - (i / 2) * 10.0 - 0.5, -60.0 - (i / 2) * 10.0 + 0.5, 4.4, b.block())
	b.box("ControlDesk", Vector3(0, 0.55, -72), Vector3(5, 1.1, 1.0), b.prop())
	b.box("BenchB1", Vector3(-11, 0.3, -76), Vector3(0.8, 0.6, 4), b.prop())
	b.box("BenchB2", Vector3(11, 0.3, -66), Vector3(0.8, 0.6, 4), b.prop())
	b.crate_table(Vector3(4, 0, -56))
	b.rect("DividerBCWest", -14, -5, -92, -91, 4.4, b.wall())
	b.rect("DividerBCEast", 5, 14, -92, -91, 4.4, b.wall())
	# C: 선로 터널 (폭 10)
	b.rect("TunnelWest", -14, -5, -150, -92, 4.4, b.block())
	b.rect("TunnelEast", 5, 14, -150, -92, 4.4, b.block())
	b.box("TrainCarA", Vector3(-2.2, 1.5, -108), Vector3(3.0, 3.0, 14), b.prop())
	b.box("TrainCarB", Vector3(2.2, 1.5, -130), Vector3(3.0, 3.0, 14), b.prop())
	# D: 다음 역 승강장
	for i: int in 4:
		b.rect("PillarD%d" % i, (-8.0 if i % 2 == 0 else 8.0) - 0.5, (-8.0 if i % 2 == 0 else 8.0) + 0.5,
				-162.0 - (i / 2) * 12.0 - 0.5, -162.0 - (i / 2) * 12.0 + 0.5, 4.4, b.block())
	b.box("BarricadeD1", Vector3(-4, 0.5, -168), Vector3(4, 1.0, 0.6), b.prop())
	b.box("BarricadeD2", Vector3(5, 0.5, -176), Vector3(4, 1.0, 0.6), b.prop())
	b.rect("ExitShutter", -4, 4, -190, -189.4, 3.4, b.marker())
	b.crate_table(Vector3(-11, 0, -154))
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "어둠 속 대합실을 지나 승강장으로 가라", 4.0,
		["역 전체가 정전이다. 손전등을 써라 — T 키.", "바닥을 기는 놈들이 있다. 발밑을 비춰라."],
		["역무실이다. 배전반을 올리면 전원이 돌아온다. 소리가 꽤 클 거다."])
	_waves(push, "ch1_4", [
		[[crawler, 4, 0.0, 3.0, &""], [walker, 3, 2.0, 3.0, &""]],
		[[crawler, 5, 0.0, 2.5, &""], [runner, 2, 4.0, 2.0, &""]],
	], {"first_wave_delay": 5.0, "intermission": 9.0, "max_active_enemies": 10, "min_spawn_distance": 9.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "전원이 돌아올 때까지 역무실을 지켜라", 10.0,
		["배전반이 예열 중이다. 그동안 버텨라."], ["전원 복구. 선로 쪽 조명이 들어왔다."])
	_waves(hold, "ch1_4", [
		[[crawler, 6, 0.0, 1.8, &""], [walker, 4, 3.0, 2.0, &""]],
		[[runner, 5, 0.0, 1.8, &""], [crawler, 6, 2.0, 1.6, &""], [screamer, 1, 8.0, 1.0, &""]],
		[[walker, 8, 0.0, 1.4, &""], [crawler, 8, 2.0, 1.4, &""], [runner, 4, 6.0, 1.8, &""], [bloater, 2, 8.0, 3.0, &""]],
	], {"first_wave_delay": 5.0, "intermission": 12.0, "max_active_enemies": 26, "min_spawn_distance": 9.0}, false)
	var track := _phase("track", PhaseData.Kind.PUSH, "선로를 따라 다음 역까지 가라", 6.0,
		["선로로 내려가라. 다음 역에서 지상으로 나갈 수 있다."],
		["다음 역이다. 출구 셔터가 내려와 있다 — 내가 열 때까지 시간을 벌어라."])
	_waves(track, "ch1_4", [
		[[crawler, 5, 0.0, 2.0, &""], [runner, 3, 2.0, 2.0, &""]],
		[[walker, 4, 0.0, 2.0, &""], [crawler, 4, 2.0, 2.0, &""], [bloater, 1, 5.0, 1.0, &""]],
	], {"first_wave_delay": 2.0, "intermission": 7.0, "max_active_enemies": 12, "min_spawn_distance": 9.0}, true)
	var last := _phase("last", PhaseData.Kind.HOLD, "출구 셔터가 열릴 때까지 승강장을 지켜라", 12.0,
		["셔터 제어를 가로채는 중이다. 승강장을 지켜라."],
		["셔터가 열렸다. 올라와라. …터널 벽에 화물 표식이 있었다. 항구 검문소로 가는 물건이다."])
	_waves(last, "ch1_4", [
		[[walker, 8, 0.0, 1.5, &""], [crawler, 6, 2.0, 1.5, &""]],
		[[runner, 6, 0.0, 1.6, &""], [crawler, 8, 2.0, 1.4, &""], [screamer, 1, 6.0, 1.0, &""]],
		[[walker, 8, 0.0, 1.3, &""], [runner, 6, 3.0, 1.5, &""], [bloater, 3, 6.0, 3.0, &""], [crawler, 6, 8.0, 1.4, &""]],
		[[walker, 10, 0.0, 1.2, &""], [runner, 8, 3.0, 1.4, &""], [crawler, 10, 5.0, 1.2, &""], [screamer, 2, 8.0, 6.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 13.0, "max_active_enemies": 30, "min_spawn_distance": 9.0}, false)
	var stage := _stage("1-4", "ch1_4", "지하철역", "노스게이트 지하철 4호선",
		"지상 도로는 전부 막혔다. 지하철 터널이 항구 쪽으로 이어진다.\n\n역은 정전 상태다. 손전등(T)에 의지해 역무실까지 가서 전원을 살리고, 선로를 따라 다음 역으로 빠져나가라.\n\n새 위협: 크롤러 — 바닥을 기어 빠르게 접근한다. 어둠 속에서는 발밑을 비춰라.",
		[push, hold, track, last] as Array[PhaseData], 450, 4)
	stage.dark = true

	_place = func() -> void:
		var a: Node3D = b.phase("push")
		b.checkpoint(a, Vector3(0, 0, 1))
		b.goal(a, Vector3(0, 0, -49))
		b.spawns(a, &"", [Vector3(-12, 0, -8), Vector3(12, 0, -18), Vector3(-12, 0, -22), Vector3(12, 0, -32), Vector3(-12, 0, -36), Vector3(12, 0, -46), Vector3(-12, 0, -48), Vector3(12, 0, 2)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateToPlatform", -3, 3, -52, 4.4)
		b.checkpoint(h, Vector3(0, 0, -55))
		b.crate(h, Vector3(4, 0, -56), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-12, 0, -89), Vector3(12, 0, -89), Vector3(0, 0, -89), Vector3(-12, 0, -54), Vector3(12, 0, -54), Vector3(-12, 0, -72), Vector3(12, 0, -80)])
		var t: Node3D = b.phase("track")
		b.gate(t, "GateToTrack", -5, 5, -91.5, 4.4)
		b.checkpoint(t, Vector3(0, 0, -88))
		b.goal(t, Vector3(0, 0, -153))
		b.spawns(t, &"", [Vector3(-4, 0, -98), Vector3(4, 0, -118), Vector3(-4, 0, -122), Vector3(4, 0, -142), Vector3(-4, 0, -146), Vector3(0, 0, -160), Vector3(0, 0, -90)])
		for i: int in 5:
			b.phase_light(t, "TrackLight%d" % i, Vector3(0, 4.0, -98.0 - i * 12.0))
		for i: int in 3:
			b.phase_light(t, "PlatformLight%d" % i, Vector3(0, 4.0, -160.0 - i * 10.0))
		b.phase_light(t, "ControlLightA", Vector3(-6, 4.0, -70))
		b.phase_light(t, "ControlLightB", Vector3(6, 4.0, -80))
		var l: Node3D = b.phase("last")
		b.checkpoint(l, Vector3(0, 0, -155))
		b.crate(l, Vector3(-11, 0, -154), SUPPLY_FULL, true)
		b.spawns(l, &"", [Vector3(-12, 0, -188), Vector3(12, 0, -188), Vector3(-12, 0, -170), Vector3(12, 0, -164), Vector3(0, 0, -146), Vector3(-3, 0, -138), Vector3(3, 0, -120), Vector3(12, 0, -152)])
		b.emergency_light("EmergencyA", Vector3(-13, 3.4, -6))
		b.emergency_light("EmergencyB", Vector3(13, 3.4, -34))
		b.emergency_light("EmergencyC", Vector3(0, 3.6, -51))
		b.emergency_light("EmergencyD", Vector3(0, 3.6, -72))
		b.emergency_light("EmergencyExit", Vector3(0, 3.8, -189))
		b.parts("PartsConcourse", Vector3(12.5, 0, -44))
		b.parts("PartsTunnel", Vector3(-4, 0, -140))
	_finish("ch1_4", "Ch1_4", stage, "dark", Vector3(0, 0, 1))


# ---------- 1-5 항구 검문소 ----------

func _harbor() -> void:
	b.begin()
	_shell(30, 6, -150, 5.0)
	# A: 컨테이너 야적장 — 컨테이너 줄이 통로를 만든다
	var rows: Array = [[-22, -6], [-10, -10], [4, -4], [18, -12], [-16, -26], [0, -22], [12, -28], [24, -24],
		[-24, -40], [-8, -38], [8, -44], [20, -40]]
	for i: int in rows.size():
		var along_x: bool = i % 3 == 1
		var size: Vector3 = Vector3(12, 2.6, 2.5) if along_x else Vector3(2.5, 2.6, 12)
		b.box("Container%d" % i, Vector3(rows[i][0], 1.3, rows[i][1]), size, b.marker())
		if i % 4 == 0:
			b.box("ContainerTop%d" % i, Vector3(rows[i][0], 3.9, rows[i][1]), size, b.marker())
	b.wall_with_gap("DividerAB", -30, 30, -57, -4, 4, 5)
	# B: 검문소 사무동
	b.rect("OfficeWest", -28, -14, -80, -64, 4.5, b.block())
	b.rect("OfficeEast", 14, 28, -92, -76, 4.5, b.block())
	b.rect("Booth", -4, 4, -72, -66, 3.2, b.block())
	b.rect("AlcoveA", -13.6, -10, -70.2, -69.8, 2.4, b.wall())
	b.rect("AlcoveB", 10, 13.6, -84.2, -83.8, 2.4, b.wall())
	b.rect("AlcoveC", -28, -24, -88.2, -87.8, 2.4, b.wall())
	_car("PatrolCarA", Vector3(-8, 0, -86), true, 12)
	_car("PatrolCarB", Vector3(8, 0, -62), false, -8)
	b.wall_with_gap("DividerBC", -30, 30, -97, -4, 4, 5)
	# C: 부두 입구 (방어)
	b.rect("WarehouseWest", -30, -18, -120, -104, 5, b.block())
	b.rect("WarehouseEast", 18, 30, -120, -104, 5, b.block())
	b.box("PierBarrierA", Vector3(-6, 0.5, -108), Vector3(5, 1.0, 0.6), b.prop())
	b.box("PierBarrierB", Vector3(6, 0.5, -114), Vector3(5, 1.0, 0.6), b.prop())
	b.box("Forklift", Vector3(12, 0.9, -101), Vector3(2.0, 1.8, 3.0), b.prop())
	b.crate_table(Vector3(-10, 0, -100))
	# D: 부두 (좁은 잔교)
	b.rect("PierWaterWest", -30, -9, -150, -126, 1.2, b.block())
	b.rect("PierWaterEast", 9, 30, -150, -126, 1.2, b.block())
	b.box("PierCrateA", Vector3(-5, 0.6, -132), Vector3(2, 1.2, 2), b.prop())
	b.box("PierCrateB", Vector3(5, 0.6, -139), Vector3(2, 1.2, 2), b.prop())
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "컨테이너 야적장을 지나 검문소로 가라", 4.0,
		["항구다. 터널에서 나온 화물은 전부 이 검문소를 거쳤다.", "진압복을 입은 채 감염된 놈들이 있다. 몸통은 막힌다 — 머리나 다리를 쏴라."],
		["검문소 사무동이다. 통관 기록을 찾아라."])
	_waves(push, "ch1_5", [
		[[walker, 5, 0.0, 2.2, &""], [armored, 1, 4.0, 1.0, &""], [runner, 2, 6.0, 2.0, &""]],
		[[armored, 2, 0.0, 4.0, &""], [crawler, 4, 2.0, 2.0, &""], [walker, 3, 4.0, 2.5, &""]],
	], {"first_wave_delay": 4.0, "intermission": 8.0, "max_active_enemies": 12}, true)
	var search := _phase("search", PhaseData.Kind.SEARCH, "검문소에서 통관 기록을 찾아라", 5.0,
		["서류 세 건이다. 화물 목록, 통과 허가서, 그리고 서명이 있는 지시서."],
		["…읽었나. 화물은 '헬릭스 연구 시료'. 검문 면제. 서명은 아이언베일. 이건 사고가 아니다, 에코. 누군가 풀어놓은 거다."])
	_waves(search, "ch1_5", [
		[[walker, 4, 0.0, 3.0, &""], [armored, 2, 4.0, 4.0, &""]],
		[[runner, 3, 0.0, 2.0, &""], [crawler, 4, 2.0, 2.0, &""], [screamer, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 8.0, "intermission": 11.0, "max_active_enemies": 10}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "보트가 준비될 때까지 부두 입구를 지켜라", 16.0,
		["증거를 들고 나가야 한다. 부두에 보트를 대는 중이다.", "총성을 듣고 항구 전체가 몰려온다. 보급을 챙겨라."],
		["보트가 잔교 끝에 닿는다. 마지막이다."])
	_waves(hold, "ch1_5", [
		[[walker, 7, 0.0, 1.8, &""], [armored, 2, 5.0, 4.0, &""]],
		[[runner, 5, 0.0, 1.8, &""], [armored, 3, 3.0, 3.0, &""], [crawler, 5, 6.0, 1.6, &""]],
		[[walker, 8, 0.0, 1.4, &""], [armored, 3, 3.0, 3.0, &""], [bloater, 3, 6.0, 3.0, &""], [screamer, 1, 9.0, 1.0, &""]],
		[[runner, 7, 0.0, 1.5, &""], [armored, 4, 2.0, 2.5, &""], [crawler, 8, 5.0, 1.4, &""], [screamer, 1, 8.0, 1.0, &""]],
		[[walker, 10, 0.0, 1.2, &""], [armored, 5, 2.0, 2.2, &""], [runner, 8, 4.0, 1.4, &""], [bloater, 3, 7.0, 3.0, &""], [screamer, 2, 9.0, 6.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 30}, false)
	var extract := _phase("extract", PhaseData.Kind.EXTRACT, "보트가 닿을 때까지 잔교에서 버텨라", 6.0,
		["잔교는 좁다. 뒤는 바다다 — 앞만 막으면 된다."],
		["탔군. 증거는 안전하다. 하지만 항구 밖으로 나가는 수로에… 뭔가 큰 게 있다."])
	extract.duration = 100.0
	extract.radio_on_event = _lines(["보트 도착. 잔교 끝으로!"])
	_waves(extract, "ch1_5", [
		[[walker, 6, 0.0, 1.4, &""], [runner, 4, 2.0, 1.6, &""], [armored, 2, 4.0, 3.0, &""]],
		[[runner, 6, 0.0, 1.4, &""], [crawler, 6, 2.0, 1.4, &""], [bloater, 2, 5.0, 3.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 6.0, "max_active_enemies": 18}, true)
	var stage := _stage("1-5", "ch1_5", "항구 검문소", "노스게이트 항 제3부두",
		"터널의 화물 표식은 항구 검문소를 가리킨다. 감염이 어디서 시작됐는지 알 수 있는 기록이 거기 있다.\n\n야적장을 뚫고 통관 기록을 확보한 뒤, 부두에서 보트로 빠져나가라.\n\n새 위협: 아머드 — 진압복 때문에 몸통 피해가 거의 들어가지 않는다. 머리와 팔다리를 노려라.",
		[push, search, hold, extract] as Array[PhaseData], 500, 5)

	_place = func() -> void:
		var a: Node3D = b.phase("push")
		b.checkpoint(a, Vector3(0, 0, 3))
		b.goal(a, Vector3(0, 0, -54))
		b.spawns(a, &"", [Vector3(-28, 0, -2), Vector3(28, 0, -6), Vector3(-28, 0, -18), Vector3(28, 0, -32), Vector3(-28, 0, -48), Vector3(28, 0, -52), Vector3(-14, 0, -54), Vector3(14, 0, -54), Vector3(28, 0, 4)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateToCheckpoint", -4, 4, -57, 5)
		b.checkpoint(s, Vector3(0, 0, -60))
		b.item(s, "Manifest", "화물 목록", Vector3(-12, 0, -67))
		b.item(s, "Permit", "통과 허가서", Vector3(12, 0, -87))
		b.item(s, "Order", "서명된 지시서", Vector3(-26, 0, -91))
		b.spawns(s, &"", [Vector3(-28, 0, -60), Vector3(28, 0, -60), Vector3(28, 0, -72), Vector3(-28, 0, -84), Vector3(0, 0, -94), Vector3(-10, 0, -94), Vector3(24, 0, -95)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateToPier", -4, 4, -97, 5)
		b.checkpoint(h, Vector3(0, 0, -100))
		b.crate(h, Vector3(-10, 0, -100), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-16, 0, -99), Vector3(16, 0, -99), Vector3(-15, 0, -123), Vector3(15, 0, -123), Vector3(-12, 0, -122), Vector3(12, 0, -110), Vector3(0, 0, -94), Vector3(-20, 0, -90), Vector3(20, 0, -70)])
		var x: Node3D = b.phase("extract")
		b.checkpoint(x, Vector3(0, 0, -128))
		b.goal(x, Vector3(0, 0, -146))
		b.spawns(x, &"", [Vector3(-15, 0, -123), Vector3(15, 0, -123), Vector3(-10, 0, -110), Vector3(10, 0, -104), Vector3(0, 0, -100), Vector3(-16, 0, -99), Vector3(16, 0, -99)])
		b.lamp("LampYardA", Vector3(-14, 0, -16))
		b.lamp("LampYardB", Vector3(14, 0, -34))
		b.lamp("LampGateB", Vector3(5.5, 0, -55.5))
		b.lamp("LampOffice", Vector3(-9, 0, -74))
		b.lamp("LampGateC", Vector3(-5.5, 0, -95.5))
		b.lamp("LampPierA", Vector3(8, 0, -124))
		b.lamp("LampPierB", Vector3(-8, 0, -138))
		b.fire("FireYard", Vector3(4, 2.9, -4))
		b.fire("FirePatrol", Vector3(-8, 1.6, -86), true)
		b.fire("FireWarehouse", Vector3(12, 2.0, -101))
		b.emergency_light("BoatLightA", Vector3(-3, 1.4, -149))
		b.emergency_light("BoatLightB", Vector3(3, 1.4, -149))
		b.parts("PartsYard", Vector3(-27.5, 0, -30))
		b.parts("PartsOffice", Vector3(27, 0, -94))
		b.parts("PartsPier", Vector3(-7.5, 0, -147))
	_finish("ch1_5", "Ch1_5", stage, "night", Vector3(0, 0, 3))


# ---------- 1-B 보스: 브루트 ----------

func _boss() -> void:
	b.begin()
	_shell(22, 8, -46, 6.0)
	# 기둥: 돌진을 여기로 유도하면 보스가 오래 기절한다
	for i: int in 6:
		var px: float = [-12.0, 0.0, 12.0][i % 3]
		var pz: float = -10.0 if i < 3 else -30.0
		b.rect("Pillar%d" % i, px - 1.1, px + 1.1, pz - 1.1, pz + 1.1, 5.0, b.block())
	b.box("WreckA", Vector3(-17, 0.7, -20), Vector3(1.9, 1.4, 4.2), b.prop())
	b.box("WreckB", Vector3(17, 0.7, -20), Vector3(1.9, 1.4, 4.2), b.prop())
	b.crate_table(Vector3(-19, 0, 4))
	b.crate_table(Vector3(19, 0, 4))
	b.bake(root)

	var fight := _phase("boss", PhaseData.Kind.BOSS, "브루트를 쓰러뜨려라", 8.0,
		["수문 앞을 막고 있는 저게 보이나. 헬릭스의 '시료' 중 하나다.", "정면은 총알이 안 박힌다. 등에 붙은 종양을 노려라 — 휘두른 뒤나 돌진한 뒤에 등을 보인다.", "돌진은 기둥으로 유도해라. 부딪히면 한동안 못 움직인다."],
		["쓰러졌다. 수문이 열린다. …에코, 이제 도시 밖이다. 놈들이 널 찾으러 올 거다. 증거를 가진 사람은 너뿐이니까."])
	fight.radio_on_event = _lines(["화가 났군. 돌진한다 — 직선으로만 온다, 옆으로 피해라!"])
	_waves(fight, "ch1_b", [
		[[walker, 3, 0.0, 3.0, &""]],
		[[walker, 3, 0.0, 3.0, &""], [crawler, 2, 4.0, 2.0, &""]],
	], {"first_wave_delay": 25.0, "intermission": 22.0, "max_active_enemies": 10, "min_spawn_distance": 10.0}, true)
	var stage := _stage("1-B", "ch1_b", "브루트", "노스게이트 항 수문",
		"보트가 항구를 빠져나가는 유일한 수로를 거대한 변이체가 막고 있다.\n\n브루트: 정면은 거의 피해를 받지 않는다. 등의 종양이 약점이다.\n· 휘두른 뒤 잠시 등을 드러낸다\n· 체력이 줄면 돌진한다 — 기둥에 부딪히게 하면 오래 기절한다\n· 마지막에는 빨라지고 감염자를 불러들인다\n\n보급 상자는 감염자 무리를 처리할 때마다 다시 열린다.",
		[fight] as Array[PhaseData], 800, 8)
	stage.unlocks_chapter = 2

	_place = func() -> void:
		var a: Node3D = b.phase("boss")
		b.checkpoint(a, Vector3(0, 0, 4))
		b.sentry(a, Vector3(0, 0, -38), 180, "res://scenes/enemies/bosses/brute.tscn")
		b.crate(a, Vector3(-19, 0, 4), SUPPLY_FULL, true)
		var second: Node3D = b._instance(a, "supply_crate.tscn", "SupplyCrateEast", Vector3(19, 0.8, 4))
		second.set("data", load(SUPPLY_FULL))
		second.set("reopen_on_wave_cleared", true)
		b.spawns(a, &"", [Vector3(-20, 0, -44), Vector3(20, 0, -44), Vector3(-20, 0, 6), Vector3(20, 0, 6), Vector3(-20, 0, -20), Vector3(20, 0, -20)])
		b.fire("FireWest", Vector3(-17, 1.6, -20), true)
		b.fire("FireEast", Vector3(17, 1.6, -20))
		b.lamp("LampSouth", Vector3(0, 0, 6.5))
		b.emergency_light("GateLightWest", Vector3(-4, 4.0, -45.5))
		b.emergency_light("GateLightEast", Vector3(4, 4.0, -45.5))
	_finish("ch1_b", "Ch1_B", stage, "night", Vector3(0, 0, 4))
