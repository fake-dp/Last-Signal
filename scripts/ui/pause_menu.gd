class_name PauseMenu
extends CanvasLayer
## 일시정지 메뉴(Esc): 계속 / 설정 / 체크포인트에서 다시 / 정비로 나가기. 게임을 멈추고 마우스를 풀어준다.

signal restart_requested
signal quit_requested

const ARMORY_SCENE: String = "res://scenes/ui/armory.tscn"

## 이 화면들이 떠 있는 동안에는 열지 않는다(브리핑·결과).
var blockers: Array[CanvasLayer] = []
## 스테이지에서만 "체크포인트에서 다시 시작"을 보인다.
var show_restart: bool = false: set = _set_show_restart

var _root: Control
var _settings: SettingsMenu
var _restart_button: Button
var _resume_button: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = MenuBuilder.THEME
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(MenuBuilder.backdrop(0.72))

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	center.add_child(panel)
	var box: VBoxContainer = MenuBuilder.vbox(12)
	panel.add_child(box)
	box.add_child(MenuBuilder.label("일시정지", 34, MenuBuilder.TEXT, true))
	box.add_child(MenuBuilder.rule())
	_resume_button = MenuBuilder.button("계속하기", resume)
	box.add_child(_resume_button)
	box.add_child(MenuBuilder.button("설정", _on_settings_pressed))
	_restart_button = MenuBuilder.button("체크포인트에서 다시 시작", _on_restart_pressed)
	_restart_button.visible = show_restart
	box.add_child(_restart_button)
	box.add_child(MenuBuilder.button("정비로 나가기", _on_quit_pressed))

	_settings = SettingsMenu.new()
	_root.add_child(_settings)
	_settings.closed.connect(_on_settings_closed)
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	for blocker: CanvasLayer in blockers:
		if blocker.visible:
			return
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func resume() -> void:
	if not is_open():
		return
	_settings.close()
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if is_open():
		resume()
	else:
		open()


func _set_show_restart(value: bool) -> void:
	show_restart = value
	if _restart_button != null:
		_restart_button.visible = value


func _on_settings_pressed() -> void:
	_settings.open()


func _on_settings_closed() -> void:
	if is_open():
		_resume_button.grab_focus()


func _on_restart_pressed() -> void:
	resume()
	restart_requested.emit()


func _on_quit_pressed() -> void:
	_settings.close()
	_root.visible = false
	get_tree().paused = false
	quit_requested.emit()
	# 스테이지가 직접 처리하지 않는 곳(사격장 등)에서는 여기서 정비 화면으로 간다.
	if quit_requested.get_connections().is_empty() and get_parent() == get_tree().current_scene:
		get_tree().change_scene_to_file(ARMORY_SCENE)
