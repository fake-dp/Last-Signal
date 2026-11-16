class_name TitleScreen
extends Control
## 타이틀 화면: 이어하기 / 새 게임 / 설정 / 종료. 게임을 켜면 여기서 시작한다.

const ARMORY_SCENE: String = "res://scenes/ui/armory.tscn"

## 새 게임을 한 번 눌러 확인을 기다리는 중.
var confirming_new_game: bool = false
## 새 게임의 난이도를 고르는 중.
var choosing_difficulty: bool = false

var _continue_button: Button
var _new_button: Button
var _status: Label
var _menu: VBoxContainer
var _difficulty_panel: VBoxContainer
var _difficulty_buttons: Array[Button] = []
var _settings: SettingsMenu
var _guide: FirstRunGuide

## 내보낼 때 tools/export.sh 가 커밋 해시를 적어 두는 파일.
const BUILD_INFO: String = "res://build_info.txt"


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
	_menu = column
	_build_difficulty_panel()
	column.add_child(MenuBuilder.label("LAST SIGNAL", 84, MenuBuilder.TEXT, true))
	column.add_child(MenuBuilder.label("마지막 신호", 26, MenuBuilder.ACCENT))
	column.add_child(MenuBuilder.spacer(0.0, 40.0))
	_continue_button = MenuBuilder.button("이어하기", continue_game)
	column.add_child(_continue_button)
	_new_button = MenuBuilder.button("새 게임", new_game)
	column.add_child(_new_button)
	column.add_child(MenuBuilder.button("설정", _on_settings_pressed))
	column.add_child(MenuBuilder.button("조작 안내", open_guide))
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

	var version: Label = MenuBuilder.label(version_text(), 16, MenuBuilder.DIM)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -420.0
	version.offset_top = -90.0
	version.offset_right = -90.0
	version.offset_bottom = -60.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(version)

	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.closed.connect(_focus_default)
	_guide = FirstRunGuide.new()
	add_child(_guide)
	_guide.finished.connect(_focus_default)
	AudioManager.enter_menu(AudioManager.BANK.music_title)
	refresh()
	_focus_default()
	if SmokeTest.requested():
		add_child(SmokeTest.new())
	elif not Settings.first_run_done:
		open_guide()


## "v0.9.0 (커밋)" — 커밋 해시는 내보낸 빌드에만 붙는다.
static func version_text() -> String:
	var text: String = "v%s" % ProjectSettings.get_setting("application/config/version", "")
	if FileAccess.file_exists(BUILD_INFO):
		text += " (%s)" % FileAccess.get_file_as_string(BUILD_INFO).strip_edges()
	return text


## 새 게임을 누르면 나오는 난이도 선택: 단계마다 이름 단추와 설명 한 줄.
func _build_difficulty_panel() -> void:
	_difficulty_panel = MenuBuilder.vbox(8)
	_difficulty_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_difficulty_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_difficulty_panel.offset_left = 150.0
	_difficulty_panel.offset_right = 760.0
	_difficulty_panel.visible = false
	add_child(_difficulty_panel)
	_difficulty_panel.add_child(MenuBuilder.label("난이도 선택", 44, MenuBuilder.TEXT, true))
	_difficulty_panel.add_child(MenuBuilder.label("나중에 정비 화면에서 언제든 바꿀 수 있다.", 18, MenuBuilder.DIM))
	_difficulty_panel.add_child(MenuBuilder.spacer(0.0, 18.0))
	for level: GameState.Difficulty in GameState.ORDER:
		var rules: DifficultyData = GameState.RULES[level]
		var button: Button = MenuBuilder.button(rules.display_name, start_new_game.bind(level))
		_difficulty_buttons.append(button)
		_difficulty_panel.add_child(button)
		var note: Label = MenuBuilder.label(rules.description, 17, MenuBuilder.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_difficulty_panel.add_child(note)
		_difficulty_panel.add_child(MenuBuilder.spacer(0.0, 6.0))
	_difficulty_panel.add_child(MenuBuilder.spacer(0.0, 10.0))
	_difficulty_panel.add_child(MenuBuilder.button("뒤로", cancel_new_game))


func open_guide() -> void:
	confirming_new_game = false
	refresh()
	_guide.open()


## 저장된 진행 상황이 있는가(스테이지를 하나라도 깼거나 무언가를 샀다).
func has_progress() -> bool:
	return not PlayerProfile.cleared.is_empty() or PlayerProfile.owned_weapons.size() > 2 \
			or not PlayerProfile.lore_found.is_empty() or PlayerProfile.credits != PlayerProfile.CATALOG.starting_credits


func refresh() -> void:
	_menu.visible = not choosing_difficulty
	_difficulty_panel.visible = choosing_difficulty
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


## 진행 상황이 있으면 한 번 더 눌러야 한다. 그다음 난이도를 고른다(그때 지워진다).
func new_game() -> void:
	if has_progress() and not confirming_new_game:
		confirming_new_game = true
		refresh()
		return
	confirming_new_game = false
	choosing_difficulty = true
	refresh()
	# 처음 하는 사람 기준인 "보통"에 초점을 둔다.
	_difficulty_buttons[GameState.ORDER.find(GameState.Difficulty.NORMAL)].grab_focus()


func cancel_new_game() -> void:
	choosing_difficulty = false
	refresh()
	_focus_default()


## 고른 난이도로 처음부터 시작한다.
func start_new_game(level: GameState.Difficulty) -> void:
	choosing_difficulty = false
	PlayerProfile.reset()
	GameState.set_difficulty(level)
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
