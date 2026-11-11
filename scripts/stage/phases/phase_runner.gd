class_name PhaseRunner
extends RefCounted
## 국면 한 종류의 진행 규칙. StageController 가 begin → tick … → end 순서로 부른다.
## 종류별 스크립트는 _on_begin / _on_tick / _on_end / detail / marker 를 덮어쓴다.

var data: PhaseData
var anchor: PhaseAnchor
var director: WaveDirector
var pool: EnemyPool
var player: PlayerController

var completed: bool = false
var failed: bool = false
var fail_reason: String = ""


static func create(kind: PhaseData.Kind) -> PhaseRunner:
	match kind:
		PhaseData.Kind.HOLD:
			return PhaseHold.new()
		PhaseData.Kind.SEARCH:
			return PhaseSearch.new()
		PhaseData.Kind.PUSH:
			return PhasePush.new()
		PhaseData.Kind.ESCORT:
			return PhaseEscort.new()
		PhaseData.Kind.STEALTH:
			return PhaseStealth.new()
		PhaseData.Kind.BOSS:
			return PhaseBoss.new()
		_:
			return PhaseExtract.new()


func begin() -> void:
	completed = false
	failed = false
	_on_begin()


func tick(delta: float) -> void:
	if not completed and not failed:
		_on_tick(delta)


func end() -> void:
	director.stop()
	_on_end()


## HUD 목표 아래에 붙는 진행 상황 문구.
func detail() -> String:
	return ""


## 목표 위치 표시가 필요하면 true.
func has_marker() -> bool:
	return false


func marker_position() -> Vector3:
	return Vector3.ZERO


func _on_begin() -> void:
	pass


func _on_tick(_delta: float) -> void:
	pass


func _on_end() -> void:
	pass


## 배경 적(국면 완료 조건이 아닌 웨이브)을 돌린다.
func _start_background_waves() -> void:
	if data.wave_set != null and not data.wave_set.waves.is_empty():
		director.start(data.wave_set, anchor.spawn_points, data.loop_waves)


func _fail(reason: String) -> void:
	failed = true
	fail_reason = reason
