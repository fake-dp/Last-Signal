extends GutTest
## 키 변경과 설정 저장.

const PATH: String = "user://test_bindings.cfg"


func after_each() -> void:
	Settings.reset_bindings()
	Settings.set_value(&"subtitle_size", 22)
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func test_rebind_replaces_keyboard_but_keeps_gamepad() -> void:
	assert_eq(Settings.binding_text(&"jump"), "Space")
	assert_true(Settings.rebind(&"jump", _key(KEY_K)))
	assert_eq(Settings.binding_text(&"jump"), "K")
	assert_true(InputMap.action_has_event(&"jump", _key(KEY_K)))
	assert_false(InputMap.action_has_event(&"jump", _key(KEY_SPACE)))
	var has_pad: bool = false
	for event: InputEvent in InputMap.action_get_events(&"jump"):
		has_pad = has_pad or event is InputEventJoypadButton
	assert_true(has_pad, "게임패드 입력은 그대로")


func test_rebind_to_mouse_button() -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_MIDDLE
	assert_true(Settings.rebind(&"reload", event))
	assert_eq(Settings.binding_text(&"reload"), "마우스 가운데")
	assert_false(Settings.rebind(&"reload", InputEventJoypadButton.new()), "키·마우스만 받는다")


func test_bindings_and_values_survive_save_and_load() -> void:
	Settings.rebind(&"interact", _key(KEY_E))
	Settings.set_value(&"subtitle_size", 30)
	assert_true(Settings.save_settings(PATH))
	Settings.reset_bindings()
	Settings.set_value(&"subtitle_size", 22)
	assert_eq(Settings.binding_text(&"interact"), "F")
	assert_true(Settings.load_settings(PATH))
	assert_eq(Settings.binding_text(&"interact"), "E")
	assert_eq(Settings.subtitle_size, 30)


func test_reset_restores_defaults() -> void:
	Settings.rebind(&"fire", _key(KEY_P))
	Settings.reset_bindings()
	assert_eq(Settings.binding_text(&"fire"), "마우스 왼쪽")
	assert_true(Settings.bindings.is_empty())
