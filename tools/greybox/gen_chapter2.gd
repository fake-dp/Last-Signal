extends SceneTree
## 2장 "은폐"(2-1 ~ 2-5, 보스 2-B) 그레이박스 생성:
##   godot --headless --path . -s tools/greybox/gen_chapter2.gd [-- 2-3 2-B]   (인자가 없으면 전부)
## 적은 아이언베일 병력. 낮은 벽·바위·차량 양옆에 엄폐 지점(CoverPoint)을 찍어 병사가 숨어 싸우게 한다.

const Builder: Script = preload("res://tools/greybox/greybox_builder.gd")
const S: String = "res://scenes/enemies/soldiers/"
const SIGNAL: String = "시그널"
const SUPPLY_FULL: String = "res://data/stages/supply_full.tres"

var _done: bool = false
var b: RefCounted
var rifle: PackedScene
var shot: PackedScene
var snip: PackedScene
var shield: PackedScene
var gren: PackedScene
var medic: PackedScene
var drone: PackedScene
var _covers: Array = []
var _place: Callable


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		rifle = load(S + "rifleman.tscn")
		shot = load(S + "shotgunner.tscn")
		snip = load(S + "sniper.tscn")
		shield = load(S + "shield.tscn")
		gren = load(S + "grenadier.tscn")
		medic = load(S + "medic.tscn")
		drone = load(S + "drone.tscn")
		var wanted: PackedStringArray = OS.get_cmdline_user_args()
		var stages: Dictionary = {"2-1": _forest, "2-2": _village, "2-3": _comms, "2-4": _railyard, "2-5": _base, "2-B": _boss}
		for id: String in stages:
			if wanted.is_empty() or wanted.has(id):
				b = Builder.new()
				_covers = []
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
	stage.chapter = 2
	stage.title = title
	stage.location = location
	stage.briefing = briefing
	stage.phases = phases
	stage.scene_path = "res://scenes/stages/%s/%s.tscn" % [slug, slug]
	stage.clear_credits = credits
	stage.clear_parts = parts
	stage.parts_per_pickup = 1
	return stage


func _finish(slug: String, node_name: String, stage: StageData, start: Vector3) -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/stages/" + slug)
	var saved: Resource = b.save_resource(stage, "res://data/stages/%s.tres" % slug)
	b.make_root(node_name, saved, "overcast")
	_place.call()
	b.covers(_covers)
	b.add_player_and_kit(start)
	b.save("res://scenes/stages/%s/%s.tscn" % [slug, slug])


func _shell(x: float, z_south: float, z_north: float, surface: Material, h: float = 6.0) -> void:
	b.floor_slab(-x - 1, x + 1, z_north - 1, z_south + 1, surface)
	b.rect("WallWest", -x - 1, -x, z_north, z_south, h, b.wall())
	b.rect("WallEast", x, x + 1, z_north, z_south, h, b.wall())
	b.rect("WallSouth", -x - 1, x + 1, z_south, z_south + 1, h, b.wall())
	b.rect("WallNorth", -x - 1, x + 1, z_north - 1, z_north, h, b.wall())


## 낮은 엄폐물(1.1m) + 양옆 엄폐 지점. along_x 면 동서로 길다(남북에서 오는 총알을 막는다).
func _barrier(name: String, x: float, z: float, length: float, along_x: bool = true) -> void:
	var size: Vector3 = Vector3(length, 1.1, 0.6) if along_x else Vector3(0.6, 1.1, length)
	b.box(name, Vector3(x, 0.55, z), size, b.prop())
	var side: Vector3 = Vector3(0, 0, 1.0) if along_x else Vector3(1.0, 0, 0)
	_covers.append(Vector3(x, 0, z) + side)
	_covers.append(Vector3(x, 0, z) - side)
	if length >= 4.0:
		var along: Vector3 = Vector3(length * 0.3, 0, 0) if along_x else Vector3(0, 0, length * 0.3)
		_covers.append(Vector3(x, 0, z) + side + along)
		_covers.append(Vector3(x, 0, z) - side - along)


## 사람 키보다 높은 엄폐물(차량·컨테이너 등): 네 귀퉁이 옆에 엄폐 지점.
func _block_cover(name: String, x: float, z: float, size: Vector3, m: Material) -> void:
	b.box(name, Vector3(x, size.y * 0.5, z), size, m)
	var hx: float = size.x * 0.5 + 0.8
	var hz: float = size.z * 0.5 + 0.8
	for offset: Vector3 in [Vector3(hx, 0, 0), Vector3(-hx, 0, 0), Vector3(0, 0, hz), Vector3(0, 0, -hz)]:
		_covers.append(Vector3(x, 0, z) + offset)


func _tree(index: int, x: float, z: float) -> void:
	b.box("Tree%d" % index, Vector3(x, 3.5, z), Vector3(0.9, 7.0, 0.9), b.block())
	_covers.append(Vector3(x, 0, z + 1.0))
	_covers.append(Vector3(x, 0, z - 1.0))


# ---------- 2-1 추락한 헬기 — 숲 ----------

func _forest() -> void:
	b.begin()
	_shell(30, 10, -152, b.dirt(), 7.0)
	var index: int = 0
	for row: int in 16:
		for column: int in 6:
			var x: float = -25.0 + column * 10.0 + ((row * 37 + column * 13) % 7) - 3.0
			var z: float = 4.0 - row * 9.5 - ((row * 11 + column * 29) % 5)
			if absf(x) < 4.0 and (z > -8.0 or (z < -20.0 and z > -32.0)):
				continue
			_tree(index, x, z)
			index += 1
	b.box("HeliBody", Vector3(0, 1.3, -25), Vector3(3.2, 2.6, 9.0), b.marker(), Vector3(0, 28, 8))
	b.box("HeliTail", Vector3(4.5, 0.6, -30.5), Vector3(1.0, 1.2, 6.0), b.marker(), Vector3(0, 60, 0))
	for i: int in 5:
		_barrier("RockA%d" % i, -20.0 + i * 10.0, -14.0 - (i % 2) * 22.0, 4.0, i % 2 == 0)
	b.wall_with_gap("RidgeAB", -30, 30, -50, -4, 4, 4.0, 2.0)
	for i: int in 6:
		_barrier("RockB%d" % i, -22.0 + i * 9.0, -62.0 - (i % 3) * 10.0, 4.5, i % 2 == 1)
	b.box("FallenLog", Vector3(0, 0.5, -70), Vector3(8, 1.0, 1.0), b.prop(), Vector3(0, 15, 0))
	b.crate_table(Vector3(5, 0, -54))
	b.wall_with_gap("RidgeBC", -30, 30, -95, -4, 4, 4.0, 2.0)
	for i: int in 6:
		_barrier("RockC%d" % i, -22.0 + i * 9.0, -106.0 - (i % 3) * 12.0, 4.5, i % 2 == 0)
	b.box("Truck", Vector3(0, 1.3, -148), Vector3(2.6, 2.6, 6.5), b.marker())
	b.bake(root)

	var search := _phase("search", PhaseData.Kind.SEARCH, "추락 지점에서 블랙박스를 회수하라", 4.0,
		["보트가 너를 내려준 곳에서 북쪽. 어젯밤 아이언베일 헬기 한 대가 이 숲에 떨어졌다.", "놈들은 감염자와 다르다. 엄폐하고, 옆으로 돌고, 수류탄을 던진다. 한자리에 오래 있지 마라."],
		["기록 확보. …수색대가 온다. 헬기 잔해 북쪽 능선에서 맞아라."])
	_waves(search, "ch2_1", [
		[[rifle, 2, 0.0, 4.0, &""]],
		[[rifle, 2, 0.0, 3.0, &""], [shot, 1, 5.0, 1.0, &""]],
	], {"first_wave_delay": 14.0, "intermission": 16.0, "max_active_enemies": 5, "min_spawn_distance": 18.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "수색대를 막아내라", 14.0,
		["능선 문을 열었다. 보급을 챙기고 자리를 잡아라."], ["수색대 격퇴. 북쪽 임도에 놈들의 트럭이 있다 — 그걸 타고 나간다."])
	_waves(hold, "ch2_1", [
		[[rifle, 4, 0.0, 2.5, &"north"]],
		[[rifle, 4, 0.0, 2.0, &"north"], [shot, 2, 5.0, 3.0, &"east"]],
		[[rifle, 5, 0.0, 2.0, &"west"], [shot, 3, 4.0, 2.5, &"north"]],
		[[rifle, 6, 0.0, 1.8, &""], [shot, 4, 5.0, 2.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 12, "min_spawn_distance": 18.0}, false)
	var push := _phase("push", PhaseData.Kind.PUSH, "임도의 트럭까지 돌파하라", 8.0,
		["북쪽으로. 나무를 엄폐물로 써라."], ["트럭 확보. 블랙박스에는 좌표가 하나 있다 — 이 아래 마을이다."])
	_waves(push, "ch2_1", [
		[[rifle, 3, 0.0, 2.5, &""], [shot, 2, 3.0, 3.0, &""]],
		[[rifle, 4, 0.0, 2.5, &""], [shot, 1, 4.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 10.0, "max_active_enemies": 8, "min_spawn_distance": 18.0}, true)
	var stage := _stage("2-1", "ch2_1", "추락한 헬기", "노스게이트 북부 산림",
		"증거를 들고 도시를 빠져나온 지 하루. 아이언베일은 감염이 아니라 당신을 쫓기 시작했다.\n\n숲에 추락한 그들의 헬기에 지휘 계통을 알 수 있는 기록이 남아 있다. 수색대보다 먼저 회수하라.\n\n새 위협: 아이언베일 병력 — 소총수는 엄폐하며 쏘고 일부는 측면으로 돈다. 산탄병은 곧장 달려든다. 한자리에 머물면 수류탄이 날아온다.",
		[search, hold, push] as Array[PhaseData], 600, 5)

	_place = func() -> void:
		var s: Node3D = b.phase("search")
		b.checkpoint(s, Vector3(0, 0, 6))
		b.item(s, "BlackBox", "블랙박스", Vector3(-3.5, 0, -24))
		b.item(s, "FlightLog", "비행 기록", Vector3(8, 0, -33))
		b.item(s, "CipherKey", "암호 키", Vector3(-18, 0, -40))
		b.spawns(s, &"", [Vector3(-28, 0, -46), Vector3(28, 0, -46), Vector3(-28, 0, -20), Vector3(28, 0, -8), Vector3(0, 0, -47), Vector3(28, 0, 6)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateRidge", -4, 4, -50, 4.0)
		b.checkpoint(h, Vector3(0, 0, -53))
		b.crate(h, Vector3(5, 0, -54), SUPPLY_FULL, true)
		b.spawns(h, &"north", [Vector3(-20, 0, -92), Vector3(0, 0, -93), Vector3(20, 0, -92)])
		b.spawns(h, &"east", [Vector3(28, 0, -60), Vector3(28, 0, -80)])
		b.spawns(h, &"west", [Vector3(-28, 0, -60), Vector3(-28, 0, -80)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateTrail", -4, 4, -95, 4.0)
		b.checkpoint(p, Vector3(0, 0, -92))
		b.goal(p, Vector3(0, 0, -142))
		b.spawns(p, &"", [Vector3(-28, 0, -100), Vector3(28, 0, -112), Vector3(-28, 0, -128), Vector3(28, 0, -140), Vector3(-12, 0, -150), Vector3(12, 0, -150)])
		b.fire("HeliFire", Vector3(0, 3.0, -25), true)
		b.parts("PartsForestA", Vector3(-27, 0, -4))
		b.parts("PartsForestB", Vector3(26, 0, -122))
	_finish("ch2_1", "Ch2_1", stage, Vector3(0, 0, 6))


# ---------- 2-2 점령된 마을 ----------

func _village() -> void:
	b.begin()
	_shell(30, 10, -162, b.dirt(), 6.0)
	# 큰길(가운데)을 따라 집들이 늘어서 있다. 뒷골목으로 돌아갈 수 있다.
	var houses: Array = [[-18, -8], [16, -14], [-16, -30], [18, -36], [-20, -52], [14, -56],
		[-16, -76], [18, -82], [-18, -100], [16, -106]]
	for i: int in houses.size():
		var hx: float = houses[i][0]
		var hz: float = houses[i][1]
		b.rect("House%d" % i, hx - 6, hx + 6, hz - 5, hz + 5, 4.5, b.block())
		for corner: Vector3 in [Vector3(hx - 7, 0, hz - 6), Vector3(hx + 7, 0, hz - 6), Vector3(hx - 7, 0, hz + 6), Vector3(hx + 7, 0, hz + 6)]:
			_covers.append(corner)
	for i: int in 7:
		_barrier("Fence%d" % i, (-4.0 if i % 2 == 0 else 4.0), -10.0 - i * 15.0, 3.5, true)
	b.box("CartA", Vector3(-2, 0.6, -44), Vector3(2.0, 1.2, 3.6), b.prop(), Vector3(0, 20, 0))
	b.wall_with_gap("WallAB", -30, 30, -62, -4, 4, 4.0)
	b.wall_with_gap("WallBC", -30, 30, -120, -4, 4, 4.0)
	# 마을 광장 (방어)
	b.box("Well", Vector3(0, 0.6, -140), Vector3(3, 1.2, 3), b.prop())
	for i: int in 4:
		_barrier("SquareWall%d" % i, [-10.0, 10.0, -10.0, 10.0][i], [-132.0, -132.0, -148.0, -148.0][i], 5.0, i < 2)
	b.rect("Chapel", -8, 8, -161, -154, 6.0, b.block())
	b.rect("SquareHouseWest", -29, -18, -146, -130, 4.5, b.block())
	b.rect("SquareHouseEast", 18, 29, -146, -130, 4.5, b.block())
	b.crate_table(Vector3(-5, 0, -123))
	b.bake(root)

	var stealth := _phase("stealth", PhaseData.Kind.STEALTH, "들키지 않고 마을 안쪽으로 들어가라", 4.0,
		["좌표의 마을은 아이언베일이 점령했다. 주민은 보이지 않는다.", "보초가 섰다. 앉아서, 뒷골목으로, 시야 뒤로 돌아라. 총을 쏘면 마을 전체가 안다."],
		["안쪽 담장까지 왔다. 여기서부터는 집마다 놈들이 있다."])
	stealth.radio_on_event = _lines(["들켰다. 증원이 온다 — 싸워서 뚫어라."])
	_waves(stealth, "ch2_2", [
		[[rifle, 4, 0.0, 2.0, &""], [shot, 2, 3.0, 2.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 12.0, "max_active_enemies": 10, "min_spawn_distance": 16.0}, false)
	var push := _phase("push", PhaseData.Kind.PUSH, "가옥을 소탕하며 광장까지 가라", 6.0,
		["지붕을 봐라. 붉은 조준선이 보이면 저격수다 — 선이 너를 따라오는 동안 움직여라. 멈추면 맞는다."],
		["광장이다. 예배당 지하에 놈들의 통신 장비가 있다. 내가 긁어내는 동안 버텨라."])
	_waves(push, "ch2_2", [
		[[rifle, 3, 0.0, 2.5, &""], [snip, 1, 0.0, 1.0, &"roof"], [shot, 1, 6.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.5, &""], [snip, 1, 2.0, 1.0, &"roof"], [shot, 2, 4.0, 3.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 11.0, "max_active_enemies": 8, "min_spawn_distance": 16.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "통신 기록을 빼내는 동안 광장을 지켜라", 14.0,
		["보급을 챙겨라. 사방의 집에서 나온다."], ["다 빼냈다. 명령은 전부 한 곳에서 나왔다 — 산 위의 통신 기지다."])
	_waves(hold, "ch2_2", [
		[[rifle, 4, 0.0, 2.2, &""], [snip, 1, 3.0, 1.0, &"roof"]],
		[[rifle, 4, 0.0, 2.0, &""], [shot, 3, 4.0, 2.5, &""], [snip, 1, 6.0, 1.0, &"roof"]],
		[[rifle, 5, 0.0, 1.8, &""], [shot, 3, 3.0, 2.0, &""], [snip, 2, 5.0, 4.0, &"roof"]],
		[[rifle, 6, 0.0, 1.6, &""], [shot, 4, 4.0, 2.0, &""], [snip, 2, 6.0, 4.0, &"roof"]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 12, "min_spawn_distance": 14.0}, false)
	var stage := _stage("2-2", "ch2_2", "점령된 마을", "그레이포드 마을",
		"블랙박스의 좌표는 숲 아래 작은 마을을 가리킨다. 아이언베일이 주민을 내보내고 중계 거점으로 쓰고 있다.\n\n보초를 피해 안쪽으로 들어가라. 들켜도 임무는 계속되지만 증원이 온다.\n\n새 위협: 저격수 — 지붕 위에서 붉은 조준선으로 겨눈 뒤 쏜다. 조준선이 따라오는 동안 계속 움직이거나 벽 뒤로 들어가라.",
		[stealth, push, hold] as Array[PhaseData], 700, 5)

	_place = func() -> void:
		var st: Node3D = b.phase("stealth")
		b.checkpoint(st, Vector3(26, 0, 6))
		# yaw: 0 = 북(-Z), 90 = 서(-X), 180 = 남(+Z), -90 = 동(+X)
		b.sentry(st, Vector3(0, 0, -6), 90, S + "rifleman.tscn")
		b.sentry(st, Vector3(-6, 0, -22), 0, S + "rifleman.tscn")
		b.sentry(st, Vector3(6, 0, -34), 90, S + "rifleman.tscn")
		b.sentry(st, Vector3(-2, 0, -50), -90, S + "shotgunner.tscn")
		b.sentry(st, Vector3(8, 0, -44), 0, S + "rifleman.tscn")
		b.goal(st, Vector3(0, 0, -59))
		b.spawns(st, &"", [Vector3(-28, 0, -60), Vector3(28, 0, -60), Vector3(-28, 0, -40), Vector3(-28, 0, 6), Vector3(28, 0, -24)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateInner", -4, 4, -62, 4.0)
		b.checkpoint(p, Vector3(0, 0, -64))
		b.goal(p, Vector3(0, 0, -117))
		b.spawns(p, &"", [Vector3(-28, 0, -66), Vector3(28, 0, -70), Vector3(-28, 0, -90), Vector3(28, 0, -96), Vector3(-28, 0, -116), Vector3(28, 0, -116)])
		b.spawns(p, &"roof", [Vector3(-16, 4.5, -76), Vector3(18, 4.5, -82), Vector3(-18, 4.5, -100), Vector3(16, 4.5, -106)], true)
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateSquare", -4, 4, -120, 4.0)
		b.checkpoint(h, Vector3(0, 0, -123))
		b.crate(h, Vector3(-5, 0, -123), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-28, 0, -124), Vector3(28, 0, -124), Vector3(-28, 0, -152), Vector3(28, 0, -152), Vector3(-14, 0, -158), Vector3(14, 0, -158), Vector3(0, 0, -116)])
		b.spawns(h, &"roof", [Vector3(-23, 4.5, -138), Vector3(23, 4.5, -138), Vector3(0, 6.0, -157)], true)
		b.lamp("LampStreetA", Vector3(-4.5, 0, -40))
		b.lamp("LampSquare", Vector3(6, 0, -136))
		b.parts("PartsAlley", Vector3(-28, 0, -30))
		b.parts("PartsChapel", Vector3(12, 0, -158))
	_finish("ch2_2", "Ch2_2", stage, Vector3(26, 0, 6))


# ---------- 2-3 통신 기지 ----------

func _comms() -> void:
	b.begin()
	_shell(30, 10, -170, b.ground(), 6.0)
	# A: 진입로와 검문 구역
	for i: int in 6:
		_barrier("RoadBlock%d" % i, (-8.0 if i % 2 == 0 else 8.0), -8.0 - i * 8.0, 5.0, true)
	_block_cover("GuardTruck", -16, -30, Vector3(2.6, 2.6, 7.0), b.marker())
	_block_cover("GuardBooth", 14, -18, Vector3(4, 3.0, 4), b.block())
	b.wall_with_gap("FenceAB", -30, 30, -56, -4, 4, 4.0)
	# B: 기지 내부 — 서버동 3채
	b.rect("ServerHallWest", -28, -14, -84, -64, 5.0, b.block())
	b.rect("ServerHallEast", 14, 28, -96, -76, 5.0, b.block())
	b.rect("Generator", -6, 6, -96, -90, 3.0, b.block())
	b.rect("AlcoveWest", -13.6, -10, -70.2, -69.8, 2.4, b.wall())
	b.rect("AlcoveEast", 10, 13.6, -90.2, -89.8, 2.4, b.wall())
	for i: int in 4:
		_barrier("YardBarrier%d" % i, [-6.0, 6.0, -8.0, 8.0][i], [-66.0, -72.0, -82.0, -100.0][i], 4.0, i % 2 == 0)
	b.wall_with_gap("FenceBC", -30, 30, -108, -4, 4, 4.0)
	# C: 안테나 마당 (방어)
	b.rect("AntennaBase", -3, 3, -131, -125, 2.0, b.block())
	b.box("AntennaMast", Vector3(0, 9, -128), Vector3(0.8, 14, 0.8), b.marker())
	for i: int in 6:
		_barrier("AntennaBarrier%d" % i, -15.0 + (i % 3) * 15.0, -116.0 - (i / 3) * 24.0, 5.0, true)
	_block_cover("DishWest", -20, -128, Vector3(4, 3.0, 4), b.block())
	_block_cover("DishEast", 20, -128, Vector3(4, 3.0, 4), b.block())
	b.crate_table(Vector3(5, 0, -111))
	b.wall_with_gap("FenceCD", -30, 30, -146, -5, 5, 4.0)
	# D: 헬기장 (탈출)
	for i: int in 4:
		_barrier("PadBarrier%d" % i, [-12.0, 12.0, -6.0, 6.0][i], [-152.0, -152.0, -164.0, -164.0][i], 4.0, true)
	b.crate_table(Vector3(-8, 0, -149))
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "진입로를 뚫고 기지 울타리까지 가라", 4.0,
		["통신 기지다. 아이언베일의 모든 명령이 여기를 거친다.", "방패를 든 놈은 정면으로는 안 뚫린다. 옆으로 돌거나 수류탄을 써라."],
		["울타리 안이다. 서버동에서 데이터를 뽑아라."])
	_waves(push, "ch2_3", [
		[[rifle, 3, 0.0, 2.5, &""], [shield, 1, 2.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.5, &""], [shield, 2, 3.0, 4.0, &""], [shot, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 11.0, "max_active_enemies": 8, "min_spawn_distance": 16.0}, true)
	var search := _phase("search", PhaseData.Kind.SEARCH, "서버동에서 저장 장치를 회수하라", 6.0,
		["저장 장치 세 개. 하늘도 봐라 — 드론이 뜬다. 약하지만 귀찮다."],
		["전부 암호화돼 있다. 안테나에 직접 물려서 풀어야 한다. 시간이 걸린다."])
	_waves(search, "ch2_3", [
		[[rifle, 2, 0.0, 3.0, &""], [drone, 2, 2.0, 3.0, &""]],
		[[shield, 1, 0.0, 1.0, &""], [rifle, 2, 2.0, 3.0, &""], [drone, 2, 5.0, 3.0, &""]],
	], {"first_wave_delay": 8.0, "intermission": 13.0, "max_active_enemies": 7, "min_spawn_distance": 14.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "암호를 푸는 동안 안테나를 지켜라", 15.0,
		["안테나 밑에서 버텨라. 보급 상자가 있다."], ["풀렸다. …연구소 위치는 여기 없다. 하지만 누가 아는지는 나왔다 — 카스텔 대령."])
	_waves(hold, "ch2_3", [
		[[rifle, 4, 0.0, 2.2, &""], [drone, 2, 3.0, 3.0, &""]],
		[[rifle, 4, 0.0, 2.0, &""], [shield, 2, 3.0, 4.0, &""], [drone, 3, 6.0, 2.5, &""]],
		[[rifle, 5, 0.0, 1.8, &""], [shot, 3, 3.0, 2.5, &""], [shield, 2, 5.0, 4.0, &""], [drone, 3, 8.0, 2.5, &""]],
		[[rifle, 6, 0.0, 1.6, &""], [shield, 3, 3.0, 3.0, &""], [shot, 3, 5.0, 2.0, &""], [drone, 4, 7.0, 2.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 14, "min_spawn_distance": 14.0}, false)
	var extract := _phase("extract", PhaseData.Kind.EXTRACT, "헬기장에서 놈들의 헬기를 기다려라", 6.0,
		["놈들의 수송 헬기를 불렀다. 조종사는 네가 누군지 모른다. 헬기장에서 버텨라."],
		["탔군. 다음은 조차장이다. 카스텔이 화물 열차로 뭔가를 빼돌리고 있다."])
	extract.duration = 90.0
	extract.radio_on_event = _lines(["헬기 착륙. 올라타라!"])
	_waves(extract, "ch2_3", [
		[[rifle, 4, 0.0, 2.0, &""], [drone, 3, 2.0, 2.5, &""]],
		[[shield, 2, 0.0, 3.0, &""], [rifle, 3, 2.0, 2.0, &""], [drone, 3, 4.0, 2.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 8.0, "max_active_enemies": 12, "min_spawn_distance": 14.0}, true)
	var stage := _stage("2-3", "ch2_3", "통신 기지", "베일 능선 중계소",
		"마을의 통신 기록은 산 위 중계소를 가리킨다. 아이언베일의 지휘 체계가 거기 있다.\n\n기지에 들어가 서버의 데이터를 빼내고, 암호가 풀릴 때까지 안테나를 지킨 뒤 헬기장으로 빠져나가라.\n\n새 위협: 방패병 — 정면의 총알을 전부 막는다. 측면이나 폭발물로 처리하라. 드론 — 공중에서 맴돌며 쏜다. 체력은 낮다.",
		[push, search, hold, extract] as Array[PhaseData], 800, 6)

	_place = func() -> void:
		var p: Node3D = b.phase("push")
		b.checkpoint(p, Vector3(0, 0, 6))
		b.goal(p, Vector3(0, 0, -53))
		b.spawns(p, &"", [Vector3(-28, 0, -10), Vector3(28, 0, -22), Vector3(-28, 0, -40), Vector3(28, 0, -50), Vector3(-12, 0, -54), Vector3(12, 0, -54)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateBase", -4, 4, -56, 4.0)
		b.checkpoint(s, Vector3(0, 0, -59))
		b.item(s, "DriveA", "저장 장치", Vector3(-12, 0, -67))
		b.item(s, "DriveB", "저장 장치", Vector3(12, 0, -93))
		b.item(s, "DriveC", "저장 장치", Vector3(-26, 0, -100))
		b.spawns(s, &"", [Vector3(-28, 0, -58), Vector3(28, 0, -60), Vector3(28, 0, -104), Vector3(-28, 0, -90), Vector3(0, 0, -105), Vector3(-10, 0, -105)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateAntenna", -4, 4, -108, 4.0)
		b.checkpoint(h, Vector3(0, 0, -111))
		b.crate(h, Vector3(5, 0, -111), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-28, 0, -110), Vector3(28, 0, -110), Vector3(-28, 0, -143), Vector3(28, 0, -143), Vector3(-12, 0, -144), Vector3(12, 0, -144), Vector3(0, 0, -104)])
		var x: Node3D = b.phase("extract")
		b.gate(x, "GatePad", -5, 5, -146, 4.0)
		b.checkpoint(x, Vector3(0, 0, -149))
		b.goal(x, Vector3(0, 0, -160))
		b.crate(x, Vector3(-8, 0, -149), SUPPLY_FULL, false)
		b.spawns(x, &"", [Vector3(-28, 0, -148), Vector3(28, 0, -148), Vector3(-28, 0, -168), Vector3(28, 0, -168), Vector3(-10, 0, -140), Vector3(10, 0, -140)])
		b.emergency_light("MastLight", Vector3(0, 16.2, -128))
		b.emergency_light("PadLightWest", Vector3(-3, 0.3, -160))
		b.emergency_light("PadLightEast", Vector3(3, 0.3, -160))
		b.lamp("LampGate", Vector3(5.5, 0, -54.5))
		b.lamp("LampYard", Vector3(-8, 0, -98))
		b.parts("PartsBooth", Vector3(18, 0, -18))
		b.parts("PartsServer", Vector3(26, 0, -73))
	_finish("ch2_3", "Ch2_3", stage, Vector3(0, 0, 6))


# ---------- 2-4 화물 조차장 ----------

func _railyard() -> void:
	b.begin()
	_shell(30, 10, -190, b.ground(), 6.0)
	# A: 화차들이 남북으로 늘어서 통로를 만든다
	var cars: Array = [[-20, -14], [-8, -22], [8, -12], [20, -24], [-14, -46], [2, -50], [16, -44], [-22, -66], [10, -70]]
	for i: int in cars.size():
		_block_cover("FreightCar%d" % i, cars[i][0], cars[i][1], Vector3(3.0, 3.4, 13.0), b.marker())
	for i: int in 5:
		_barrier("YardCrate%d" % i, -12.0 + i * 6.0, -34.0 - (i % 2) * 26.0, 3.0, true)
	b.wall_with_gap("FenceAB", -30, 30, -84, -5, 5, 4.0)
	# B·C: 본선. 열차가 x=0 선로를 따라 북쪽으로 간다
	for i: int in 8:
		_barrier("TrackBarrier%d" % i, (-9.0 if i % 2 == 0 else 9.0), -92.0 - i * 11.0, 4.5, true)
	_block_cover("SignalHut", -18, -110, Vector3(5, 3.2, 5), b.block())
	_block_cover("WaterTower", 18, -128, Vector3(4, 8.0, 4), b.block())
	_block_cover("LoadingDock", -20, -150, Vector3(8, 1.4, 10), b.prop())
	b.crate_table(Vector3(6, 0, -88))
	b.crate_table(Vector3(-7, 0, -168))
	for i: int in 4:
		_barrier("EndBarrier%d" % i, [-14.0, 14.0, -6.0, 6.0][i], [-172.0, -172.0, -182.0, -182.0][i], 4.5, true)
	b.bake(root)

	var push := _phase("push", PhaseData.Kind.PUSH, "화차 사이를 지나 본선까지 가라", 4.0,
		["조차장이다. 카스텔의 화물 열차가 본선에 서 있다.", "유탄병이 있다. 엄폐물 뒤에 숨어도 포물선으로 넘겨 던진다 — 계속 자리를 옮겨라."],
		["본선이다. 열차를 우리가 몬다. 화물칸에 뭐가 실렸는지 봐야겠다."])
	_waves(push, "ch2_4", [
		[[rifle, 3, 0.0, 2.5, &""], [gren, 1, 3.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.5, &""], [gren, 2, 2.0, 4.0, &""], [shot, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 11.0, "max_active_enemies": 8, "min_spawn_distance": 16.0}, true)
	var escort := _phase("escort", PhaseData.Kind.ESCORT, "열차가 조차장을 빠져나갈 때까지 호위하라", 10.0,
		["시동을 걸었다. 열차 곁에 붙어라. 놈들이 열차를 세우려 들 거다."],
		["분기점 통과. 그런데 앞쪽 신호가 붉다 — 놈들이 선로를 막았다."])
	escort.escort_target_ratio = 0.4
	_waves(escort, "ch2_4", [
		[[rifle, 4, 0.0, 2.2, &""], [gren, 1, 3.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.2, &""], [shot, 2, 2.0, 2.5, &""], [gren, 2, 5.0, 4.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 9.0, "max_active_enemies": 10, "min_spawn_distance": 14.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "선로가 열릴 때까지 열차를 지켜라", 12.0,
		["전철기를 원격으로 돌리는 중이다. 그동안 열차 주변을 지켜라."],
		["선로가 열렸다. 화물칸은… 비어 있었다. 미끼였어. 하지만 운행표에 목적지가 있다 — 전진기지."])
	_waves(hold, "ch2_4", [
		[[rifle, 4, 0.0, 2.0, &""], [gren, 2, 3.0, 4.0, &""]],
		[[rifle, 5, 0.0, 1.8, &""], [shot, 2, 3.0, 3.0, &""], [gren, 2, 5.0, 3.0, &""]],
		[[rifle, 5, 0.0, 1.8, &""], [shield, 2, 2.0, 4.0, &""], [gren, 3, 5.0, 3.0, &""], [drone, 2, 8.0, 3.0, &""]],
		[[rifle, 6, 0.0, 1.6, &""], [shot, 3, 3.0, 2.5, &""], [gren, 3, 5.0, 2.5, &""], [drone, 3, 7.0, 2.5, &""]],
	], {"first_wave_delay": 6.0, "intermission": 15.0, "max_active_enemies": 14, "min_spawn_distance": 14.0}, false)
	var stage := _stage("2-4", "ch2_4", "화물 조차장", "베일 분기역",
		"카스텔 대령은 조차장에서 화물 열차로 무언가를 옮기고 있다. 열차를 빼앗으면 그의 다음 행선지를 알 수 있다.\n\n화차 사이를 뚫고 본선의 열차를 확보한 뒤, 조차장을 빠져나갈 때까지 지켜라.\n\n새 위협: 유탄병 — 엄폐물 너머로 유탄을 던진다. 한자리에 머물지 마라.",
		[push, escort, hold] as Array[PhaseData], 850, 6)

	_place = func() -> void:
		var p: Node3D = b.phase("push")
		b.checkpoint(p, Vector3(0, 0, 6))
		b.goal(p, Vector3(0, 0, -81))
		b.spawns(p, &"", [Vector3(-28, 0, -8), Vector3(28, 0, -20), Vector3(-28, 0, -36), Vector3(28, 0, -56), Vector3(-28, 0, -78), Vector3(28, 0, -80), Vector3(0, 0, -82)])
		var e: Node3D = b.phase("escort")
		b.gate(e, "GateMainline", -5, 5, -84, 4.0)
		b.checkpoint(e, Vector3(5, 0, -88))
		b.crate(e, Vector3(6, 0, -88), SUPPLY_FULL, false)
		b.escort(e, [Vector3(0, 0, -96), Vector3(0, 0, -120), Vector3(0, 0, -145), Vector3(0, 0, -164)], "escort_train.tscn")
		b.spawns(e, &"", [Vector3(-28, 0, -100), Vector3(28, 0, -112), Vector3(-28, 0, -130), Vector3(28, 0, -146), Vector3(-28, 0, -160), Vector3(28, 0, -166), Vector3(0, 0, -186)])
		var h: Node3D = b.phase("hold")
		b.checkpoint(h, Vector3(-6, 0, -166))
		b.crate(h, Vector3(-7, 0, -168), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-28, 0, -150), Vector3(28, 0, -150), Vector3(-28, 0, -186), Vector3(28, 0, -186), Vector3(-10, 0, -188), Vector3(10, 0, -188), Vector3(0, 0, -130)])
		b.emergency_light("SignalRed", Vector3(4, 4.0, -180))
		b.lamp("LampYardA", Vector3(-3, 0, -30))
		b.lamp("LampMainline", Vector3(12, 0, -100))
		b.lamp("LampEnd", Vector3(-12, 0, -160))
		b.parts("PartsCar", Vector3(27, 0, -40))
		b.parts("PartsDock", Vector3(-27, 0, -150))
	_finish("ch2_4", "Ch2_4", stage, Vector3(0, 0, 6))


# ---------- 2-5 아이언베일 전진기지 ----------

func _base() -> void:
	b.begin()
	_shell(30, 10, -200, b.dirt(), 6.0)
	# A: 외곽 (잠입) — 천막과 보급 더미
	var tents: Array = [[-16, -10], [14, -18], [-12, -32], [18, -40], [-18, -52]]
	for i: int in tents.size():
		_block_cover("Tent%d" % i, tents[i][0], tents[i][1], Vector3(7, 2.8, 5), b.block())
	for i: int in 5:
		_barrier("SupplyStack%d" % i, [0.0, -6.0, 6.0, -2.0, 8.0][i], -8.0 - i * 11.0, 3.5, i % 2 == 0)
	b.wall_with_gap("WallAB", -30, 30, -64, -4, 4, 4.0)
	# B: 지휘 구역 (탐색)
	b.rect("CommandPost", -8, 8, -92, -82, 4.0, b.block())
	b.rect("BarracksWest", -28, -16, -100, -70, 4.0, b.block())
	b.rect("BarracksEast", 16, 28, -90, -68, 4.0, b.block())
	b.rect("AlcoveA", -15.6, -12, -76.2, -75.8, 2.4, b.wall())
	b.rect("AlcoveB", 12, 15.6, -86.2, -85.8, 2.4, b.wall())
	b.rect("AlcoveC", 8.4, 12, -96.2, -95.8, 2.4, b.wall())
	for i: int in 3:
		_barrier("CommandBarrier%d" % i, -6.0 + i * 6.0, -72.0 - i * 12.0, 3.5, true)
	b.wall_with_gap("WallBC", -30, 30, -110, -4, 4, 4.0)
	# C: 차량 정비소 (돌파)
	var vehicles: Array = [[-16, -120], [12, -126], [-8, -138], [18, -144], [-18, -152]]
	for i: int in vehicles.size():
		_block_cover("Vehicle%d" % i, vehicles[i][0], vehicles[i][1], Vector3(2.8, 2.4, 6.5), b.marker())
	for i: int in 4:
		_barrier("MotorBarrier%d" % i, [0.0, -10.0, 8.0, 0.0][i], -118.0 - i * 11.0, 4.0, true)
	# D: 헬기 격납 마당 (방어)
	b.rect("Hangar", -12, 12, -199, -190, 6.0, b.block())
	for i: int in 6:
		_barrier("YardBarrier%d" % i, -15.0 + (i % 3) * 15.0, -172.0 - (i / 3) * 12.0, 5.0, true)
	b.crate_table(Vector3(6, 0, -167))
	b.wall_with_gap("WallCD", -30, 30, -164, -5, 5, 4.0)
	b.bake(root)

	var stealth := _phase("stealth", PhaseData.Kind.STEALTH, "들키지 않고 지휘 구역 담장까지 가라", 4.0,
		["전진기지다. 카스텔이 여기 있다. 일단 조용히 들어가라.", "위생병이 섞여 있다. 쓰러뜨린 놈을 되살린다 — 싸우게 되면 위생병부터 잡아라."],
		["담장이다. 지휘소 안에서 카스텔의 위치를 찾아라."])
	stealth.radio_on_event = _lines(["들켰다. 기지 전체가 깨어난다."])
	_waves(stealth, "ch2_5", [
		[[rifle, 4, 0.0, 2.0, &""], [shot, 2, 2.0, 2.5, &""], [medic, 1, 4.0, 1.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 12.0, "max_active_enemies": 12, "min_spawn_distance": 16.0}, false)
	var search := _phase("search", PhaseData.Kind.SEARCH, "지휘소에서 대령의 위치를 찾아라", 6.0,
		["작전 지도, 당직 일지, 무전 암호표. 셋을 맞추면 그가 어디 있는지 나온다."],
		["북쪽 격납고다. 카스텔은 거기서 헬기를 기다리고 있다. 정비소를 뚫고 가라."])
	_waves(search, "ch2_5", [
		[[rifle, 3, 0.0, 3.0, &""], [medic, 1, 3.0, 1.0, &""]],
		[[shield, 1, 0.0, 1.0, &""], [rifle, 2, 2.0, 3.0, &""], [gren, 1, 5.0, 1.0, &""]],
	], {"first_wave_delay": 8.0, "intermission": 13.0, "max_active_enemies": 7, "min_spawn_distance": 14.0}, true)
	var push := _phase("push", PhaseData.Kind.PUSH, "정비소를 돌파해 격납고 마당으로 가라", 6.0,
		["차량 사이로. 온갖 병과가 다 나온다."], ["격납고 마당이다. 놈들이 대령이 뜰 때까지 널 묶어두려 한다."])
	_waves(push, "ch2_5", [
		[[rifle, 3, 0.0, 2.5, &""], [shot, 2, 2.0, 3.0, &""], [medic, 1, 4.0, 1.0, &""]],
		[[rifle, 3, 0.0, 2.5, &""], [gren, 1, 2.0, 1.0, &""], [shield, 1, 4.0, 1.0, &""], [drone, 2, 6.0, 3.0, &""]],
	], {"first_wave_delay": 3.0, "intermission": 11.0, "max_active_enemies": 9, "min_spawn_distance": 16.0}, true)
	var hold := _phase("hold", PhaseData.Kind.HOLD, "격납고 마당에서 버텨라", 14.0,
		["보급을 챙겨라. 이게 기지의 마지막 방어선이다."],
		["조용해졌다. 격납고 문이 열린다. …그가 직접 나온다."])
	_waves(hold, "ch2_5", [
		[[rifle, 5, 0.0, 2.0, &""], [medic, 1, 3.0, 1.0, &""], [gren, 1, 5.0, 1.0, &""]],
		[[rifle, 5, 0.0, 1.8, &""], [shot, 3, 3.0, 2.5, &""], [shield, 2, 5.0, 4.0, &""], [medic, 1, 6.0, 1.0, &""]],
		[[rifle, 6, 0.0, 1.8, &""], [gren, 2, 2.0, 4.0, &""], [drone, 3, 4.0, 2.5, &""], [snip, 1, 5.0, 1.0, &"roof"], [medic, 2, 6.0, 5.0, &""]],
		[[rifle, 6, 0.0, 1.6, &""], [shot, 4, 2.0, 2.0, &""], [shield, 3, 4.0, 3.0, &""], [gren, 2, 6.0, 3.0, &""], [drone, 4, 7.0, 2.0, &""], [medic, 2, 8.0, 4.0, &""]],
		[[rifle, 8, 0.0, 1.5, &""], [shot, 4, 2.0, 2.0, &""], [shield, 3, 4.0, 3.0, &""], [gren, 3, 5.0, 3.0, &""], [snip, 2, 6.0, 4.0, &"roof"], [medic, 2, 8.0, 4.0, &""]],
	], {"first_wave_delay": 6.0, "intermission": 16.0, "max_active_enemies": 16, "min_spawn_distance": 14.0}, false)
	var stage := _stage("2-5", "ch2_5", "아이언베일 전진기지", "베일 고원 전진기지",
		"열차의 운행표가 가리킨 곳. 아이언베일의 현장 지휘부이자 카스텔 대령의 거처다.\n\n조용히 들어가 그의 위치를 확인하고, 기지를 뚫고 격납고까지 가라.\n\n새 위협: 위생병 — 쓰러진 병사를 되살린다. 교전이 시작되면 가장 먼저 처치하라. 이 기지에는 지금까지 만난 모든 병과가 있다.",
		[stealth, search, push, hold] as Array[PhaseData], 900, 7)

	_place = func() -> void:
		var st: Node3D = b.phase("stealth")
		b.checkpoint(st, Vector3(-26, 0, 6))
		b.sentry(st, Vector3(-4, 0, -4), -90, S + "rifleman.tscn")
		b.sentry(st, Vector3(6, 0, -24), 90, S + "rifleman.tscn")
		b.sentry(st, Vector3(-6, 0, -40), 0, S + "medic.tscn")
		b.sentry(st, Vector3(4, 0, -50), 90, S + "shotgunner.tscn")
		b.sentry(st, Vector3(24, 0, -28), 180, S + "rifleman.tscn")
		b.sentry(st, Vector3(-2, 0, -58), -90, S + "rifleman.tscn")
		b.goal(st, Vector3(0, 0, -61))
		b.spawns(st, &"", [Vector3(-28, 0, -62), Vector3(28, 0, -62), Vector3(28, 0, -6), Vector3(-28, 0, -30), Vector3(28, 0, -50)])
		var s: Node3D = b.phase("search")
		b.gate(s, "GateCommand", -4, 4, -64, 4.0)
		b.checkpoint(s, Vector3(0, 0, -67))
		b.item(s, "OpsMap", "작전 지도", Vector3(-14, 0, -73))
		b.item(s, "DutyLog", "당직 일지", Vector3(14, 0, -89))
		b.item(s, "CodeSheet", "무전 암호표", Vector3(10, 0, -99))
		b.spawns(s, &"", [Vector3(-28, 0, -66), Vector3(28, 0, -66), Vector3(28, 0, -106), Vector3(-28, 0, -106), Vector3(0, 0, -107), Vector3(-12, 0, -106)])
		var p: Node3D = b.phase("push")
		b.gate(p, "GateMotorPool", -4, 4, -110, 4.0)
		b.checkpoint(p, Vector3(0, 0, -113))
		b.goal(p, Vector3(0, 0, -161))
		b.spawns(p, &"", [Vector3(-28, 0, -114), Vector3(28, 0, -118), Vector3(-28, 0, -136), Vector3(28, 0, -150), Vector3(-28, 0, -160), Vector3(12, 0, -162)])
		var h: Node3D = b.phase("hold")
		b.gate(h, "GateHangarYard", -5, 5, -164, 4.0)
		b.checkpoint(h, Vector3(0, 0, -167))
		b.crate(h, Vector3(6, 0, -167), SUPPLY_FULL, true)
		b.spawns(h, &"", [Vector3(-28, 0, -168), Vector3(28, 0, -168), Vector3(-28, 0, -196), Vector3(28, 0, -196), Vector3(-16, 0, -197), Vector3(16, 0, -197), Vector3(0, 0, -160)])
		b.spawns(h, &"roof", [Vector3(-8, 6.0, -194), Vector3(8, 6.0, -194)], true)
		b.lamp("LampTentA", Vector3(-8, 0, -22))
		b.lamp("LampCommand", Vector3(10, 0, -80))
		b.lamp("LampMotor", Vector3(-4, 0, -130))
		b.emergency_light("HangarLightWest", Vector3(-6, 5.0, -189.6))
		b.emergency_light("HangarLightEast", Vector3(6, 5.0, -189.6))
		b.parts("PartsTent", Vector3(27, 0, -40))
		b.parts("PartsBarracks", Vector3(-14.5, 0, -102))
		b.parts("PartsMotor", Vector3(27, 0, -138))
	_finish("ch2_5", "Ch2_5", stage, Vector3(-26, 0, 6))


# ---------- 2-B 보스: 카스텔 대령 ----------

func _boss() -> void:
	b.begin()
	_shell(24, 8, -52, b.ground(), 6.0)
	for i: int in 9:
		_barrier("ArenaBarrier%d" % i, -16.0 + (i % 3) * 16.0, -6.0 - (i / 3) * 16.0, 5.0, i % 2 == 0)
	_block_cover("CrateStackWest", -20, -26, Vector3(3, 2.6, 3), b.marker())
	_block_cover("CrateStackEast", 20, -26, Vector3(3, 2.6, 3), b.marker())
	b.rect("HangarDoor", -8, 8, -52, -51.4, 5.0, b.marker())
	b.crate_table(Vector3(-21, 0, 4))
	b.crate_table(Vector3(21, 0, 4))
	b.bake(root)

	var fight := _phase("boss", PhaseData.Kind.BOSS, "카스텔 대령을 쓰러뜨려라", 8.0,
		["카스텔 대령. 헬릭스 연구소의 경비 책임자이자 유출을 덮은 자다.", "중장갑이다. 처음에는 어디를 쏴도 거의 안 박힌다. 계속 때리면 헬멧이 먼저 깨진다 — 그때부터 머리가 약점이다.", "미니건은 돌기 시작한 뒤에 쏜다. 그 사이에 엄폐물 뒤로 들어가라."],
		["끝났다. 그의 단말기에 좌표가 있다 — 설산 위, 헬릭스 연구소. …에코. 거기 가면 내가 누군지 알게 될 거다."])
	fight.radio_on_event = _lines(["헬멧이 깨졌다! 머리를 노려라. 드론이 뜬다 — 하늘도 봐라."])
	_waves(fight, "ch2_b", [
		[[rifle, 2, 0.0, 3.0, &""]],
		[[rifle, 2, 0.0, 3.0, &""], [shot, 1, 4.0, 1.0, &""]],
	], {"first_wave_delay": 30.0, "intermission": 26.0, "max_active_enemies": 9, "min_spawn_distance": 12.0}, true)
	var stage := _stage("2-B", "ch2_b", "카스텔 대령", "전진기지 격납고",
		"격납고 문이 열리고 카스텔 대령이 직접 나온다. 중장갑에 미니건.\n\n· 장갑: 처음에는 모든 부위가 거의 피해를 받지 않는다\n· 체력이 줄면 헬멧이 깨져 머리가 약점이 되고, 드론을 부른다\n· 더 줄면 흉갑이 깨져 가슴의 코어가 드러나고, 병력을 부르며 수류탄을 던진다\n· 미니건은 예열 후 길게 쏜다 — 예열 동안 엄폐물 뒤로\n\n보급 상자는 증원을 처리할 때마다 다시 열린다.",
		[fight] as Array[PhaseData], 1500, 10)
	stage.unlocks_chapter = 3

	_place = func() -> void:
		var a: Node3D = b.phase("boss")
		b.checkpoint(a, Vector3(0, 0, 4))
		b.sentry(a, Vector3(0, 0, -46), 180, "res://scenes/enemies/bosses/castel.tscn")
		b.crate(a, Vector3(-21, 0, 4), SUPPLY_FULL, true)
		var second: Node3D = b._instance(a, "supply_crate.tscn", "SupplyCrateEast", Vector3(21, 0.8, 4))
		second.set("data", load(SUPPLY_FULL))
		second.set("reopen_on_wave_cleared", true)
		b.spawns(a, &"", [Vector3(-22, 0, -50), Vector3(22, 0, -50), Vector3(-22, 0, 6), Vector3(22, 0, 6), Vector3(-22, 0, -24), Vector3(22, 0, -24)])
		b.emergency_light("DoorLightWest", Vector3(-6, 4.5, -51))
		b.emergency_light("DoorLightEast", Vector3(6, 4.5, -51))
	_finish("ch2_b", "Ch2_B", stage, Vector3(0, 0, 4))
