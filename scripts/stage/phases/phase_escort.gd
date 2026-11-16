class_name PhaseEscort
extends PhaseRunner
## 호위: 호위 대상이 경로 끝까지 가면 완료, 죽으면 실패(체크포인트부터 다시).
## 생성되는 적의 일부는 호위 대상을 노린다.

func _on_begin() -> void:
	var escort: EscortUnit = anchor.escort
	escort.begin(player)
	_start_background_waves()
	director.alt_target = escort
	director.alt_target_ratio = data.escort_target_ratio


func _on_end() -> void:
	anchor.escort.stop()


func _on_tick(_delta: float) -> void:
	var escort: EscortUnit = anchor.escort
	if not escort.is_alive():
		_fail("%s 사망" % escort.data.display_name)
	elif escort.has_arrived():
		completed = true


func detail() -> String:
	var escort: EscortUnit = anchor.escort
	return "진행 %d%%  ·  %s 체력 %d" % [
		roundi(escort.progress_ratio() * 100.0), escort.data.display_name, ceili(escort.health.current_health)]


func has_marker() -> bool:
	return true


func marker_position() -> Vector3:
	return anchor.escort.global_position + Vector3(0.0, 2.0, 0.0)
