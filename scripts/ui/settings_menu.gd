class_name SettingsMenu
extends Control
## 설정 화면. 두 쪽으로 나뉜다: ① 조작 / 그래픽 / 키 변경  ② 소리(버스별 음량) / 접근성. 닫을 때 저장한다.

signal closed

## 설정 키 → 그 값을 보여 주는 위젯들(같은 옵션이 두 쪽에 다 나올 수 있다).
var _value_labels: Dictionary[StringName, Array] = {}
var _toggle_buttons: Dictionary[StringName, Array] = {}
var _binding_buttons: Dictionary[StringName, Button] = {}
## 키 입력을 기다리는 액션. 없으면 빈 이름.
var _listening: StringName = &""
var _formats: Dictionary[StringName, String] = {}
## 선택형 옵션: 설정 키 → 고를 수 있는 값들 / 표시 이름들.
var _choice_values: Dictionary[StringName, Array] = {}
var _choice_labels: Dictionary[StringName, Array] = {}
## 현재 쪽(0 = 조작·그래픽·키, 1 = 소리·접근성).
var page: int = 0
var _pages: Array[Control] = []
var _page_button: Button


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_child(MenuBuilder.backdrop(0.97))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 80)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 70)
	add_child(margin)
	var root: VBoxContainer = MenuBuilder.vbox(16)
	margin.add_child(root)
	root.add_child(MenuBuilder.label("설정", 40, MenuBuilder.TEXT, true))
	root.add_child(MenuBuilder.rule())

	var columns: HBoxContainer = MenuBuilder.hbox(48)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	_pages.append(columns)
	_build_second_page(root)

	var left: VBoxContainer = MenuBuilder.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(MenuBuilder.label("조작", 18, MenuBuilder.DIM))
	_add_stepper(left, "마우스 감도", &"mouse_sensitivity", 0.01, 0.02, 0.5, "%.2f")
	_add_stepper(left, "조준 중 감도 배율", &"ads_sensitivity_multiplier", 0.05, 0.3, 1.5, "%.2f")
	_add_stepper(left, "시야각", &"fov", 5.0, Settings.FOV_MIN, Settings.FOV_MAX, "%.0f")
	_add_toggle(left, "머리 흔들림", &"head_bob_enabled")
	_add_toggle(left, "화면 흔들림", &"camera_shake_enabled")
	_add_toggle(left, "목표 위치 표시", &"objective_markers")
	_add_stepper(left, "전체 음량", &"master_volume", 0.1, 0.0, 1.0, "%.1f")

	var middle: VBoxContainer = MenuBuilder.vbox(8)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(middle)
	middle.add_child(MenuBuilder.label("그래픽", 18, MenuBuilder.DIM))
	_add_toggle(middle, "전체 화면", &"fullscreen")
	_add_toggle(middle, "수직 동기화", &"vsync")
	_add_choice(middle, "프리셋", &"gfx_preset", [0, 1, 2, 3, Graphics.CUSTOM], ["낮음", "중간", "높음", "최고", "사용자 지정"])
	_add_choice(middle, "그림자", &"gfx_shadow_quality", [0, 1, 2, 3], ["낮음", "중간", "높음", "최고"])
	_add_toggle(middle, "주변광 차폐 (SSAO)", &"gfx_ssao")
	_add_toggle(middle, "볼류메트릭 안개", &"gfx_volumetric_fog")
	_add_choice(middle, "안티에일리어싱", &"gfx_antialiasing", [0, 1, 2], ["없음", "FXAA", "TAA"])
	_add_stepper(middle, "해상도 배율", &"gfx_render_scale", 0.05, 0.5, 1.0, "%.2f")
	_add_toggle(middle, "FSR 업스케일", &"gfx_fsr")
	_add_choice(middle, "FPS 제한", &"gfx_fps_limit", Graphics.FPS_LIMITS, ["제한 없음", "30", "60", "120", "144"])
	_add_toggle(middle, "필름 그레인", &"gfx_film_grain")

	var right: VBoxContainer = MenuBuilder.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(MenuBuilder.label("키 설정  (누른 뒤 새 키 입력 · Esc 취소)", 18, MenuBuilder.DIM))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 6)
	right.add_child(grid)
	for action: StringName in Settings.REBINDABLE:
		var name_label: Label = MenuBuilder.label(Settings.REBINDABLE[action], 18)
		name_label.custom_minimum_size = Vector2(130.0, 0.0)
		grid.add_child(name_label)
		var bind_button: Button = MenuBuilder.button("", _on_binding_pressed.bind(action))
		bind_button.custom_minimum_size = Vector2(140.0, 0.0)
		bind_button.add_theme_font_size_override(&"font_size", 17)
		grid.add_child(bind_button)
		_binding_buttons[action] = bind_button
	right.add_child(MenuBuilder.button("키 기본값으로", _on_reset_bindings))

	var footer: HBoxContainer = MenuBuilder.hbox(12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)
	_page_button = MenuBuilder.button("", _on_page_pressed)
	footer.add_child(_page_button)
	footer.add_child(MenuBuilder.button("닫기", close))
	show_page(0)

	Settings.changed.connect(_on_setting_changed)
	Settings.bindings_changed.connect(_refresh_bindings)
	_refresh_bindings()


## 둘째 쪽: 버스별 음량과 접근성 옵션.
func _build_second_page(root: Control) -> void:
	var columns: HBoxContainer = MenuBuilder.hbox(64)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	_pages.append(columns)

	var sound: VBoxContainer = MenuBuilder.vbox(8)
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(sound)
	sound.add_child(MenuBuilder.label("소리", 18, MenuBuilder.DIM))
	_add_stepper(sound, "전체 음량", &"master_volume", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "총성 · 폭발", &"volume_gunfire", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "적", &"volume_enemies", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "환경", &"volume_ambient", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "음악", &"volume_music", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "무전", &"volume_radio", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(sound, "메뉴 · 알림", &"volume_ui", 0.1, 0.0, 1.0, "%.1f")

	var access: VBoxContainer = MenuBuilder.vbox(8)
	access.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(access)
	access.add_child(MenuBuilder.label("접근성", 18, MenuBuilder.DIM))
	_add_stepper(access, "자막 크기", &"subtitle_size", 2.0, 16.0, 36.0, "%.0f")
	_add_stepper(access, "자막 배경 불투명도", &"subtitle_background", 0.1, 0.0, 1.0, "%.1f")
	_add_stepper(access, "HUD 크기", &"hud_scale", 0.1, 1.0, 1.5, "%.1f")
	_add_choice(access, "강조색", &"hud_accent", [0, 1, 2], Settings.ACCENT_NAMES)
	_add_toggle(access, "조준을 눌러서 켜고 끄기", &"aim_toggle")
	_add_toggle(access, "앉기를 눌러서 켜고 끄기", &"crouch_toggle")
	_add_toggle(access, "번쩍임 줄이기", &"reduce_flashes")
	_add_toggle(access, "화면 흔들림", &"camera_shake_enabled")
	_add_toggle(access, "머리 흔들림", &"head_bob_enabled")
	columns.add_child(MenuBuilder.spacer())


func show_page(index: int) -> void:
	page = clampi(index, 0, _pages.size() - 1)
	for i: int in _pages.size():
		_pages[i].visible = i == page
	_page_button.text = "소리 · 접근성  ›" if page == 0 else "‹  조작 · 그래픽 · 키"


func _on_page_pressed() -> void:
	show_page(1 - page)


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
	(_value_labels.get_or_add(key, []) as Array).append(value_label)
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
	(_toggle_buttons.get_or_add(key, []) as Array).append(toggle)
	_on_setting_changed(key)


## 정해진 값들 중에서 고르는 옵션(이전/다음).
func _add_choice(parent: Control, text: String, key: StringName, values: Array, labels: Array) -> void:
	var row: HBoxContainer = MenuBuilder.hbox(10)
	parent.add_child(row)
	var name_label: Label = MenuBuilder.label(text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(MenuBuilder.button("‹", _cycle.bind(key, -1)))
	var value_label: Label = MenuBuilder.label("", 20, MenuBuilder.TEXT, true)
	value_label.custom_minimum_size = Vector2(130.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value_label)
	row.add_child(MenuBuilder.button("›", _cycle.bind(key, 1)))
	(_value_labels.get_or_add(key, []) as Array).append(value_label)
	_choice_values[key] = values
	_choice_labels[key] = labels
	_on_setting_changed(key)


func _cycle(key: StringName, direction: int) -> void:
	var values: Array = _choice_values[key]
	var index: int = values.find(Settings.get(key))
	if key == &"gfx_preset":
		# 프리셋은 실제 프리셋 4개 사이에서만 돈다("사용자 지정"은 고를 수 없다).
		var count: int = Graphics.PRESETS.size()
		var from: int = index if index >= 0 and index < count else (0 if direction > 0 else count - 1)
		var target: int = clampi(from + direction, 0, count - 1) if index >= 0 and index < count else from
		Graphics.use_preset(target)
		return
	index = clampi((index if index >= 0 else 0) + direction, 0, values.size() - 1)
	Settings.set_value(key, values[index])


func _step(key: StringName, amount: float, minimum: float, maximum: float) -> void:
	var value: float = clampf(snappedf(float(Settings.get(key)) + amount, absf(amount)), minimum, maximum)
	Settings.set_value(key, int(value) if typeof(Settings.get(key)) == TYPE_INT else value)


func _toggle(key: StringName) -> void:
	Settings.set_value(key, not bool(Settings.get(key)))


func _on_setting_changed(key: StringName) -> void:
	# 개별 그래픽 옵션을 바꾸면 프리셋 표시를 맞춘다(일치하는 프리셋이 없으면 "사용자 지정").
	if String(key).begins_with("gfx_") and key != &"gfx_preset" and key != &"gfx_fps_limit":
		var matching: int = Graphics.matching_preset()
		if Settings.gfx_preset != matching:
			Settings.set_value(&"gfx_preset", matching)
	if _choice_values.has(key):
		var index: int = _choice_values[key].find(Settings.get(key))
		for label: Label in _value_labels[key]:
			label.text = str(_choice_labels[key][index]) if index >= 0 else "사용자 지정"
	elif _value_labels.has(key):
		for label: Label in _value_labels[key]:
			label.text = _formats[key] % float(Settings.get(key))
	elif _toggle_buttons.has(key):
		for toggle: Button in _toggle_buttons[key]:
			toggle.text = "켜짐" if bool(Settings.get(key)) else "꺼짐"


func _on_binding_pressed(action: StringName) -> void:
	_listening = action
	_refresh_bindings()


func _on_reset_bindings() -> void:
	_listening = &""
	Settings.reset_bindings()


func _refresh_bindings() -> void:
	for action: StringName in _binding_buttons:
		_binding_buttons[action].text = "입력 대기…" if action == _listening else Settings.binding_text(action)
