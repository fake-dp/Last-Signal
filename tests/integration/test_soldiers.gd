extends GutTest
## 아이언베일 병사의 행동: 엄폐·측면·돌격·저격·방패·유탄·위생·드론·분대 경계. 2-B 아레나(엄폐물이 많은 마당)에서 확인한다.

const ARENA: PackedScene = preload("res://scenes/stages/ch2_b/ch2_b.tscn")
const S: String = "res://scenes/enemies/soldiers/"

var stage: StageController
var player: PlayerController
var pool: EnemyPool


func before_each() -> void:
	stage = ARENA.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	pool = stage.kit.pool
	await wait_physics_frames(20)
	# 병사의 사격으로 죽지 않게 체력을 크게 잡아 둔다.
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)
	player.vitals.restore(0, 0.0)


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


func _spawn(kind: String, at: Vector3, idle: bool = false) -> Soldier:
	var soldier: Soldier = pool.spawn(load(S + kind + ".tscn"), at, player, idle) as Soldier
	soldier.data = soldier.data.duplicate()
	return soldier


func _damage_taken() -> float:
	return player.health.max_health - player.health.current_health


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await wait_physics_frames(3)
	return condition.call()


# ---------- 엄폐 ----------

func test_rifleman_takes_cover_then_peeks_and_shoots() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(2.0, 0.05, 4.0))
	var soldier: Soldier = _spawn("rifleman", Vector3(4.0, 0.1, -40.0))
	var in_cover: bool = await _wait_until(func() -> bool: return soldier.is_hidden() and soldier.cover != null, 12.0)
	assert_true(in_cover, "엄폐 지점으로 가서 숨는다")
	assert_same(soldier.cover.claimed_by, soldier)
	assert_lt(soldier.global_position.distance_to(soldier.cover.global_position), 1.2)
	assert_true(soldier._is_protected(soldier.cover.global_position), "숨으면 플레이어에게 보이지 않는 자리")
	var visual: Node3D = soldier.get_node("Visual")
	assert_almost_eq(visual.position.y, -soldier.soldier_data().crouch_drop, 0.01, "숨을 때는 몸을 낮춘다")
	var range_to_player: float = soldier.global_position.distance_to(player.global_position)
	assert_between(range_to_player, soldier.soldier_data().engage_min, soldier.soldier_data().engage_max, "교전 거리 안의 자리")

	var fired: bool = await _wait_until(func() -> bool: return soldier.tactic == Soldier.Tactic.FIRE, 6.0)
	assert_true(fired, "몸을 내밀고 쏜다")
	assert_eq(visual.position.y, 0.0, "쏠 때는 일어선다")
	var hid_again: bool = await _wait_until(func() -> bool: return soldier.is_hidden(), 4.0)
	assert_true(hid_again, "연사 뒤 다시 숨는다")
	var hurt: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 25.0)
	assert_true(hurt, "계속 서 있으면 결국 맞는다")
	assert_signal_emitted(EventBus, "player_damaged")
	assert_lt(soldier.ammo, soldier.soldier_data().magazine)


func test_soldiers_do_not_share_cover_and_some_flank() -> void:
	player.teleport(Vector3(0.0, 0.05, 4.0))
	var squad: Array[Soldier] = []
	for i: int in 6:
		squad.append(_spawn("rifleman", Vector3(-10.0 + i * 4.0, 0.1, -44.0)))
	await wait_seconds(9.0)
	var used: Dictionary = {}
	var flankers: int = 0
	for soldier: Soldier in squad:
		if soldier.is_flanker:
			flankers += 1
		if soldier.cover != null:
			assert_false(used.has(soldier.cover), "한 자리에 한 명")
			used[soldier.cover] = true
	assert_gte(used.size(), 4, "대부분 엄폐 지점을 잡는다")
	assert_between(flankers, 1, 3, "분대의 일부만 측면으로 돈다")
	var spread_x: float = 0.0
	for soldier: Soldier in squad:
		spread_x = maxf(spread_x, absf(soldier.global_position.x))
	assert_gt(spread_x, 10.0, "한 줄로 오지 않고 넓게 퍼진다")


func test_cover_is_abandoned_when_player_flanks_it() -> void:
	player.teleport(Vector3(0.0, 0.05, 4.0))
	var soldier: Soldier = _spawn("rifleman", Vector3(0.0, 0.1, -40.0))
	await _wait_until(func() -> bool: return soldier.is_hidden() and soldier.cover != null, 12.0)
	var first: CoverPoint = soldier.cover
	assert_not_null(first)
	# 병사의 등 뒤(북쪽)로 돌아간다 → 그 엄폐물은 더는 막아주지 못한다.
	player.teleport(first.global_position + Vector3(6.0, 0.0, -14.0))
	var moved: bool = await _wait_until(func() -> bool: return soldier.cover != first, 8.0)
	assert_true(moved, "측면을 잡히면 자리를 버린다")


# ---------- 돌격 · 방패 ----------

func test_shotgunner_rushes_without_cover() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var soldier: Soldier = _spawn("shotgunner", Vector3(8.0, 0.1, -44.0))
	await wait_seconds(10.5)
	assert_null(soldier.cover, "엄폐하지 않는다")
	assert_lt(soldier.global_position.distance_to(player.global_position), soldier.soldier_data().engage_max + 2.0, "붙는다")
	var hurt: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 8.0)
	assert_true(hurt)


func test_shield_blocks_the_front_only() -> void:
	var soldier: Soldier = _spawn("shield", Vector3(8.0, 0.1, -30.0))
	soldier.data.move_speed = 0.0
	var shield: Hitbox = soldier.get_node("Visual/ArmorShieldHitbox")
	var torso: Hitbox = soldier.get_node("Visual/TorsoHitbox")
	var hit: DamageInfo = DamageInfo.new()
	hit.amount = 80.0
	shield.apply_hit(hit)
	assert_eq(soldier.health.current_health, soldier.data.max_health, "방패는 피해를 전부 막는다")
	assert_lt(shield.position.z, torso.position.z, "방패는 몸 앞(-Z)에 있다")
	var back: DamageInfo = DamageInfo.new()
	back.amount = 80.0
	torso.apply_hit(back)
	assert_eq(soldier.health.current_health, soldier.data.max_health - 80.0, "몸에 맞으면 그대로 들어간다")
	assert_lt(soldier.data.turn_speed, 3.0, "천천히 돌아서 옆을 잡을 수 있다")


# ---------- 저격수 ----------

func test_sniper_laser_then_shot_hits_a_still_target() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var sniper: Soldier = _spawn("sniper", Vector3(8.0, 0.1, -46.0))
	var laser: MeshInstance3D = sniper.get_node("Laser")
	var aiming: bool = await _wait_until(func() -> bool: return sniper.tactic == Soldier.Tactic.AIM, 3.0)
	assert_true(aiming)
	await wait_physics_frames(3)
	assert_true(laser.visible, "조준하는 동안 붉은 조준선이 보인다")
	var start: Vector3 = sniper.global_position
	await wait_seconds(sniper.soldier_data().aim_time + 0.5)
	assert_almost_eq(_damage_taken(), sniper.soldier_data().shot_damage, 0.01, "가만히 있으면 한 발에 크게 맞는다")
	assert_false(laser.visible)
	assert_lt(sniper.global_position.distance_to(start), 0.2, "자리를 지킨다")


func test_sniper_misses_a_target_that_keeps_moving() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var sniper: Soldier = _spawn("sniper", Vector3(8.0, 0.1, -46.0))
	await _wait_until(func() -> bool: return sniper.tactic == Soldier.Tactic.AIM, 3.0)
	await wait_seconds(sniper.soldier_data().aim_time * 0.5)
	player.teleport(Vector3(12.0, 0.05, 4.0))
	await wait_seconds(sniper.soldier_data().aim_time * 0.5 + 0.6)
	assert_eq(_damage_taken(), 0.0, "조준이 시작된 자리에서 벗어나면 빗나간다")


# ---------- 유탄병 · 위생병 · 드론 ----------

func test_grenadier_lobs_grenades_over_cover() -> void:
	player.teleport(Vector3(0.0, 0.05, 4.0))
	var soldier: Soldier = _spawn("grenadier", Vector3(0.0, 0.1, -22.0))
	var thrown: bool = await _wait_until(
			func() -> bool: return soldier._projectile != null and soldier._projectile.is_active, 14.0)
	assert_true(thrown, "수류탄을 던진다")
	var hurt: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 6.0)
	assert_true(hurt, "피하지 않으면 폭발에 휘말린다")
	assert_true(soldier.is_alive(), "자기 수류탄에 죽을 만큼 가깝지 않다")


func test_medic_revives_fallen_soldier() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(0.0, 0.05, 4.0))
	var rifleman: Soldier = _spawn("rifleman", Vector3(6.0, 0.1, -34.0))
	rifleman.data.move_speed = 0.0
	var medic: Soldier = _spawn("medic", Vector3(-6.0, 0.1, -40.0))
	await wait_seconds(0.5)
	var kill: DamageInfo = DamageInfo.new()
	kill.amount = 9999.0
	rifleman.health.apply_damage(kill)
	assert_true(rifleman.can_be_revived())
	var revived: bool = await _wait_until(func() -> bool: return rifleman.is_alive(), 14.0)
	assert_true(revived, "위생병이 쓰러진 아군을 되살린다")
	assert_signal_emitted(EventBus, "enemy_revived")
	assert_almost_eq(rifleman.health.current_health, rifleman.data.max_health * medic.soldier_data().revive_health_ratio, 0.01)
	assert_ne(rifleman.collision_layer, 0, "다시 맞는다")


func test_dead_medic_revives_nobody() -> void:
	var rifleman: Soldier = _spawn("rifleman", Vector3(6.0, 0.1, -34.0))
	rifleman.data.move_speed = 0.0
	rifleman.data.corpse_time = 3.0
	var medic: Soldier = _spawn("medic", Vector3(-6.0, 0.1, -40.0))
	await wait_seconds(0.3)
	var kill: DamageInfo = DamageInfo.new()
	kill.amount = 9999.0
	medic.health.apply_damage(kill)
	var second: DamageInfo = DamageInfo.new()
	second.amount = 9999.0
	rifleman.health.apply_damage(second)
	await wait_seconds(4.5)
	assert_false(rifleman.is_alive(), "위생병을 먼저 잡으면 되살아나지 않는다")
	assert_eq(rifleman.state, Enemy.State.INACTIVE, "시체는 사라져 풀로 돌아간다")


func test_drone_hovers_shoots_and_is_fragile() -> void:
	player.teleport(Vector3(0.0, 0.05, -20.0))
	var drone: Soldier = _spawn("drone", Vector3(0.0, 0.1, -40.0))
	assert_true(drone is Drone)
	await wait_seconds(4.0)
	assert_gt(drone.global_position.y, 3.0, "공중에 떠 있다")
	assert_lt(Vector2(drone.global_position.x - player.global_position.x, drone.global_position.z - player.global_position.z).length(),
			drone.soldier_data().orbit_radius + 5.0, "목표 주변을 맴돈다")
	var hurt: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 12.0)
	assert_true(hurt, "공중에서 쏜다")
	assert_lte(drone.data.max_health, 40.0, "체력이 낮다")
	var kill: DamageInfo = DamageInfo.new()
	kill.amount = 100.0
	drone.health.apply_damage(kill)
	var height: float = drone.global_position.y
	await wait_seconds(0.8)
	assert_lt(drone.global_position.y, height - 1.0, "격추되면 떨어진다")


# ---------- 분대 ----------

func test_alert_spreads_to_nearby_squadmates_only() -> void:
	player.teleport(Vector3(20.0, 0.05, 4.0))
	var first: Soldier = _spawn("rifleman", Vector3(-10.0, 0.1, -40.0), true)
	var near: Soldier = _spawn("rifleman", Vector3(-2.0, 0.1, -44.0), true)
	var far: Soldier = _spawn("rifleman", Vector3(20.0, 0.1, -48.0), true)
	for soldier: Soldier in [first, near, far]:
		soldier.data.sight_range = 0.5
	far.data.alert_radius = 10.0
	await wait_seconds(0.4)
	assert_eq(near.state, Enemy.State.IDLE)
	first.alert()
	assert_ne(near.state, Enemy.State.IDLE, "가까운 동료도 함께 경계한다")
	assert_eq(far.state, Enemy.State.IDLE, "멀리 있는 병사는 모른다")


func test_walls_stop_bullets() -> void:
	# 높은 상자 더미(2.6m) 바로 뒤에 선다.
	player.teleport(Vector3(-20.0, 0.05, -23.0))
	var soldier: Soldier = _spawn("shotgunner", Vector3(-20.0, 0.1, -46.0))
	soldier.data.move_speed = 0.0
	soldier.data.engage_max = 60.0
	soldier.data.weapon_range = 60.0
	await wait_seconds(5.0)
	assert_eq(_damage_taken(), 0.0, "엄폐물 뒤에서는 맞지 않는다")
