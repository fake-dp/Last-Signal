extends GutTest
## Weapon 로직(연사·탄약·재장전·반동·퍼짐)을 씬 트리 없이 tick() 으로 검증.

const STEP: float = 1.0 / 60.0

var weapon: Weapon


func before_each() -> void:
	var data: WeaponData = WeaponData.new()
	data.automatic = true
	data.damage = 10.0
	data.fire_rate_rpm = 600.0
	data.magazine_size = 10
	data.reserve_ammo_start = 15
	data.reserve_ammo_max = 30
	data.reload_time = 1.0
	data.reload_time_empty = 1.5
	data.recoil_pattern = PackedVector2Array([Vector2(0.0, 1.0)])
	data.recoil_snappiness = 30.0
	data.recoil_recovery_delay = 0.1
	data.recoil_recovery_speed = 10.0
	data.recoil_pattern_reset_time = 0.3
	data.recoil_ads_multiplier = 0.5
	data.spread_hip = 2.0
	data.spread_ads = 0.2
	data.spread_move_penalty = 1.0
	data.spread_air_penalty = 3.0
	data.ads_time = 0.2
	weapon = Weapon.new()
	weapon.data = data
	weapon.initialize()
	autofree(weapon)


func _run(seconds: float) -> void:
	var steps: int = roundi(seconds / STEP)
	for i: int in steps:
		weapon.tick(STEP)


func test_starts_with_full_magazine() -> void:
	assert_eq(weapon.ammo_in_magazine, 10)
	assert_eq(weapon.reserve_ammo, 15)


func test_first_shot_is_immediate() -> void:
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_eq(weapon.ammo_in_magazine, 9)


func test_automatic_fire_rate() -> void:
	watch_signals(weapon)
	weapon.set_trigger(true)
	_run(0.5)
	# 600rpm = 초당 10발 → 0.5초에 5~6발
	assert_between(get_signal_emit_count(weapon, "fired"), 5, 6)


func test_semi_auto_fires_once_per_press() -> void:
	weapon.data.automatic = false
	weapon.set_trigger(true)
	_run(0.5)
	assert_eq(weapon.ammo_in_magazine, 9)
	weapon.set_trigger(false)
	weapon.tick(STEP)
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_eq(weapon.ammo_in_magazine, 8)


func test_blocked_weapon_does_not_fire() -> void:
	weapon.blocked = true
	weapon.set_trigger(true)
	_run(0.3)
	assert_eq(weapon.ammo_in_magazine, 10)


func test_empty_magazine_dry_fires_and_auto_reloads() -> void:
	weapon.set_trigger(true)
	_run(1.2)
	assert_eq(weapon.ammo_in_magazine, 0)
	weapon.set_trigger(false)
	weapon.tick(STEP)
	watch_signals(weapon)
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_signal_emitted(weapon, "dry_fired")
	assert_true(weapon.is_reloading)


func test_reload_moves_ammo_from_reserve() -> void:
	weapon.set_trigger(true)
	_run(0.35)
	weapon.set_trigger(false)
	var used: int = 10 - weapon.ammo_in_magazine
	assert_gt(used, 0)
	assert_true(weapon.request_reload())
	_run(0.9)
	assert_true(weapon.is_reloading, "1.0초 재장전이 아직 안 끝남")
	_run(0.2)
	assert_false(weapon.is_reloading)
	assert_eq(weapon.ammo_in_magazine, 10)
	assert_eq(weapon.reserve_ammo, 15 - used)


func test_empty_reload_takes_longer() -> void:
	weapon.ammo_in_magazine = 0
	watch_signals(weapon)
	weapon.request_reload()
	assert_signal_emitted_with_parameters(weapon, "reload_started", [1.5])


func test_reload_limited_by_reserve() -> void:
	weapon.ammo_in_magazine = 0
	weapon.reserve_ammo = 4
	weapon.request_reload()
	_run(1.6)
	assert_eq(weapon.ammo_in_magazine, 4)
	assert_eq(weapon.reserve_ammo, 0)
	assert_false(weapon.request_reload(), "예비탄이 없으면 재장전 불가")


func test_cannot_fire_or_reload_again_while_reloading() -> void:
	weapon.ammo_in_magazine = 5
	weapon.request_reload()
	assert_false(weapon.request_reload())
	weapon.set_trigger(true)
	_run(0.3)
	assert_eq(weapon.ammo_in_magazine, 5)


func test_full_magazine_cannot_reload() -> void:
	assert_false(weapon.request_reload())


func test_add_reserve_ammo_clamps_to_max() -> void:
	assert_eq(weapon.add_reserve_ammo(100), 15)
	assert_eq(weapon.reserve_ammo, 30)


func test_recoil_kicks_up_then_recovers() -> void:
	weapon.set_trigger(true)
	_run(0.3)
	weapon.set_trigger(false)
	assert_gt(weapon.recoil_offset.y, 1.0, "연사하면 총구가 올라간다")
	_run(1.5)
	assert_almost_eq(weapon.recoil_offset.y, 0.0, 0.05, "멈추면 복귀한다")


func test_recoil_is_smaller_when_aiming() -> void:
	weapon.set_trigger(true)
	_run(0.3)
	var hip_recoil: float = weapon.recoil_offset.y
	weapon.set_trigger(false)
	weapon.initialize()
	weapon.set_aiming(true)
	_run(0.4)
	assert_almost_eq(weapon.ads_blend, 1.0, 0.001)
	weapon.set_trigger(true)
	_run(0.3)
	assert_lt(weapon.recoil_offset.y, hip_recoil * 0.7)


func test_ads_blend_takes_ads_time() -> void:
	weapon.set_aiming(true)
	_run(0.1)
	assert_almost_eq(weapon.ads_blend, 0.5, 0.05)
	_run(0.15)
	assert_eq(weapon.ads_blend, 1.0)
	weapon.set_aiming(false)
	_run(0.25)
	assert_eq(weapon.ads_blend, 0.0)


func test_spread_depends_on_state() -> void:
	assert_almost_eq(weapon.current_spread(), 2.0, 0.001)
	weapon.move_factor = 1.0
	assert_almost_eq(weapon.current_spread(), 3.0, 0.001)
	weapon.airborne = true
	assert_almost_eq(weapon.current_spread(), 6.0, 0.001)
	weapon.move_factor = 0.0
	weapon.airborne = false
	weapon.set_aiming(true)
	_run(0.3)
	assert_almost_eq(weapon.current_spread(), 0.2, 0.001)


func test_spread_direction_stays_inside_cone() -> void:
	weapon.rng.seed = 1234
	var limit: float = deg_to_rad(weapon.current_spread()) + 0.0001
	for i: int in 200:
		var direction: Vector3 = weapon._spread_direction(Basis.IDENTITY)
		assert_lte(direction.angle_to(Vector3.FORWARD), limit)


func test_pellets_use_one_round_per_shot() -> void:
	weapon.data.pellets = 8
	weapon.data.automatic = false
	watch_signals(weapon)
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_eq(weapon.ammo_in_magazine, 9)
	assert_signal_emit_count(weapon, "fired", 1)


func test_per_round_reload_loads_one_at_a_time() -> void:
	weapon.data.reload_per_round = true
	weapon.data.reload_time = 0.5
	weapon.data.reload_time_empty = 0.8
	weapon.ammo_in_magazine = 0
	weapon.reserve_ammo = 3
	watch_signals(weapon)
	weapon.request_reload()
	_run(0.7)
	assert_eq(weapon.ammo_in_magazine, 0, "빈 상태의 첫 발은 더 오래 걸린다")
	_run(0.2)
	assert_eq(weapon.ammo_in_magazine, 1)
	assert_true(weapon.is_reloading)
	_run(0.5)
	assert_eq(weapon.ammo_in_magazine, 2)
	_run(0.6)
	assert_eq(weapon.ammo_in_magazine, 3)
	assert_false(weapon.is_reloading, "예비탄이 떨어지면 끝난다")
	assert_eq(weapon.reserve_ammo, 0)
	assert_signal_emit_count(weapon, "reload_finished", 1)


func test_per_round_reload_can_be_interrupted_by_firing() -> void:
	weapon.data.reload_per_round = true
	weapon.data.automatic = false
	weapon.data.reload_time = 0.5
	weapon.ammo_in_magazine = 2
	weapon.request_reload()
	_run(0.6)
	assert_eq(weapon.ammo_in_magazine, 3)
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_false(weapon.is_reloading, "쏘려고 하면 장전을 끊는다")
	weapon.set_trigger(false)
	weapon.tick(STEP)
	weapon.set_trigger(true)
	weapon.tick(STEP)
	assert_eq(weapon.ammo_in_magazine, 2)


func test_cancel_reload_keeps_ammo() -> void:
	weapon.ammo_in_magazine = 4
	weapon.request_reload()
	_run(0.3)
	weapon.cancel_reload()
	assert_false(weapon.is_reloading)
	assert_eq(weapon.ammo_in_magazine, 4)

