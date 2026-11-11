extends GutTest
## 1-1에 없는 두 국면(호위 · 잠입)을 훈련장 맵에서 검증한다.

const MAP_SCENE: PackedScene = preload("res://scenes/stages/phase_sandbox/phase_sandbox.tscn")
const RUNNER: PackedScene = preload("res://scenes/enemies/infected/runner.tscn")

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
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in stage.stage_data.phases:
		phase.start_delay = 0.1
	await wait_physics_frames(20)


func after_each() -> void:
	Radio.clear()
	Input.action_release(&"fire")


func _anchor(id: String) -> PhaseAnchor:
	return stage.get_node("Phases/" + id)


func _begin(phase: int, with_waves: bool) -> void:
	if not with_waves:
		for data: PhaseData in stage.stage_data.phases:
			data.wave_set = null
	stage.begin_stage(phase)
	await wait_seconds(0.3)


func _sentries() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for node: Node in pool.get_children():
		if (node as Enemy).state != Enemy.State.INACTIVE:
			list.append(node)
	return list


# ---------- 호위 ----------

func test_escort_moves_only_with_player_nearby() -> void:
	await _begin(0, false)
	var escort: EscortUnit = _anchor("escort").escort
	assert_eq(stage.current_phase().kind, PhaseData.Kind.ESCORT)
	await wait_seconds(1.0)
	var near_progress: float = escort.progress
	assert_gt(near_progress, 1.0, "플레이어가 곁에 있으면 걷는다")
	player.teleport(Vector3(17.0, 0.05, 27.0))
	await wait_physics_frames(3)
	var paused_at: float = escort.progress
	await wait_seconds(0.8)
	assert_almost_eq(escort.progress, paused_at, 0.01, "멀어지면 멈춘다")
	assert_string_starts_with((stage.kit.hud.get_node("%ObjectiveDetail") as Label).text, "진행 ")


func test_escort_stops_when_enemy_is_close() -> void:
	await _begin(0, false)
	var escort: EscortUnit = _anchor("escort").escort
	var enemy: Enemy = pool.spawn(RUNNER, escort.global_position + Vector3(2.0, 0.1, 0.0), player)
	enemy.data = enemy.data.duplicate()
	enemy.data.move_speed = 0.0
	await wait_physics_frames(3)
	var paused_at: float = escort.progress
	await wait_seconds(0.6)
	assert_almost_eq(escort.progress, paused_at, 0.01, "적이 가까우면 멈춘다")


func test_escort_arrival_completes_phase() -> void:
	watch_signals(EventBus)
	await _begin(0, false)
	var escort: EscortUnit = _anchor("escort").escort
	escort.data = escort.data.duplicate()
	escort.data.move_speed = 40.0
	escort.data.follow_radius = 100.0
	await wait_seconds(1.5)
	assert_true(escort.has_arrived())
	assert_signal_emit_count(EventBus, "phase_completed", 1)
	assert_eq(stage.phase_index, 1, "다음 국면(잠입)으로")
	assert_true(_anchor("stealth").gates[0].is_open)


func test_enemies_can_target_and_kill_escort_then_checkpoint_resets() -> void:
	stage.stage_data.phases[0].escort_target_ratio = 1.0
	var waves: WaveSetData = stage.stage_data.phases[0].wave_set.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	waves.first_wave_delay = 0.1
	stage.stage_data.phases[0].wave_set = waves
	await _begin(0, true)
	var escort: EscortUnit = _anchor("escort").escort
	await wait_seconds(0.5)
	assert_gt(director.alive_count(), 0)
	for enemy: Enemy in _sentries():
		assert_same(enemy.target, escort, "비율 1.0 이면 모두 호위 대상을 노린다")
	# 바로 옆에 붙은 러너가 실제로 때리는지
	var attacker: Enemy = pool.spawn(RUNNER, escort.global_position + Vector3(1.2, 0.1, 0.0), escort)
	await wait_seconds(1.2)
	assert_lt(escort.health.current_health, escort.data.max_health, "공격을 받는다")
	assert_true(attacker.is_alive())
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	escort.take_damage(info)
	await wait_physics_frames(3)
	assert_eq(stage.state, StageController.State.FAILED)
	assert_eq((stage.kit.result.get_node("%ResultTitle") as Label).text, "생존자 사망")
	stage.restore_checkpoint()
	await wait_physics_frames(3)
	assert_true(escort.is_alive())
	assert_eq(escort.health.current_health, escort.data.max_health)
	assert_eq(escort.progress, 0.0)
	assert_eq(_sentries().size(), 0)


# ---------- 잠입 ----------

func test_sentries_wait_idle_and_do_not_see_checkpoint() -> void:
	await _begin(1, true)
	assert_eq(stage.current_phase().kind, PhaseData.Kind.STEALTH)
	var sentries: Array[Enemy] = _sentries()
	assert_eq(sentries.size(), 4)
	await wait_seconds(1.5)
	for sentry: Enemy in sentries:
		assert_eq(sentry.state, Enemy.State.IDLE)
		assert_eq(Vector2(sentry.velocity.x, sentry.velocity.z).length(), 0.0)
	assert_false((stage.runner as PhaseStealth).detected)
	assert_false(director.is_running(), "들키기 전에는 증원이 없다")
	assert_string_starts_with((stage.kit.hud.get_node("%ObjectiveDetail") as Label).text, "발각되지 않음")


func test_being_seen_alerts_everyone_and_calls_reinforcements() -> void:
	watch_signals(EventBus)
	await _begin(1, true)
	var sentries: Array[Enemy] = _sentries()
	# 첫 보초(서쪽을 본다)의 정면 6m 앞에 선다.
	player.teleport(sentries[0].global_position + Vector3(-6.0, 0.0, 0.0))
	await wait_seconds(0.4)
	assert_gt(sentries[0].detection, 0.0, "경계가 차오른다")
	await wait_seconds(2.0)
	assert_signal_emitted(EventBus, "enemy_alerted")
	assert_true((stage.runner as PhaseStealth).detected)
	for sentry: Enemy in sentries:
		assert_ne(sentry.state, Enemy.State.IDLE, "모든 보초가 달려든다")
	assert_true(director.is_running(), "증원 웨이브 시작")
	assert_eq(stage.state, StageController.State.PLAYING, "들켜도 실패는 아니다")
	await wait_seconds(0.3)
	assert_eq((stage.kit.hud.get_node("%ObjectiveDetail") as Label).text, "발각됨  ·  증원 접근 중")


func test_crouching_shortens_sight_and_back_is_blind() -> void:
	await _begin(1, false)
	var sentry: Enemy = _sentries()[0]
	var front: Vector3 = sentry.global_position + Vector3(-10.0, 0.0, 0.0)
	player.teleport(front)
	player.is_crouching = false
	assert_true(sentry._can_see_target(), "서 있으면 10m 에서 보인다")
	player.is_crouching = true
	assert_false(sentry._can_see_target(), "앉으면 시야 거리가 줄어든다")
	player.is_crouching = false
	player.teleport(sentry.global_position + Vector3(4.0, 0.0, 0.0))
	assert_false(sentry._can_see_target(), "등 뒤는 보지 못한다")


func test_gunshot_alerts_sentries() -> void:
	await _begin(1, false)
	var sentries: Array[Enemy] = _sentries()
	Input.action_press(&"fire")
	await wait_physics_frames(4)
	Input.action_release(&"fire")
	assert_true((stage.runner as PhaseStealth).detected, "총성을 듣는다")
	assert_ne(sentries[0].state, Enemy.State.IDLE)


func test_reaching_goal_unseen_completes_stage() -> void:
	watch_signals(EventBus)
	await _begin(1, true)
	player.teleport(_anchor("stealth").goal_zone.global_position + Vector3(0.0, 0.05, 0.0))
	await wait_seconds(0.4)
	assert_eq(stage.state, StageController.State.COMPLETE)
	assert_signal_not_emitted(EventBus, "enemy_alerted")
	assert_true(stage.kit.result.visible)
