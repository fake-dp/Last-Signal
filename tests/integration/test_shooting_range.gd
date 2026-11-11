extends GutTest
## 사격장 씬을 실제로 띄워 이동·사격·HUD 가 함께 동작하는지 확인하는 스모크/통합 테스트.

const RANGE_SCENE: PackedScene = preload("res://scenes/stages/shooting_range/shooting_range.tscn")
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint",
	&"crouch", &"lean_left", &"lean_right", &"fire", &"aim", &"reload",
]
## 사격선 뒤 넓은 빈 바닥.
const OPEN_FLOOR: Vector3 = Vector3(0.0, 0.05, 10.0)

var stage: Node3D
var player: PlayerController
var weapon: Weapon
var movement: PlayerMovementData


func before_each() -> void:
	stage = RANGE_SCENE.instantiate()
	add_child_autofree(stage)
	player = stage.get_node("Player")
	movement = player.movement
	await wait_physics_frames(20)
	weapon = (player.get_node("Head/CameraRig/Camera3D/WeaponHandler") as PlayerWeaponHandler).weapon
	weapon.rng.seed = 42


func after_each() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)


## 플레이어를 옮기고 지정한 지점을 바라보게 한다.
func _place_looking_at(feet: Vector3, target: Vector3) -> void:
	var eye: Vector3 = feet + Vector3(0.0, movement.stand_height - movement.eye_offset, 0.0)
	var to_target: Vector3 = target - eye
	player.teleport(feet, atan2(-to_target.x, -to_target.z))
	player.look_pitch = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await wait_physics_frames(10)


func test_player_spawns_on_floor_with_weapon() -> void:
	assert_true(player.is_on_floor())
	assert_not_null(weapon)
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size)
	assert_eq(player.health.current_health, player.stats.max_health)


func test_walk_reaches_walk_speed() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	var start_z: float = player.global_position.z
	Input.action_press(&"move_forward")
	await wait_seconds(0.8)
	assert_almost_eq(player.horizontal_speed(), movement.walk_speed, 0.2)
	assert_lt(player.global_position.z, start_z - 1.5, "앞(-Z)으로 이동")
	Input.action_release(&"move_forward")
	await wait_seconds(0.5)
	assert_almost_eq(player.horizontal_speed(), 0.0, 0.05, "입력을 떼면 멈춘다")


func test_movement_follows_look_direction() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	player.apply_look(Vector2(90.0, 0.0))
	var start: Vector3 = player.global_position
	Input.action_press(&"move_forward")
	await wait_seconds(0.6)
	assert_gt(player.global_position.x, start.x + 1.0, "오른쪽으로 90도 돌면 +X 로 전진")
	assert_almost_eq(player.global_position.z, start.z, 0.3)


func test_sprint_is_faster_and_blocks_firing() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_seconds(0.8)
	assert_true(player.is_sprinting)
	assert_almost_eq(player.horizontal_speed(), movement.sprint_speed, 0.3)
	Input.action_press(&"fire")
	await wait_seconds(0.2)
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size, "질주 중에는 쏠 수 없다")


func test_crouch_lowers_body_and_slows() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	Input.action_press(&"crouch")
	Input.action_press(&"move_forward")
	await wait_seconds(0.8)
	assert_true(player.is_crouching)
	assert_almost_eq(player.current_height(), movement.crouch_height, 0.01)
	assert_almost_eq(player.horizontal_speed(), movement.crouch_speed, 0.2)
	assert_almost_eq(player.camera.global_position.y - player.global_position.y,
			movement.crouch_height - movement.eye_offset, 0.08, "카메라도 내려간다")
	Input.action_release(&"crouch")
	await wait_seconds(0.5)
	assert_false(player.is_crouching)
	assert_almost_eq(player.current_height(), movement.stand_height, 0.01)


func test_cannot_stand_up_under_low_ceiling() -> void:
	# 서쪽 코스의 낮은 터널(z -28 ~ -34) 입구에서 앉아 들어간다.
	player.teleport(Vector3(-16.0, 0.05, -26.5), 0.0)
	Input.action_press(&"crouch")
	await wait_seconds(0.4)
	Input.action_press(&"move_forward")
	await wait_seconds(1.6)
	Input.action_release(&"move_forward")
	Input.action_release(&"crouch")
	await wait_seconds(0.5)
	assert_between(player.global_position.z, -33.5, -28.5, "터널 안에 있어야 한다")
	assert_true(player.is_crouching, "천장이 낮으면 일어설 수 없다")
	assert_almost_eq(player.current_height(), movement.crouch_height, 0.01)


func test_jump_leaves_floor_and_lands() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	watch_signals(player)
	var floor_y: float = player.global_position.y
	Input.action_press(&"jump")
	await wait_seconds(0.25)
	assert_false(player.is_on_floor())
	assert_gt(player.global_position.y, floor_y + 0.3)
	Input.action_release(&"jump")
	await wait_seconds(1.0)
	assert_true(player.is_on_floor())
	assert_signal_emitted(player, "jumped")
	assert_signal_emitted(player, "landed")


func test_slide_from_sprint() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	watch_signals(player)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_seconds(0.8)
	Input.action_press(&"crouch")
	await wait_physics_frames(4)
	assert_true(player.is_sliding)
	assert_gt(player.horizontal_speed(), movement.sprint_speed, "슬라이딩 시작 시 가속")
	assert_lt(player.current_height(), movement.stand_height)
	await wait_seconds(movement.slide_max_duration + 0.3)
	assert_false(player.is_sliding)
	assert_signal_emitted(player, "slide_started")
	assert_signal_emitted(player, "slide_ended")


func test_lean_shifts_and_rolls_camera() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	await wait_physics_frames(5)
	var rest_x: float = player.camera.global_position.x
	Input.action_press(&"lean_right")
	await wait_seconds(0.5)
	assert_almost_eq(player.current_lean(), 1.0, 0.01)
	assert_almost_eq(player.camera.global_position.x - rest_x, movement.lean_offset, 0.05)
	assert_lt(player.camera.global_rotation.z, -0.1, "오른쪽으로 기운다")
	Input.action_release(&"lean_right")
	await wait_seconds(0.5)
	assert_almost_eq(player.camera.global_position.x, rest_x, 0.02)


func test_headshots_drop_target_and_it_resets() -> void:
	var target: RangeTarget = stage.get_node("Targets/Target_10m_1")
	watch_signals(EventBus)
	await _place_looking_at(Vector3(target.global_position.x, 0.05, -5.0), target.global_position + Vector3(0.0, 1.6, 0.0))
	Input.action_press(&"aim")
	await wait_seconds(0.4)
	Input.action_press(&"fire")
	await wait_seconds(0.4)
	Input.action_release(&"fire")
	assert_true(target.is_down, "머리를 맞혀 쓰러뜨린다")
	assert_signal_emitted(EventBus, "hit_confirmed")
	assert_signal_emitted_with_parameters(EventBus, "target_destroyed", [target])
	assert_lt(weapon.ammo_in_magazine, weapon.data.magazine_size)
	await wait_seconds(target.data.reset_delay + target.data.fall_time * 2.0 + 0.3)
	assert_false(target.is_down, "잠시 뒤 다시 선다")
	assert_eq(target.health.current_health, target.data.max_health)


func test_body_shot_does_base_damage() -> void:
	var target: RangeTarget = stage.get_node("Targets/Target_10m_2")
	await _place_looking_at(Vector3(target.global_position.x, 0.05, -5.0), target.global_position + Vector3(0.0, 1.075, 0.0))
	weapon.data = weapon.data.duplicate()
	weapon.data.automatic = false
	Input.action_press(&"aim")
	await wait_seconds(0.4)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size - 1)
	assert_almost_eq(target.health.current_health, target.data.max_health - weapon.data.damage, 0.01)


func test_recoil_moves_camera_while_firing() -> void:
	await _place_looking_at(OPEN_FLOOR, OPEN_FLOOR + Vector3(0.0, 1.65, -20.0))
	var rest_pitch: float = player.camera.global_rotation.x
	Input.action_press(&"fire")
	await wait_seconds(0.5)
	assert_gt(player.camera.global_rotation.x, rest_pitch + deg_to_rad(1.0), "연사 중 시점이 올라간다")
	Input.action_release(&"fire")
	await wait_seconds(1.5)
	assert_almost_eq(player.camera.global_rotation.x, rest_pitch, deg_to_rad(0.2), "사격을 멈추면 복귀")


func test_aiming_narrows_fov_and_slows_movement() -> void:
	player.teleport(OPEN_FLOOR, 0.0)
	Input.action_press(&"aim")
	Input.action_press(&"move_forward")
	await wait_seconds(0.8)
	assert_almost_eq(player.camera.fov, Settings.fov * weapon.data.ads_fov_multiplier, 0.5)
	assert_almost_eq(player.horizontal_speed(), movement.walk_speed * weapon.data.ads_move_multiplier, 0.2)


func test_wall_hit_leaves_pooled_impact_mark() -> void:
	var pool: ImpactPool = stage.get_node("ImpactPool")
	assert_eq(pool.active_count(), 0)
	await _place_looking_at(OPEN_FLOOR, Vector3(0.0, 2.0, 14.0))
	Input.action_press(&"fire")
	await wait_seconds(0.3)
	Input.action_release(&"fire")
	assert_gt(pool.active_count(), 0)
	assert_lte(pool.active_count(), pool.data.pool_size)


func test_hud_shows_ammo_health_and_reload() -> void:
	var hud: Hud = stage.get_node("Hud")
	var magazine: Label = hud.get_node("%Magazine")
	var reload: Label = hud.get_node("%Reload")
	assert_eq(magazine.text, str(weapon.data.magazine_size))
	assert_eq((hud.get_node("%Reserve") as Label).text, "/ %d" % weapon.data.reserve_ammo_start)
	assert_eq((hud.get_node("%HealthValue") as Label).text, "100")
	assert_eq((hud.get_node("%WeaponName") as Label).text, weapon.data.display_name)
	await _place_looking_at(OPEN_FLOOR, Vector3(0.0, 2.0, 14.0))
	Input.action_press(&"fire")
	await wait_seconds(0.3)
	Input.action_release(&"fire")
	assert_eq(magazine.text, str(weapon.ammo_in_magazine))
	assert_false(reload.visible)
	Input.action_press(&"reload")
	await wait_physics_frames(3)
	Input.action_release(&"reload")
	assert_true(reload.visible, "재장전 중 표시")
	await wait_seconds(weapon.data.reload_time + 0.3)
	assert_false(reload.visible)
	assert_eq(magazine.text, str(weapon.data.magazine_size))
