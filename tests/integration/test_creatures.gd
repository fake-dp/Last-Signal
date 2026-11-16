extends GutTest
## 3장 실험체의 행동: 하운드(무리)·스토커(은신·도약)·스피터(산성)·브리처(돌진·벽 뚫기)·하이브(생성), 환경 위험, 유탄 발사기.
## 2-B 아레나(낮은 엄폐물이 있는 넓은 마당)에서 확인한다.

const ARENA: PackedScene = preload("res://scenes/stages/ch2_b/ch2_b.tscn")
const C: String = "res://scenes/enemies/creatures/"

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
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)
	player.vitals.restore(0, 0.0)


func after_each() -> void:
	GameState.enemy_sight_multiplier = 1.0
	Radio.clear()
	PlayerProfile.reset()


func _spawn(kind: String, at: Vector3, idle: bool = false, yaw: float = 0.0) -> Enemy:
	var enemy: Enemy = pool.spawn(load(C + kind + ".tscn"), at, player, idle, yaw)
	enemy.data = enemy.data.duplicate()
	return enemy


func _data(enemy: Enemy) -> CreatureData:
	return enemy.data as CreatureData


func _damage_taken() -> float:
	return player.health.max_health - player.health.current_health


func _hurt(enemy: Enemy, amount: float) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	enemy.health.apply_damage(info)


func _alive(kind: StringName) -> int:
	var count: int = 0
	for node: Node in get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP):
		if (node as Enemy).data.id == kind:
			count += 1
	return count


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await wait_physics_frames(3)
	return condition.call()


# ---------- 하운드 ----------

func test_hounds_circle_from_different_sides_then_commit() -> void:
	player.teleport(Vector3(8.0, 0.05, -20.0))
	var pack: Array[Hound] = []
	for i: int in 5:
		pack.append(_spawn("hound", Vector3(-8.0 + i * 4.0, 0.1, -46.0)) as Hound)
	var angles: Dictionary = {}
	for hound: Hound in pack:
		angles[snappedf(hound.flank_angle, 0.01)] = true
		var far: Vector3 = hound._chase_destination()
		assert_almost_eq(far.distance_to(player.global_position), _data(hound).pack_flank_radius, 0.1, "멀리서는 목표 주위의 한 점으로 간다")
	assert_eq(angles.size(), 5, "무리의 각자가 다른 방향을 맡는다")
	pack[0].global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	assert_eq(pack[0]._chase_destination(), player.global_position, "가까워지면 곧장 달려든다")


func test_hounds_are_fast_and_bite() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var hound: Enemy = _spawn("hound", Vector3(8.0, 0.1, -30.0))
	assert_gt(hound.data.move_speed, player.movement.sprint_speed * 0.8, "달려서 떼어내기 어렵다")
	var bitten: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 12.0)
	assert_true(bitten, "돌아 들어와 문다")
	assert_almost_eq(_damage_taken(), hound.data.attack_damage, 0.01)


# ---------- 스토커 ----------

func test_stalker_is_cloaked_until_hit() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var stalker: Stalker = _spawn("stalker", Vector3(8.0, 0.1, -40.0)) as Stalker
	stalker.data.move_speed = 0.0
	stalker.data.leap_time = 0.0
	await wait_seconds(0.3)
	assert_true(stalker.is_cloaked())
	assert_almost_eq(stalker.alpha, _data(stalker).cloak_alpha, 0.01, "멀리서는 거의 보이지 않는다")
	_hurt(stalker, 5.0)
	var shown: bool = await _wait_until(func() -> bool: return stalker.alpha > 0.95, 1.5)
	assert_true(shown, "맞으면 드러난다")
	var hidden: bool = await _wait_until(func() -> bool: return stalker.is_cloaked(), _data(stalker).reveal_time + 2.0)
	assert_true(hidden, "잠시 뒤 다시 숨는다")


func test_flashlight_reveals_stalker() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0), 0.0)
	var stalker: Stalker = _spawn("stalker", Vector3(8.0, 0.1, -9.0)) as Stalker
	stalker.data.move_speed = 0.0
	stalker.data.leap_time = 0.0
	await wait_seconds(0.4)
	assert_true(stalker.is_cloaked(), "손전등이 꺼져 있으면 13m 앞에서도 보이지 않는다")
	player.flashlight.set_on(true)
	var lit: bool = await _wait_until(func() -> bool: return stalker.alpha > 0.95, 1.5)
	assert_true(lit, "손전등 빛 안에서는 드러난다")
	player.teleport(Vector3(8.0, 0.05, 4.0), PI)
	var dark_again: bool = await _wait_until(func() -> bool: return stalker.is_cloaked(), 2.0)
	assert_true(dark_again, "빛이 다른 곳을 향하면 다시 숨는다")
	player.teleport(Vector3(8.0, 0.05, -5.5), PI)
	var close: bool = await _wait_until(func() -> bool: return stalker.alpha > 0.95, 1.5)
	assert_true(close, "코앞에서는 빛이 없어도 보인다")


func test_stalker_leaps_onto_the_player() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var stalker: Stalker = _spawn("stalker", Vector3(8.0, 0.1, -6.0)) as Stalker
	stalker.data.move_speed = 0.0
	stalker.data.attack_range = 0.0
	stalker._leap_cooldown = 0.2
	var crouched: bool = await _wait_until(func() -> bool: return stalker.leap == Stalker.Leap.WINDUP, 2.0)
	assert_true(crouched, "웅크리는 예비 동작")
	assert_lt((stalker.get_node("Visual") as Node3D).scale.y, 1.0)
	var peak: Array[float] = [0.0]
	var landed: bool = await _wait_until(func() -> bool:
		peak[0] = maxf(peak[0], stalker.global_position.y)
		return stalker.leap == Stalker.Leap.NONE and peak[0] > 0.3, 4.0)
	assert_true(landed, "공중으로 뛰어올랐다가 내려온다")
	assert_lt(stalker.global_position.distance_to(player.global_position), 3.0, "플레이어 자리에 떨어진다")
	assert_almost_eq(_damage_taken(), _data(stalker).leap_damage, 0.01)
	assert_false(stalker.is_cloaked(), "뛰어든 직후에는 모습이 보인다")


# ---------- 스피터 ----------

func test_spitter_keeps_distance_swells_and_spits_acid() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var spitter: Spitter = _spawn("spitter", Vector3(8.0, 0.1, -32.0)) as Spitter
	var throat: Node3D = spitter.get_node("Visual/TumorThroat")
	var swelled: bool = await _wait_until(func() -> bool: return spitter.is_spitting and throat.scale.x > 1.2, 12.0)
	assert_true(swelled, "뱉기 전에 목이 부푼다")
	var hurt: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 5.0)
	assert_true(hurt, "산성이 서 있는 자리에 떨어진다")
	assert_almost_eq(throat.scale.x, 1.0, 0.01)
	var distance: float = spitter.global_position.distance_to(player.global_position)
	assert_gt(distance, _data(spitter).keep_distance - 3.0, "붙지 않고 거리를 둔다")
	# 웅덩이: 계속 서 있으면 피해가 쌓인다.
	var first: float = _damage_taken()
	await wait_seconds(1.6)
	assert_gt(_damage_taken(), first, "떨어진 자리에 산성 웅덩이가 남는다")


func test_spit_is_interrupted_by_stagger() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var spitter: Spitter = _spawn("spitter", Vector3(8.0, 0.1, -12.0)) as Spitter
	spitter.data.move_speed = 0.0
	(spitter.data as CreatureData).spit_cooldown = 0.5
	var swelling: bool = await _wait_until(func() -> bool: return spitter.is_spitting, 4.0)
	assert_true(swelling)
	_hurt(spitter, spitter.data.stagger_damage + 1.0)
	assert_eq(spitter.state, Enemy.State.STAGGER)
	assert_false(spitter.is_spitting, "휘청이면 뱉기가 끊긴다")
	assert_eq(_damage_taken(), 0.0)


# ---------- 브리처 ----------

func test_breacher_charges_and_hits() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var breacher: Breacher = _spawn("breacher", Vector3(8.0, 0.1, -10.0)) as Breacher
	breacher._charge_cooldown = 0.2
	var winding: bool = await _wait_until(func() -> bool: return breacher.special == Breacher.Special.CHARGE_WINDUP, 3.0)
	assert_true(winding, "돌진 전 예비 동작")
	var charging: bool = await _wait_until(func() -> bool: return breacher.special == Breacher.Special.CHARGING, 2.0)
	assert_true(charging)
	assert_gt(_data(breacher).charge_speed, breacher.data.move_speed * 3.0)
	var hit: bool = await _wait_until(func() -> bool: return _damage_taken() > 0.0, 3.0)
	assert_true(hit, "일직선 위에 서 있으면 맞는다")
	assert_almost_eq(_damage_taken(), _data(breacher).charge_damage, 0.01)


func test_dodged_charge_ends_in_a_wall_stun() -> void:
	player.teleport(Vector3(8.0, 0.05, 5.0))
	var breacher: Breacher = _spawn("breacher", Vector3(8.0, 0.1, -6.0)) as Breacher
	breacher._charge_cooldown = 0.2
	var charging: bool = await _wait_until(func() -> bool: return breacher.special == Breacher.Special.CHARGING, 5.0)
	assert_true(charging)
	player.teleport(Vector3(-8.0, 0.05, -44.0))
	var stunned: bool = await _wait_until(func() -> bool: return breacher.is_stunned(), 3.0)
	assert_true(stunned, "피하면 벽에 박혀 멈춘다")
	assert_eq(_damage_taken(), 0.0)
	assert_gt(breacher.global_position.z, 4.0, "남쪽 벽까지 갔다")
	# 등(약점)은 더 아프고 앞의 뼈판은 거의 막는다.
	var info: DamageInfo = DamageInfo.new()
	info.amount = 100.0
	var before: float = breacher.health.current_health
	(breacher.get_node("Visual/TumorBackHitbox") as Hitbox).apply_hit(info)
	assert_almost_eq(before - breacher.health.current_health, 150.0, 0.01)
	info = DamageInfo.new()
	info.amount = 100.0
	before = breacher.health.current_health
	(breacher.get_node("Visual/ArmorPlateHitbox") as Hitbox).apply_hit(info)
	assert_almost_eq(before - breacher.health.current_health, 25.0, 0.01)
	var recovered: bool = await _wait_until(func() -> bool: return breacher.special == Breacher.Special.NONE, _data(breacher).wall_stun_time + 1.0)
	assert_true(recovered)


func _make_breach_wall(center: Vector3, size: Vector3) -> BreachWall:
	var wall: BreachWall = BreachWall.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	stage.add_child(wall)
	wall.global_position = center
	return wall


func test_breacher_bursts_through_a_weak_wall() -> void:
	var wall: BreachWall = _make_breach_wall(Vector3(8.0, 1.5, -24.0), Vector3(6.0, 3.0, 0.5))
	watch_signals(wall)
	player.teleport(Vector3(8.0, 0.05, 4.0))
	await wait_physics_frames(3)
	var breacher: Breacher = _spawn("breacher", Vector3(8.0, 0.1, -28.0)) as Breacher
	assert_eq(breacher.special, Breacher.Special.CHARGE_WINDUP, "벽 뒤에서 나타나면 바로 돌진 자세")
	assert_false(wall.is_broken)
	var broke: bool = await _wait_until(func() -> bool: return wall.is_broken, 4.0)
	assert_true(broke, "벽을 뚫고 나온다")
	assert_signal_emitted(wall, "broken")
	assert_false(wall.visible)
	assert_eq(wall.collision_layer, 0, "뚫린 벽은 더 막지 않는다")
	var through: bool = await _wait_until(func() -> bool: return breacher.special == Breacher.Special.NONE, 3.0)
	assert_true(through)
	assert_gt(breacher.global_position.z, -24.0, "벽 반대편으로 나왔다")
	assert_false(breacher.is_stunned(), "약한 벽에는 박히지 않는다")
	wall.reset_phase_state()
	assert_false(wall.is_broken, "체크포인트로 돌아가면 다시 막힌다")
	assert_true(wall.visible)
	assert_ne(wall.collision_layer, 0)


# ---------- 하이브 ----------

func test_hive_stays_put_and_keeps_spawning_hounds_beside_itself() -> void:
	# 생성 지점이 있는 웨이브가 진행 중이어도 하이브의 새끼는 하이브 옆에 나온다.
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy_scene = load(C + "hive.tscn")
	entry.count = 1
	var wave: WaveData = WaveData.new()
	wave.entries = [entry] as Array[WaveEntry]
	var waves: WaveSetData = WaveSetData.new()
	waves.waves = [wave] as Array[WaveData]
	waves.first_wave_delay = 0.1
	waves.max_active_enemies = 30
	waves.spawn_retry_interval = 0.1
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var director: WaveDirector = stage.kit.director
	director.start(waves, (stage.get_node("Phases/boss") as PhaseAnchor).spawn_points)
	var appeared: bool = await _wait_until(func() -> bool: return _alive(&"hive") == 1, 3.0)
	assert_true(appeared)
	var hive: Hive
	for node: Node in get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP):
		hive = node as Hive
	hive.data = hive.data.duplicate()
	var creature: CreatureData = hive.data
	creature.brood_interval = 1.0
	creature.brood_windup = 0.4
	creature.brood_max_alive = 3
	hive._brood_timer = 0.2
	var origin: Vector3 = hive.global_position
	var swelled: bool = await _wait_until(func() -> bool: return hive.is_swelling, 2.0)
	assert_true(swelled, "낳기 전에 부풀어 오른다")
	var born: bool = await _wait_until(func() -> bool: return _alive(&"hound") >= creature.brood_count, 3.0)
	assert_true(born, "하운드를 낳는다")
	for node: Node in get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP):
		if (node as Enemy).data.id == &"hound":
			assert_lt((node as Node3D).global_position.distance_to(origin), 6.0, "하이브 옆에서 나온다")
	assert_eq(director.remaining_count(), 1 + _alive(&"hound"), "낳은 적도 이번 웨이브에 포함된다")
	await wait_seconds(4.0)
	assert_lt(hive.global_position.distance_to(origin), 0.3, "움직이지 않는다")
	assert_between(_alive(&"hound"), creature.brood_max_alive, creature.brood_max_alive + creature.brood_count - 1,
			"주변에 충분히 있으면 더 낳지 않는다")


func test_hive_shell_stops_bullets_but_not_explosions() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var hive: Hive = _spawn("hive", Vector3(-8.0, 0.1, -30.0)) as Hive
	(hive.data as CreatureData).brood_interval = 999.0
	hive._brood_timer = 999.0
	var info: DamageInfo = DamageInfo.new()
	info.amount = 100.0
	(hive.get_node("Visual/ArmorShellHitbox") as Hitbox).apply_hit(info)
	assert_almost_eq(hive.health.max_health - hive.health.current_health, 25.0, 0.01, "껍질은 총알을 대부분 막는다")
	AreaDamage.explode(hive, hive.global_position + Vector3(2.0, 0.5, 0.0), 6.0, 200.0, 200.0, player, true)
	assert_almost_eq(hive.health.max_health - hive.health.current_health, 225.0, 0.01, "폭발은 그대로 들어간다")
	_hurt(hive, 99999.0)
	await wait_physics_frames(3)
	assert_false(hive.is_alive())
	assert_signal_emitted(EventBus, "hazard_requested", "죽으면 터지며 산성 웅덩이를 남긴다")


# ---------- 환경 위험 ----------

func _make_hazard(at: Vector3, size: Vector3) -> EnvHazard:
	var data: EnvHazardData = (load("res://data/stages/hazard_steam.tres") as EnvHazardData).duplicate()
	data.idle_time = 0.4
	data.warn_time = 0.4
	data.active_time = 0.8
	data.tick = 0.2
	var hazard: EnvHazard = EnvHazard.new()
	hazard.data = data
	hazard.size = size
	stage.add_child(hazard)
	hazard.global_position = at
	return hazard


func test_env_hazard_warns_then_hurts_everyone_inside() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var hound: Enemy = _spawn("hound", Vector3(8.0, 0.1, 4.5))
	hound.data.move_speed = 0.0
	hound.data.attack_range = 0.0
	var outside: Enemy = _spawn("hound", Vector3(-8.0, 0.1, -30.0))
	outside.data.move_speed = 0.0
	var hazard: EnvHazard = _make_hazard(Vector3(8.0, 0.0, 4.0), Vector3(4.0, 3.0, 4.0))
	assert_true(hazard.contains(player.global_position))
	assert_false(hazard.contains(Vector3(8.0, 0.0, 8.0)))
	assert_false(hazard.contains(Vector3(8.0, 4.0, 4.0)), "범위 위쪽은 닿지 않는다")
	assert_eq(hazard.state, EnvHazard.State.IDLE)
	var warned: bool = await _wait_until(func() -> bool: return hazard.state == EnvHazard.State.WARNING, 1.0)
	assert_true(warned, "켜지기 전에 예고가 있다")
	assert_eq(_damage_taken(), 0.0, "예고 중에는 피해가 없다")
	var active: bool = await _wait_until(func() -> bool: return hazard.is_active(), 1.0)
	assert_true(active)
	await _wait_until(func() -> bool: return not hazard.is_active(), 2.0)
	assert_gt(_damage_taken(), hazard.data.damage * 2.0, "켜져 있는 동안 계속 다친다")
	assert_lt(hound.health.current_health, hound.health.max_health, "실험체도 다친다")
	assert_eq(outside.health.current_health, outside.health.max_health, "범위 밖은 멀쩡하다")
	var taken: float = _damage_taken()
	await wait_seconds(0.3)
	assert_eq(_damage_taken(), taken, "꺼지면 안전하다")


func test_cooling_plant_has_both_hazards_and_breach_alcoves() -> void:
	var plant: StageController = (load("res://scenes/stages/ch3_4/ch3_4.tscn") as PackedScene).instantiate()
	plant.autostart = false
	add_child_autofree(plant)
	await wait_physics_frames(5)
	var kinds: Dictionary = {}
	for node: Node in plant.get_node("Hazards").get_children():
		var hazard: EnvHazard = node
		kinds[hazard.data.display_name] = int(kinds.get(hazard.data.display_name, 0)) + 1
	assert_gte(int(kinds.get("증기", 0)), 5, "증기 구역")
	assert_gte(int(kinds.get("누전", 0)), 4, "누전 바닥")
	var walls: int = 0
	for phase_id: String in ["hold", "last"]:
		var anchor: PhaseAnchor = plant.get_node("Phases/" + phase_id)
		var behind: int = 0
		for point: SpawnPoint in anchor.spawn_points:
			if point.group == &"breach":
				behind += 1
				assert_true(point.exclusive, "벽 뒤 자리는 브리처만 쓴다")
		assert_eq(behind, 2)
		for child: Node in anchor.get_children():
			if child is BreachWall:
				walls += 1
	assert_eq(walls, 4)


# ---------- 시정 · 고정 배치 ----------

func test_blizzard_shortens_enemy_sight() -> void:
	player.teleport(Vector3(8.0, 0.05, 4.0))
	var hound: Enemy = _spawn("hound", Vector3(8.0, 0.1, -6.0), true, PI)
	hound.rotation.y = PI
	await wait_physics_frames(3)
	assert_true(hound._can_see_target(), "평소에는 10m 앞이 보인다")
	GameState.enemy_sight_multiplier = 0.6
	assert_false(hound._can_see_target(), "눈보라 속에서는 보이지 않는다")
	GameState.enemy_sight_multiplier = 1.0
	var outskirts: StageController = (load("res://scenes/stages/ch3_1/ch3_1.tscn") as PackedScene).instantiate()
	outskirts.autostart = false
	add_child_autofree(outskirts)
	await wait_physics_frames(5)
	assert_eq(GameState.enemy_sight_multiplier, 0.6, "3-1 은 눈보라")
	outskirts.free()
	assert_eq(GameState.enemy_sight_multiplier, 1.0, "스테이지를 나가면 되돌아온다")


func test_hives_placed_on_the_map_appear_when_their_phase_starts() -> void:
	stage.free()
	var kennels: StageController = (load("res://scenes/stages/ch3_3/ch3_3.tscn") as PackedScene).instantiate()
	kennels.autostart = false
	add_child_autofree(kennels)
	await wait_physics_frames(10)
	kennels.stage_data = kennels.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	kennels.stage_data.phases[0].start_delay = 0.1
	kennels.stage_data.phases[0].wave_set = null
	kennels.begin_stage()
	await wait_seconds(0.5)
	assert_eq(_alive(&"hive"), 2, "돌파 국면의 우리에 하이브 둘이 자리 잡고 있다")
	assert_true(kennels.runner is PhasePush)
	assert_false(kennels.runner.completed, "하이브는 완료 조건이 아니다")
	kennels.restore_checkpoint()
	assert_eq(_alive(&"hive"), 0)
	await wait_seconds(StageController.RETRY_DELAY + 0.5)
	assert_eq(_alive(&"hive"), 2, "체크포인트로 돌아가면 다시 나온다")


# ---------- 유탄 발사기 ----------

func test_launcher_fires_an_exploding_round() -> void:
	player.teleport(Vector3(-8.0, 0.05, 4.0))
	var hive: Hive = _spawn("hive", Vector3(8.0, 0.1, -30.0)) as Hive
	(hive.data as CreatureData).brood_interval = 999.0
	hive._brood_timer = 999.0
	var weapon: Weapon = (load("res://scenes/weapons/gl3_launcher.tscn") as PackedScene).instantiate()
	stage.add_child(weapon)
	var aim: Node3D = Node3D.new()
	stage.add_child(aim)
	aim.global_position = Vector3(8.0, 1.6, -12.0)
	aim.look_at(Vector3(8.0, 0.6, -27.5))
	weapon.aim_source = aim
	weapon.shooter = player
	weapon.rng.seed = 1
	weapon.set_aiming(true)
	await wait_seconds(0.5)
	assert_not_null(weapon.data.projectile)
	weapon.set_trigger(true)
	await wait_physics_frames(2)
	weapon.set_trigger(false)
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size - 1)
	var hurt: bool = await _wait_until(func() -> bool: return hive.health.current_health < hive.health.max_health, 3.0)
	assert_true(hurt, "유탄이 터져 하이브가 다친다")
	assert_gt(hive.health.max_health - hive.health.current_health, 100.0, "껍질에 막히지 않는 폭발 피해")
	assert_eq(_damage_taken(), 0.0, "멀리서 쏘면 쏜 사람은 안전하다")
