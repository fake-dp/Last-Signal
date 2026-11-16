class_name FirstRunGuide
extends Control
## 처음 실행 안내: ① 게임 소개와 현재 상태 ② 조작 ③ 화면·소리 기본 설정. 끝내면 다시 뜨지 않는다(타이틀의 "조작 안내"로 다시 볼 수 있다).

signal finished

const PAGE_COUNT: int = 3
const CONTROLS: Array[Array] = [
	["이동", "W A S D"], ["시점", "마우스"], ["사격 / 조준", "마우스 왼쪽 / 오른쪽"], ["재장전", "R"],
	["질주 / 앉기", "Shift / Ctrl"], ["슬라이딩", "질주 중 Ctrl"], ["기울이기", "Q / E"], ["점프", "Space"],
	["무기 교체", "1 · 2 / 휠"], ["수류탄 / 화염병", "G / 4"], ["상호작용", "F"], ["손전등", "T"],
	["일시정지", "Esc"],
]

var page: int = 0

var _pages: Array[Control] = []
var _next_button: Button
var _back_button: Button
var _step: Label
var _preset_button: Button
var _fullscreen_button: Button
var _volume_button: Button


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(MenuBuilder.backdrop(1.0))
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 260)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 110)
	add_child(margin)
	var root: VBoxContainer = MenuBuilder.vbox(18)
	margin.add_child(root)
	_step = MenuBuilder.label("", 18, MenuBuilder.ACCENT)
	root.add_child(_step)
	var body: Control = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	for builder: Callable in [_build_welcome, _build_controls, _build_setup]:
		var column: VBoxContainer = MenuBuilder.vbox(14)
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.add_child(column)
		builder.call(column)
		_pages.append(column)
	root.add_child(MenuBuilder.rule())
	var footer: HBoxContainer = MenuBuilder.hbox(12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)
	_back_button = MenuBuilder.button("이전", previous)
	footer.add_child(_back_button)
	_next_button = MenuBuilder.button("", next)
	_next_button.custom_minimum_size = Vector2(200.0, 0.0)
	footer.add_child(_next_button)
	Settings.changed.connect(_on_setting_changed)


func open() -> void:
	visible = true
	show_page(0)
	_next_button.grab_focus()


func show_page(index: int) -> void:
	page = clampi(index, 0, PAGE_COUNT - 1)
	for i: int in _pages.size():
		_pages[i].visible = i == page
	_step.text = "처음 실행 안내   %d / %d" % [page + 1, PAGE_COUNT]
	_back_button.visible = page > 0
	_next_button.text = "시작하기" if page == PAGE_COUNT - 1 else "다음"
	_refresh_setup()


func next() -> void:
	if page < PAGE_COUNT - 1:
		show_page(page + 1)
		return
	Settings.set_value(&"first_run_done", true)
	Settings.save_settings()
	visible = false
	finished.emit()


func previous() -> void:
	show_page(page - 1)


func _build_welcome(column: VBoxContainer) -> void:
	column.add_child(MenuBuilder.label("LAST SIGNAL", 64, MenuBuilder.TEXT, true))
	var text: Label = MenuBuilder.label(
		"감염된 도시 노스게이트. 정체를 숨긴 목소리 \"시그널\"의 무전을 따라 살아남고, 이 사태를 설계한 자를 끝까지 쫓는다.\n\n"
		+ "· 3개의 장, 18개 스테이지. 스테이지마다 방어 · 탐색 · 돌파 · 호위 · 잠입 · 탈출이 이어진다.\n"
		+ "· 스테이지 사이의 정비 화면에서 무기를 사고 강화한다. 진행 상황은 자동으로 저장된다.\n"
		+ "· 죽으면 그 국면의 처음(체크포인트)에서 다시 시작한다.\n\n"
		+ "이 버전은 개발 중인 미리보기다. 캐릭터와 무기는 임시 모형이고 소리는 임시 음원이다.", 24)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override(&"line_spacing", 10)
	column.add_child(text)


func _build_controls(column: VBoxContainer) -> void:
	column.add_child(MenuBuilder.label("조작", 40, MenuBuilder.TEXT, true))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 28)
	grid.add_theme_constant_override(&"v_separation", 12)
	column.add_child(grid)
	for row: Array in CONTROLS:
		var action: Label = MenuBuilder.label(row[0], 22, MenuBuilder.DIM)
		action.custom_minimum_size = Vector2(190.0, 0.0)
		grid.add_child(action)
		var key: Label = MenuBuilder.label(row[1], 22, MenuBuilder.TEXT, true)
		key.custom_minimum_size = Vector2(300.0, 0.0)
		grid.add_child(key)
	column.add_child(MenuBuilder.label("키는 설정에서 바꿀 수 있다. 게임패드는 전투 조작을 지원한다(메뉴는 마우스·키보드 권장).", 18, MenuBuilder.DIM))


func _build_setup(column: VBoxContainer) -> void:
	column.add_child(MenuBuilder.label("화면 · 소리", 40, MenuBuilder.TEXT, true))
	column.add_child(MenuBuilder.label("눌러서 바꾼다. 나중에 설정에서 더 자세히 고칠 수 있다.", 18, MenuBuilder.DIM))
	_preset_button = MenuBuilder.button("", cycle_preset)
	column.add_child(_preset_button)
	_fullscreen_button = MenuBuilder.button("", func() -> void: Settings.set_value(&"fullscreen", not Settings.fullscreen))
	column.add_child(_fullscreen_button)
	_volume_button = MenuBuilder.button("", cycle_volume)
	column.add_child(_volume_button)
	var note: Label = MenuBuilder.label(
		"그래픽 품질 기준: 낮음 = 내장 그래픽, 중간 = GTX 1060 · Apple M1 급, 높음 이상 = 그보다 좋은 그래픽 카드.\n"
		+ "끊기면 낮음으로 내리거나 설정에서 해상도 배율을 낮춘다. F3 으로 초당 프레임을 볼 수 있다.", 18, MenuBuilder.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)


## 그래픽 프리셋을 다음 것으로(최고 다음은 낮음).
func cycle_preset() -> void:
	var current: int = Settings.gfx_preset
	Graphics.use_preset(0 if current < 0 else (current + 1) % Graphics.PRESETS.size())


## 전체 음량을 20%씩 내린다(0 다음은 100%).
func cycle_volume() -> void:
	var value: float = snappedf(Settings.master_volume - 0.2, 0.1)
	Settings.set_value(&"master_volume", 1.0 if value < 0.0 else value)


func _refresh_setup() -> void:
	_preset_button.text = "그래픽 품질   ·   %s" % Graphics.preset_name(Settings.gfx_preset)
	_fullscreen_button.text = "전체 화면   ·   %s" % ("켜짐" if Settings.fullscreen else "꺼짐")
	_volume_button.text = "전체 음량   ·   %d%%" % roundi(Settings.master_volume * 100.0)


func _on_setting_changed(_key: StringName) -> void:
	_refresh_setup()
