class_name TitleScreen
extends Control
## 타이틀 화면: 이어하기 / 새 게임 / 설정 / 종료. 게임을 켜면 여기서 시작한다.

const ARMORY_SCENE: String = "res://scenes/ui/armory.tscn"

## 새 게임을 한 번 눌러 확인을 기다리는 중.
var confirming_new_game: bool = false

var _continue_button: Button
var _new_button: Button
var _status: Label
var _settings: SettingsMenu


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	add_child(MenuBuilder.backdrop(1.0))

	var column: VBoxContainer = MenuBuilder.vbox(14)
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.offset_left = 150.0
	column.offset_right = 590.0
	add_child(column)
	column.add_child(MenuBuilder.label("LAST SIGNAL", 84, MenuBuilder.TEXT, true))
	column.add_child(MenuBuilder.label("마지막 신호", 26, MenuBuilder.ACCENT))
	column.add_child(MenuBuilder.spacer(0.0, 40.0))
	_continue_button = MenuBuilder.button("이어하기", continue_game)
	column.add_child(_continue_button)
	_new_button = MenuBuilder.button("새 게임", new_game)
	column.add_child(_new_button)
	column.add_child(MenuBuilder.button("설정", _on_settings_pressed))
	column.add_child(MenuBuilder.button("종료", _on_quit_pressed))
	column.add_child(MenuBuilder.spacer(0.0, 16.0))
	_status = MenuBuilder.label("", 18, MenuBuilder.DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)

	var hint: Label = MenuBuilder.label("이동 WASD  ·  사격 / 조준 마우스  ·  재장전 R  ·  상호작용 F  ·  손전등 T  ·  일시정지 Esc", 18, MenuBuilder.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_left = 150.0
	hint.offset_top = -90.0
	hint.offset_bottom = -60.0
	add_child(hint)

	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.closed.connect(_focus_default)
	AudioManager.enter_menu(AudioManager.BANK.music_title)
	refresh()
	_focus_default()


## 저장된 진행 상황이 있는가(스테이지를 하나라도 깼거나 무언가를 샀다).
func has_progress() -> bool:
	return not PlayerProfile.cleared.is_empty() or PlayerProfile.owned_weapons.size() > 2 \
			or not PlayerProfile.lore_found.is_empty() or PlayerProfile.credits != PlayerProfile.CATALOG.starting_credits


func refresh() -> void:
	_continue_button.visible = has_progress()
	_new_button.text = "한 번 더 누르면 처음부터 시작" if confirming_new_game else "새 게임"
	if confirming_new_game:
		_status.text = "지금까지의 진행 상황(클리어 기록 · 무기 · 별 · 기록)이 지워진다."
	elif has_progress():
		_status.text = "클리어 %d / %d  ·  별 %d  ·  기록 %d / %d" % [
			PlayerProfile.cleared.size(), PlayerProfile.CATALOG.stages.size(), PlayerProfile.total_stars(),
			PlayerProfile.lore_found.size(), PlayerProfile.CATALOG.collectible_count()]
	else:
		_status.text = ""


func continue_game() -> void:
	_go_to_armory()


## 진행 상황이 있으면 한 번 더 눌러야 지워진다.
func new_game() -> void:
	if has_progress() and not confirming_new_game:
		confirming_new_game = true
		refresh()
		return
	confirming_new_game = false
	PlayerProfile.reset()
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	PlayerProfile.save()
	_go_to_armory()


func _go_to_armory() -> void:
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(ARMORY_SCENE)


func _focus_default() -> void:
	if _continue_button.visible:
		_continue_button.grab_focus()
	else:
		_new_button.grab_focus()


func _on_settings_pressed() -> void:
	confirming_new_game = false
	refresh()
	_settings.open()


func _on_quit_pressed() -> void:
	get_tree().quit()
