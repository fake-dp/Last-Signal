extends GutTest
## 무기 교체, 새 무기 3종, 투척물 2종, 특성 적용을 실제 씬에서 확인한다.

const RANGE_SCENE: PackedScene = preload("res://scenes/stages/shooting_range/shooting_range.tscn")
const DEFENSE_SCENE: PackedScene = preload("res://scenes/stages/greybox_defense/greybox_defense.tscn")
const WALKER: PackedScene = preload("res://scenes/enemies/infected/walker.tscn")
const ACTIONS: Array[StringName] = [&"fire", &"aim", &"weapon_1", &"weapon_2", &"weapon_next", &"grenade", &"throw_secondary"]

var scene: Node3D
var player: PlayerController
var handler: PlayerWeaponHandler


func after_each() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	PlayerProfile.reset()
	Radio.clear()


func _open_range() -> void:
	scene = RANGE_SCENE.instantiate()
	add_child_autofree(scene)
	player = scene.get_node("Player")
	await wait_physics_frames(20)
	handler = player.weapon_handler
	for weapon: Weapon in handler.weapons:
		weapon.rng.seed = 11


func _open_defense() -> StageController:
	var stage: StageController = DEFENSE_SCENE.instantiate()
	stage.autostart = false
	scene = stage
	add_child_autofree(stage)
	player = stage.get_node("Player")
	await wait_physics_frames(20)
	handler = player.weapon_handler
	return stage


func _switch_and_wait(new_index: int) -> void:
	handler.switch_to(new_index)
	await wait_seconds(1.0)


func _look_at(feet: Vector3, target: Vector3) -> void:
	var eye: Vector3 = feet + Vector3(0.0, player.movement.stand_height - player.movement.eye_offset, 0.0)
	var to_target: Vector3 = target - eye
	player.teleport(feet, atan2(-to_target.x, -to_target.z))
	player.look_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await wait_physics_frames(8)


func _still_walker(pool: EnemyPool, at: Vector3) -> Enemy:
	var enemy: Enemy = pool.spawn(WALKER, at, player)
	enemy.data = enemy.data.duplicate()
	enemy.data.move_speed = 0.0
	enemy.data.attack_damage = 0.0
	return enemy


# ---------- 무기 교체 ----------

func test_range_carries_all_four_weapons() -> void:
	await _open_range()
	assert_eq(handler.weapons.size(), 4)
	assert_eq(handler.weapon.data.id, &"vk4_rifle")
	var visible_count: int = 0
	for weapon: Weapon in handler.weapons:
		if weapon.visible:
			visible_count += 1
	assert_eq(visible_count, 1, "든 무기만 보인다")


func test_switch_by_key_takes_time_and_updates_hud() -> void:
	await _open_range()
	var hud: Hud = scene.get_node("Hud")
	var rifle: Weapon = handler.weapons[0]
	var pistol: Weapon = handler.weapons[1]
	Input.action_press(&"weapon_2")
	await wait_physics_frames(3)
	Input.action_release(&"weapon_2")
	assert_true(handler.is_switching())
	assert_same(handler.weapon, rifle, "집어넣는 동안은 아직 이전 무기")
	Input.action_press(&"fire")
	await wait_physics_frames(4)
	Input.action_release(&"fire")
	assert_eq(rifle.ammo_in_magazine, rifle.data.magazine_size, "교체 중에는 쏠 수 없다")
	await wait_seconds(rifle.data.holster_time + pistol.data.equip_time + 0.2)
	assert_false(handler.is_switching())
	assert_same(handler.weapon, pistol)
	assert_false(rifle.visible)
	assert_true(pistol.visible)
	assert_eq((hud.get_node("%WeaponName") as Label).text, pistol.data.display_name)
	assert_eq((hud.get_node("%Magazine") as Label).text, str(pistol.data.magazine_size))


func test_each_weapon_keeps_its_own_ammo() -> void:
	await _open_range()
	var rifle: Weapon = handler.weapons[0]
	await _look_at(Vector3(0.0, 0.05, 10.0), Vector3(0.0, 2.0, 14.0))
	Input.action_press(&"fire")
	await wait_seconds(0.3)
	Input.action_release(&"fire")
	var rifle_ammo: int = rifle.ammo_in_magazine
	assert_lt(rifle_ammo, rifle.data.magazine_size)
	await _switch_and_wait(1)
	assert_eq(handler.weapon.ammo_in_magazine, handler.weapon.data.magazine_size)
	await _switch_and_wait(0)
	assert_eq(rifle.ammo_in_magazine, rifle_ammo)


func test_mouse_wheel_cycles_weapons() -> void:
	await _open_range()
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await wait_seconds(1.0)
	assert_eq(handler.index, 1)


func test_switching_cancels_reload() -> void:
	await _open_range()
	var rifle: Weapon = handler.weapons[0]
	rifle.ammo_in_magazine = 5
	rifle.request_reload()
	await _switch_and_wait(1)
	assert_false(rifle.is_reloading)
	assert_eq(rifle.ammo_in_magazine, 5, "재장전이 끝나지 않았으므로 탄은 그대로")
	assert_false((scene.get_node("Hud").get_node("%Reload") as Label).visible)


# ---------- 새 무기 ----------

func test_pistol_is_semi_auto() -> void:
	await _open_range()
	await _switch_and_wait(1)
	var pistol: Weapon = handler.weapon
	await _look_at(Vector3(0.0, 0.05, 10.0), Vector3(0.0, 2.0, 14.0))
	Input.action_press(&"fire")
	await wait_seconds(0.5)
	Input.action_release(&"fire")
	assert_eq(pistol.ammo_in_magazine, pistol.data.magazine_size - 1, "누르고 있어도 한 발")


func test_smg_fires_faster_than_rifle() -> void:
	await _open_range()
	var rifle: Weapon = handler.weapons[0]
	var smg: Weapon = handler.weapons[2]
	assert_gt(smg.data.fire_rate_rpm, rifle.data.fire_rate_rpm)
	assert_lt(smg.data.damage, rifle.data.damage)
	await _switch_and_wait(2)
	await _look_at(Vector3(0.0, 0.05, 10.0), Vector3(0.0, 2.0, 14.0))
	Input.action_press(&"fire")
	await wait_seconds(0.5)
	Input.action_release(&"fire")
	assert_between(smg.data.magazine_size - smg.ammo_in_magazine, 6, 9, "850rpm → 0.5초에 약 7발")


func test_shotgun_lands_many_pellets_as_one_shot() -> void:
	await _open_range()
	await _switch_and_wait(3)
	var shotgun: Weapon = handler.weapon
	assert_eq(shotgun.data.id, &"r12_shotgun")
	var target: RangeTarget = scene.get_node("Targets/Target_10m_1")
	target.data = target.data.duplicate()
	target.data.max_health = 1000.0
	target.health.setup(1000.0)
	watch_signals(EventBus)
	await _look_at(Vector3(target.global_position.x, 0.05, -6.0), target.global_position + Vector3(0.0, 1.1, 0.0))
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	assert_eq(shotgun.ammo_in_magazine, shotgun.data.magazine_size - 1)
	var dealt: float = 1000.0 - target.health.current_health
	assert_gt(dealt, shotgun.data.damage * 3.0, "4m 에서는 산탄 여러 발이 맞는다")
	assert_lte(dealt, shotgun.data.damage * shotgun.data.pellets * shotgun.data.head_multiplier)
	assert_signal_emit_count(EventBus, "hit_confirmed", 1)
	assert_signal_emit_count(EventBus, "weapon_fired", 1)


# ---------- 투척물 ----------

func test_throwing_uses_count_and_shows_on_hud() -> void:
	await _open_range()
	var thrower: PlayerThrower = player.thrower
	var label: Label = scene.get_node("Hud").get_node("%Throwables")
	assert_eq(thrower.counts[0], 2)
	assert_eq(thrower.counts[1], 1)
	assert_eq(label.text, "세열 수류탄 2   ·   화염병 1")
	await _look_at(Vector3(0.0, 0.05, 10.0), Vector3(0.0, 2.5, -10.0))
	Input.action_press(&"grenade")
	await wait_physics_frames(3)
	Input.action_release(&"grenade")
	assert_eq(thrower.counts[0], 1)
	assert_eq(label.text, "세열 수류탄 1   ·   화염병 1")
	var projectile: ThrowableProjectile = thrower._pool[0]
	assert_true(projectile.is_active)
	await wait_seconds(0.5)
	assert_lt(projectile.global_position.z, 6.0, "앞으로 날아간다")
	Input.action_press(&"grenade")
	await wait_physics_frames(3)
	Input.action_release(&"grenade")
	assert_eq(thrower.counts[0], 1, "쿨다운 중에는 던질 수 없다")
	thrower.counts[1] = 0
	assert_false(thrower.throw(1), "없으면 던질 수 없다")


func test_grenade_explosion_kills_nearby_but_not_behind_wall() -> void:
	var stage: StageController = await _open_defense()
	var pool: EnemyPool = stage.kit.pool
	watch_signals(EventBus)
	var near: Enemy = _still_walker(pool, Vector3(1.5, 0.1, -16.0))
	var edge: Enemy = _still_walker(pool, Vector3(0.0, 0.1, -20.8))
	var far: Enemy = _still_walker(pool, Vector3(0.0, 0.1, -28.0))
	# 남쪽 데크(높이 1.6m) 위: 데크 앞 바닥에서 터지면 거리는 3m 남짓이지만 데크 벽에 가린다.
	var on_deck: Enemy = _still_walker(pool, Vector3(0.0, 1.7, 10.5))
	var beside: Enemy = _still_walker(pool, Vector3(2.5, 0.1, 6.5))
	player.teleport(Vector3(0.0, 0.05, 2.0))
	await wait_physics_frames(3)
	var grenade: ThrowableData = player.thrower.type_at(0)
	player.thrower._acquire().launch(grenade, Vector3(0.0, 0.3, -16.0), Vector3.ZERO, player)
	await wait_seconds(grenade.fuse_time - 0.5)
	assert_true(near.is_alive(), "신관 시간 전에는 터지지 않는다")
	await wait_seconds(0.8)
	assert_false(near.is_alive(), "가까운 적은 죽는다")
	assert_true(edge.is_alive(), "가장자리의 적은 피해만 입는다")
	assert_lt(edge.health.current_health, edge.data.max_health)
	assert_eq(far.health.current_health, far.data.max_health, "반경 밖")
	assert_signal_emitted(EventBus, "noise_emitted")
	player.teleport(Vector3(0.0, 0.05, -20.0))
	var wall_grenade: ThrowableProjectile = player.thrower._acquire()
	wall_grenade.launch(grenade, Vector3(0.0, 0.3, 7.6), Vector3.ZERO, player)
	await wait_seconds(grenade.fuse_time + 0.3)
	assert_lt(beside.health.current_health, beside.data.max_health, "같은 바닥에 있으면 맞는다")
	assert_lt(on_deck.global_position.distance_to(Vector3(0.0, 0.3, 7.6)), grenade.radius, "거리는 반경 안")
	assert_eq(on_deck.health.current_health, on_deck.data.max_health, "벽에 가리면 맞지 않는다")


func test_grenade_hurts_thrower_at_close_range() -> void:
	await _open_defense()
	player.teleport(Vector3(0.0, 0.05, -15.0))
	await wait_physics_frames(3)
	var grenade: ThrowableData = player.thrower.type_at(0)
	player.thrower._acquire().launch(grenade, Vector3(1.0, 0.3, -15.0), Vector3.ZERO, player)
	await wait_seconds(grenade.fuse_time + 0.3)
	assert_eq(player.vitals.armor_plates, 0, "방탄판이 깨진다")
	assert_lt(player.health.current_health, player.stats.max_health)
	assert_true(player.health.is_alive(), "자기 피해는 절반")


func test_firebomb_bursts_on_impact_and_burns_over_time() -> void:
	var stage: StageController = await _open_defense()
	var enemy: Enemy = _still_walker(stage.kit.pool, Vector3(0.0, 0.1, -16.0))
	enemy.data.max_health = 500.0
	enemy.health.setup(500.0)
	player.teleport(Vector3(0.0, 0.05, 2.0))
	await wait_physics_frames(3)
	var firebomb: ThrowableData = player.thrower.type_at(1)
	var projectile: ThrowableProjectile = player.thrower._acquire()
	projectile.launch(firebomb, Vector3(0.5, 2.0, -16.0), Vector3(0.0, -4.0, 0.0), player)
	await wait_seconds(1.2)
	var after_impact: float = enemy.health.current_health
	assert_lt(after_impact, 500.0, "땅에 닿는 순간 터진다(신관 6초보다 훨씬 전)")
	await wait_seconds(2.0)
	assert_lt(enemy.health.current_health, after_impact - firebomb.burn_damage * 2.0, "불길이 계속 태운다")
	assert_true(projectile.is_active)
	await wait_seconds(firebomb.burn_duration - 2.0)
	assert_false(projectile.is_active, "불이 꺼지면 풀로 돌아간다")
	var burned: float = enemy.health.current_health
	await wait_seconds(0.8)
	assert_eq(enemy.health.current_health, burned)


func test_supply_crate_refills_throwables_and_checkpoint_restores_them() -> void:
	var stage: StageController = await _open_defense()
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	stage.stage_data.phases[0].start_delay = 0.0
	stage.begin_stage()
	await wait_physics_frames(5)
	var thrower: PlayerThrower = player.thrower
	thrower.set_counts(PackedInt32Array([0, 0]))
	handler.weapons[1].ammo_in_magazine = 1
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	player.take_damage(info)
	await wait_physics_frames(3)
	stage.restore_checkpoint()
	assert_eq(thrower.counts[0], 2, "투척물도 국면 시작 때로")
	assert_eq(handler.weapons[1].ammo_in_magazine, handler.weapons[1].data.magazine_size, "보조무기 탄약도")
	# 보급 상자(방탄판 + 투척물 보급용 데이터로 바꿔서)
	var crate: SupplyCrate = stage.get_node("Phases/hold/SupplyCrate")
	crate.data = load("res://data/stages/supply_full.tres")
	thrower.set_counts(PackedInt32Array([0, 0]))
	crate.interact(player)
	assert_eq(thrower.counts[0], 2)
	assert_eq(thrower.counts[1], 1)
	assert_false(crate.is_open)


# ---------- 특성 ----------

func test_equipped_perks_change_the_player_in_a_stage() -> void:
	PlayerProfile.credits = 5000
	PlayerProfile.buy_perk(&"vitality")
	PlayerProfile.buy_perk(&"grenadier")
	PlayerProfile.buy_perk(&"plate_carrier")
	PlayerProfile.equipped_perks = [&"vitality", &"grenadier", &"plate_carrier"]
	await _open_defense()
	assert_eq(player.stats.max_health, 125.0)
	assert_eq(player.health.current_health, 125.0)
	assert_eq(player.vitals.armor_plates, 2)
	assert_eq(player.thrower.counts[0], 3)
	assert_eq(handler.weapons[0].data.id, &"vs5_smg", "프로필의 주무기")
	assert_eq(handler.weapons[1].data.id, &"k7_pistol")
	assert_eq((scene.get_node("StageKit/Hud").get_node("%HealthValue") as Label).text, "125")
