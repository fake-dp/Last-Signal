class_name BriefingScreen
extends CanvasLayer
## 스테이지 시작 전 브리핑 화면: 스테이지 번호·제목·장소, 상황 설명, 작전 목표(국면 순서).
## 지도·사진 카드는 실제 에셋이 들어오는 M9에서 채운다.

signal accepted

@onready var _number: Label = %StageNumber
@onready var _title: Label = %StageTitle
@onready var _location: Label = %StageLocation
@onready var _body: Label = %BriefingBody
@onready var _objectives: Label = %ObjectiveList

## 작전 정보 카드(난이도 · 도전 과제 · 수집품 · 기록). 목표 목록 아래에 붙는다.
var _info: Label


func _ready() -> void:
	visible = false
	var column: Control = _objectives.get_parent()
	column.add_child(MenuBuilder.spacer(0.0, 18.0))
	column.add_child(MenuBuilder.label("작전 정보", 18, MenuBuilder.DIM))
	column.add_child(MenuBuilder.rule())
	_info = MenuBuilder.label("", 22)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_constant_override(&"line_spacing", 12)
	column.add_child(_info)


func open(stage: StageData) -> void:
	_number.text = stage.id
	_title.text = stage.title
	_location.text = stage.location
	_body.text = stage.briefing
	var lines: PackedStringArray = PackedStringArray()
	for i: int in stage.phases.size():
		lines.append("%02d   %s" % [i + 1, stage.phases[i].objective])
	_objectives.text = "\n".join(lines)
	_info.text = info_text(stage)
	visible = true


## 난이도, 세 번째 별의 조건, 이 스테이지의 수집품·기록.
static func info_text(stage: StageData) -> String:
	var rows: PackedStringArray = PackedStringArray()
	rows.append("난이도   %s" % GameState.rules().display_name)
	var extra: StageExtraData = PlayerProfile.CATALOG.extra(stage.id)
	if extra != null:
		var done: bool = PlayerProfile.star_mask(stage.id) & PlayerProfile.STAR_CHALLENGE != 0
		rows.append("도전   %s%s" % [extra.challenge_text, "  (달성)" if done else ""])
		var found: int = 0
		for collectible: CollectibleData in extra.collectibles:
			if PlayerProfile.has_lore(collectible.id):
				found += 1
		rows.append("기록   %d / %d 확보" % [found, extra.collectibles.size()])
	rows.append("별   %d / 3" % PlayerProfile.star_count(stage.id))
	var record: Dictionary = PlayerProfile.cleared.get(stage.id, {})
	if not record.is_empty():
		var best: int = int(float(record["best_time"]))
		rows.append("최고 기록   %d:%02d" % [best / 60, best % 60])
	return "\n".join(rows)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_accept"):
		visible = false
		get_viewport().set_input_as_handled()
		accepted.emit()
