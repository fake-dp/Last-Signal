extends Node
## 무전 자막 시스템. 대사를 줄 세워 한 줄씩 띄운다 (EventBus.radio_line_changed → HUD).
## 음성은 없고(추후) 자막만. 잡음 효과음 자리는 AudioManager 로 연결돼 있다.

## duration 이 0인 대사의 표시 시간 = 기본 + 글자 수 × 글자당 시간.
const AUTO_BASE_SECONDS: float = 1.6
const AUTO_SECONDS_PER_CHAR: float = 0.075
## 대사 사이 간격.
const GAP_SECONDS: float = 0.35

var static_sound: AudioStream = null

var _queue: Array[RadioLine] = []
var _current: RadioLine = null
var _timer: float = 0.0
var _gap: float = 0.0


func say(line: RadioLine) -> void:
	if line != null:
		_queue.append(line)


func say_all(lines: Array[RadioLine]) -> void:
	for line: RadioLine in lines:
		say(line)


## 대기 중인 대사와 현재 자막을 모두 지운다.
func clear() -> void:
	_queue.clear()
	_gap = 0.0
	if _current != null:
		_current = null
		EventBus.radio_line_changed.emit("", "")


func is_speaking() -> bool:
	return _current != null or not _queue.is_empty()


func current_line() -> RadioLine:
	return _current


static func duration_of(line: RadioLine) -> float:
	if line.duration > 0.0:
		return line.duration
	return AUTO_BASE_SECONDS + AUTO_SECONDS_PER_CHAR * line.text.length()


func _process(delta: float) -> void:
	if _current != null:
		_timer -= delta
		if _timer <= 0.0:
			_current = null
			_gap = GAP_SECONDS
			EventBus.radio_line_changed.emit("", "")
		return
	if _gap > 0.0:
		_gap -= delta
		return
	if not _queue.is_empty():
		_current = _queue.pop_front()
		_timer = duration_of(_current)
		AudioManager.play_2d(static_sound, AudioManager.BUS_RADIO)
		EventBus.radio_line_changed.emit(_current.speaker, _current.text)
