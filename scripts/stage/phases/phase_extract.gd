class_name PhaseExtract
extends PhaseRunner
## 탈출: 정해진 시간 동안 버틴 뒤, 탈출 지점(GoalZone)이 있으면 그곳에 들어가야 완료.

var time_left: float = 0.0

var _arrived: bool = false


func _on_begin() -> void:
	time_left = data.duration
	_arrived = false
	_start_background_waves()


func _on_end() -> void:
	if anchor.goal_zone != null:
		anchor.goal_zone.active = false


func _on_tick(delta: float) -> void:
	if not _arrived:
		time_left -= delta
		if time_left > 0.0:
			return
		time_left = 0.0
		_arrived = true
		Radio.say_all(data.radio_on_event)
		if anchor.goal_zone == null:
			completed = true
			return
		anchor.goal_zone.active = true
		EventBus.announcement.emit("탈출 지점으로 이동")
	if anchor.goal_zone.contains(player):
		completed = true


func detail() -> String:
	if _arrived:
		return "탈출 지점으로 이동"
	var seconds: int = ceili(time_left)
	return "도착까지 %d:%02d" % [seconds / 60, seconds % 60]


func has_marker() -> bool:
	return _arrived and anchor.goal_zone != null


func marker_position() -> Vector3:
	return anchor.goal_zone.global_position
