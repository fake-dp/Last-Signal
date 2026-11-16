extends GutTest
## 최종 스테이지 3-F: 실험체 알파 → 크로우의 방호 캡슐 해제 → 암살 → 송신 → 엔딩.

const FINALE: PackedScene = preload("res://scenes/stages/ch3_f/ch3_f.tscn")
const ENDING: PackedScene = preload("res://scenes/ui/ending.tscn")

var stage: StageController
var player: PlayerController
var alpha: Alpha
var crow: Crow


func before_each() -> void:
	stage = FINALE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in stage.stage_data.phases:
		phase.start_delay = 0.1
		phase.wave_set = null
	stage.stage_data.phases[3].duration = 0.6
	await wait_physics_frames(20)
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)
	player.vitals.restore(0, 0.0)


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


## 보스전(세 번째 국면)부터 시작한다.
func _start_boss_fight() -> void:
	stage.begin_stage(2)
	await wait_seconds(0.4)
	alpha = (stage.runner as PhaseBoss).boss as Alpha
	alpha.data = alpha.data.duplicate()
	for node: Node in stage.kit.pool.get_children():
		if node is Crow:
			crow = node


func _hit(enemy: Enemy, part: String, amount: float) -> float:
	var before: float = enemy.health.current_health
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	info.source = player
	(enemy.get_node("Visual/%sHitbox" % part) as Hitbox).apply_hit(info)
	return before - enemy.health.current_health


func _kill(enemy: Enemy) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = 999999.0
	info.source = player
	enemy.health.apply_damage(info)


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await wait_physics_frames(3)
	return condition.call()


func test_finale_layout() -> void:
	var data: StageData = PlayerProfile.CATALOG.stage("3-F")
	assert_true(data.is_finale)
	assert_eq(data.unlocks_chapter, 0)
	assert_eq(data.phases.size(), 4)
	assert_eq(data.phases[3].kind, PhaseData.Kind.EXTRACT)
	assert_null((stage.get_node("Phases/transmit") as PhaseAnchor).goal_zone, "송신은 그 자리에서 버티면 끝난다")
	for other: StageData in PlayerProfile.CATALOG.stages:
		if other.id != "3-F":
			assert_false(other.is_finale, other.id)


func test_alpha_appears_with_crow_sealed_in_the_capsule() -> void:
	await _start_boss_fight()
	assert_not_null(alpha)
	assert_not_null(crow)
	assert_eq((stage.kit.hud.get_node("%BossName") as Label).text, "실험체 알파")
	assert_true(crow.is_protected)
	assert_true((crow.get_node("Visual/ArmorShield") as Node3D).visible)
	var origin: Vector3 = crow.global_position
	assert_eq(_hit(crow, "Head", 500.0), 0.0, "캡슐이 있는 동안은 어디를 맞아도 피해가 없다")
	assert_eq(_hit(crow, "ArmorShield", 500.0), 0.0)
	AreaDamage.explode(crow, crow.global_position + Vector3(1.0, 0.5, 1.0), 6.0, 500.0, 500.0, player, true)
	assert_eq(crow.health.current_health, crow.health.max_health, "폭발도 통하지 않는다")
	crow.alert()
	await wait_seconds(1.0)
	assert_lt(crow.global_position.distance_to(origin), 0.3, "캡슐 안에서는 움직이지 않는다")
	assert_true(stage.runner is PhaseBoss)
	assert_false(stage.runner.completed)


func test_alpha_armor_and_weak_points() -> void:
	await _start_boss_fight()
	assert_almost_eq(_hit(alpha, "Torso", 100.0), 25.0, 0.01, "몸통은 거의 안 박힌다")
	assert_almost_eq(_hit(alpha, "Head", 100.0), 60.0, 0.01)
	assert_almost_eq(_hit(alpha, "TumorShoulderLeft", 100.0), 120.0, 0.01, "어깨의 산성 주머니는 약점")
	assert_almost_eq(_hit(alpha, "TumorBack", 100.0), 150.0, 0.01, "등의 주머니가 가장 큰 약점")


func test_alpha_spits_acid_while_walking() -> void:
	await _start_boss_fight()
	player.teleport(Vector3(0.0, 0.05, -104.0))
	alpha._spit_cooldown = 0.2
	var sac: Node3D = alpha.get_node("Visual/TumorBack")
	var swelled: bool = await _wait_until(func() -> bool: return alpha.is_spitting and sac.scale.x > 1.1, 3.0)
	assert_true(swelled, "뱉기 전에 주머니가 부푼다")
	assert_eq(alpha.state, Enemy.State.CHASE, "걸음을 멈추지 않는다")
	var hurt: bool = await _wait_until(func() -> bool: return player.health.current_health < player.health.max_health, 5.0)
	assert_true(hurt, "산성이 떨어진다")


func test_alpha_charges_and_enrages_like_the_brute() -> void:
	watch_signals(EventBus)
	await _start_boss_fight()
	var info: DamageInfo = DamageInfo.new()
	info.amount = alpha.health.max_health * 0.4
	alpha.health.apply_damage(info)
	assert_eq(alpha.phase, 1)
	assert_signal_emitted_with_parameters(EventBus, "boss_phase_changed", [1])
	player.teleport(Vector3(0.0, 0.05, -104.0))
	alpha._charge_cooldown = 0.1
	var charging: bool = await _wait_until(func() -> bool: return alpha.special == Brute.Special.CHARGING, 5.0)
	assert_true(charging, "2단계부터 돌진한다")
	info = DamageInfo.new()
	info.amount = alpha.health.max_health * 0.3
	alpha.health.apply_damage(info)
	assert_eq(alpha.phase, 2)
	assert_gt(alpha._move_speed(), alpha.data.move_speed, "3단계는 광폭화")


func test_killing_alpha_opens_the_capsule_and_killing_crow_ends_the_fight() -> void:
	watch_signals(EventBus)
	await _start_boss_fight()
	_kill(alpha)
	await wait_physics_frames(3)
	assert_signal_not_emitted(EventBus, "boss_defeated", "알파가 죽어도 보스전은 끝나지 않는다")
	assert_true(stage.runner is PhaseBoss)
	assert_false(crow.is_protected, "캡슐이 풀린다")
	assert_false((crow.get_node("Visual/ArmorShield") as Node3D).visible)
	assert_eq((stage.kit.hud.get_node("%BossName") as Label).text, "크로우", "체력 막대가 크로우로 바뀐다")
	var origin: Vector3 = crow.global_position
	var moved: bool = await _wait_until(func() -> bool: return crow.global_position.distance_to(origin) > 1.0, 6.0)
	assert_true(moved, "캡슐에서 나와 움직인다")
	assert_gt(_hit(crow, "Torso", 50.0), 0.0, "이제 피해가 들어간다")
	_kill(crow)
	await wait_seconds(0.5)
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_eq(stage.phase_index, 3, "송신 국면으로 넘어간다")


func test_crow_shoots_back_once_exposed() -> void:
	await _start_boss_fight()
	player.teleport(Vector3(0.0, 0.05, -132.0))
	_kill(alpha)
	var hurt: bool = await _wait_until(func() -> bool: return player.health.current_health < player.health.max_health, 20.0)
	assert_true(hurt, "권총으로 저항한다")


func test_retry_seals_the_capsule_again() -> void:
	await _start_boss_fight()
	_kill(alpha)
	await wait_physics_frames(3)
	assert_false(crow.is_protected)
	stage.restore_checkpoint()
	await wait_seconds(StageController.RETRY_DELAY + 0.5)
	alpha = (stage.runner as PhaseBoss).boss as Alpha
	assert_true(alpha.is_alive())
	assert_eq(alpha.health.current_health, alpha.health.max_health)
	var sealed: Crow = null
	for node: Node in stage.kit.pool.get_children():
		if node is Crow and (node as Crow).is_alive():
			sealed = node
	assert_not_null(sealed)
	assert_true(sealed.is_protected, "다시 시작하면 캡슐이 닫혀 있다")
	assert_true(sealed.health.invulnerable)


func test_transmission_completes_the_game() -> void:
	await _start_boss_fight()
	_kill(alpha)
	await wait_physics_frames(3)
	_kill(crow)
	var done: bool = await _wait_until(func() -> bool: return stage.state == StageController.State.COMPLETE, 6.0)
	assert_true(done, "전송이 끝나면 클리어")
	assert_true(PlayerProfile.is_stage_cleared("3-F"))
	assert_gte(stage.stats.credits, 2500 + 600 + 400, "알파·크로우 처치 보상 포함")
	assert_true(stage.kit.result.visible)


func test_ending_pages_then_title_then_back_to_armory() -> void:
	var ending: EndingScreen = ENDING.instantiate()
	ending.data = ending.data.duplicate()
	ending.data.input_delay = 0.0
	ending.data.fade_time = 0.05
	add_child_autofree(ending)
	watch_signals(ending)
	await wait_physics_frames(3)
	var pages: int = ending.data.pages.size()
	assert_gte(pages, 3)
	assert_eq(ending.page, 0)
	var body: Label = ending._body
	assert_eq(body.text, ending.data.pages[0])
	assert_true(ending.data.pages[1].contains("서윤"), "시그널이 이름을 밝힌다")
	for i: int in pages:
		assert_false(ending.is_last_page())
		var press: InputEventAction = InputEventAction.new()
		press.action = &"ui_accept"
		press.pressed = true
		Input.parse_input_event(press)
		await wait_physics_frames(3)
		var release: InputEventAction = InputEventAction.new()
		release.action = &"ui_accept"
		release.pressed = false
		Input.parse_input_event(release)
		await wait_physics_frames(2)
	assert_true(ending.is_last_page())
	assert_eq(ending._title.text, "LAST SIGNAL")
	assert_true(ending._title.visible)
	assert_false(body.visible)
	assert_ne(ending._credits.text, "")
	assert_signal_not_emitted(ending, "finished")
	ending.advance()
	assert_signal_emitted(ending, "finished", "마지막 장에서 넘기면 끝난다")
