extends GutTest
## HealthComponent · Hitbox 피해 흐름.

var health: HealthComponent


func before_each() -> void:
	health = HealthComponent.new()
	add_child_autofree(health)
	health.setup(100.0)


func _damage(amount: float) -> DamageInfo:
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	return info


func test_damage_reduces_health() -> void:
	watch_signals(health)
	assert_false(health.apply_damage(_damage(30.0)))
	assert_eq(health.current_health, 70.0)
	assert_signal_emitted(health, "damaged")
	assert_signal_emitted_with_parameters(health, "health_changed", [70.0, 100.0])


func test_dies_once_and_ignores_further_damage() -> void:
	watch_signals(health)
	assert_true(health.apply_damage(_damage(150.0)))
	assert_eq(health.current_health, 0.0)
	assert_false(health.apply_damage(_damage(10.0)))
	assert_signal_emit_count(health, "died", 1)


func test_heal_clamps_to_max() -> void:
	health.apply_damage(_damage(50.0))
	health.heal(80.0)
	assert_eq(health.current_health, 100.0)


func test_reset_revives() -> void:
	health.apply_damage(_damage(100.0))
	health.reset()
	assert_true(health.is_alive())
	assert_eq(health.current_health, 100.0)


func test_hitbox_forwards_damage_with_zone() -> void:
	var hitbox: Hitbox = Hitbox.new()
	hitbox.zone = Hitbox.Zone.HEAD
	hitbox.health = health
	add_child_autofree(hitbox)
	var info: DamageInfo = _damage(100.0)
	assert_true(hitbox.apply_hit(info))
	assert_eq(info.zone, Hitbox.Zone.HEAD)


func test_hitbox_without_health_is_harmless() -> void:
	var hitbox: Hitbox = Hitbox.new()
	add_child_autofree(hitbox)
	assert_false(hitbox.apply_hit(_damage(10.0)))


func test_hitbox_damage_multiplier_scales_damage() -> void:
	var armor: Hitbox = Hitbox.new()
	armor.health = health
	armor.damage_multiplier = 0.2
	add_child_autofree(armor)
	armor.apply_hit(_damage(50.0))
	assert_almost_eq(health.current_health, 90.0, 0.001, "방어구: 20%만")
	var weak: Hitbox = Hitbox.new()
	weak.health = health
	weak.damage_multiplier = 1.5
	add_child_autofree(weak)
	weak.apply_hit(_damage(20.0))
	assert_almost_eq(health.current_health, 60.0, 0.001, "약점: 1.5배")

