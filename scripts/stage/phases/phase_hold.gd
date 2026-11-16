class_name PhaseHold
extends PhaseRunner
## 방어: 정해진 웨이브를 전부 막아내면 완료.

var _wave: int = 0
var _total: int = 0
var _remaining: int = 0


func _on_begin() -> void:
	_wave = 0
	_total = data.wave_set.waves.size()
	_remaining = 0
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemies_remaining_changed.connect(_on_remaining_changed)
	EventBus.waves_completed.connect(_on_waves_completed)
	director.start(data.wave_set, anchor.spawn_points, false)


func _on_end() -> void:
	EventBus.wave_started.disconnect(_on_wave_started)
	EventBus.enemies_remaining_changed.disconnect(_on_remaining_changed)
	EventBus.waves_completed.disconnect(_on_waves_completed)


func detail() -> String:
	if _wave == 0:
		return "적 접근 중"
	return "웨이브 %d / %d  ·  남은 적 %d" % [_wave, _total, _remaining]


func _on_wave_started(index: int, total: int) -> void:
	_wave = index
	_total = total
	EventBus.announcement.emit("웨이브 %d / %d" % [index, total])


func _on_remaining_changed(remaining: int) -> void:
	_remaining = remaining


func _on_waves_completed() -> void:
	completed = true
