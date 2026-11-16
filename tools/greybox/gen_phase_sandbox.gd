extends SceneTree
## 호위·잠입 국면 시험용 맵 생성: godot --headless --path . -s tools/greybox/gen_phase_sandbox.gd
## 1-1에는 없는 두 국면(호위 → 잠입)을 짧게 이어 붙인 훈련장.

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
	var walker: PackedScene = load(WALKER)
	var runner: PackedScene = load(RUNNER)
	b.begin()
	b.floor_slab(-21, 21, -61, 31)
	b.rect("WallWest", -21, -20, -61, 31, 5, b.wall())
	b.rect("WallEast", 20, 21, -61, 31, 5, b.wall())
	b.rect("WallSouth", -20, 20, 30, 31, 5, b.wall())
	b.rect("WallNorth", -20, 20, -61, -60, 5, b.wall())
	# 호위 구역 (z 30 ~ -5)
	b.rect("EscortBlockWest", -14, -6, 8, 18, 4, b.block())
	b.rect("EscortBlockEast", 6, 14, 2, 12, 4, b.block())
	b.wall_with_gap("Divider", -20, 20, -6, -3, 3, 5)
	# 잠입 구역 (z -6 ~ -60): 낮은 엄폐물과 시야를 끊는 벽
	b.rect("CoverA", -12, -4, -16, -15.4, 1.2, b.prop())
	b.rect("CoverB", 2, 12, -24, -23.4, 2.6, b.wall())
	b.rect("CoverC", -14, -2, -34, -33.4, 2.6, b.wall())
	b.rect("CoverD", 4, 14, -44, -43.4, 1.2, b.prop())
	b.rect("CoverE", -9, -8.4, -30, -20, 2.6, b.wall())
	b.bake(root)

	var escort := PhaseData.new()
	escort.id = &"escort"
	escort.kind = PhaseData.Kind.ESCORT
	escort.objective = "생존자를 문까지 호위하라"
	escort.start_delay = 2.0
	escort.loop_waves = true
	escort.escort_target_ratio = 0.5
	escort.wave_set = b.save_resource(b.wave_set([
		[[walker, 4, 0.0, 3.0, &""], [runner, 1, 6.0, 1.0, &""]],
	], {"first_wave_delay": 4.0, "intermission": 8.0, "max_active_enemies": 6, "min_spawn_distance": 10.0}),
		"res://data/stages/phase_sandbox_escort_waves.tres")
	escort.radio_on_start = [b.line("시그널", "생존자는 네가 곁에 있고 주변이 조용할 때만 움직인다. 앞길을 정리해라.")] as Array[RadioLine]

	var stealth := PhaseData.new()
	stealth.id = &"stealth"
	stealth.kind = PhaseData.Kind.STEALTH
	stealth.objective = "들키지 않고 북쪽 끝까지 가라"
	stealth.start_delay = 3.0
	stealth.wave_set = b.save_resource(b.wave_set([
		[[runner, 4, 0.0, 1.5, &""], [walker, 4, 2.0, 2.0, &""]],
	], {"first_wave_delay": 2.0, "intermission": 8.0, "max_active_enemies": 10, "min_spawn_distance": 10.0}),
		"res://data/stages/phase_sandbox_stealth_waves.tres")
	stealth.radio_on_start = [b.line("시그널", "앞쪽 놈들은 아직 널 못 봤다. 앉아서, 등 뒤로 돌아가라. 총을 쏘면 전부 듣는다.")] as Array[RadioLine]
	stealth.radio_on_event = [b.line("시그널", "들켰다. 증원이 온다 — 뚫고 나가라.")] as Array[RadioLine]

	var stage := StageData.new()
	stage.id = "T-1"
	stage.chapter = 0
	stage.title = "호위 · 잠입 훈련"
	stage.location = "그레이박스 훈련장"
	stage.briefing = "1-1에는 나오지 않는 두 국면을 시험한다.\n\n호위: 생존자가 문에 닿을 때까지 지킨다. 생존자가 죽으면 국면을 다시 한다.\n잠입: 보초의 시야(정면 100도, 14m)를 피해 북쪽 끝까지 간다. 들키면 증원이 오지만 실패는 아니다."
	stage.phases = [escort, stealth] as Array[PhaseData]
	var stage_res: Resource = b.save_resource(stage, "res://data/stages/phase_sandbox.tres")

	b.make_root("PhaseSandbox", stage_res)
	var e: Node3D = b.phase("escort")
	b.checkpoint(e, Vector3(2, 0, 26))
	b.escort(e, [Vector3(0, 0, 24), Vector3(0, 0, 20), Vector3(-2, 0, 6), Vector3(0, 0, -2), Vector3(0, 0, -5)])
	b.spawns(e, &"", [Vector3(-18, 0, 28), Vector3(18, 0, 28), Vector3(-18, 0, 4), Vector3(18, 0, 16), Vector3(-17, 0, -3), Vector3(17, 0, -3)])

	var s: Node3D = b.phase("stealth")
	b.gate(s, "GateToStealth", -3, 3, -6)
	b.checkpoint(s, Vector3(0, 0, -8))
	# yaw: 0 = 북(-Z), 90 = 서(-X), 180 = 남(+Z), -90 = 동(+X)
	b.sentry(s, Vector3(6, 0, -20), 90, WALKER)
	b.sentry(s, Vector3(-6, 0, -29), -90, WALKER)
	b.sentry(s, Vector3(8, 0, -38), 180, WALKER)
	b.sentry(s, Vector3(6, 0, -50), 90, RUNNER)
	b.goal(s, Vector3(0, 0, -56))
	b.spawns(s, &"", [Vector3(-18, 0, -8), Vector3(18, 0, -8), Vector3(-18, 0, -58), Vector3(18, 0, -58), Vector3(-18, 0, -32), Vector3(18, 0, -32)])
	b.add_player_and_kit(Vector3(2, 0, 26))
	b.save("res://scenes/stages/phase_sandbox/phase_sandbox.tscn")
