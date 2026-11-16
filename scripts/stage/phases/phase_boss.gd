class_name PhaseBoss
extends PhaseRunner
## 보스전: 맵의 SentryPoint 자리에 보스를 내놓고, EventBus.boss_defeated 가 오면 완료. 그동안 배경 적이 나올 수 있다.

var boss: Enemy = null

var _defeated: bool = false
var _event_said: bool = false


func _owns_sentries() -> bool:
	return true


func _on_begin() -> void:
	_defeated = false
	_event_said = false
	# 첫 SentryPoint 가 보스. 나머지는 함께 나오는 대상(최종전의 크로우).
	boss = null
	for point: SentryPoint in anchor.sentry_points:
		var spawned: Enemy = pool.spawn(point.enemy_scene, point.global_position, player, false, point.global_rotation.y)
		if boss == null:
			boss = spawned
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.boss_health_changed.emit(boss.data.display_name, boss.health.current_health, boss.health.max_health)
	_start_background_waves()


func _on_end() -> void:
	EventBus.boss_defeated.disconnect(_on_boss_defeated)
	EventBus.boss_phase_changed.disconnect(_on_boss_phase_changed)


func detail() -> String:
	if boss == null:
		return ""
	return "%s  체력 %d%%" % [boss.data.display_name, ceili(boss.health.current_health / boss.health.max_health * 100.0)]


func _on_boss_defeated() -> void:
	_defeated = true
	completed = true


func _on_boss_phase_changed(_phase: int) -> void:
	if not _event_said:
		_event_said = true
		Radio.say_all(data.radio_on_event)
