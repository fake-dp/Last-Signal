extends GutTest
## 방탄판 흡수와 체력 자동회복.

var stats: PlayerStatsData
var health: HealthComponent
var vitals: PlayerVitals


func before_each() -> void:
	stats = PlayerStatsData.new()
	stats.max_health = 100.0
	stats.regen_delay = 0.2
	stats.regen_rate = 200.0
	stats.regen_cap_ratio = 0.6
	stats.max_armor_plates = 3
	stats.start_armor_plates = 1
	stats.armor_plate_health = 50.0
	health = HealthComponent.new()
	add_child_autofree(health)
	health.setup(stats.max_health)
	vitals = PlayerVitals.new()
	add_child_autofree(vitals)
	vitals.setup(stats, health)


func after_each() -> void:
	GameState.set_difficulty(GameState.Difficulty.NORMAL)


func _hit(amount: float) -> bool:
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	return vitals.apply_damage(info)


func test_armor_absorbs_before_health() -> void:
	_hit(30.0)
	assert_eq(health.current_health, 100.0)
	assert_eq(vitals.armor_plates, 1)
	assert_almost_eq(vitals.top_plate_health, 20.0, 0.001)


func test_damage_overflows_broken_plate_into_health() -> void:
	_hit(70.0)
	assert_eq(vitals.armor_plates, 0)
	assert_almost_eq(health.current_health, 80.0, 0.001)


func test_multiple_plates_break_in_order() -> void:
	assert_eq(vitals.add_armor_plates(5), 2, "최대 3장까지만")
	assert_eq(vitals.armor_plates, 3)
	_hit(120.0)
	assert_eq(vitals.armor_plates, 1)
	assert_almost_eq(vitals.top_plate_health, 30.0, 0.001)
	assert_eq(health.current_health, 100.0)


func test_lethal_damage_reports_death() -> void:
	watch_signals(EventBus)
	assert_true(_hit(500.0))
	assert_false(health.is_alive())
	assert_signal_emitted(EventBus, "player_damaged")


func test_regen_starts_after_delay_and_stops_at_cap() -> void:
	# 프레임이 한 번 길게 끊겨도 흔들리지 않게 지연을 넉넉히 둔다.
	stats.regen_delay = 0.8
	_hit(50.0 + 80.0)
	assert_almost_eq(health.current_health, 20.0, 0.001)
	await wait_seconds(0.1)
	assert_almost_eq(health.current_health, 20.0, 0.001, "지연 시간 전에는 회복하지 않는다")
	await wait_seconds(1.3)
	assert_almost_eq(health.current_health, 60.0, 0.001, "최대 체력의 60%까지만 회복")


func test_no_regen_above_cap() -> void:
	_hit(50.0 + 20.0)
	await wait_seconds(0.5)
	assert_almost_eq(health.current_health, 80.0, 0.001)


func test_no_regen_on_nightmare() -> void:
	GameState.set_difficulty(GameState.Difficulty.NIGHTMARE)
	_hit(50.0 + 80.0)
	await wait_seconds(0.5)
	assert_almost_eq(health.current_health, 20.0, 0.001)
