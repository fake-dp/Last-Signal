class_name PhaseStealth
extends PhaseRunner
## 잠입: 대기 중인 적(SentryPoint)에게 들키지 않고 도착 지점까지 간다.
## 들켜도 실패는 아니다 — 모든 보초가 달려들고 증원 웨이브가 온다.

var detected: bool = false

var _sentries: Array[Enemy] = []


func _owns_sentries() -> bool:
	return true


func _on_begin() -> void:
	detected = false
	_sentries.clear()
	anchor.goal_zone.active = true
	for point: SentryPoint in anchor.sentry_points:
		_sentries.append(pool.spawn(point.enemy_scene, point.global_position, player, true, point.global_rotation.y))
	EventBus.enemy_alerted.connect(_on_enemy_alerted)


func _on_end() -> void:
	EventBus.enemy_alerted.disconnect(_on_enemy_alerted)
	anchor.goal_zone.active = false


func _on_tick(_delta: float) -> void:
	if anchor.goal_zone.contains(player):
		completed = true


func detail() -> String:
	if detected:
		return "발각됨  ·  증원 접근 중"
	var alertness: float = 0.0
	for sentry: Enemy in _sentries:
		if sentry.state == Enemy.State.IDLE:
			alertness = maxf(alertness, sentry.detection)
	return "발각되지 않음  ·  경계 %d%%" % roundi(alertness * 100.0)


func has_marker() -> bool:
	return true


func marker_position() -> Vector3:
	return anchor.goal_zone.global_position


func _on_enemy_alerted(_enemy: Node) -> void:
	if detected:
		return
	detected = true
	for sentry: Enemy in _sentries:
		sentry.alert()
	EventBus.announcement.emit("발각됨")
	Radio.say_all(data.radio_on_event)
	_start_background_waves()
