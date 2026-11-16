class_name PhasePush
extends PhaseRunner
## 돌파: 도착 지점(GoalZone)에 들어가면 완료. 가는 길에 적이 나온다.

func _on_begin() -> void:
	anchor.goal_zone.active = true
	_start_background_waves()


func _on_end() -> void:
	anchor.goal_zone.active = false


func _on_tick(_delta: float) -> void:
	if anchor.goal_zone.contains(player):
		completed = true


func detail() -> String:
	return "목표까지 %dm" % roundi(player.global_position.distance_to(anchor.goal_zone.global_position))


func has_marker() -> bool:
	return true


func marker_position() -> Vector3:
	return anchor.goal_zone.global_position
