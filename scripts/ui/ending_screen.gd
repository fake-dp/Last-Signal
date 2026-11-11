class_name EndingScreen
extends Control
## 엔딩: 검은 화면에 글을 한 장씩 띄운다(타이틀 음악이 깔린다). 마지막 장(제목 + 제작 정보)에서 Enter 를 누르면 정비 화면으로.

const ARMORY_SCENE: String = "res://scenes/ui/armory.tscn"

signal finished

@export var data: EndingData

## 현재 장, 0부터. 본문이 끝나면 pages.size() 가 되고 제목 장을 보여 준다.
var page: int = 0

var _shown_at: int = 0
var _tween: Tween
var _body: Label
var _title: Label
var _credits: Label
var _hint: Label


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.0, 0.0, 0.0, 1.0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var column: VBoxContainer = MenuBuilder.vbox(28)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.offset_left = 260.0
	column.offset_right = -260.0
	add_child(column)
	_title = MenuBuilder.label("", 72, MenuBuilder.TEXT, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_body = MenuBuilder.label("", 28)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_constant_override(&"line_spacing", 14)
	column.add_child(_body)
	_credits = MenuBuilder.label("", 20, MenuBuilder.DIM)
	_credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_credits)

	_hint = MenuBuilder.label("", 18, MenuBuilder.DIM)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -360.0
	_hint.offset_top = -80.0
	_hint.offset_right = -60.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.enter_menu(AudioManager.BANK.music_title)
	show_page(0)


func is_last_page() -> bool:
	return page >= data.pages.size()


func show_page(index: int) -> void:
	page = clampi(index, 0, data.pages.size())
	var last: bool = is_last_page()
	_title.visible = last
	_credits.visible = last
	_body.visible = not last
	if last:
		_title.text = data.title
		_credits.text = data.credits
		_hint.text = "Enter  정비로"
	else:
		_body.text = data.pages[page]
		_hint.text = "Enter  계속"
	_shown_at = Time.get_ticks_msec()
	if _tween != null:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, data.fade_time)


## 다음 장으로. 마지막 장에서는 정비 화면으로 나간다.
func advance() -> void:
	if not is_last_page():
		show_page(page + 1)
		return
	finished.emit()
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(ARMORY_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_accept"):
		return
	if Time.get_ticks_msec() - _shown_at < int(data.input_delay * 1000.0):
		return
	get_viewport().set_input_as_handled()
	advance()
