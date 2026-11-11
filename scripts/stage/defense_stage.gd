class_name DefenseStage
extends Node3D
## 방어 국면 그레이박스 맵의 진행: 웨이브 안내, 성공/실패 판정, 다시 시작.
## M3에서 ObjectiveTracker · 체크포인트 · 결과 화면으로 대체된다.

@export var director: WaveDirector

var finished: bool = false


func _ready() -> void:
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.waves_completed.connect(_on_waves_completed)
	EventBus.player_died.connect(_on_player_died)


func _unhandled_input(event: InputEvent) -> void:
	if finished and event.is_action_pressed(&"ui_accept") and get_tree().current_scene == self:
		get_tree().reload_current_scene()


func _on_wave_started(index: int, total: int) -> void:
	EventBus.announcement.emit("웨이브 %d / %d" % [index, total])


func _on_wave_cleared(index: int, total: int) -> void:
	if index < total:
		EventBus.announcement.emit("웨이브 %d 방어 — 보급 상자 개방" % index)


func _on_waves_completed() -> void:
	finished = true
	EventBus.stage_result.emit(true, "방어 성공")


func _on_player_died() -> void:
	if finished:
		return
	finished = true
	director.stop()
	EventBus.stage_result.emit(false, "사망")
