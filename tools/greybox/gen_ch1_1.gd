extends SceneTree
## 1-1 "첫 신호 — 아파트 단지" 그레이박스 생성: godot --headless --path . -s tools/greybox/gen_ch1_1.gd
## 구역은 남→북(-Z)으로 이어진다: A 탐색(z 0~48) → B 방어(-44~0) → C 돌파(-100~-44) → D 탈출(-130~-100).

const Builder: Script = preload("res://tools/greybox/greybox_builder.gd")
const WALKER: String = "res://scenes/enemies/infected/walker.tscn"
const RUNNER: String = "res://scenes/enemies/infected/runner.tscn"

var _done: bool = false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_build()
		quit()
	return false


func _build() -> void:
	var b: RefCounted = Builder.new()
	b.begin()
	_geometry(b)
	b.bake(root)
	var stage: Resource = b.save_resource(_stage_data(b), "res://data/stages/ch1_1.tres")
	b.make_root("Ch1_1", stage, "night")
	_phases(b)
	_lights(b)
	# 부품 상자: 길에서 조금 벗어난 곳
	b.parts("PartsCourtyard", Vector3(33, 0, 44))
	b.parts("PartsPlaza", Vector3(-33, 0, -40))
	b.parts("PartsLot", Vector3(33, 0, -85))
	b.add_player_and_kit(Vector3(0, 0, 44))
	b.save("res://scenes/stages/ch1_1/ch1_1.tscn")


func _geometry(b: RefCounted) -> void:
	b.floor_slab(-37, 37, -131, 49)
	b.rect("WallWest", -37, -36, -131, 49, 6, b.wall())
	b.rect("WallEast", 36, 37, -131, 49, 6, b.wall())
	b.rect("WallSouth", -36, 36, 48, 49, 6, b.wall())
	b.rect("WallNorthA", -36, -5, -131, -130, 6, b.wall())
	b.rect("WallNorthB", 5, 36, -131, -130, 6, b.wall())
	b.rect("MainGate", -5, 5, -131, -130.4, 3, b.marker())

	# --- A: 아파트 단지 남쪽 (탐색) ---
	# 시작 방: 북쪽으로 문이 난 작은 방
	b.rect("StartRoomWest", -4.4, -4, 40, 48, 3, b.wall())
	b.rect("StartRoomEast", 4, 4.4, 40, 48, 3, b.wall())
	b.rect("StartRoomNorthA", -4.4, -1.2, 39.6, 40, 3, b.wall())
	b.rect("StartRoomNorthB", 1.2, 4.4, 39.6, 40, 3, b.wall())
	b.rect("ApartmentSW", -30, -10, 22, 36, 7, b.block())
	b.rect("ApartmentSE", 10, 30, 22, 36, 7, b.block())
	b.rect("ApartmentNW", -30, -14, 4, 16, 7, b.block())
	b.rect("ApartmentNE", 14, 30, 4, 16, 7, b.block())
	b.box("PlanterA", Vector3(0, 0.45, 28), Vector3(5, 0.9, 1.2), b.prop())
	b.box("PlanterB", Vector3(-5, 0.45, 12), Vector3(1.2, 0.9, 5), b.prop())
	b.box("PlanterC", Vector3(6, 0.45, 9), Vector3(4, 0.9, 1.2), b.prop())
	b.box("CarA", Vector3(-22, 0.7, 19), Vector3(4.2, 1.4, 1.9), b.prop())
	b.box("CarB", Vector3(20, 0.7, 19.2), Vector3(4.2, 1.4, 1.9), b.prop(), Vector3(0, 12, 0))
	# 목표물 주변 가림벽 (찾아 들어가야 보인다)
	b.rect("AlcoveWest", -33.5, -30, 31.6, 32, 2.4, b.wall())
	b.rect("AlcoveEast", 30, 33.5, 8.6, 9, 2.4, b.wall())
	b.rect("AlcoveNorthWest", -33.5, -30, 8, 8.4, 2.4, b.wall())

	# --- A/B 경계 ---
	b.wall_with_gap("DividerAB", -36, 36, 0, -3, 3, 5)

	# --- B: 중앙 광장 (방어) ---
	b.rect("PlazaBlockSW", -30, -8, -16, -4, 6, b.block())
	b.rect("PlazaBlockSE", 8, 30, -16, -4, 6, b.block())
	b.rect("PlazaBlockNW", -30, -8, -40, -28, 6, b.block())
	b.rect("PlazaBlockNE", 8, 30, -40, -28, 6, b.block())
	b.box("Fountain", Vector3(0, 0.5, -22), Vector3(3.5, 1.0, 3.5), b.prop())
	b.box("BenchWest", Vector3(-6, 0.5, -22), Vector3(0.5, 1.0, 4), b.prop())
	b.box("BenchEast", Vector3(6, 0.5, -22), Vector3(0.5, 1.0, 4), b.prop())
	b.box("BenchNorth", Vector3(0, 0.5, -27.5), Vector3(4, 1.0, 0.5), b.prop())
	b.box("PlazaCarWest", Vector3(-18, 0.7, -20), Vector3(4.2, 1.4, 1.9), b.prop())
	b.box("PlazaCarEast", Vector3(19, 0.7, -24), Vector3(4.2, 1.4, 1.9), b.prop(), Vector3(0, -15, 0))
	# 높은 곳: 남쪽 통로 옆 화단 위(1.2m), 계단식으로 오른다
	b.rect("Ledge", -7.5, -4, -12, -5, 1.2, b.prop())
	b.rect("LedgeStep", -4, -3, -9, -7, 0.6, b.prop())
	b.crate_table(Vector3(5.5, 0, -6))

	# --- B/C 경계 ---
	b.wall_with_gap("DividerBC", -36, 36, -44, -3, 3, 5)

	# --- C: 주차장 (돌파) — 엇갈린 벽이 지그재그 길을 만든다 ---
	b.rect("LotWallA", -36, 14, -59, -58, 3, b.wall())
	b.rect("LotWallB", -14, 36, -75, -74, 3, b.wall())
	b.rect("LotWallC", -36, 14, -89, -88, 3, b.wall())
	var cars: Array = [
		Vector3(-20, 0, -50), Vector3(-6, 0, -52), Vector3(8, 0, -49), Vector3(26, 0, -54),
		Vector3(24, 0, -66), Vector3(6, 0, -68), Vector3(-12, 0, -64), Vector3(-28, 0, -70),
		Vector3(-26, 0, -81), Vector3(-8, 0, -83), Vector3(10, 0, -80), Vector3(27, 0, -84),
		Vector3(22, 0, -95), Vector3(-14, 0, -95),
	]
	for i: int in cars.size():
		var along_x: bool = i % 3 == 0
		var car_size: Vector3 = Vector3(4.2, 1.4, 1.9) if along_x else Vector3(1.9, 1.4, 4.2)
		b.box("LotCar%d" % i, cars[i] + Vector3(0, 0.7, 0), car_size, b.prop(), Vector3(0, (i * 37) % 30 - 15, 0))

	# --- C/D 경계: 문 없이 열려 있다 ---
	b.wall_with_gap("DividerCD", -36, 36, -100, -5, 5, 5)

	# --- D: 정문 앞 (탈출) ---
	b.rect("GuardPostWest", -30, -24, -112, -104, 4, b.block())
	b.rect("GuardPostEast", 24, 30, -112, -104, 4, b.block())
	b.box("BarricadeA", Vector3(-8, 0.5, -112), Vector3(5, 1.0, 0.6), b.prop())
	b.box("BarricadeB", Vector3(8, 0.5, -112), Vector3(5, 1.0, 0.6), b.prop())
	b.box("BarricadeC", Vector3(0, 0.5, -119), Vector3(0.6, 1.0, 5), b.prop(), Vector3(0, 90, 0))
	b.box("BusWreck", Vector3(-16, 1.4, -122), Vector3(10, 2.8, 2.6), b.prop(), Vector3(0, 20, 0))
	b.box("TruckWreck", Vector3(17, 1.2, -121), Vector3(7, 2.4, 2.5), b.prop(), Vector3(0, -25, 0))
	b.crate_table(Vector3(7, 0, -103))


## 1장 색감: 차가운 밤 + 화재의 주황. 가로등은 다음에 갈 문을, 붉은 비상등은 탈출 지점을 알린다.
func _lights(b: RefCounted) -> void:
	b.fire("FireCourtyard", Vector3(-22, 1.4, 19))
	b.fire("FirePlaza", Vector3(-18, 1.4, -20), true)
	b.fire("FireLotSouth", Vector3(8, 1.4, -49))
	b.fire("FireLotNorth", Vector3(-8, 1.4, -83))
	b.fire("FireBus", Vector3(-16, 2.8, -122))
	b.lamp("LampStart", Vector3(3, 0, 38))
	b.lamp("LampGatePlazaWest", Vector3(-4.5, 0, 1.5))
	b.lamp("LampGatePlazaEast", Vector3(4.5, 0, 1.5))
	b.lamp("LampPlaza", Vector3(7, 0, -29))
	b.lamp("LampGateLotWest", Vector3(-4.5, 0, -42.5))
	b.lamp("LampGateLotEast", Vector3(4.5, 0, -42.5))
	b.lamp("LampLotA", Vector3(25, 0, -58))
	b.lamp("LampLotB", Vector3(-25, 0, -74))
	b.lamp("LampLotC", Vector3(25, 0, -88))
	b.lamp("LampMainGate", Vector3(-6.5, 0, -100.8))
	b.emergency_light("EmergencyGateWest", Vector3(-4.5, 3.2, -129.6))
	b.emergency_light("EmergencyGateEast", Vector3(4.5, 3.2, -129.6))


func _phases(b: RefCounted) -> void:
	var search: Node3D = b.phase("search")
	b.checkpoint(search, Vector3(0, 0, 44))
	b.item(search, "RadioBody", "무전기 본체", Vector3(-33, 0, 34))
	b.item(search, "Battery", "배터리", Vector3(33, 0, 6.5))
	b.item(search, "Antenna", "안테나", Vector3(-33, 0, 5.5))
	b.spawns(search, &"", [
		Vector3(-34, 0, 46), Vector3(34, 0, 46), Vector3(-34, 0, 19), Vector3(34, 0, 19),
		Vector3(-34, 0, 2), Vector3(34, 0, 2), Vector3(-12, 0, 2), Vector3(12, 0, 2), Vector3(20, 0, 38), Vector3(-20, 0, 38),
	])

	var hold: Node3D = b.phase("hold")
	b.gate(hold, "GateToPlaza", -3, 3, 0)
	b.checkpoint(hold, Vector3(0, 0, -3))
	b.crate(hold, Vector3(5.5, 0, -6), "res://data/stages/supply_full.tres", true)
	b.spawns(hold, &"north", [Vector3(-33, 0, -42), Vector3(-20, 0, -42), Vector3(0, 0, -42), Vector3(20, 0, -42), Vector3(33, 0, -42)])
	b.spawns(hold, &"west", [Vector3(-33, 0, -34), Vector3(-33, 0, -22), Vector3(-33, 0, -10), Vector3(-33, 0, -2)])
	b.spawns(hold, &"east", [Vector3(33, 0, -34), Vector3(33, 0, -22), Vector3(33, 0, -10), Vector3(33, 0, -2)])

	var push: Node3D = b.phase("push")
	b.gate(push, "GateToLot", -3, 3, -44)
	b.checkpoint(push, Vector3(0, 0, -41))
	b.goal(push, Vector3(0, 0, -103.5))
	b.spawns(push, &"", [
		Vector3(-33, 0, -47), Vector3(33, 0, -47), Vector3(-33, 0, -62), Vector3(33, 0, -62), Vector3(-33, 0, -72),
		Vector3(33, 0, -78), Vector3(-33, 0, -86), Vector3(33, 0, -92), Vector3(-33, 0, -97), Vector3(0, 0, -97),
	])

	var extract: Node3D = b.phase("extract")
	b.checkpoint(extract, Vector3(0, 0, -103))
	b.goal(extract, Vector3(0, 0, -126))
	b.crate(extract, Vector3(7, 0, -103), "res://data/stages/supply_full.tres", false)
	b.spawns(extract, &"flank", [Vector3(-33, 0, -102), Vector3(33, 0, -102), Vector3(-33, 0, -128), Vector3(33, 0, -128), Vector3(-33, 0, -115), Vector3(33, 0, -115)])
	b.spawns(extract, &"rear", [Vector3(-25, 0, -93), Vector3(25, 0, -93), Vector3(0, 0, -92), Vector3(-33, 0, -80), Vector3(33, 0, -70)])


func _stage_data(b: RefCounted) -> StageData:
	var walker: PackedScene = load(WALKER)
	var runner: PackedScene = load(RUNNER)
	var signal_name: String = "시그널"

	var search := PhaseData.new()
	search.id = &"search"
	search.kind = PhaseData.Kind.SEARCH
	search.objective = "비상 무전기 부품을 찾아라"
	search.start_delay = 4.0
	search.loop_waves = true
	search.wave_set = b.save_resource(b.wave_set([
		[[walker, 3, 0.0, 5.0, &""]],
		[[walker, 4, 0.0, 4.0, &""]],
		[[walker, 3, 0.0, 4.0, &""], [runner, 1, 8.0, 1.0, &""]],
	], {"first_wave_delay": 12.0, "intermission": 14.0, "max_active_enemies": 6}), "res://data/stages/ch1_1_search_waves.tres")
	search.radio_on_start = [
		b.line(signal_name, "…에코. 이 주파수가 들린다면 움직여라. 설명할 시간이 없다."),
		b.line(signal_name, "단지 안에 비상 무전기 부품이 흩어져 있다. 본체, 배터리, 안테나. 셋 다 필요하다."),
		b.line(signal_name, "밖에 있는 사람들은… 더는 사람이 아니다. 머리를 노려라."),
	] as Array[RadioLine]
	search.radio_on_complete = [
		b.line(signal_name, "조립됐군. 이제 내 목소리가 또렷할 거다. 나를 시그널이라고 불러라."),
	] as Array[RadioLine]

	var hold := PhaseData.new()
	hold.id = &"hold"
	hold.kind = PhaseData.Kind.HOLD
	hold.objective = "광장에서 구조 신호를 송신하라"
	hold.start_delay = 18.0
	hold.wave_set = b.save_resource(b.wave_set([
		[[walker, 6, 0.0, 2.0, &"north"]],
		[[walker, 6, 0.0, 1.8, &"west"], [walker, 3, 5.0, 2.0, &"east"], [runner, 2, 10.0, 3.0, &"north"]],
		[[walker, 7, 0.0, 1.5, &"north"], [walker, 4, 3.0, 2.0, &"east"], [runner, 5, 7.0, 2.2, &"west"]],
		[[walker, 8, 0.0, 1.3, &"east"], [walker, 7, 0.0, 1.3, &"west"], [runner, 5, 6.0, 1.8, &"north"], [runner, 4, 14.0, 1.8, &""]],
		[[walker, 10, 0.0, 1.2, &"north"], [walker, 8, 4.0, 1.5, &""], [runner, 6, 6.0, 1.6, &"east"], [runner, 6, 10.0, 1.6, &"west"]],
	], {"first_wave_delay": 6.0, "intermission": 14.0, "max_active_enemies": 30}), "res://data/stages/ch1_1_hold_waves.tres")
	hold.radio_on_start = [
		b.line(signal_name, "북쪽 문을 열었다. 중앙 광장으로 가라. 거기가 송신이 가장 잘 잡힌다."),
		b.line(signal_name, "문 옆에 보급 상자가 있다. 챙겨라. 송신을 시작하면 소리를 듣고 몰려온다."),
	] as Array[RadioLine]
	hold.radio_on_complete = [
		b.line(signal_name, "송신 완료. 응답이 왔다 — 구조 차량이 정문으로 간다."),
	] as Array[RadioLine]

	var push := PhaseData.new()
	push.id = &"push"
	push.kind = PhaseData.Kind.PUSH
	push.objective = "주차장을 지나 정문으로 가라"
	push.start_delay = 8.0
	push.loop_waves = true
	push.wave_set = b.save_resource(b.wave_set([
		[[walker, 5, 0.0, 2.0, &""], [runner, 2, 4.0, 2.5, &""]],
		[[walker, 4, 0.0, 2.0, &""], [runner, 3, 2.0, 2.0, &""]],
	], {"first_wave_delay": 2.0, "intermission": 7.0, "max_active_enemies": 12}), "res://data/stages/ch1_1_push_waves.tres")
	push.radio_on_start = [
		b.line(signal_name, "주차장 쪽 문이 열렸다. 차 사이로 지나가야 한다. 멈추지 마라."),
	] as Array[RadioLine]
	push.radio_on_complete = [
		b.line(signal_name, "정문이다. 차량 도착까지 구십 초."),
	] as Array[RadioLine]

	var extract := PhaseData.new()
	extract.id = &"extract"
	extract.kind = PhaseData.Kind.EXTRACT
	extract.objective = "구조 차량이 올 때까지 버텨라"
	extract.start_delay = 6.0
	extract.duration = 90.0
	extract.loop_waves = true
	extract.wave_set = b.save_resource(b.wave_set([
		[[walker, 6, 0.0, 1.5, &"rear"], [runner, 3, 5.0, 2.0, &"flank"]],
		[[walker, 5, 0.0, 1.5, &"flank"], [runner, 4, 3.0, 1.8, &"rear"]],
		[[walker, 6, 0.0, 1.2, &""], [runner, 5, 2.0, 1.5, &""]],
	], {"first_wave_delay": 3.0, "intermission": 6.0, "max_active_enemies": 18}), "res://data/stages/ch1_1_extract_waves.tres")
	extract.radio_on_start = [
		b.line(signal_name, "사방에서 온다. 보급을 챙기고 정문 앞을 지켜라."),
	] as Array[RadioLine]
	extract.radio_on_event = [
		b.line(signal_name, "차량 도착. 지금이다, 에코 — 정문으로 뛰어라!"),
	] as Array[RadioLine]
	extract.radio_on_complete = [
		b.line(signal_name, "잘했다. 하지만 이건 시작일 뿐이다. 이 도시에서 무슨 일이 벌어졌는지, 곧 알게 될 거다."),
	] as Array[RadioLine]

	var stage := StageData.new()
	stage.id = "1-1"
	stage.chapter = 1
	stage.title = "첫 신호"
	stage.location = "노스게이트 · 리버사이드 아파트 단지"
	stage.briefing = "노스게이트 전역에서 원인 불명의 폭력 사태가 보고되고 있다. 통신망은 대부분 끊겼다.\n\n휴가 중이던 당신은 총성에 잠을 깼다. 단지는 이미 아수라장이고, 낡은 군용 주파수에서 누군가 당신의 호출부호를 부르고 있다.\n\n목소리를 따라 단지를 빠져나가라."
	stage.phases = [search, hold, push, extract] as Array[PhaseData]
	stage.scene_path = "res://scenes/stages/ch1_1/ch1_1.tscn"
	stage.clear_credits = 300
	stage.clear_parts = 3
	stage.parts_per_pickup = 1
	return stage
