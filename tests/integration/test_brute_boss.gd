extends GutTest
## 보스 "브루트": 약점·단계·휘두른 뒤 빈틈·돌진·기절·광폭화·보스 체력 표시.

const BOSS_SCENE: PackedScene = preload("res://scenes/stages/ch1_b/ch1_b.tscn")

var stage: StageController
var player: PlayerController
var boss: Brute


func before_each() -> void:
	stage = BOSS_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	stage.stage_data.phases[0].start_delay = 0.1
	stage.stage_data.phases[0].wave_set = null
	await wait_physics_frames(20)
	stage.begin_stage()
	await wait_seconds(0.4)
	boss = (stage.runner as PhaseBoss).boss as Brute
	boss.data = boss.data.duplicate()


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


func _hurt_to(ratio: float) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = boss.health.current_health - boss.health.max_health * ratio
	boss.health.apply_damage(info)


func _freeze_player_damage() -> void:
	# 보스의 공격으로 죽지 않게 체력을 크게 잡아 둔다.
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)


func test_boss_appears_with_health_bar() -> void:
	assert_not_null(boss)
	assert_eq(stage.current_phase().kind, PhaseData.Kind.BOSS)
	assert_true(boss.is_alive())
	var hud: Hud = stage.kit.hud
	assert_true((hud.get_node("%BossPanel") as Control).visible)
	assert_eq((hud.get_node("%BossName") as Label).text, "브루트")
	assert_eq((hud.get_node("%BossBar") as ProgressBar).value, boss.health.max_health)
	await wait_seconds(0.4)
	assert_eq((hud.get_node("%ObjectiveDetail") as Label).text, "브루트  체력 100%")


func test_front_is_armoured_and_back_tumor_is_the_weak_point() -> void:
	var torso: Hitbox = boss.get_node("Visual/TorsoHitbox")
	var tumor: Hitbox = boss.get_node("Visual/TumorHitbox")
	var before: float = boss.health.current_health
	var front_hit: DamageInfo = DamageInfo.new()
	front_hit.amount = 100.0
	torso.apply_hit(front_hit)
	assert_almost_eq(before - boss.health.current_health, 20.0, 0.01, "정면은 20%만 들어간다")
	before = boss.health.current_health
	var weak_hit: DamageInfo = DamageInfo.new()
	weak_hit.amount = 100.0
	tumor.apply_hit(weak_hit)
	assert_almost_eq(before - boss.health.current_health, 150.0, 0.01, "종양은 1.5배")
	assert_eq(tumor.zone, Hitbox.Zone.HEAD, "무기의 머리 배수도 적용된다")
	assert_gt(tumor.position.z, 0.0, "종양은 등 쪽(+Z)에 있다")
	assert_eq(boss.state != Enemy.State.STAGGER, true, "보스는 휘청이지 않는다")


func test_phases_change_with_health() -> void:
	watch_signals(EventBus)
	assert_eq(boss.phase, 0)
	_hurt_to(0.6)
	assert_eq(boss.phase, 1)
	assert_signal_emitted_with_parameters(EventBus, "boss_phase_changed", [1])
	assert_true(Radio.is_speaking(), "단계가 바뀌면 무전으로 알려준다")
	var normal_speed: float = boss._move_speed()
	_hurt_to(0.3)
	assert_eq(boss.phase, 2)
	assert_almost_eq(boss._move_speed(), normal_speed * boss.boss_data().enrage_speed_multiplier, 0.001, "광폭화: 빨라진다")
	assert_almost_eq((stage.kit.hud.get_node("%BossBar") as ProgressBar).value, boss.health.max_health * 0.3, 1.0)


func test_smash_hurts_then_leaves_back_exposed() -> void:
	watch_signals(EventBus)
	_freeze_player_damage()
	boss.global_position = Vector3(6.0, 0.1, -20.0)
	player.teleport(Vector3(6.0, 0.05, -17.0))
	var waited: float = 0.0
	while not boss.is_exposed() and waited < 4.0:
		await wait_physics_frames(3)
		waited += 0.05
	assert_true(boss.is_exposed(), "휘두른 뒤 빈틈이 생긴다")
	assert_signal_emitted(EventBus, "player_damaged")
	assert_almost_eq(player.health.max_health - player.health.current_health, 0.0, 0.01, "첫 타격은 방탄판이 받는다")
	assert_lt(player.vitals.top_plate_health, player.stats.armor_plate_health)
	assert_eq(Vector2(boss.velocity.x, boss.velocity.z).length(), 0.0, "빈틈 동안 멈춰 있다")
	await wait_seconds(boss.boss_data().exposed_time[0] + 0.3)
	assert_false(boss.is_exposed(), "시간이 지나면 다시 움직인다")


func test_charge_only_from_phase_two_and_hits_hard() -> void:
	watch_signals(EventBus)
	_freeze_player_damage()
	boss.global_position = Vector3(6.0, 0.1, -24.0)
	player.teleport(Vector3(6.0, 0.05, 0.0))
	boss._charge_cooldown = 0.0
	await wait_seconds(0.6)
	assert_eq(boss.special, Brute.Special.NONE, "1단계에서는 돌진하지 않는다")
	_hurt_to(0.6)
	boss._charge_cooldown = 0.0
	await wait_seconds(0.3)
	assert_eq(boss.special, Brute.Special.CHARGE_WINDUP, "예비 동작(피할 시간)")
	assert_eq(Vector2(boss.velocity.x, boss.velocity.z).length(), 0.0)
	await wait_seconds(boss.boss_data().charge_windup + 0.3)
	assert_eq(boss.special, Brute.Special.CHARGING)
	assert_almost_eq(Vector2(boss.velocity.x, boss.velocity.z).length(), boss.boss_data().charge_speed, 1.0)
	var health_before: float = player.health.current_health + player.vitals.top_plate_health
	await wait_seconds(1.7)
	assert_lt(player.health.current_health + player.vitals.top_plate_health,
			health_before - boss.boss_data().charge_damage * 0.9, "맞으면 크게 다친다")


func test_charging_into_a_wall_stuns_the_boss() -> void:
	_freeze_player_damage()
	boss.data.set("charge_max_time", 5.0)
	_hurt_to(0.6)
	boss.global_position = Vector3(6.0, 0.1, -24.0)
	player.teleport(Vector3(6.0, 0.05, 0.0))
	boss._charge_cooldown = 0.0
	await wait_seconds(boss.boss_data().charge_windup + 0.6)
	assert_eq(boss.special, Brute.Special.CHARGING)
	# 옆으로 피한다 → 보스는 직선으로 달려 남쪽 벽에 부딪힌다.
	player.teleport(Vector3(-16.0, 0.05, -34.0))
	var waited: float = 0.0
	while boss.special == Brute.Special.CHARGING and waited < 4.0:
		await wait_physics_frames(3)
		waited += 0.05
	assert_eq(boss.special, Brute.Special.WALL_STUN, "벽에 부딪히면 기절한다")
	assert_gt(boss.global_position.z, 2.0, "남쪽 벽까지 달려갔다")
	assert_true(boss.is_exposed())
	await wait_seconds(boss.boss_data().wall_stun_time - 0.5)
	assert_true(boss.is_exposed(), "기절은 일반 빈틈보다 길다")
	assert_gt(boss.boss_data().wall_stun_time, boss.boss_data().exposed_time[1])


func test_enraged_boss_summons_infected() -> void:
	watch_signals(EventBus)
	_freeze_player_damage()
	boss.data.set("summon_cooldown", 1.0)
	_hurt_to(0.3)
	boss._summon_cooldown = 0.2
	player.teleport(Vector3(0.0, 0.05, 4.0))
	await wait_seconds(1.5)
	assert_signal_emitted(EventBus, "reinforcements_requested")
	assert_gte(get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP).size(), 1 + boss.boss_data().summon_count)


func test_killing_the_boss_clears_the_stage_and_unlocks_chapter_two() -> void:
	watch_signals(EventBus)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 999999.0
	info.source = player
	boss.health.apply_damage(info)
	await wait_physics_frames(5)
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_eq(stage.state, StageController.State.COMPLETE)
	assert_false((stage.kit.hud.get_node("%BossPanel") as Control).visible)
	assert_eq(PlayerProfile.chapters_unlocked(), 2)
	assert_gte(stage.stats.credits, boss.data.credit_reward + stage.stage_data.clear_credits)
	SaveManager.delete_save(PlayerProfile.save_path)
