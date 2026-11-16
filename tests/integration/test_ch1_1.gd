extends GutTest
## 1-1 그레이박스를 처음부터 끝까지: 브리핑 → 탐색 → 방어 → 돌파 → 탈출 → 결과.
## 시간(대기·웨이브 간격·버티는 시간)만 줄이고, 맵·국면 구성·규칙은 실제 그대로 쓴다.

const MAP_SCENE: PackedScene = preload("res://scenes/stages/ch1_1/ch1_1.tscn")

var stage: StageController
var player: PlayerController
var pool: EnemyPool
var director: WaveDirector


func before_each() -> void:
	stage = MAP_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	pool = stage.kit.pool
	director = stage.kit.director
	await wait_physics_frames(20)


func after_each() -> void:
	Radio.clear()
	for action: StringName in [&"interact", &"move_forward", &"ui_accept"]:
		Input.action_release(action)


func _anchor(id: String) -> PhaseAnchor:
	return stage.get_node("Phases/" + id)


## 구성은 그대로, 시간만 줄인 스테이지 데이터로 바꾼다.
func _use_fast_stage() -> void:
	var fast: StageData = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in fast.phases:
		phase.start_delay = 0.1
		if phase.duration > 0.0:
			phase.duration = 1.5
		var waves: WaveSetData = phase.wave_set.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		waves.first_wave_delay = 0.1
		waves.intermission = 0.1
		waves.spawn_retry_interval = 0.05
		for wave: WaveData in waves.waves:
			for entry: WaveEntry in wave.entries:
				entry.start_delay = 0.0
				entry.spawn_interval = 0.02
		phase.wave_set = waves
	stage.stage_data = fast


func _kill_all() -> int:
	var killed: int = 0
	for enemy: Node in pool.get_children():
		if (enemy as Enemy).is_alive():
			var info: DamageInfo = DamageInfo.new()
			info.amount = 9999.0
			info.zone = Hitbox.Zone.HEAD
			info.source = player
			(enemy as Enemy).health.apply_damage(info)
			killed += 1
	return killed


func _look_at(feet: Vector3, target: Vector3) -> void:
	var eye: Vector3 = feet + Vector3(0.0, player.movement.stand_height - player.movement.eye_offset, 0.0)
	var to_target: Vector3 = target - eye
	player.teleport(feet, atan2(-to_target.x, -to_target.z))
	player.look_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await wait_physics_frames(8)


func _wait_for_phase(index: int, kill: bool, seconds: float = 30.0) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if stage.phase_index >= index and stage.state == StageController.State.PLAYING:
			return
		if stage.state == StageController.State.COMPLETE:
			return
		if kill:
			_kill_all()
		await wait_physics_frames(6)


func test_stage_data_matches_plan() -> void:
	var data: StageData = stage.stage_data
	assert_eq(data.id, "1-1")
	assert_eq(data.title, "첫 신호")
	var kinds: Array[PhaseData.Kind] = []
	for phase: PhaseData in data.phases:
		kinds.append(phase.kind)
		assert_not_null(_anchor(String(phase.id)), "맵에 국면 노드가 있어야 한다: %s" % phase.id)
		assert_ne(phase.objective, "")
		assert_gt(phase.radio_on_start.size(), 0)
	assert_eq(kinds, [PhaseData.Kind.SEARCH, PhaseData.Kind.HOLD, PhaseData.Kind.PUSH, PhaseData.Kind.EXTRACT] as Array[PhaseData.Kind])
	assert_eq(_anchor("search").search_items.size(), 3)
	assert_eq(data.phases[1].wave_set.waves.size(), 5)
	assert_eq(data.phases[3].duration, 90.0)


func test_briefing_then_accept_starts_stage() -> void:
	var fresh: StageController = MAP_SCENE.instantiate()
	add_child_autofree(fresh)
	await wait_physics_frames(5)
	var briefing: BriefingScreen = fresh.kit.briefing
	assert_true(briefing.visible)
	assert_eq((briefing.get_node("%StageNumber") as Label).text, "1-1")
	assert_eq((briefing.get_node("%StageTitle") as Label).text, "첫 신호")
	assert_string_contains((briefing.get_node("%ObjectiveList") as Label).text, "04   구조 차량이 올 때까지 버텨라")
	assert_eq(fresh.state, StageController.State.BRIEFING)
	assert_true((fresh.get_node("Player") as PlayerController).input_locked)
	var accept: InputEventAction = InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	Input.parse_input_event(accept)
	await wait_physics_frames(5)
	assert_false(briefing.visible)
	assert_eq(fresh.phase_index, 0)
	assert_false((fresh.get_node("Player") as PlayerController).input_locked)


func test_every_spawn_point_can_reach_its_checkpoint() -> void:
	# 내비메시가 구역 안에서 끊기지 않았는지: 모든 생성 지점 → 그 국면의 체크포인트까지 경로가 닿아야 한다.
	var map: RID = stage.get_world_3d().navigation_map
	for phase: PhaseData in stage.stage_data.phases:
		var anchor: PhaseAnchor = _anchor(String(phase.id))
		assert_gt(anchor.spawn_points.size(), 0)
		for point: SpawnPoint in anchor.spawn_points:
			var path: PackedVector3Array = NavigationServer3D.map_get_path(
					map, point.global_position, anchor.checkpoint_position(), true)
			assert_gt(path.size(), 1, "%s/%s 경로 없음" % [phase.id, point.name])
			if path.size() > 1:
				assert_lt(path[path.size() - 1].distance_to(anchor.checkpoint_position()), 1.5,
						"%s/%s 가 체크포인트에 닿지 못함" % [phase.id, point.name])


func test_gate_blocks_until_its_phase_starts() -> void:
	_use_fast_stage()
	stage.begin_stage()
	var gate: PhaseGate = _anchor("hold").gates[0]
	assert_false(gate.is_open)
	player.teleport(Vector3(0.0, 0.05, 3.0), 0.0)
	Input.action_press(&"move_forward")
	await wait_seconds(1.5)
	Input.action_release(&"move_forward")
	assert_gt(player.global_position.z, 0.5, "닫힌 문은 지나갈 수 없다")
	for item: SearchItem in _anchor("search").search_items:
		item.interact(player)
	await wait_physics_frames(5)
	assert_true(gate.is_open, "탐색을 끝내면 광장 문이 열린다")
	player.teleport(Vector3(0.0, 0.05, 3.0), 0.0)
	Input.action_press(&"move_forward")
	await wait_seconds(1.5)
	assert_lt(player.global_position.z, -0.5, "열린 문은 지나간다")


func test_full_playthrough() -> void:
	watch_signals(EventBus)
	_use_fast_stage()
	stage.begin_stage()
	await _wait_for_phase(0, false)
	var hud: Hud = stage.kit.hud

	# --- 탐색: 첫 부품은 실제로 바라보고 F, 나머지는 직접 회수 ---
	assert_eq(stage.current_phase().kind, PhaseData.Kind.SEARCH)
	assert_almost_eq(player.global_position.z, 44.0, 0.5, "시작 방에서 출발")
	assert_true(Radio.is_speaking(), "시작 무전")
	await wait_seconds(0.5)
	assert_true((hud.get_node("%Subtitle") as Control).visible)
	assert_eq((hud.get_node("%Speaker") as Label).text, "시그널")
	assert_eq((hud.get_node("%Objective") as Label).text, "비상 무전기 부품을 찾아라")
	assert_eq((hud.get_node("%ObjectiveDetail") as Label).text, "0 / 3")
	assert_signal_emitted(EventBus, "objective_marker_changed")
	var items: Array[SearchItem] = _anchor("search").search_items
	await _look_at(items[0].global_position + Vector3(1.6, -0.75, 0.0), items[0].global_position + Vector3(0.0, 0.15, 0.0))
	assert_eq((hud.get_node("%InteractPrompt") as Label).text, "F  회수")
	Input.action_press(&"interact")
	await wait_physics_frames(3)
	Input.action_release(&"interact")
	assert_true(items[0].collected)
	await wait_seconds(0.3)
	assert_eq((hud.get_node("%ObjectiveDetail") as Label).text, "1 / 3")
	items[1].interact(player)
	items[2].interact(player)

	# --- 방어: 5웨이브 ---
	await _wait_for_phase(1, false)
	assert_eq(stage.current_phase().kind, PhaseData.Kind.HOLD)
	assert_true(_anchor("hold").gates[0].is_open)
	player.teleport(_anchor("hold").checkpoint_position(), 0.0)
	await _wait_for_phase(2, true)
	assert_signal_emit_count(EventBus, "wave_cleared", 5)

	# --- 돌파 ---
	assert_eq(stage.current_phase().kind, PhaseData.Kind.PUSH)
	assert_true(_anchor("push").gates[0].is_open)
	await wait_seconds(0.4)
	assert_string_starts_with((hud.get_node("%ObjectiveDetail") as Label).text, "목표까지 ")
	assert_true(_anchor("push").goal_zone.active)
	player.teleport(_anchor("push").goal_zone.global_position + Vector3(0.0, 0.05, 0.0), 0.0)

	# --- 탈출: 버틴 뒤 탈출 지점으로 ---
	await _wait_for_phase(3, true)
	assert_eq(stage.current_phase().kind, PhaseData.Kind.EXTRACT)
	var extract_zone: GoalZone = _anchor("extract").goal_zone
	assert_false(extract_zone.active, "시간이 다 되기 전에는 탈출 지점이 닫혀 있다")
	player.teleport(extract_zone.global_position + Vector3(0.0, 0.05, 0.0), 0.0)
	await wait_seconds(0.5)
	assert_eq(stage.state, StageController.State.PLAYING, "미리 가 있어도 시간은 버텨야 한다")
	assert_string_starts_with((hud.get_node("%ObjectiveDetail") as Label).text, "도착까지 0:0")
	await _wait_for_phase(4, true, 10.0)

	# --- 결과 ---
	assert_eq(stage.state, StageController.State.COMPLETE)
	assert_signal_emit_count(EventBus, "phase_started", 4)
	assert_signal_emit_count(EventBus, "phase_completed", 4)
	assert_signal_emitted(EventBus, "stage_completed")
	var result: ResultScreen = stage.kit.result
	assert_true(result.visible)
	assert_eq((result.get_node("%ResultTitle") as Label).text, "임무 완료")
	assert_string_contains((result.get_node("%ResultSubtitle") as Label).text, "1-1")
	assert_gt(stage.stats.kills, 30)
	assert_eq(stage.stats.kills, stage.stats.headshot_kills)
	assert_gt(stage.stats.time, 1.0)
	assert_eq(stage.stats.deaths, 0)
	assert_false(director.is_running())


func test_checkpoint_keeps_earlier_progress() -> void:
	_use_fast_stage()
	stage.begin_stage()
	await _wait_for_phase(0, false)
	for item: SearchItem in _anchor("search").search_items:
		item.interact(player)
	await _wait_for_phase(1, false)
	var reserve: int = player.current_weapon().reserve_ammo
	player.current_weapon().reserve_ammo = 5
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	player.take_damage(info)
	await wait_physics_frames(3)
	assert_eq(stage.state, StageController.State.FAILED)
	stage.restore_checkpoint()
	await wait_physics_frames(3)
	assert_eq(stage.phase_index, 1, "방어 국면부터 다시")
	assert_lt(player.global_position.distance_to(_anchor("hold").checkpoint_position()), 0.5)
	assert_eq(player.current_weapon().reserve_ammo, reserve)
	assert_true(_anchor("hold").gates[0].is_open)
	for item: SearchItem in _anchor("search").search_items:
		assert_true(item.collected, "이전 국면의 진행은 유지된다")
	assert_true((_anchor("hold").get_node("SupplyCrate") as SupplyCrate).is_open)


func test_result_screen_accept_restores_after_failure() -> void:
	_use_fast_stage()
	stage.begin_stage()
	await _wait_for_phase(0, false)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	player.take_damage(info)
	await wait_physics_frames(3)
	var result: ResultScreen = stage.kit.result
	assert_true(result.visible)
	assert_eq((result.get_node("%ResultHint") as Label).text, "Enter  체크포인트에서 다시 시작")
	result.input_delay = 0.0
	var accept: InputEventAction = InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	Input.parse_input_event(accept)
	await wait_physics_frames(5)
	assert_false(result.visible)
	assert_true(player.health.is_alive())
	assert_ne(stage.state, StageController.State.FAILED)
