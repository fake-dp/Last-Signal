extends GutTest
## 새 감염자 4종(블로터·스크리머·크롤러·아머드)의 행동을 방어 훈련 맵에서 확인한다.

const MAP_SCENE: PackedScene = preload("res://scenes/stages/greybox_defense/greybox_defense.tscn")
const I: String = "res://scenes/enemies/infected/"

var stage: StageController
var player: PlayerController
var pool: EnemyPool
var weapon: Weapon


func before_each() -> void:
	stage = MAP_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	player = stage.get_node("Player")
	pool = stage.kit.pool
	await wait_physics_frames(20)
	weapon = player.current_weapon()
	weapon.rng.seed = 3


func after_each() -> void:
	for action: StringName in [&"fire", &"aim"]:
		Input.action_release(action)
	Radio.clear()


func _spawn(kind: String, at: Vector3) -> Enemy:
	var enemy: Enemy = pool.spawn(load(I + kind + ".tscn"), at, player)
	enemy.data = enemy.data.duplicate()
	return enemy


func _alive_count() -> int:
	return get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP).size()


func _look_at(feet: Vector3, target: Vector3) -> void:
	var eye: Vector3 = feet + Vector3(0.0, player.movement.stand_height - player.movement.eye_offset, 0.0)
	var to_target: Vector3 = target - eye
	player.teleport(feet, atan2(-to_target.x, -to_target.z))
	player.look_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await wait_physics_frames(8)


func _fire_once() -> void:
	weapon.data = weapon.data.duplicate()
	weapon.data.automatic = false
	Input.action_press(&"aim")
	await wait_seconds(0.3)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	Input.action_release(&"aim")


# ---------- 블로터 ----------

func test_bloater_swells_explodes_and_leaves_gas() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(0.0, 0.05, -12.0))
	var bloater: Enemy = _spawn("bloater", Vector3(0.0, 0.1, -16.0))
	var hazards: HazardPool = stage.kit.get_node("HazardPool")
	await wait_seconds(1.6)
	assert_eq(bloater.state, Enemy.State.ATTACK, "가까이 오면 자폭 준비")
	assert_gt((bloater.get_node("Visual") as Node3D).scale.x, 1.02, "부풀어 오른다(위협 신호)")
	await wait_seconds(1.2)
	assert_false(bloater.is_alive(), "터지면서 죽는다")
	assert_signal_emitted(EventBus, "player_damaged")
	assert_lt(player.vitals.top_plate_health + player.health.current_health, 150.0)
	assert_eq(hazards.active_count(), 1, "독가스가 남는다")
	var after_blast: float = player.vitals.top_plate_health + player.health.current_health + player.vitals.armor_plates * 0.0
	await wait_seconds(1.2)
	assert_lt(player.vitals.top_plate_health + player.health.current_health, after_blast, "가스 안에 있으면 계속 피해")
	player.teleport(Vector3(0.0, 0.05, 2.0))
	await wait_seconds(bloater.data.hazard.duration)
	assert_eq(hazards.active_count(), 0, "시간이 지나면 사라진다")


func test_bloater_killed_at_range_hurts_other_infected_not_player() -> void:
	player.teleport(Vector3(0.0, 0.05, 2.0))
	var bloater: Enemy = _spawn("bloater", Vector3(0.0, 0.1, -18.0))
	bloater.data.move_speed = 0.0
	var walker: Enemy = _spawn("walker", Vector3(2.0, 0.1, -18.0))
	walker.data.move_speed = 0.0
	await wait_physics_frames(3)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	info.source = player
	bloater.health.apply_damage(info)
	await wait_physics_frames(4)
	assert_lt(walker.health.current_health, walker.data.max_health, "옆의 감염자도 휘말린다")
	assert_eq(player.health.current_health, player.stats.max_health, "멀리서 잡으면 안전하다")
	assert_eq(player.vitals.top_plate_health, player.stats.armor_plate_health)


# ---------- 스크리머 ----------

func test_screamer_keeps_distance_and_calls_reinforcements() -> void:
	watch_signals(EventBus)
	player.teleport(Vector3(0.0, 0.05, 2.0))
	var screamer: Enemy = _spawn("screamer", Vector3(0.0, 0.1, -26.0))
	assert_eq(_alive_count(), 1)
	await wait_seconds(6.5)
	assert_signal_emitted(EventBus, "reinforcements_requested")
	assert_eq(_alive_count(), 1 + screamer.data.scream_count, "비명으로 감염자를 불러온다")
	var distance: float = screamer.global_position.distance_to(player.global_position)
	assert_gt(distance, screamer.data.keep_distance - 2.0, "붙지 않고 거리를 둔다")
	assert_true(screamer.is_alive())
	await wait_seconds(screamer.data.scream_cooldown + screamer.data.scream_windup + 0.5)
	assert_eq(_alive_count(), 1 + screamer.data.scream_count * 2, "살려두면 계속 부른다")


func test_reinforcements_count_toward_the_wave() -> void:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy_scene = load(I + "screamer.tscn")
	entry.count = 1
	var wave: WaveData = WaveData.new()
	wave.entries = [entry] as Array[WaveEntry]
	var waves: WaveSetData = WaveSetData.new()
	waves.waves = [wave] as Array[WaveData]
	waves.first_wave_delay = 0.1
	waves.max_active_enemies = 30
	waves.min_spawn_distance = 10.0
	waves.spawn_retry_interval = 0.1
	var director: WaveDirector = stage.kit.director
	var anchor: PhaseAnchor = stage.get_node("Phases/hold")
	director.start(waves, anchor.spawn_points)
	await wait_seconds(0.5)
	assert_eq(director.remaining_count(), 1)
	EventBus.reinforcements_requested.emit(pool.get_child(0), load(I + "walker.tscn"), 3)
	assert_eq(director.remaining_count(), 4, "불려온 적도 이번 웨이브에 포함된다")
	for node: Node in pool.get_children():
		if (node as Enemy).is_alive() and (node as Enemy).data.id == &"screamer":
			var info: DamageInfo = DamageInfo.new()
			info.amount = 9999.0
			(node as Enemy).health.apply_damage(info)
	assert_eq(director.state, WaveDirector.State.ACTIVE, "스크리머만 잡아서는 웨이브가 끝나지 않는다")
	assert_eq(director.remaining_count(), 3)


# ---------- 크롤러 ----------

func test_crawler_is_low_and_lunges() -> void:
	var crawler: Enemy = _spawn("crawler", Vector3(0.0, 0.1, -14.0))
	crawler.data.move_speed = 0.0
	# 서 있는 적의 가슴 높이(1.2m)를 쏘면 위로 지나간다.
	await _look_at(Vector3(0.0, 0.05, -8.0), Vector3(0.0, 1.2, -14.0))
	await _fire_once()
	assert_eq(crawler.health.current_health, crawler.data.max_health, "낮게 깔려 있어 가슴 높이 사격은 빗나간다")
	await _look_at(Vector3(0.0, 0.05, -8.0), Vector3(0.0, 0.3, -14.0))
	await _fire_once()
	assert_lt(crawler.health.current_health, crawler.data.max_health, "바닥을 겨누면 맞는다")

	watch_signals(EventBus)
	var hunter: Enemy = _spawn("crawler", Vector3(3.0, 0.1, -12.0))
	await wait_seconds(2.5)
	assert_signal_emitted(EventBus, "player_damaged")
	assert_gt(hunter.data.attack_lunge_speed, hunter.data.move_speed, "공격할 때 튀어 든다")


# ---------- 아머드 ----------

func test_armored_torso_blocks_most_damage_but_head_does_not() -> void:
	var armored: Enemy = _spawn("armored", Vector3(0.0, 0.1, -14.0))
	armored.data.move_speed = 0.0
	var vest: Hitbox = armored.get_node("Visual/ArmorVestHitbox")
	var head: Hitbox = armored.get_node("Visual/HeadHitbox")
	assert_almost_eq(vest.damage_multiplier, 0.2, 0.001)
	assert_eq(head.damage_multiplier, 1.0)
	await _look_at(Vector3(0.0, 0.05, -8.0), Vector3(0.0, 1.15, -14.0))
	await _fire_once()
	var body_damage: float = armored.data.max_health - armored.health.current_health
	assert_almost_eq(body_damage, weapon.data.damage * 0.2, 0.05, "몸통은 방어구가 대부분 막는다")
	await _look_at(Vector3(0.0, 0.05, -8.0), Vector3(0.0, 1.66, -14.0))
	await _fire_once()
	var head_damage: float = armored.data.max_health - armored.health.current_health - body_damage
	assert_almost_eq(head_damage, weapon.data.damage * weapon.data.head_multiplier, 0.05, "머리는 그대로 들어간다")
	var vest_mesh: MeshInstance3D = armored.get_node("Visual/ArmorVest")
	var leg_mesh: MeshInstance3D = armored.get_node("Visual/LegLeft")
	assert_ne((vest_mesh.material_override as StandardMaterial3D).albedo_color,
			(leg_mesh.material_override as StandardMaterial3D).albedo_color, "방어구는 색으로 구분된다")
