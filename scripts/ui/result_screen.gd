class_name ResultScreen
extends CanvasLayer
## 결과 화면. 성공: 기록(시간·처치·명중률·재시도) 표시. 실패: 사유와 체크포인트 재시작 안내.

signal accepted

@export var accent_color: Color = Color(1.0, 0.45, 0.1)
@export var text_color: Color = Color(0.92, 0.94, 0.94)
## 떠오른 직후 실수로 넘기지 않게 입력을 받지 않는 시간(초).
@export var input_delay: float = 0.6

var _opened_at: int = 0

@onready var _title: Label = %ResultTitle
@onready var _subtitle: Label = %ResultSubtitle
@onready var _stats: Label = %ResultStats
@onready var _values: Label = %ResultValues
@onready var _hint: Label = %ResultHint


func _ready() -> void:
	visible = false


func open_success(stage: StageData, stats: StageStats) -> void:
	_title.text = "임무 완료"
	_title.add_theme_color_override(&"font_color", text_color)
	_subtitle.text = "%s  %s" % [stage.id, stage.title]
	var extra: StageExtraData = PlayerProfile.CATALOG.extra(stage.id)
	var challenge: String = extra.challenge_text if extra != null else "도전 과제"
	_stats.text = "소요 시간\n처치\n헤드샷 처치\n명중률\n재시도\n\n획득 크레딧\n획득 부품\n\n난이도\n클리어\n어려움 이상으로 클리어\n%s" % challenge
	_values.text = "%s\n%d\n%d\n%d%%\n%d\n\n%d\n%d\n\n%s\n%s\n%s\n%s" % [
		stats.time_text(), stats.kills, stats.headshot_kills, roundi(stats.accuracy() * 100.0), stats.deaths,
		stats.credits, stats.parts, GameState.rules().display_name,
		_star_text(stats.stars, PlayerProfile.STAR_CLEAR), _star_text(stats.stars, PlayerProfile.STAR_HARD),
		_star_text(stats.stars, PlayerProfile.STAR_CHALLENGE)]
	_hint.text = "Enter  엔딩으로" if stage.is_finale else "Enter  정비로"
	_show()


func _star_text(mask: int, bit: int) -> String:
	return "달성" if mask & bit != 0 else "—"


## retries_left: 이 국면에서 남은 체크포인트 횟수(-1 = 제한 없음, 0 = 처음부터 다시).
func open_failure(reason: String, retries_left: int = -1) -> void:
	_title.text = reason
	_title.add_theme_color_override(&"font_color", accent_color)
	_subtitle.text = "임무 실패"
	_stats.text = ""
	_values.text = ""
	if retries_left == 0:
		_hint.text = "Enter  스테이지 처음부터 다시 시작"
	elif retries_left > 0:
		_hint.text = "Enter  체크포인트에서 다시 시작  (남은 횟수 %d)" % retries_left
	else:
		_hint.text = "Enter  체크포인트에서 다시 시작"
	_show()


func _show() -> void:
	_opened_at = Time.get_ticks_msec()
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_accept"):
		return
	if Time.get_ticks_msec() - _opened_at < int(input_delay * 1000.0):
		return
	visible = false
	get_viewport().set_input_as_handled()
	accepted.emit()
