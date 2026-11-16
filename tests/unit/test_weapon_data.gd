extends GutTest
## WeaponData 계산 함수와 실제 무기 데이터 정합성.

const RIFLE: WeaponData = preload("res://data/weapons/vk4_rifle.tres")


func _make_data() -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.damage = 40.0
	data.head_multiplier = 2.0
	data.body_multiplier = 1.0
	data.limb_multiplier = 0.75
	data.falloff_start = 10.0
	data.falloff_end = 30.0
	data.falloff_min_multiplier = 0.5
	data.fire_rate_rpm = 600.0
	data.recoil_pattern = PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.5, 0.5)])
	return data


func test_shot_interval_from_rpm() -> void:
	assert_almost_eq(_make_data().shot_interval(), 0.1, 0.0001)


func test_zone_multipliers() -> void:
	var data: WeaponData = _make_data()
	assert_eq(data.damage_for(Hitbox.Zone.HEAD, 0.0), 80.0)
	assert_eq(data.damage_for(Hitbox.Zone.BODY, 0.0), 40.0)
	assert_eq(data.damage_for(Hitbox.Zone.LIMB, 0.0), 30.0)


func test_damage_falloff() -> void:
	var data: WeaponData = _make_data()
	assert_eq(data.falloff_multiplier(5.0), 1.0, "감쇠 시작 전")
	assert_almost_eq(data.falloff_multiplier(20.0), 0.75, 0.0001, "중간")
	assert_almost_eq(data.falloff_multiplier(100.0), 0.5, 0.0001, "최소 배율에서 멈춤")


func test_recoil_pattern_repeats_last() -> void:
	var data: WeaponData = _make_data()
	assert_eq(data.recoil_at(0), Vector2(0.0, 1.0))
	assert_eq(data.recoil_at(9), Vector2(0.5, 0.5))
	assert_eq(WeaponData.new().recoil_at(3), Vector2.ZERO)


func test_rifle_data_is_sane() -> void:
	assert_gt(RIFLE.damage, 0.0)
	assert_gt(RIFLE.fire_rate_rpm, 0.0)
	assert_gt(RIFLE.magazine_size, 0)
	assert_gt(RIFLE.reload_time_empty, RIFLE.reload_time, "빈 탄창 재장전이 더 길다")
	assert_lt(RIFLE.spread_ads, RIFLE.spread_hip, "조준 사격이 더 정확하다")
	assert_lt(RIFLE.ads_fov_multiplier, 1.0)
	assert_eq(RIFLE.recoil_pattern.size(), RIFLE.magazine_size)
	assert_almost_eq(RIFLE.head_multiplier, 2.0, 0.001)
	assert_almost_eq(RIFLE.limb_multiplier, 0.75, 0.001)
	assert_ne(RIFLE.display_name, "")
