class_name SettingsMenu
extends Control
## 설정 화면: 조작 감도·시야각·화면 흔들림·자막 크기·음량 + 키 변경. 닫을 때 저장한다.
## 그래픽 옵션은 M5(그래픽 프리셋)에서 추가한다.

signal closed

var _value_labels: Dictionary[StringName, Label] = {}
var _toggle_buttons: Dictionary[StringName, Button] = {}
var _binding_buttons: Dictionary[StringName, Button] = {}
## 키 입력을 기다리는 액션. 없으면 빈 이름.
var _listening: StringName = &""
var _formats: Dictionary[StringName, String] = {}


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_child(MenuBuilder.backdrop(0.97))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 140)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 70)
	add_child(margin)
	var root: VBoxContainer = MenuBuilder.vbox(16)
	margin.add_child(root)
	root.add_child(MenuBuilder.label("설정", 40, MenuBuilder.TEXT, true))
	root.add_child(MenuBuilder.rule())

	var columns: HBoxContainer = MenuBuilder.hbox(80)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)

	var left: VBoxContainer = MenuBuilder.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(MenuBuilder.label("조작 · 화면 · 소리", 18, MenuBuilder.DIM))
	_add_stepper(left, "마우스 감도", &"mouse_sensitivity", 0.01, 0.02, 0.5, "%.2f")
	_add_stepper(left, "조준 중 감도 배율", &"ads_sensitivity_multiplier", 0.05, 0.3, 1.5, "%.2f")
	_add_stepper(left, "시야각", &"fov", 5.0, Settings.FOV_MIN, Settings.FOV_MAX, "%.0f")
	_add_toggle(left, "머리 흔들림", &"head_bob_enabled")
	_add_toggle(left, "화면 흔들림", &"camera_shake_enabled")
	_add_toggle(left, "목표 위치 표시", &"objective_markers")
	_add_stepper(left, "자막 크기", &"subtitle_size", 2.0, 16.0, 36.0, "%.0f")
	_add_stepper(left, "전체 음량", &"master_volume", 0.1, 0.0, 1.0, "%.1f")

	var right: VBoxContainer = MenuBuilder.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(MenuBuilder.label("키 설정  (누른 뒤 새 키 입력 · Esc 취소)", 18, MenuBuilder.DIM))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 6)
	right.add_child(grid)
	for action: StringName in Settings.REBINDABLE:
		var name_label: Label = MenuBuilder.label(Settings.REBINDABLE[action], 18)
		name_label.custom_minimum_size = Vector2(170.0, 0.0)
		grid.add_child(name_label)
		var bind_button: Button = MenuBuilder.button("", _on_binding_pressed.bind(action))
		bind_button.custom_minimum_size = Vector2(170.0, 0.0)
		bind_button.add_theme_font_size_override(&"font_size", 17)
		grid.add_child(bind_button)
		_binding_buttons[action] = bind_button
	right.add_child(MenuBuilder.button("키 기본값으로", _on_reset_bindings))

	var footer: HBoxContainer = MenuBuilder.hbox(12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)
	footer.add_child(MenuBuilder.button("닫기", close))

	Settings.changed.connect(_on_setting_changed)
	Settings.bindings_changed.connect(_refresh_bindings)
	_refresh_bindings()


func open() -> void:
	_listening = &""
	_refresh_bindings()
	visible = true


func close() -> void:
	if not visible:
		return
	_listening = &""
	visible = false
	Settings.save_settings()
	closed.emit()


func is_listening() -> bool:
	return _listening != &""


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _listening != &"":
		if event is InputEventKey and (event as InputEventKey).pressed:
			if (event as InputEventKey).physical_keycode != KEY_ESCAPE:
				Settings.rebind(_listening, event)
			_listening = &""
			_refresh_bindings()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			Settings.rebind(_listening, event)
			_listening = &""
			_refresh_bindings()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _add_stepper(parent: Control, text: String, key: StringName, step: float, minimum: float, maximum: float, format: String) -> void:
	var row: HBoxContainer = MenuBuilder.hbox(10)
	parent.add_child(row)
	var name_label: Label = MenuBuilder.label(text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(MenuBuilder.button("−", _step.bind(key, -step, minimum, maximum)))
	var value_label: Label = MenuBuilder.label("", 20, MenuBuilder.TEXT, true)
	value_label.custom_minimum_size = Vector2(80.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value_label)
	row.add_child(MenuBuilder.button("+", _step.bind(key, step, minimum, maximum)))
	_value_labels[key] = value_label
	_formats[key] = format
	_on_setting_changed(key)


func _add_toggle(parent: Control, text: String, key: StringName) -> void:
	var row: HBoxContainer = MenuBuilder.hbox(10)
	parent.add_child(row)
	var name_label: Label = MenuBuilder.label(text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var toggle: Button = MenuBuilder.button("", _toggle.bind(key))
	toggle.custom_minimum_size = Vector2(120.0, 0.0)
	row.add_child(toggle)
	_toggle_buttons[key] = toggle
	_on_setting_changed(key)


func _step(key: StringName, amount: float, minimum: float, maximum: float) -> void:
	var value: float = clampf(snappedf(float(Settings.get(key)) + amount, absf(amount)), minimum, maximum)
	Settings.set_value(key, int(value) if typeof(Settings.get(key)) == TYPE_INT else value)


func _toggle(key: StringName) -> void:
	Settings.set_value(key, not bool(Settings.get(key)))


func _on_setting_changed(key: StringName) -> void:
	if _value_labels.has(key):
		_value_labels[key].text = _formats[key] % float(Settings.get(key))
	elif _toggle_buttons.has(key):
		_toggle_buttons[key].text = "켜짐" if bool(Settings.get(key)) else "꺼짐"


func _on_binding_pressed(action: StringName) -> void:
	_listening = action
	_refresh_bindings()


func _on_reset_bindings() -> void:
	_listening = &""
	Settings.reset_bindings()


func _refresh_bindings() -> void:
	for action: StringName in _binding_buttons:
		_binding_buttons[action].text = "입력 대기…" if action == _listening else Settings.binding_text(action)
