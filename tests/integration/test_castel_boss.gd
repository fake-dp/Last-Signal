extends GutTest
## 보스 "카스텔 대령": 중장갑 → 헬멧 파괴(머리 약점·드론) → 흉갑 파괴(코어 약점·병력·수류탄), 미니건 예열.

const BOSS_SCENE: PackedScene = preload("res://scenes/stages/ch2_b/ch2_b.tscn")

var stage: StageController
var player: PlayerController
var boss: Castel


func before_each() -> void:
	stage = BOSS_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	stage.stage_data.phases[0].start_delay = 0.1
	stage.stage_data.phases[0].wave_set = null
	await wait_physics_frames(20)
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)
	player.vitals.restore(0, 0.0)
	stage.begin_stage()
	await wait_seconds(0.4)
	boss = (stage.runner as PhaseBoss).boss as Castel
	boss.data = boss.data.duplicate()


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


func _hurt_to(ratio: float) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = boss.health.current_health - boss.health.max_health * ratio
	boss.health.apply_damage(info)


func _hit(part: String, amount: float) -> float:
	var before: float = boss.health.current_health
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	(boss.get_node("Visual/%sHitbox" % part) as Hitbox).apply_hit(info)
	return before - boss.health.current_health


func test_boss_appears_fully_armoured() -> void:
	assert_not_null(boss)
	assert_eq((stage.kit.hud.get_node("%BossName") as Label).text, "카스텔 대령")
	assert_true((stage.kit.hud.get_node("%BossPanel") as Control).visible)
	assert_almost_eq(_hit("Head", 100.0), 15.0, 0.01, "헬멧이 있는 동안 머리도 거의 안 박힌다")
	assert_almost_eq(_hit("Torso", 100.0), 25.0, 0.01)
	assert_almost_eq(_hit("Core", 100.0), 15.0, 0.01)
	assert_true((boss.get_node("Visual/ArmorHelmet") as Node3D).visible)
	assert_true((boss.get_node("Visual/ArmorPlate") as Node3D).visible)


func test_helmet_breaks_then_chest_plate_breaks() -> void:
	watch_signals(EventBus)
	_hurt_to(0.6)
	assert_eq(boss.phase, 1)
	assert_signal_emitted_with_parameters(EventBus, "boss_phase_changed", [1])
	assert_false((boss.get_node("Visual/ArmorHelmet") as Node3D).visible, "헬멧이 깨져 사라진다")
	assert_almost_eq(_hit("Head", 100.0), 120.0, 0.01, "머리가 약점이 된다")
	assert_almost_eq(_hit("Core", 100.0), 15.0, 0.01, "흉갑은 아직 멀쩡하다")
	assert_true(Radio.is_speaking())
	_hurt_to(0.3)
	assert_eq(boss.phase, 2)
	assert_false((boss.get_node("Visual/ArmorPlate") as Node3D).visible, "흉갑이 깨져 사라진다")
	assert_almost_eq(_hit("Core", 100.0), 160.0, 0.01, "가슴 코어가 가장 큰 약점")


func test_minigun_spins_up_before_a_long_burst() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	boss.global_position = Vector3(8.0, 0.1, -20.0)
	var deadline: int = Time.get_ticks_msec() + 6000
	while boss.tactic != Soldier.Tactic.AIM and Time.get_ticks_msec() < deadline:
		await wait_physics_frames(3)
	assert_eq(boss.tactic, Soldier.Tactic.AIM, "쏘기 전 예열한다(피할 틈)")
	var before: float = player.health.current_health
	await wait_seconds(boss.boss_data().aim_time * 0.6)
	assert_eq(player.health.current_health, before, "예열 중에는 쏘지 않는다")
	await wait_seconds(boss.boss_data().aim_time * 0.4 + 1.5)
	assert_lt(player.health.current_health, before, "긴 연사가 쏟아진다")
	assert_gte(boss.boss_data().burst_size, 30)


func test_boss_calls_drones_then_troops() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(-20.0, 0.05, -23.0))
	boss.data.set("summon_cooldown", 1.0)
	_hurt_to(0.6)
	boss._summon_cooldown = 0.2
	await wait_seconds(1.0)
	var drones: int = 0
	for node: Node in get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP):
		if node is Drone:
			drones += 1
	assert_eq(drones, boss.boss_data().drone_count, "헬멧이 깨지면 드론을 부른다")
	_hurt_to(0.3)
	boss._summon_cooldown = 0.2
	await wait_seconds(1.0)
	var riflemen: int = 0
	for node: Node in get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP):
		if (node as Enemy).data.id == &"rifleman":
			riflemen += 1
	assert_eq(riflemen, boss.boss_data().squad_count, "흉갑이 깨지면 병력도 부른다")


func test_grenades_only_in_final_phase() -> void:
	boss.data.set("grenade_cooldown", 0.5)
	boss.data.set("grenade_stationary_time", 0.0)
	boss._grenade_cooldown = 0.0
	player.teleport(Vector3(8.0, 0.05, 4.0))
	boss.global_position = Vector3(8.0, 0.1, -14.0)
	await wait_seconds(1.5)
	assert_true(boss._projectile == null or not boss._projectile.is_active, "초반에는 수류탄을 쓰지 않는다")
	_hurt_to(0.3)
	boss._grenade_cooldown = 0.0
	await wait_seconds(1.5)
	assert_true(boss._projectile != null and boss._projectile.is_active, "마지막 단계에는 던진다")


func test_killing_castel_unlocks_chapter_three() -> void:
	watch_signals(EventBus)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999999.0
	info.source = player
	boss.health.apply_damage(info)
	await wait_physics_frames(5)
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_eq(stage.state, StageController.State.COMPLETE)
	assert_true(PlayerProfile.is_stage_cleared("2-B"))
	assert_gte(PlayerProfile.chapters_unlocked(), 3)
	SaveManager.delete_save(PlayerProfile.save_path)
