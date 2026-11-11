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


func _ready() -> void:
	visible = false


func open(stage: StageData) -> void:
	_number.text = stage.id
	_title.text = stage.title
	_location.text = stage.location
	_body.text = stage.briefing
	var lines: PackedStringArray = PackedStringArray()
	for i: int in stage.phases.size():
		lines.append("%02d   %s" % [i + 1, stage.phases[i].objective])
	_objectives.text = "\n".join(lines)
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_accept"):
		visible = false
		get_viewport().set_input_as_handled()
		accepted.emit()
