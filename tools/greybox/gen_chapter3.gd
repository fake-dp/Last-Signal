extends SceneTree
## 3장 "근원"(3-1 ~ 3-5, 최종 3-F) 그레이박스 생성:
##   godot --headless --path . -s tools/greybox/gen_chapter3.gd [-- 3-3 3-F]   (인자가 없으면 전부)
## 적은 헬릭스의 실험체. 설산 외곽(눈보라)에서 시작해 연구소 지하로 내려간다.

const Builder: Script = preload("res://tools/greybox/greybox_builder.gd")
const C: String = "res://scenes/enemies/creatures/"
const S: String = "res://scenes/enemies/soldiers/"
const SIGNAL: String = "시그널"
const SUPPLY_FULL: String = "res://data/stages/supply_full.tres"
const STEAM: String = "res://data/stages/hazard_steam.tres"
const ELECTRIC: String = "res://data/stages/hazard_electric.tres"

var _done: bool = false
var b: RefCounted
var hound: PackedScene
var stalker: PackedScene
var spitter: PackedScene
var breacher: PackedScene
var hive: PackedScene
var rifle: PackedScene
var shot: PackedScene
var shield: PackedScene
var medic: PackedScene
var _covers: Array = []
## [국면 id, 이름, 중심, 크기] — bake 뒤에 놓는 약한 벽.
var _breach_walls: Array = []
var _place: Callable


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		hound = load(C + "hound.tscn")
		stalker = load(C + "stalker.tscn")
		spitter = load(C + "spitter.tscn")
		breacher = load(C + "breacher.tscn")
		hive = load(C + "hive.tscn")
		rifle = load(S + "rifleman.tscn")
		shot = load(S + "shotgunner.tscn")
		shield = load(S + "shield.tscn")
		medic = load(S + "medic.tscn")
		var wanted: PackedStringArray = OS.get_cmdline_user_args()
		var stages: Dictionary = {"3-1": _outskirts, "3-2": _quarantine, "3-3": _kennels, "3-4": _cooling, "3-5": _depths, "3-F": _finale}
		for id: String in stages:
			if wanted.is_empty() or wanted.has(id):
				b = Builder.new()
				_covers = []
				_breach_walls = []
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
	stage.chapter = 3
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
	for spec: Array in _breach_walls:
		b.breach_wall(b.phases.get_node(spec[0] as String), spec[1], spec[2], spec[3])
	if not _covers.is_empty():
		b.covers(_covers)
	b.add_player_and_kit(start)
	b.save("res://scenes/stages/%s/%s.tscn" % [slug, slug])


func _shell(x: float, z_south: float, z_north: float, surface: Material, h: float) -> void:
	b.floor_slab(-x - 1, x + 1, z_north - 1, z_south + 1, surface)
	b.rect("WallWest", -x - 1, -x, z_north, z_south, h, b.wall())
	b.rect("WallEast", x, x + 1, z_north, z_south, h, b.wall())
	b.rect("WallSouth", -x - 1, x + 1, z_south, z_south + 1, h, b.wall())
	b.rect("WallNorth", -x - 1, x + 1, z_north - 1, z_north, h, b.wall())


## 낮은 엄폐물(1.1m) + 양옆 엄폐 지점(병사용).
func _barrier(name: String, x: float, z: float, length: float, along_x: bool = true) -> void:
	var size: Vector3 = Vector3(length, 1.1, 0.6) if along_x else Vector3(0.6, 1.1, length)
	b.box(name, Vector3(x, 0.55, z), size, b.prop())
	var side: Vector3 = Vector3(0, 0, 1.0) if along_x else Vector3(1.0, 0, 0)
	_covers.append(Vector3(x, 0, z) + side)
	_covers.append(Vector3(x, 0, z) - side)


func _pillar(name: String, x: float, z: float, h: float, half: float = 0.6) -> void:
	b.rect(name, x - half, x + half, z - half, z + half, h, b.block())


## 옆벽에 붙은 막힌 방. 트인 쪽은 약한 벽(BreachWall)으로 막는다 — 브리처가 여기서 뚫고 나온다.
## side: -1 = 서쪽 벽, 1 = 동쪽 벽. 돌려주는 값은 방 안의 생성 지점.
func _alcove(phase_id: String, name: String, side: float, wall_x: float, z: float, h: float) -> Vector3:
	var inner: float = wall_x - 5.0
	var x0: float = minf(side * inner, side * wall_x)
	var x1: float = maxf(side * inner, side * wall_x)
	b.rect(name + "SideA", x0, x1, z - 2.9, z - 2.5, h, b.wall())
	b.rect(name + "SideB", x0, x1, z + 2.5, z + 2.9, h, b.wall())
	_breach_walls.append([phase_id, name + "Breach", Vector3(side * inner, h * 0.5, z), Vector3(0.5, h, 5.0)])
	return Vector3(side * (wall_x - 2.0), 0, z)


func _ceiling_lights(prefix: String, z_from: float, z_to: float, step: float, y: float, x: float = 0.0) -> void:
	var z: float = z_from
	var i: int = 0
	while z >= z_to:
		b.ceiling_light("%s%d" % [prefix, i], Vector3(x, y, z))
		z -= step
		i += 1


# ---------- 3-1 설산 외곽 ----------

func _outskirts() -> void:
	b.begin()
	_shell(30, 10, -152, b.snow(), 7.0)
	# A: 눈에 묻힌 수송대 (잠입)
	b.box("ConvoyTruckA", Vector3(-6, 1.3, -8), Vector3(2.6, 2.6, 7.0), b.marker(), Vector3(0, 18, 0))
	b.box("ConvoyTruckB", Vector3(9, 1.3, -24), Vector3(2.6, 2.6, 7.0), b.marker(), Vector3(0, -30, 6))
	b.box("ConvoyTruckC", Vector3(-10, 1.3, -40), Vector3(2.6, 2.6, 7.0), b.marker(), Vector3(0, 70, 0))
	for i: int in 8:
		b.box("DriftA%d" % i, Vector3(-22.0 + (i % 4) * 14.0 + (i / 4) * 5.0, 0.7, -6.0 - (i / 4) * 24.0 - (i % 3) * 5.0),
				Vector3(5.0, 1.4, 2.4), b.snow(), Vector3(0, i * 37.0, 0))
	for i: int in 6:
		b.box("PineA%d" % i, Vector3([-24.0, 20.0, -16.0, 24.0, 2.0, -26.0][i], 3.5, [-16.0, -10.0, -30.0, -38.0, -46.0, -50.0][i]),
				Vector3(0.9, 7.0, 0.9), b.block())
	b.wall_with_gap("FenceAB", -30, 30, -58, -4, 4, 4.0)
	# B: 외곽 초소 사이 (돌파)
	for i: int in 6:
		b.box("DriftB%d" % i, Vector3(-18.0 + (i % 3) * 18.0, 0.7, -68.0 - (i / 3) * 18.0), Vector3(6.0, 1.4, 2.4), b.snow(), Vector3(0, i * 53.0, 0))
	b.rect("WatchPostWest", -24, -16, -84, -76, 3.2, b.block())
	b.rect("WatchPostEast", 14, 22, -98, -90, 3.2, b.block())
	b.box("SnowCat", Vector3(4, 1.2, -80), Vector3(3.0, 2.4, 5.5), b.marker(), Vector3(0, 12, 0))
	b.wall_with_gap("FenceBC", -30, 30, -106, -4, 4, 4.0)
	# C: 연구소 정문 마당 (방어)
	b.rect("LabGate", -7, 7, -152, -151.4, 6.0, b.marker())
	b.rect("GateHouse", -4, 4, -146, -140, 3.0, b.block())
	for i: int in 6:
		_barrier("YardBarrier%d" % i, -16.0 + (i % 3) * 16.0, -116.0 - (i / 3) * 16.0, 5.0, i % 2 == 0)
	b.box("FuelTankWest", Vector3(-22, 1.5, -126), Vector3(4, 3.0, 4), b.block())
	b.box("FuelTankEast", Vector3(22, 1.5, -126), Vector3(4, 3.0, 4), b.block())
	b.crate_table(Vector3(6, 0, -109))
	b.bake(root)

	var stealth := _phase("stealth", PhaseData.Kind.STEALTH, "눈보라를 틈타 수송대 잔해를 지나가라", 4.0,
		["카스텔의 좌표다. 이 능선 너머가 헬릭스 연구소다.", "앞에 있는 건 병사가 아니다. 연구소에서 풀려난 것들이다 — 하운드. 눈보라 속에서는 놈들도 멀리 못 본다. 앉아서 돌아가라."],
		["외곽 울타리다. 여기서부터는 숨을 곳이 없다."])
	stealth.radio_on_event = _lines(["들켰다. 무리 전체가 온다 — 등을 벽에 붙여라."])
	_waves(stealth, "ch3_1", [
		[[hound, 6, 0.0, 1.2, &""]],
	], {"first_wave_delay": 2.0, "intermission": 10.0, "max_active_enemies": 10, "min_spawn_distance": 14.0}, false)
	var push := _phase("push", PhaseData.Kind.PUSH, "외곽 초소를 지나 정문까지 돌파하라", 6.0,
		["하운드는 한 마리씩 오지 않는다. 정면의 놈을 쏘는 동안 옆에서 다른 놈이 들어온다. 계속 돌아봐라."],
		["정문이다. 잠금은 내가 푼다 — 그동안 마당을 지켜라."])
	_waves(push, "ch3_1", [
		[[hound, 5, 0.0, 1.0, &""]],
		[[hound, 6, 0.0, 0.9, &""]],
	], {"first_wave_delay": 3.0, "intermission": 9.0, "max_active_enemies": 9, "min_spawn_distance": 14.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "정문 잠금이 풀릴 때까지 마당을 지켜라", 14.0,
		["보급을 챙겨라. 이 문은 안에서 잠겼다 — 누군가 일부러 놈들을 밖에 둔 거다."],
		["열렸다. 들어가라. …에코, 이 안의 구조는 내가 잘 안다. 이유는 곧 말하겠다."])
	_waves(hold, "ch3_1", [
		[[hound, 8, 0.0, 0.9, &""]],
		[[hound, 6, 0.0, 0.8, &"west"], [hound, 6, 4.0, 0.8, &"east"]],
		[[hound, 8, 0.0, 0.7, &""], [hound, 6, 6.0, 0.7, &"south"]],
		[[hound, 10, 0.0, 0.6, &""], [hound, 8, 5.0, 0.6, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 16, "min_spawn_distance": 14.0}, false)
	var stage := _stage("3-1", "ch3_1", "설산 외곽", "헬릭스 연구소 진입로",
		"카스텔의 단말기가 가리킨 곳은 노스게이트 북쪽 설산이다. 헬릭스의 연구소가 그 안에 있다.\n\n진입로에는 버려진 수송대와, 연구소에서 빠져나온 실험체가 있다. 눈보라가 시야를 가린다 — 당신에게도, 놈들에게도.\n\n새 위협: 하운드 — 빠르고, 무리 지어 사방에서 들어온다. 산탄총과 연사 화기가 잘 듣는다.",
		[stealth, push, hold] as Array[PhaseData], 800, 5)
	stage.enemy_sight_multiplier = 0.6
	stage.ambience = &"amb_wind"

	_place = func() -> void:
		var st: Node3D = b.phase("stealth")
		b.checkpoint(st, Vector3(24, 0, 6))
		b.sentry(st, Vector3(-2, 0, -14), 180, C + "hound.tscn")
		b.sentry(st, Vector3(-9, 0, -18), -90, C + "hound.tscn")
		b.sentry(st, Vector3(6, 0, -30), 90, C + "hound.tscn")
		b.sentry(st, Vector3(14, 0, -34), 0, C + "hound.tscn")
		b.sentry(st, Vector3(-4, 0, -46), -90, C + "hound.tscn")
		b.sentry(st, Vector3(-16, 0, -44), 180, C + "hound.tscn")
		b.goal(st, Vector3(0, 0, -55))
		b.spawns(st, &"", [Vector3(-28, 0, -56), Vector3(28, 0, -56), Vector3(-28, 0, -30), Vector3(28, 0, -20), Vector3(-28, 0, 6)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateOuter", -4, 4, -58, 4.0)
		b.checkpoint(p, Vector3(0, 0, -60))
		b.goal(p, Vector3(0, 0, -103))
		b.spawns(p, &"", [Vector3(-28, 0, -62), Vector3(28, 0, -66), Vector3(-28, 0, -88), Vector3(28, 0, -84), Vector3(-28, 0, -104), Vector3(28, 0, -104)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateYard", -4, 4, -106, 4.0)
		b.checkpoint(h, Vector3(0, 0, -109))
		b.crate(h, Vector3(6, 0, -109), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-28, 0, -148), Vector3(28, 0, -148), Vector3(-12, 0, -149), Vector3(12, 0, -149)])
		b.spawns(h, &"west", [Vector3(-28, 0, -116), Vector3(-28, 0, -136)])
		b.spawns(h, &"east", [Vector3(28, 0, -116), Vector3(28, 0, -136)])
		b.spawns(h, &"south", [Vector3(-14, 0, -108), Vector3(14, 0, -108), Vector3(0, 0, -100)])
		b.lamp("LampGateWest", Vector3(-8, 0, -148))
		b.lamp("LampGateEast", Vector3(8, 0, -148))
		b.lamp("LampPost", Vector3(-14, 0, -88))
		b.emergency_light("GateLight", Vector3(0, 5.5, -151))
		b.parts("PartsConvoy", Vector3(11, 0, -20))
		b.parts("PartsPost", Vector3(-27, 0, -80))
	_finish("ch3_1", "Ch3_1", stage, "snow", Vector3(24, 0, 6))


# ---------- 3-2 격리동 ----------

func _quarantine() -> void:
	var h: float = 4.4
	b.begin()
	_shell(16, 6, -152, b.lab(), h)
	b.ceiling("Ceiling", -17, 17, -153, 7, h)
	# A: 격리실 복도 (탐색). 가운데 복도 양옆으로 격리실이 늘어서 있다.
	for i: int in 4:
		var z: float = -6.0 - i * 13.0
		b.rect("CellWestBack%d" % i, -16, -6, z - 5.2, z - 4.8, h, b.wall())
		b.rect("CellWestFront%d" % i, -6.2, -5.8, z - 5.0, z + 1.0, h, b.wall())
		b.rect("CellEastBack%d" % i, 6, 16, z - 5.2, z - 4.8, h, b.wall())
		b.rect("CellEastFront%d" % i, 5.8, 6.2, z - 1.0, z + 5.0, h, b.wall())
		b.box("CellBedWest%d" % i, Vector3(-13.5, 0.35, z - 2), Vector3(2.2, 0.7, 1.0), b.prop())
		b.box("CellBedEast%d" % i, Vector3(13.5, 0.35, z + 2), Vector3(2.2, 0.7, 1.0), b.prop())
	b.box("Gurney", Vector3(1.5, 0.45, -22), Vector3(0.9, 0.9, 2.2), b.prop(), Vector3(0, 25, 0))
	b.box("NurseDesk", Vector3(0, 0.55, -50), Vector3(5, 1.1, 1.0), b.prop())
	b.wall_with_gap("DividerAB", -16, 16, -60, -3, 3, h)
	# B: 관찰 홀 (방어)
	for i: int in 6:
		_pillar("HallPillar%d" % i, (-8.0 if i % 2 == 0 else 8.0), -70.0 - (i / 2) * 11.0, h)
	b.box("ObservationDesk", Vector3(0, 0.55, -82), Vector3(6, 1.1, 1.2), b.prop())
	b.box("TankWest", Vector3(-13, 1.4, -76), Vector3(2.4, 2.8, 2.4), b.marker())
	b.box("TankEast", Vector3(13, 1.4, -88), Vector3(2.4, 2.8, 2.4), b.marker())
	b.crate_table(Vector3(4, 0, -64))
	b.wall_with_gap("DividerBC", -16, 16, -104, -3, 3, h)
	# C: 엇갈린 벽의 통로 (돌파)
	b.rect("BaffleA", -16, 5, -115, -114, h, b.wall())
	b.rect("BaffleB", -5, 16, -127, -126, h, b.wall())
	b.rect("BaffleC", -16, 5, -139, -138, h, b.wall())
	b.box("CartA", Vector3(10, 0.5, -120), Vector3(1.2, 1.0, 2.0), b.prop())
	b.box("CartB", Vector3(-10, 0.5, -132), Vector3(1.2, 1.0, 2.0), b.prop())
	b.rect("LiftDoor", -4, 4, -152, -151.4, 3.4, b.marker())
	b.bake(root)

	var search := _phase("search", PhaseData.Kind.SEARCH, "격리실에서 출입카드 3장을 찾아라", 4.0,
		["격리동이다. 전원이 반쯤 나갔다 — 손전등을 켜라.", "여기 있던 것들은 거의 보이지 않는다. 스토커. 손전등 빛 안에 들어오면 윤곽이 드러난다. 어둠을 계속 훑어라."],
		["세 장 다 모였다. 관찰 홀의 단말기에서 승강기 권한을 살릴 수 있다."])
	_waves(search, "ch3_2", [
		[[stalker, 2, 0.0, 6.0, &""]],
		[[hound, 3, 0.0, 1.5, &""], [stalker, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 12.0, "intermission": 16.0, "max_active_enemies": 5, "min_spawn_distance": 9.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "승강기 권한이 살아날 때까지 관찰 홀을 지켜라", 14.0,
		["카드를 꽂아라. 인증에 시간이 걸린다.", "…이 격리동의 잠금 절차는 내가 썼다. 그래서 푸는 법도 안다."],
		["인증 완료. 통로 끝에 화물 승강기가 있다."])
	_waves(hold, "ch3_2", [
		[[hound, 5, 0.0, 1.2, &""], [stalker, 2, 4.0, 4.0, &""]],
		[[stalker, 4, 0.0, 3.0, &""], [hound, 4, 5.0, 1.0, &""]],
		[[hound, 8, 0.0, 0.9, &""], [stalker, 4, 3.0, 3.0, &""]],
		[[stalker, 6, 0.0, 2.5, &""], [hound, 8, 4.0, 0.8, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 14, "min_spawn_distance": 9.0}, false)
	var push := _phase("push", PhaseData.Kind.PUSH, "화물 승강기까지 돌파하라", 6.0,
		["모퉁이마다 멈춰서 비춰 봐라. 놈들은 네가 등을 보일 때 뛴다."],
		["승강기다. 내려간다 — 다음은 사육장이다. 거기에 내 기록이 남아 있을 거다."])
	_waves(push, "ch3_2", [
		[[stalker, 3, 0.0, 3.0, &""], [hound, 3, 2.0, 1.2, &""]],
		[[stalker, 2, 0.0, 3.0, &""], [hound, 5, 3.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 9.0, "max_active_enemies": 8, "min_spawn_distance": 9.0}, true)
	var stage := _stage("3-2", "ch3_2", "격리동", "헬릭스 연구소 지상 1층",
		"정문 안쪽은 격리동이다. 실험체를 한 마리씩 가둬 두던 방들이 전부 열려 있다.\n\n승강기를 움직이려면 격리실에 흩어진 출입카드 3장이 필요하다.\n\n새 위협: 스토커 — 거의 투명한 채로 다가와 멀리서 뛰어든다. 가까이 오거나, 총에 맞거나, 손전등(T) 빛에 들어오면 모습이 드러난다.",
		[search, hold, push] as Array[PhaseData], 850, 5)
	stage.dark = true

	_place = func() -> void:
		var s: Node3D = b.phase("search")
		b.checkpoint(s, Vector3(0, 0, 3))
		b.item(s, "KeycardA", "출입카드 A", Vector3(-14, 0, -10))
		b.item(s, "KeycardB", "출입카드 B", Vector3(14, 0, -27))
		b.item(s, "KeycardC", "출입카드 C", Vector3(-14, 0, -49))
		b.spawns(s, &"", [Vector3(-14, 0, 3), Vector3(14, 0, 3), Vector3(-10, 0, -57), Vector3(10, 0, -57), Vector3(0, 0, -57), Vector3(14, 0, -40), Vector3(-14, 0, -23)])
		var hh: Node3D = b.phase("hold")
		b.gate(hh, "GateHall", -3, 3, -60, h)
		b.checkpoint(hh, Vector3(0, 0, -63))
		b.crate(hh, Vector3(4, 0, -64), SUPPLY_FULL, true)
		b.spawns(hh, &"", [Vector3(-14, 0, -101), Vector3(14, 0, -101), Vector3(0, 0, -101), Vector3(-14, 0, -62), Vector3(14, 0, -62), Vector3(-14, 0, -84), Vector3(14, 0, -72), Vector3(0, 0, -54)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateBaffle", -3, 3, -104, h)
		b.checkpoint(p, Vector3(0, 0, -107))
		b.goal(p, Vector3(0, 0, -148))
		b.spawns(p, &"", [Vector3(-14, 0, -110), Vector3(14, 0, -122), Vector3(-14, 0, -134), Vector3(14, 0, -146), Vector3(-14, 0, -148), Vector3(0, 0, -100)])
		_ceiling_lights("CorridorLight", -8.0, -52.0, 22.0, 4.0)
		b.ceiling_light("HallLight", Vector3(0, 4.0, -82))
		for i: int in 4:
			b.emergency_light("CellEmergency%d" % i, Vector3((-15.0 if i % 2 == 0 else 15.0), 3.6, -8.0 - i * 13.0))
		b.emergency_light("HallEmergencyWest", Vector3(-15, 3.6, -92))
		b.emergency_light("HallEmergencyEast", Vector3(15, 3.6, -70))
		b.emergency_light("BaffleEmergencyA", Vector3(10, 3.6, -114))
		b.emergency_light("BaffleEmergencyB", Vector3(-10, 3.6, -138))
		b.emergency_light("LiftEmergency", Vector3(0, 3.8, -151))
		b.parts("PartsCell", Vector3(14, 0, -1))
		b.parts("PartsBaffle", Vector3(-14, 0, -120))
	_finish("ch3_2", "Ch3_2", stage, "lab", Vector3(0, 0, 3))


# ---------- 3-3 지하 사육장 ----------

func _kennels() -> void:
	var h: float = 6.0
	b.begin()
	_shell(22, 6, -192, b.lab(), h)
	b.ceiling("Ceiling", -23, 23, -193, 7, h)
	# A: 사육 우리 (돌파). 낮은 칸막이 사이로 지나간다.
	for i: int in 6:
		var z: float = -8.0 - (i / 2) * 14.0
		var x: float = -11.0 if i % 2 == 0 else 11.0
		b.rect("PenBack%d" % i, x - 7, x + 7, z - 4.3, z - 3.9, 1.6, b.prop())
		b.rect("PenSide%d" % i, x - 0.2, x + 0.2, z - 4.0, z + 2.0, 1.6, b.prop())
	b.box("FeedCart", Vector3(1, 0.6, -30), Vector3(1.6, 1.2, 2.6), b.marker(), Vector3(0, 20, 0))
	b.wall_with_gap("DividerAB", -22, 22, -52, -4, 4, h)
	# B: 기록 보관실 (탐색)
	b.rect("ArchiveShelfA", -18, -8, -62, -61, 3.0, b.block())
	b.rect("ArchiveShelfB", 8, 18, -72, -71, 3.0, b.block())
	b.rect("ArchiveShelfC", -18, -8, -82, -81, 3.0, b.block())
	b.rect("ArchiveShelfD", 8, 18, -92, -91, 3.0, b.block())
	b.rect("ArchiveOffice", -5, 5, -80, -72, 3.0, b.block())
	b.wall_with_gap("DividerBC", -22, 22, -102, -4, 4, h)
	# C: 부화장 (방어). 하이브가 자라는 구덩이 둘레.
	for i: int in 4:
		_pillar("HatcheryPillar%d" % i, [-10.0, 10.0, -10.0, 10.0][i], [-114.0, -114.0, -134.0, -134.0][i], h, 0.8)
	b.box("HatcheryTable", Vector3(0, 0.55, -124), Vector3(5, 1.1, 1.4), b.prop())
	b.crate_table(Vector3(5, 0, -105))
	b.wall_with_gap("DividerCD", -22, 22, -148, -5, 5, h)
	# D: 화물 승강장 (탈출)
	for i: int in 4:
		b.box("LoadingCrate%d" % i, Vector3([-12.0, 12.0, -6.0, 8.0][i], 0.9, [-158.0, -164.0, -176.0, -180.0][i]), Vector3(2.4, 1.8, 2.4), b.marker())
	b.rect("FreightLift", -5, 5, -192, -191.4, 4.0, b.marker())
	b.crate_table(Vector3(-8, 0, -151))
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "사육 우리를 지나 기록 보관실로 가라", 4.0,
		["사육장이다. 여기서 놈들을 길렀다.", "스피터를 조심해라 — 목이 부풀면 산성을 뱉는다. 떨어진 자리에 웅덩이가 남는다. 서 있지 마라.", "구석의 살덩어리가 하이브다. 하운드를 계속 낳는다. 총알은 껍질에 막힌다 — 폭발물을 써라."],
		["보관실이다. …여기 내 기록이 있다. 네가 직접 읽는 게 맞겠다."])
	_waves(push, "ch3_3", [
		[[spitter, 2, 0.0, 4.0, &""], [hound, 3, 2.0, 1.2, &""]],
		[[spitter, 2, 0.0, 4.0, &""], [hound, 4, 3.0, 1.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 10.0, "max_active_enemies": 10, "min_spawn_distance": 12.0}, true)
	var search := _phase("search", PhaseData.Kind.SEARCH, "보관실에서 시그널의 기록을 찾아라", 6.0,
		["세 가지다. 실험 일지, 음성 기록, 그리고 신원 카드."],
		["읽었나. 내 이름은 서윤이다. 헬릭스의 연구원이었고, 저것들의 설계에 손을 댔다.", "유출은 사고가 아니었다. 크로우가 '실전 자료'가 필요하다며 문을 열었다. 나는 그걸 막지 못했고 — 그래서 너를 불렀다."])
	_waves(search, "ch3_3", [
		[[hound, 3, 0.0, 1.5, &""], [spitter, 1, 4.0, 1.0, &""]],
		[[spitter, 2, 0.0, 5.0, &""], [hound, 2, 3.0, 1.5, &""]],
	], {"first_wave_delay": 10.0, "intermission": 14.0, "max_active_enemies": 6, "min_spawn_distance": 12.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "부화장의 하이브를 파괴하고 버텨라", 14.0,
		["승강장으로 가려면 부화장을 지나야 한다. 하이브가 살아 있는 한 끝나지 않는다 — 수류탄을 아끼지 마라."],
		["부화장 정리 완료. 승강기를 부른다. 시간이 걸린다."])
	_waves(hold, "ch3_3", [
		[[hive, 1, 0.0, 1.0, &"hive"], [hound, 4, 2.0, 1.2, &""], [spitter, 2, 5.0, 4.0, &""]],
		[[hive, 1, 0.0, 1.0, &"hive"], [spitter, 3, 2.0, 3.0, &""], [hound, 6, 4.0, 1.0, &""]],
		[[hive, 2, 0.0, 6.0, &"hive"], [spitter, 3, 3.0, 3.0, &""], [hound, 8, 5.0, 0.9, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 16, "min_spawn_distance": 10.0}, false)
	var extract := _phase("extract", PhaseData.Kind.EXTRACT, "화물 승강기가 올 때까지 버텨라", 8.0,
		["승강기가 올라오는 중이다. 소리를 듣고 전부 몰려온다."],
		["탔다. 내려간다 — 냉각 시설이다. 최심부는 그 아래다."])
	extract.duration = 90.0
	extract.radio_on_event = _lines(["승강기 도착. 타라!"])
	_waves(extract, "ch3_3", [
		[[hound, 6, 0.0, 1.0, &""], [spitter, 2, 3.0, 4.0, &""]],
		[[hound, 8, 0.0, 0.9, &""], [spitter, 3, 4.0, 3.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 8.0, "max_active_enemies": 14, "min_spawn_distance": 12.0}, true)
	var stage := _stage("3-3", "ch3_3", "지하 사육장", "헬릭스 연구소 지하 2층",
		"승강기는 사육장에서 멈춘다. 실험체를 기르고 늘리던 곳이다.\n\n시그널은 이 층의 보관실에 자신의 기록이 남아 있다고 했다. 찾아서 읽어라. 그다음 부화장을 정리하고 아래로 내려간다.\n\n새 위협: 스피터 — 거리를 두고 산성을 뱉는다. 목이 부풀면 곧 날아온다. 하이브 — 움직이지 않지만 하운드를 계속 낳는다. 폭발물로 부숴라.",
		[push, search, hold, extract] as Array[PhaseData], 950, 6)

	_place = func() -> void:
		var a: Node3D = b.phase("push")
		b.checkpoint(a, Vector3(0, 0, 3))
		b.goal(a, Vector3(0, 0, -49))
		b.sentry(a, Vector3(-19, 0, -24), 0, C + "hive.tscn")
		b.sentry(a, Vector3(19, 0, -40), 0, C + "hive.tscn")
		b.spawns(a, &"", [Vector3(-20, 0, 3), Vector3(20, 0, 3), Vector3(-20, 0, -14), Vector3(20, 0, -26), Vector3(-20, 0, -48), Vector3(20, 0, -48), Vector3(0, 0, -50)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateArchive", -4, 4, -52, h)
		b.checkpoint(s, Vector3(0, 0, -55))
		b.item(s, "ResearchLog", "실험 일지", Vector3(-19, 0, -66))
		b.item(s, "VoiceRecord", "음성 기록", Vector3(19, 0, -86))
		b.item(s, "IdentityCard", "신원 카드 — 서윤", Vector3(0, 0, -83))
		b.spawns(s, &"", [Vector3(-20, 0, -99), Vector3(20, 0, -99), Vector3(-20, 0, -55), Vector3(20, 0, -55), Vector3(-20, 0, -76), Vector3(20, 0, -78), Vector3(0, 0, -99)])
		var hh: Node3D = b.phase("hold")
		b.gate(hh, "GateHatchery", -4, 4, -102, h)
		b.checkpoint(hh, Vector3(0, 0, -105))
		b.crate(hh, Vector3(5, 0, -105), SUPPLY_FULL, true)
		b.spawns(hh, &"hive", [Vector3(-18, 0, -142), Vector3(18, 0, -142), Vector3(-18, 0, -124), Vector3(18, 0, -124)], true)
		b.spawns(hh, &"", [Vector3(-20, 0, -146), Vector3(20, 0, -146), Vector3(0, 0, -146), Vector3(-20, 0, -106), Vector3(20, 0, -106), Vector3(-20, 0, -132), Vector3(20, 0, -116)])
		var x: Node3D = b.phase("extract")
		b.gate(x, "GateLoading", -5, 5, -148, h)
		b.checkpoint(x, Vector3(0, 0, -151))
		b.crate(x, Vector3(-8, 0, -151), SUPPLY_FULL, false)
		b.goal(x, Vector3(0, 0, -187))
		b.spawns(x, &"", [Vector3(-20, 0, -150), Vector3(20, 0, -150), Vector3(-20, 0, -170), Vector3(20, 0, -172), Vector3(-20, 0, -190), Vector3(20, 0, -190), Vector3(0, 0, -140)])
		_ceiling_lights("KennelLight", -6.0, -46.0, 13.0, 5.6)
		_ceiling_lights("ArchiveLight", -58.0, -98.0, 13.0, 5.6)
		_ceiling_lights("HatcheryLight", -110.0, -142.0, 16.0, 5.6)
		_ceiling_lights("LoadingLight", -156.0, -186.0, 15.0, 5.6)
		b.emergency_light("HatcheryEmergencyWest", Vector3(-21, 4.5, -124))
		b.emergency_light("HatcheryEmergencyEast", Vector3(21, 4.5, -124))
		b.emergency_light("LiftEmergency", Vector3(0, 4.5, -191))
		b.parts("PartsPen", Vector3(-20, 0, -34))
		b.parts("PartsArchive", Vector3(20, 0, -62))
	_finish("ch3_3", "Ch3_3", stage, "lab", Vector3(0, 0, 3))


# ---------- 3-4 냉각 시설 ----------

func _cooling() -> void:
	var h: float = 6.0
	b.begin()
	_shell(20, 6, -152, b.lab(), h)
	b.ceiling("Ceiling", -21, 21, -153, 7, h)
	# A: 냉각기 홀 (방어). 바닥 곳곳이 누전된다.
	for i: int in 4:
		b.box("Chiller%d" % i, Vector3([-11.0, 11.0, -11.0, 11.0][i], 1.6, [-10.0, -10.0, -32.0, -32.0][i]), Vector3(3.0, 3.2, 3.0), b.marker())
	b.box("ControlConsole", Vector3(0, 0.55, -21), Vector3(4, 1.1, 1.2), b.prop())
	var alcove_a: Vector3 = _alcove("hold", "AlcoveA", -1.0, 20.0, -21.0, h)
	var alcove_b: Vector3 = _alcove("hold", "AlcoveB", 1.0, 20.0, -21.0, h)
	b.crate_table(Vector3(5, 0, 2))
	b.wall_with_gap("DividerAB", -20, 20, -46, -3, 3, h)
	# B: 증기 배관 통로 (돌파). 폭 8의 통로를 증기가 가로지른다.
	b.rect("PipeBankWest", -20, -4, -104, -46, h, b.block())
	b.rect("PipeBankEast", 4, 20, -104, -46, h, b.block())
	b.box("PipeValveA", Vector3(-2.6, 0.5, -60), Vector3(1.2, 1.0, 1.2), b.prop())
	b.box("PipeValveB", Vector3(2.6, 0.5, -78), Vector3(1.2, 1.0, 1.2), b.prop())
	b.box("PipeValveC", Vector3(-2.6, 0.5, -94), Vector3(1.2, 1.0, 1.2), b.prop())
	# C: 주 냉각조 (방어)
	b.rect("CoolantTank", -5, 5, -134, -124, 2.6, b.marker())
	for i: int in 4:
		_pillar("TankPillar%d" % i, [-12.0, 12.0, -12.0, 12.0][i], [-114.0, -114.0, -142.0, -142.0][i], h, 0.8)
	var alcove_c: Vector3 = _alcove("last", "AlcoveC", -1.0, 20.0, -128.0, h)
	var alcove_d: Vector3 = _alcove("last", "AlcoveD", 1.0, 20.0, -128.0, h)
	b.crate_table(Vector3(6, 0, -108))
	b.rect("ShaftDoor", -4, 4, -152, -151.4, 4.0, b.marker())
	b.bake(root)

	var hold := _phase("hold", PhaseData.Kind.HOLD, "냉각기를 재가동하는 동안 홀을 지켜라", 12.0,
		["냉각 시설이다. 냉각기가 멈춰서 아래층 문이 전부 잠겼다. 다시 돌려야 한다.", "바닥이 누전된다. 파랗게 빛나기 시작하면 그 자리에서 나와라. 놈들도 감전된다 — 써먹어라.", "벽 안쪽에서 소리가 난다. 브리처다. 벽을 뚫고 나와 일직선으로 돌진한다. 옆으로 피하고, 벽에 박혔을 때 등을 쏴라."],
		["냉각기 재가동. 배관 통로가 열렸다 — 하지만 증기가 샌다."])
	_waves(hold, "ch3_4", [
		[[hound, 6, 0.0, 1.0, &""], [breacher, 1, 6.0, 1.0, &"breach"]],
		[[spitter, 2, 0.0, 4.0, &""], [hound, 6, 2.0, 0.9, &""], [breacher, 1, 8.0, 1.0, &"breach"]],
		[[stalker, 3, 0.0, 3.0, &""], [hound, 8, 2.0, 0.8, &""], [spitter, 2, 6.0, 4.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 14, "min_spawn_distance": 9.0}, false)
	var push := _phase("push", PhaseData.Kind.PUSH, "증기 구역을 지나 주 냉각조로 가라", 6.0,
		["증기는 일정한 간격으로 뿜는다. 하얗게 차오르면 곧 터진다 — 멎은 직후에 지나가라."],
		["주 냉각조다. 여기 압력을 빼야 수직 통로가 열린다."])
	_waves(push, "ch3_4", [
		[[hound, 4, 0.0, 1.2, &""], [stalker, 1, 4.0, 1.0, &""]],
		[[hound, 5, 0.0, 1.0, &""], [stalker, 2, 3.0, 4.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 10.0, "max_active_enemies": 7, "min_spawn_distance": 9.0}, true)
	var last := _phase("last", PhaseData.Kind.HOLD, "압력이 빠질 때까지 냉각조를 지켜라", 14.0,
		["밸브를 열었다. 압력이 빠지는 동안 버텨라. 벽 양쪽에 브리처가 있다."],
		["통로가 열렸다. 이 아래가 심층부다. 크로우는 거기 있다."])
	_waves(last, "ch3_4", [
		[[hound, 8, 0.0, 0.9, &""], [spitter, 2, 4.0, 4.0, &""]],
		[[breacher, 2, 0.0, 6.0, &"breach"], [hound, 6, 2.0, 0.9, &""], [stalker, 2, 6.0, 4.0, &""]],
		[[spitter, 3, 0.0, 3.0, &""], [hound, 10, 2.0, 0.7, &""], [stalker, 3, 6.0, 3.0, &""]],
		[[breacher, 2, 0.0, 5.0, &""], [hound, 10, 3.0, 0.7, &""], [spitter, 3, 6.0, 3.0, &""], [stalker, 3, 9.0, 3.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 16, "min_spawn_distance": 9.0}, false)
	var stage := _stage("3-4", "ch3_4", "냉각 시설", "헬릭스 연구소 지하 3층",
		"연구소의 냉각 계통이 멈춰 아래층이 봉쇄됐다. 냉각기를 다시 돌리고 압력을 빼야 내려갈 수 있다.\n\n시설 자체가 위험하다. 바닥은 누전되고 배관에서는 증기가 샌다. 둘 다 예고가 있다 — 빛나기 시작하면 벗어나라. 실험체도 똑같이 다친다.\n\n새 위협: 브리처 — 벽을 뚫고 나와 일직선으로 돌진한다. 앞의 뼈판은 총알을 거의 막는다. 벽에 박혀 멈췄을 때 등의 약점을 노려라.",
		[hold, push, last] as Array[PhaseData], 1000, 6)

	_place = func() -> void:
		var a: Node3D = b.phase("hold")
		b.checkpoint(a, Vector3(0, 0, 3))
		b.crate(a, Vector3(5, 0, 2), SUPPLY_FULL, true)
		b.spawns(a, &"breach", [alcove_a, alcove_b], true)
		b.spawns(a, &"", [Vector3(-18, 0, -43), Vector3(18, 0, -43), Vector3(0, 0, -43), Vector3(-18, 0, 3), Vector3(18, 0, 3), Vector3(-18, 0, -8), Vector3(18, 0, -34)])
		b.hazard("ElectricA", Vector3(-5, 0, -12), Vector3(6, 0.4, 6), ELECTRIC, 0.0)
		b.hazard("ElectricB", Vector3(5, 0, -30), Vector3(6, 0.4, 6), ELECTRIC, 2.5)
		b.hazard("ElectricC", Vector3(0, 0, -39), Vector3(8, 0.4, 5), ELECTRIC, 5.0)
		var p: Node3D = b.phase("push")
		b.gate(p, "GatePipes", -3, 3, -46, h)
		b.checkpoint(p, Vector3(0, 0, -44))
		b.goal(p, Vector3(0, 0, -107))
		b.spawns(p, &"", [Vector3(0, 0, -103), Vector3(-2, 0, -70), Vector3(2, 0, -86), Vector3(-14, 0, -110), Vector3(14, 0, -110), Vector3(0, 0, -36)])
		for i: int in 5:
			b.hazard("Steam%d" % i, Vector3(0, 0, -54.0 - i * 10.0), Vector3(8, 3.0, 2.4), STEAM, i * 1.3)
		var l: Node3D = b.phase("last")
		b.checkpoint(l, Vector3(0, 0, -108))
		b.crate(l, Vector3(6, 0, -108), SUPPLY_FULL, true)
		b.spawns(l, &"breach", [alcove_c, alcove_d], true)
		b.spawns(l, &"", [Vector3(-18, 0, -149), Vector3(18, 0, -149), Vector3(0, 0, -148), Vector3(-18, 0, -108), Vector3(18, 0, -108), Vector3(-18, 0, -140), Vector3(18, 0, -116), Vector3(0, 0, -100)])
		b.hazard("ElectricD", Vector3(-9, 0, -122), Vector3(6, 0.4, 8), ELECTRIC, 1.0)
		b.hazard("ElectricE", Vector3(9, 0, -136), Vector3(6, 0.4, 8), ELECTRIC, 4.5)
		b.hazard("SteamTankA", Vector3(0, 0, -119), Vector3(10, 3.0, 2.4), STEAM, 0.5)
		b.hazard("SteamTankB", Vector3(0, 0, -139), Vector3(10, 3.0, 2.4), STEAM, 3.5)
		_ceiling_lights("ChillerLight", -6.0, -40.0, 17.0, 5.6)
		_ceiling_lights("PipeLight", -56.0, -100.0, 22.0, 5.6)
		_ceiling_lights("TankLight", -112.0, -146.0, 17.0, 5.6)
		b.emergency_light("PipeEmergencyA", Vector3(-3.5, 4.5, -66))
		b.emergency_light("PipeEmergencyB", Vector3(3.5, 4.5, -88))
		b.emergency_light("ShaftEmergency", Vector3(0, 4.5, -151))
		b.parts("PartsChiller", Vector3(-18, 0, -36))
		b.parts("PartsTank", Vector3(18, 0, -146))
	_finish("ch3_4", "Ch3_4", stage, "lab", Vector3(0, 0, 3))


# ---------- 3-5 심층부 ----------

func _depths() -> void:
	var h: float = 6.0
	b.begin()
	_shell(22, 6, -198, b.lab(), h)
	b.ceiling("Ceiling", -23, 23, -199, 7, h)
	# A: 붕괴한 실험동 (돌파)
	for i: int in 6:
		b.box("RubbleA%d" % i, Vector3(-14.0 + (i % 3) * 14.0, 0.8, -8.0 - (i / 3) * 20.0 - (i % 2) * 6.0), Vector3(5.0, 1.6, 2.6), b.prop(), Vector3(0, i * 41.0, 0))
	b.rect("LabBlockWest", -22, -12, -40, -30, h, b.block())
	b.rect("LabBlockEast", 12, 22, -22, -12, h, b.block())
	b.wall_with_gap("DividerAB", -22, 22, -52, -4, 4, h)
	# B: 통제 구역 (탐색)
	b.rect("ControlRoomWest", -22, -8, -78, -66, 3.2, b.block())
	b.rect("ControlRoomEast", 8, 22, -90, -78, 3.2, b.block())
	b.box("ServerRackA", Vector3(-3, 1.1, -60), Vector3(1.0, 2.2, 3.0), b.marker())
	b.box("ServerRackB", Vector3(3, 1.1, -72), Vector3(1.0, 2.2, 3.0), b.marker())
	b.box("ServerRackC", Vector3(-3, 1.1, -94), Vector3(1.0, 2.2, 3.0), b.marker())
	var alcove_b: Vector3 = _alcove("search", "AlcoveSearch", 1.0, 22.0, -60.0, h)
	b.wall_with_gap("DividerBC", -22, 22, -102, -4, 4, h)
	# C: 표본 보관 홀 (방어)
	for i: int in 6:
		b.box("SpecimenTank%d" % i, Vector3((-11.0 if i % 2 == 0 else 11.0), 1.5, -112.0 - (i / 2) * 12.0), Vector3(2.4, 3.0, 2.4), b.marker())
	b.box("HallConsole", Vector3(0, 0.55, -124), Vector3(5, 1.1, 1.2), b.prop())
	var alcove_c: Vector3 = _alcove("hold", "AlcoveHoldWest", -1.0, 22.0, -124.0, h)
	var alcove_d: Vector3 = _alcove("hold", "AlcoveHoldEast", 1.0, 22.0, -124.0, h)
	b.crate_table(Vector3(5, 0, -105))
	b.wall_with_gap("DividerCD", -22, 22, -148, -4, 4, h)
	# D: 최심부 전실 (잠입). 잠든 실험체 사이를 지나간다.
	b.rect("AnteWallA", -22, 6, -161, -160, h, b.wall())
	b.rect("AnteWallB", -6, 22, -175, -174, h, b.wall())
	b.box("AnteCrateA", Vector3(-12, 0.9, -154), Vector3(2.4, 1.8, 2.4), b.marker())
	b.box("AnteCrateB", Vector3(14, 0.9, -168), Vector3(2.4, 1.8, 2.4), b.marker())
	b.box("AnteCrateC", Vector3(-14, 0.9, -182), Vector3(2.4, 1.8, 2.4), b.marker())
	b.box("AnteCrateD", Vector3(2, 0.9, -186), Vector3(2.4, 1.8, 2.4), b.marker())
	b.rect("VaultDoor", -5, 5, -198, -197.4, 5.0, b.marker())
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "붕괴한 실험동을 돌파하라", 4.0,
		["심층부다. 여기부터는 놈들이 전부 섞여 있다.", "비상등만 살아 있다. 손전등을 켜 둬라."],
		["통제 구역이다. 크로우가 어디 있는지는 여기 단말기들이 안다."])
	_waves(push, "ch3_5", [
		[[hound, 5, 0.0, 1.0, &""], [spitter, 2, 3.0, 4.0, &""], [stalker, 1, 6.0, 1.0, &""]],
		[[hound, 6, 0.0, 0.9, &""], [stalker, 2, 3.0, 4.0, &""], [spitter, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 10.0, "max_active_enemies": 10, "min_spawn_distance": 10.0}, true)
	var search := _phase("search", PhaseData.Kind.SEARCH, "단말기에서 크로우의 위치를 찾아라", 6.0,
		["출입 기록, 전력 배분, 감시 화면. 세 곳을 맞춰 보면 위치가 나온다."],
		["찾았다. 최심부 관제실 — 방호 캡슐 안이다. 놈은 숨은 게 아니라 구경하고 있다."])
	_waves(search, "ch3_5", [
		[[stalker, 2, 0.0, 5.0, &""], [hound, 3, 3.0, 1.5, &""]],
		[[breacher, 1, 0.0, 1.0, &"breach"], [spitter, 2, 4.0, 4.0, &""]],
		[[hound, 5, 0.0, 1.2, &""], [stalker, 1, 5.0, 1.0, &""]],
	], {"first_wave_delay": 10.0, "intermission": 14.0, "max_active_enemies": 7, "min_spawn_distance": 10.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "최심부 문이 열릴 때까지 보관 홀을 지켜라", 14.0,
		["문은 내 권한으로 연다. 크로우가 눈치채고 남은 것들을 전부 풀었다. 버텨라."],
		["열렸다. 전실에는 아직 깨어나지 않은 것들이 있다. 깨우지 마라."])
	_waves(hold, "ch3_5", [
		[[hound, 8, 0.0, 0.8, &""], [spitter, 2, 3.0, 4.0, &""], [stalker, 2, 6.0, 4.0, &""]],
		[[breacher, 2, 0.0, 6.0, &"breach"], [hound, 8, 2.0, 0.8, &""], [spitter, 3, 5.0, 3.0, &""]],
		[[hive, 1, 0.0, 1.0, &"hive"], [stalker, 4, 2.0, 3.0, &""], [hound, 8, 4.0, 0.8, &""], [spitter, 2, 8.0, 4.0, &""]],
		[[hive, 1, 0.0, 1.0, &"hive"], [breacher, 2, 2.0, 6.0, &""], [hound, 10, 4.0, 0.7, &""], [spitter, 3, 6.0, 3.0, &""], [stalker, 3, 9.0, 3.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 18, "min_spawn_distance": 10.0}, false)
	var stealth := _phase("stealth", PhaseData.Kind.STEALTH, "잠든 실험체를 깨우지 말고 최심부 문까지 가라", 8.0,
		["전실이다. 앉아서, 벽을 따라. 총을 쏘면 전부 깬다."],
		["문 앞이다. …에코. 이 문 너머에서 끝난다."])
	stealth.radio_on_event = _lines(["깼다! 싸워서 뚫어라 — 문까지 달려!"])
	_waves(stealth, "ch3_5", [
		[[hound, 8, 0.0, 0.8, &""], [stalker, 2, 2.0, 3.0, &""]],
	], {"first_wave_delay": 2.0, "intermission": 10.0, "max_active_enemies": 14, "min_spawn_distance": 9.0}, false)
	var stage := _stage("3-5", "ch3_5", "심층부", "헬릭스 연구소 지하 4층",
		"냉각 계통 아래, 연구소의 가장 깊은 층이다. 크로우는 이 어딘가에서 모든 것을 지켜보고 있다.\n\n통제 구역의 단말기에서 그의 위치를 찾고, 최심부로 가는 문을 열어라. 마지막 전실에는 아직 잠든 실험체가 있다 — 깨우지 않고 지나가는 것이 가장 빠르다.\n\n지금까지의 모든 실험체가 함께 나온다.",
		[push, search, hold, stealth] as Array[PhaseData], 1200, 7)
	stage.dark = true

	_place = func() -> void:
		var a: Node3D = b.phase("push")
		b.checkpoint(a, Vector3(0, 0, 3))
		b.goal(a, Vector3(0, 0, -49))
		b.sentry(a, Vector3(19, 0, -36), 0, C + "hive.tscn")
		b.spawns(a, &"", [Vector3(-20, 0, 3), Vector3(20, 0, 3), Vector3(-20, 0, -20), Vector3(20, 0, -28), Vector3(-20, 0, -48), Vector3(20, 0, -48), Vector3(0, 0, -50)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateControl", -4, 4, -52, h)
		b.checkpoint(s, Vector3(0, 0, -55))
		b.item(s, "AccessLog", "출입 기록", Vector3(-20, 0, -62))
		b.item(s, "PowerMap", "전력 배분도", Vector3(-20, 0, -96))
		b.item(s, "CameraFeed", "감시 화면", Vector3(20, 0, -96))
		b.spawns(s, &"breach", [alcove_b], true)
		b.spawns(s, &"", [Vector3(-20, 0, -99), Vector3(20, 0, -99), Vector3(-20, 0, -55), Vector3(10, 0, -55), Vector3(0, 0, -99), Vector3(20, 0, -72), Vector3(-20, 0, -84)])
		var hh: Node3D = b.phase("hold")
		b.gate(hh, "GateSpecimen", -4, 4, -102, h)
		b.checkpoint(hh, Vector3(0, 0, -105))
		b.crate(hh, Vector3(5, 0, -105), SUPPLY_FULL, true)
		b.spawns(hh, &"breach", [alcove_c, alcove_d], true)
		b.spawns(hh, &"hive", [Vector3(-18, 0, -144), Vector3(18, 0, -144)], true)
		b.spawns(hh, &"", [Vector3(-20, 0, -146), Vector3(20, 0, -146), Vector3(0, 0, -146), Vector3(-20, 0, -106), Vector3(20, 0, -106), Vector3(-20, 0, -134), Vector3(20, 0, -114), Vector3(0, 0, -98)])
		var st: Node3D = b.phase("stealth")
		b.gate(st, "GateAnte", -4, 4, -148, h)
		b.checkpoint(st, Vector3(0, 0, -151))
		# yaw: 0 = 북(-Z), 90 = 서(-X), 180 = 남(+Z), -90 = 동(+X)
		b.sentry(st, Vector3(-4, 0, -157), 90, C + "hound.tscn")
		b.sentry(st, Vector3(16, 0, -156), 0, C + "stalker.tscn")
		b.sentry(st, Vector3(12, 0, -164), 90, C + "hound.tscn")
		b.sentry(st, Vector3(-10, 0, -168), 0, C + "spitter.tscn")
		b.sentry(st, Vector3(-16, 0, -172), -90, C + "hound.tscn")
		b.sentry(st, Vector3(-12, 0, -178), 0, C + "stalker.tscn")
		b.sentry(st, Vector3(8, 0, -184), 90, C + "hound.tscn")
		b.goal(st, Vector3(0, 0, -194))
		b.spawns(st, &"", [Vector3(-20, 0, -150), Vector3(20, 0, -196), Vector3(-20, 0, -196), Vector3(20, 0, -150), Vector3(0, 0, -140)])
		_ceiling_lights("ControlLight", -60.0, -96.0, 18.0, 5.6)
		b.ceiling_light("SpecimenLight", Vector3(0, 5.6, -124))
		for i: int in 5:
			b.emergency_light("RuinEmergency%d" % i, Vector3((-21.0 if i % 2 == 0 else 21.0), 4.5, -6.0 - i * 10.0))
		for i: int in 4:
			b.emergency_light("HallEmergency%d" % i, Vector3((-21.0 if i % 2 == 0 else 21.0), 4.5, -110.0 - i * 10.0))
		for i: int in 4:
			b.emergency_light("AnteEmergency%d" % i, Vector3((-21.0 if i % 2 == 0 else 21.0), 4.5, -154.0 - i * 12.0))
		b.emergency_light("VaultEmergency", Vector3(0, 5.2, -197))
		b.parts("PartsRuin", Vector3(-20, 0, -26))
		b.parts("PartsControl", Vector3(20, 0, -66))
	_finish("ch3_5", "Ch3_5", stage, "lab", Vector3(0, 0, 3))


# ---------- 3-F 최종: 크로우 암살 ----------

func _finale() -> void:
	var h: float = 7.0
	b.begin()
	_shell(24, 6, -172, b.lab(), h)
	b.ceiling("Ceiling", -25, 25, -173, 7, h)
	# A: 경호 구역 (잠입)
	for i: int in 6:
		_barrier("GuardBarrier%d" % i, (-9.0 if i % 2 == 0 else 9.0), -8.0 - i * 7.0, 5.0, true)
	b.rect("GuardRoomWest", -24, -14, -30, -18, 3.4, b.block())
	b.rect("GuardRoomEast", 14, 24, -44, -32, 3.4, b.block())
	for corner: Vector3 in [Vector3(-13, 0, -17), Vector3(-13, 0, -31), Vector3(13, 0, -31), Vector3(13, 0, -45)]:
		_covers.append(corner)
	b.wall_with_gap("DividerAB", -24, 24, -52, -4, 4, h)
	# B: 관제실로 가는 회랑 (추격)
	b.rect("GalleryWest", -24, -10, -96, -52, h, b.block())
	b.rect("GalleryEast", 10, 24, -96, -52, h, b.block())
	for i: int in 5:
		_barrier("GalleryBarrier%d" % i, (-4.0 if i % 2 == 0 else 4.0), -60.0 - i * 8.0, 4.0, true)
	b.wall_with_gap("DividerBC", -24, 24, -98, -5, 5, h)
	# C: 관제실 (최종전). 기둥은 알파의 돌진을 받아낸다.
	for i: int in 6:
		_pillar("ArenaPillar%d" % i, [-13.0, 13.0, -13.0, 13.0, -13.0, 13.0][i], -110.0 - (i / 2) * 14.0, h, 1.0)
	b.rect("CapsuleDais", -4, 4, -152, -148.5, 0.2, b.marker())
	b.box("ContainmentWest", Vector3(-21, 1.6, -124), Vector3(3, 3.2, 6), b.marker())
	b.box("ContainmentEast", Vector3(21, 1.6, -124), Vector3(3, 3.2, 6), b.marker())
	b.crate_table(Vector3(-20, 0, -101))
	b.crate_table(Vector3(20, 0, -101))
	b.rect("DividerCDWest", -24, -3, -154, -153, h, b.wall())
	b.rect("DividerCDEast", 3, 24, -154, -153, h, b.wall())
	# D: 송신실
	b.rect("TransmitterBase", -2, 2, -170, -166, 1.2, b.marker())
	b.box("TransmitterMast", Vector3(0, 3.6, -168), Vector3(0.7, 4.8, 0.7), b.marker())
	b.box("TransmitterConsoleWest", Vector3(-8, 0.55, -164), Vector3(4, 1.1, 1.0), b.prop())
	b.box("TransmitterConsoleEast", Vector3(8, 0.55, -164), Vector3(4, 1.1, 1.0), b.prop())
	b.bake(root)

	var stealth := _phase("stealth", PhaseData.Kind.STEALTH, "경호 병력을 피해 관제실 쪽으로 들어가라", 4.0,
		["최심부다. 크로우의 경호는 실험체가 아니라 아이언베일의 마지막 분대다.", "여기서 총성이 나면 그가 먼저 움직인다. 가능하면 조용히."],
		["회랑 입구다. 그가 봤다 — 관제실로 물러나고 있다."])
	stealth.radio_on_event = _lines(["들켰다. 분대 전체가 온다 — 밀어붙여라."])
	_waves(stealth, "ch3_f", [
		[[rifle, 4, 0.0, 2.0, &""], [shot, 2, 3.0, 2.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 12.0, "max_active_enemies": 10, "min_spawn_distance": 14.0}, false)
	var chase := _phase("chase", PhaseData.Kind.PUSH, "크로우를 쫓아 회랑을 돌파하라", 6.0,
		["쫓아라. 회랑에 남은 병력이 시간을 끌 거다."],
		["관제실이다. …저 캡슐 안이 크로우다. 그리고 저 옆의 격리조가 열리고 있다."])
	_waves(chase, "ch3_f", [
		[[rifle, 3, 0.0, 2.0, &""], [shield, 1, 2.0, 1.0, &""], [shot, 1, 5.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.0, &""], [medic, 1, 3.0, 1.0, &""], [shot, 2, 5.0, 2.5, &""]],
	], {"first_wave_delay": 2.0, "intermission": 10.0, "max_active_enemies": 8, "min_spawn_distance": 12.0}, true)
	var boss := _phase("boss", PhaseData.Kind.BOSS, "실험체 알파를 쓰러뜨리고 크로우를 사살하라", 8.0,
		["알파. 그가 '완성품'이라고 부르던 것이다. 내가 설계했고, 약점도 내가 안다.", "어깨와 등의 산성 주머니를 쏴라. 몸통은 거의 안 박힌다. 돌진은 기둥으로 받아내라 — 박히면 등이 드러난다.", "캡슐은 알파와 같은 전원을 쓴다. 알파가 쓰러지면 캡슐도 열린다."],
		["…끝났다. 에이브러햄 크로우는 죽었다.", "마지막 하나가 남았다. 뒤쪽 문 — 연구소의 비상 송신기다. 우리가 모은 걸 전부 내보낸다."])
	boss.radio_on_event = _lines(["알파가 격해진다! 돌진이 온다 — 기둥을 등지지 말고 옆에 둬라."])
	_waves(boss, "ch3_f", [
		[[hound, 3, 0.0, 1.5, &""]],
		[[hound, 4, 0.0, 1.2, &""], [spitter, 1, 4.0, 1.0, &""]],
	], {"first_wave_delay": 35.0, "intermission": 28.0, "max_active_enemies": 9, "min_spawn_distance": 12.0}, true)
	var transmit := _phase("transmit", PhaseData.Kind.EXTRACT, "전송이 끝날 때까지 송신기를 지켜라", 10.0,
		["송신기를 켰다. 전송에 시간이 걸린다. 연구소에 남은 것들이 전부 이쪽으로 온다.", "조금만 더 버텨라, 에코. 이게 마지막이다."],
		["전송 완료."])
	transmit.duration = 80.0
	_waves(transmit, "ch3_f", [
		[[hound, 8, 0.0, 0.8, &""], [spitter, 2, 3.0, 4.0, &""]],
		[[stalker, 3, 0.0, 3.0, &""], [hound, 8, 2.0, 0.8, &""], [breacher, 1, 6.0, 1.0, &""]],
		[[hound, 10, 0.0, 0.7, &""], [spitter, 3, 3.0, 3.0, &""], [stalker, 2, 6.0, 3.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 8.0, "max_active_enemies": 16, "min_spawn_distance": 10.0}, true)
	var stage := _stage("3-F", "ch3_f", "크로우 암살", "헬릭스 연구소 최심부 관제실",
		"연구소장 에이브러햄 크로우. 감염을 설계하고, 유출을 지시하고, 은폐를 명령한 사람이다. 이 문 너머 관제실에 있다.\n\n· 경호 병력을 지나 관제실까지 쫓아라\n· 크로우는 방호 캡슐 안에 있고, 캡슐이 있는 한 어떤 무기도 통하지 않는다\n· 그가 풀어놓는 최종 실험체 '알파'를 쓰러뜨리면 캡슐이 열린다 — 그때 크로우를 사살하라\n· 그 뒤 비상 송신기로 모든 증거를 외부에 전송한다\n\n보급 상자는 증원을 처리할 때마다 다시 열린다.",
		[stealth, chase, boss, transmit] as Array[PhaseData], 2500, 12)
	stage.is_finale = true

	_place = func() -> void:
		var st: Node3D = b.phase("stealth")
		b.checkpoint(st, Vector3(20, 0, 3))
		# yaw: 0 = 북(-Z), 90 = 서(-X), 180 = 남(+Z), -90 = 동(+X)
		b.sentry(st, Vector3(0, 0, -6), 90, S + "rifleman.tscn")
		b.sentry(st, Vector3(-6, 0, -18), 0, S + "rifleman.tscn")
		b.sentry(st, Vector3(4, 0, -26), 90, S + "shield.tscn")
		b.sentry(st, Vector3(-2, 0, -38), -90, S + "shotgunner.tscn")
		b.sentry(st, Vector3(6, 0, -44), 0, S + "rifleman.tscn")
		b.goal(st, Vector3(0, 0, -49))
		b.spawns(st, &"", [Vector3(-22, 0, -50), Vector3(22, 0, -50), Vector3(-22, 0, -12), Vector3(-22, 0, 3), Vector3(22, 0, -24)])
		var c: Node3D = b.phase("chase")
		b.gate(c, "GateGallery", -4, 4, -52, h)
		b.checkpoint(c, Vector3(0, 0, -54))
		b.goal(c, Vector3(0, 0, -95))
		b.spawns(c, &"", [Vector3(-8, 0, -94), Vector3(8, 0, -94), Vector3(0, 0, -96), Vector3(-8, 0, -72), Vector3(8, 0, -80), Vector3(0, 0, -44)])
		var a: Node3D = b.phase("boss")
		b.gate(a, "GateArena", -5, 5, -98, h)
		b.checkpoint(a, Vector3(0, 0, -101))
		b.sentry(a, Vector3(0, 0, -138), 180, "res://scenes/enemies/bosses/alpha.tscn")
		b.sentry(a, Vector3(0, 0.2, -150), 180, "res://scenes/enemies/bosses/crow.tscn")
		b.crate(a, Vector3(-20, 0, -101), SUPPLY_FULL, true)
		var second: Node3D = b._instance(a, "supply_crate.tscn", "SupplyCrateEast", Vector3(20, 0.8, -101))
		second.set("data", load(SUPPLY_FULL))
		second.set("reopen_on_wave_cleared", true)
		b.spawns(a, &"", [Vector3(-22, 0, -150), Vector3(22, 0, -150), Vector3(-22, 0, -102), Vector3(22, 0, -102), Vector3(-22, 0, -132), Vector3(22, 0, -116)])
		var t: Node3D = b.phase("transmit")
		b.gate(t, "GateTransmitter", -3, 3, -153.5, h)
		b.checkpoint(t, Vector3(0, 0, -157))
		b.crate(t, Vector3(-20, 0, -101), SUPPLY_FULL, false)
		b.spawns(t, &"", [Vector3(-22, 0, -102), Vector3(22, 0, -102), Vector3(0, 0, -100), Vector3(-22, 0, -132), Vector3(22, 0, -132), Vector3(-22, 0, -158), Vector3(22, 0, -158), Vector3(-22, 0, -170), Vector3(22, 0, -170)])
		_ceiling_lights("GuardLight", -8.0, -46.0, 19.0, 6.6)
		_ceiling_lights("GalleryLight", -60.0, -92.0, 16.0, 6.6)
		_ceiling_lights("ArenaLightWest", -106.0, -146.0, 20.0, 6.6, -8.0)
		_ceiling_lights("ArenaLightEast", -106.0, -146.0, 20.0, 6.6, 8.0)
		b.ceiling_light("TransmitterLight", Vector3(0, 6.6, -162))
		b.emergency_light("CapsuleLightWest", Vector3(-5, 4.0, -151))
		b.emergency_light("CapsuleLightEast", Vector3(5, 4.0, -151))
		b.emergency_light("TransmitterEmergency", Vector3(0, 5.5, -171))
	_finish("ch3_f", "Ch3_F", stage, "lab", Vector3(20, 0, 3))
