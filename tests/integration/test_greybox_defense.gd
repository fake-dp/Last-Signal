extends GutTest
## 방어 맵을 실제로 띄워 적 AI · 부위별 피격 · 풀링 · 웨이브 진행 · 보급을 검증한다.

const MAP_SCENE: PackedScene = preload("res://scenes/stages/greybox_defense/greybox_defense.tscn")
const WALKER: PackedScene = preload("res://scenes/enemies/infected/walker.tscn")
const RUNNER: PackedScene = preload("res://scenes/enemies/infected/runner.tscn")
const ACTIONS: Array[StringName] = [&"fire", &"aim", &"interact", &"move_forward"]

var stage: StageController
var player: PlayerController
var pool: EnemyPool
var director: WaveDirector
var anchor: PhaseAnchor
var weapon: Weapon


func before_each() -> void:
	stage = MAP_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	pool = stage.kit.pool
	director = stage.kit.director
	anchor = stage.get_node("Phases/hold")
	await wait_physics_frames(20)
	weapon = player.current_weapon()
	weapon.rng.seed = 7
	director.rng.seed = 7


func after_each() -> void:
	Radio.clear()
	for action: StringName in ACTIONS:
		Input.action_release(action)


func _place_looking_at(feet: Vector3, target: Vector3) -> void:
	var eye: Vector3 = feet + Vector3(0.0, player.movement.stand_height - player.movement.eye_offset, 0.0)
	var to_target: Vector3 = target - eye
	player.teleport(feet, atan2(-to_target.x, -to_target.z))
	player.look_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await wait_physics_frames(10)


## 시체 연출 시간을 줄인 사본 데이터를 쓰게 한다.
func _quick_corpse(enemy: Enemy) -> void:
	enemy.data = enemy.data.duplicate()
	enemy.data.fall_time = 0.05
	enemy.data.corpse_time = 0.6
	enemy.data.fade_time = 0.05


func _kill(enemy: Enemy) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	enemy.health.apply_damage(info)


## 웨이브 구성은 그대로 두고 시간만 줄인 사본.
func _fast_waves() -> WaveSetData:
	var fast: WaveSetData = stage.stage_data.phases[0].wave_set.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	fast.first_wave_delay = 0.1
	fast.intermission = 0.1
	fast.spawn_retry_interval = 0.05
	for wave: WaveData in fast.waves:
		for entry: WaveEntry in wave.entries:
			entry.start_delay = 0.0
			entry.spawn_interval = 0.02
	return fast


## 시간만 줄인 웨이브로 스테이지를 시작한다.
func _begin_fast_stage() -> WaveSetData:
	var fast: WaveSetData = _fast_waves()
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	stage.stage_data.phases[0].wave_set = fast
	stage.stage_data.phases[0].start_delay = 0.0
	stage.begin_stage()
	return fast


func test_runner_chases_and_hurts_player() -> void:
	watch_signals(EventBus)
	var enemy: Enemy = pool.spawn(RUNNER, Vector3(0.0, 0.1, -9.0), player)
	var start_distance: float = enemy.global_position.distance_to(player.global_position)
	await wait_seconds(1.0)
	assert_lt(enemy.global_position.distance_to(player.global_position), start_distance - 2.0, "플레이어 쪽으로 달려온다")
	await wait_seconds(3.0)
	assert_signal_emitted(EventBus, "player_damaged")
	assert_lt(player.vitals.top_plate_health, player.stats.armor_plate_health, "방탄판이 먼저 깎인다")


func test_walker_is_slower_than_runner() -> void:
	var walker: Enemy = pool.spawn(WALKER, Vector3(-3.0, 0.1, -20.0), player)
	var runner: Enemy = pool.spawn(RUNNER, Vector3(3.0, 0.1, -20.0), player)
	await wait_seconds(1.5)
	assert_almost_eq(Vector2(walker.velocity.x, walker.velocity.z).length(), walker.data.move_speed, 0.3)
	assert_almost_eq(Vector2(runner.velocity.x, runner.velocity.z).length(), runner.data.move_speed, 0.6)
	assert_gt(runner.global_position.z, walker.global_position.z + 2.0, "러너가 더 많이 전진")


func test_enemy_navigates_around_buildings() -> void:
	# 바깥 순환로 모서리 → 건물을 돌아 마당으로 와야 한다(직선 경로는 건물에 막힘).
	var spawn: Vector3 = Vector3(30.0, 0.1, -30.0)
	var enemy: Enemy = pool.spawn(RUNNER, spawn, player)
	await wait_seconds(5.0)
	assert_gt(enemy.global_position.distance_to(spawn), 15.0, "막히지 않고 이동한다")
	await wait_seconds(8.0)
	assert_lt(enemy.global_position.distance_to(player.global_position), 6.0, "플레이어에게 도착한다")


func test_zone_damage_multipliers_on_enemy() -> void:
	var enemy: Enemy = pool.spawn(WALKER, Vector3(0.0, 0.1, -25.0), player)
	var data: WeaponData = weapon.data
	var cases: Dictionary[String, float] = {
		"Visual/HeadHitbox": data.head_multiplier,
		"Visual/TorsoHitbox": data.body_multiplier,
		"Visual/LegLeftHitbox": data.limb_multiplier,
		"Visual/ArmRightHitbox": data.limb_multiplier,
	}
	for path: String in cases:
		var hitbox: Hitbox = enemy.get_node(path)
		assert_almost_eq(data.zone_multiplier(hitbox.zone), cases[path], 0.001, path)


func test_headshots_kill_walker_and_body_returns_to_pool() -> void:
	watch_signals(EventBus)
	await _place_looking_at(Vector3(0.0, 0.05, -8.0), Vector3(0.0, 1.66, -14.0))
	var enemy: Enemy = pool.spawn(WALKER, Vector3(0.0, 0.1, -14.0), player)
	_quick_corpse(enemy)
	enemy.data.move_speed = 0.0
	await wait_physics_frames(3)
	Input.action_press(&"aim")
	await wait_seconds(0.35)
	Input.action_press(&"fire")
	await wait_seconds(0.3)
	Input.action_release(&"fire")
	assert_eq(enemy.state, Enemy.State.DEAD, "머리 2발이면 죽는다")
	assert_signal_emitted(EventBus, "enemy_died")
	assert_signal_emitted(EventBus, "hit_confirmed")
	assert_eq(enemy.collision_layer, 0, "시체는 길을 막지 않는다")
	await wait_seconds(1.0)
	assert_eq(enemy.state, Enemy.State.INACTIVE, "시체가 사라지면 풀로 돌아간다")
	assert_false(enemy.visible)
	var again: Enemy = pool.spawn(WALKER, Vector3(0.0, 0.1, -20.0), player)
	assert_same(again, enemy, "같은 인스턴스를 재사용한다")
	assert_eq(pool.total_created(), 1)
	assert_eq(again.health.current_health, again.data.max_health)
	assert_true(again.is_alive())


func test_leg_shot_does_limb_damage() -> void:
	await _place_looking_at(Vector3(0.0, 0.05, -8.0), Vector3(0.14, 0.4, -13.0))
	var enemy: Enemy = pool.spawn(WALKER, Vector3(0.0, 0.1, -13.0), player)
	enemy.data = enemy.data.duplicate()
	enemy.data.move_speed = 0.0
	weapon.data = weapon.data.duplicate()
	weapon.data.automatic = false
	await wait_physics_frames(3)
	Input.action_press(&"aim")
	await wait_seconds(0.35)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	assert_almost_eq(enemy.health.current_health,
			enemy.data.max_health - weapon.data.damage * weapon.data.limb_multiplier, 0.01)


func test_headshot_staggers() -> void:
	var enemy: Enemy = pool.spawn(WALKER, Vector3(0.0, 0.1, -15.0), player)
	await wait_seconds(0.3)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 10.0
	(enemy.get_node("Visual/HeadHitbox") as Hitbox).apply_hit(info)
	assert_eq(enemy.state, Enemy.State.STAGGER)
	await wait_seconds(enemy.data.stagger_time + 0.2)
	assert_eq(enemy.state, Enemy.State.CHASE)


func test_spawn_points_are_out_of_sight() -> void:
	var fast: WaveSetData = _fast_waves()
	director.start(fast, anchor.spawn_points)
	director.state = WaveDirector.State.IDLE
	# 마당 한가운데에서 북쪽 진입로를 바라본다.
	await _place_looking_at(Vector3(0.0, 0.05, 1.0), Vector3(0.0, 1.6, -30.0))
	assert_true(director.is_visible_to_player(Vector3(0.0, 0.1, -30.0)), "진입로 끝은 보인다")
	assert_false(director.is_visible_to_player(Vector3(-30.0, 0.1, -30.0)), "건물 뒤는 보이지 않는다")
	assert_false(director.is_visible_to_player(Vector3(0.0, 0.1, 30.0)), "등 뒤는 보이지 않는다")
	for i: int in 40:
		var point: SpawnPoint = director.pick_spawn_point(&"north")
		assert_eq(point.group, &"north")
		assert_false(director.is_visible_to_player(point.global_position), "보이는 지점은 고르지 않는다")
		assert_gte(point.global_position.distance_to(player.global_position), fast.min_spawn_distance)


func test_active_enemy_cap_is_respected() -> void:
	var fast: WaveSetData = _fast_waves()
	fast.max_active_enemies = 3
	director.start(fast, anchor.spawn_points)
	await wait_seconds(1.0)
	assert_eq(director.alive_count(), 3, "상한까지만 생성")
	assert_eq(director.remaining_count(), fast.waves[0].total_count())
	for enemy: Node in pool.get_children():
		if (enemy as Enemy).is_alive():
			_kill(enemy as Enemy)
			break
	await wait_seconds(0.5)
	assert_eq(director.alive_count(), 3, "빈자리가 나면 다시 채운다")
	assert_eq(director.remaining_count(), fast.waves[0].total_count() - 1)


func test_five_waves_defended_end_to_end() -> void:
	watch_signals(EventBus)
	var fast: WaveSetData = _begin_fast_stage()
	var total: int = 0
	for wave: WaveData in fast.waves:
		total += wave.total_count()
	var killed: int = 0
	var peak_alive: int = 0
	var deadline: int = Time.get_ticks_msec() + 40000
	while stage.state != StageController.State.COMPLETE and Time.get_ticks_msec() < deadline:
		await wait_physics_frames(10)
		peak_alive = maxi(peak_alive, director.alive_count())
		for enemy: Node in pool.get_children():
			if (enemy as Enemy).is_alive():
				_kill(enemy as Enemy)
				killed += 1
	assert_eq(fast.waves.size(), 5)
	assert_eq(stage.state, StageController.State.COMPLETE, "5웨이브를 모두 막아낸다")
	assert_eq(killed, total, "정의된 수만큼만 나온다")
	assert_lte(peak_alive, fast.max_active_enemies)
	assert_signal_emit_count(EventBus, "wave_started", 5)
	assert_signal_emit_count(EventBus, "wave_cleared", 5)
	assert_signal_emit_count(EventBus, "waves_completed", 1)
	assert_signal_emit_count(EventBus, "phase_completed", 1)
	assert_signal_emitted(EventBus, "stage_completed")
	assert_true(stage.kit.result.visible)
	assert_eq((stage.kit.result.get_node("%ResultTitle") as Label).text, "임무 완료")
	assert_true(player.input_locked)


func test_hud_shows_objective_and_wave_progress() -> void:
	_begin_fast_stage()
	await wait_seconds(0.8)
	var hud: Hud = stage.kit.hud
	assert_eq((hud.get_node("%Objective") as Label).text, "마당을 지켜라")
	assert_string_starts_with((hud.get_node("%ObjectiveDetail") as Label).text, "웨이브 1 / 5")


func test_player_death_fails_then_checkpoint_restores() -> void:
	watch_signals(EventBus)
	_begin_fast_stage()
	await wait_seconds(0.5)
	weapon.ammo_in_magazine = 3
	player.teleport(Vector3(3.0, 0.05, 3.0))
	assert_gt(director.alive_count(), 0)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	info.direction = Vector3.FORWARD
	assert_true(player.take_damage(info))
	await wait_physics_frames(3)
	assert_signal_emitted_with_parameters(EventBus, "stage_failed", ["사망"])
	assert_eq(stage.state, StageController.State.FAILED)
	assert_false(director.is_running())
	assert_false(player.controls_active)
	assert_true(stage.kit.result.visible)
	assert_eq((stage.kit.result.get_node("%ResultTitle") as Label).text, "사망")
	assert_eq((stage.kit.hud.get_node("%HealthValue") as Label).text, "0")

	stage.restore_checkpoint()
	await wait_physics_frames(3)
	assert_signal_emitted(EventBus, "checkpoint_restored")
	assert_true(player.health.is_alive(), "되살아난다")
	assert_eq(player.health.current_health, player.stats.max_health)
	assert_eq(player.vitals.armor_plates, player.stats.start_armor_plates)
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size, "탄약도 국면 시작 때로")
	assert_almost_eq(player.global_position.x, 0.0, 0.2, "체크포인트 위치로")
	assert_true(player.controls_active)
	assert_eq(stage.stats.deaths, 1)
	for enemy: Node in pool.get_children():
		assert_eq((enemy as Enemy).state, Enemy.State.INACTIVE, "적은 모두 회수")
	await wait_seconds(StageController.RETRY_DELAY + 0.6)
	assert_eq(stage.state, StageController.State.PLAYING, "국면을 처음부터 다시 진행")
	assert_gt(director.alive_count(), 0)


func test_supply_crate_refills_once_per_wave() -> void:
	var crate: SupplyCrate = anchor.get_node("SupplyCrate")
	var prompt: Label = stage.kit.hud.get_node("%InteractPrompt")
	weapon.reserve_ammo = 10
	assert_false(prompt.visible)
	await _place_looking_at(Vector3(4.6, 0.05, 6.4), crate.global_position + Vector3(0.0, 0.2, 0.0))
	assert_true(prompt.visible, "바라보면 안내가 뜬다")
	assert_eq(prompt.text, "F  보급 받기")
	Input.action_press(&"interact")
	await wait_physics_frames(3)
	Input.action_release(&"interact")
	assert_eq(weapon.reserve_ammo, weapon.data.reserve_ammo_max)
	assert_false(crate.is_open)
	await wait_physics_frames(3)
	assert_false(prompt.visible, "쓴 상자는 안내가 없다")
	EventBus.wave_cleared.emit(1, 5)
	assert_true(crate.is_open, "웨이브를 막으면 다시 열린다")
