class_name Armory
extends Control
## 정비 화면(상점): 무기 구매·장착·강화, 특성 구매·장착, 스테이지 출격, 설정.
## 게임을 켜면 여기서 시작하고, 스테이지를 끝내면 여기로 돌아온다. 바뀔 때마다 저장한다.

var selected_weapon: StringName = &""
var selected_stage: StageData = null
var selected_chapter: int = 1

var _catalog: ArmoryCatalog
var _credits: Label
var _parts: Label
var _weapon_buttons: Dictionary[StringName, Button] = {}
var _detail_name: Label
var _detail_info: Label
var _detail_stats: Label
var _buy_button: Button
var _equip_button: Button
var _upgrade_labels: Dictionary[StringName, Label] = {}
var _upgrade_buttons: Dictionary[StringName, Button] = {}
var _perk_caption: Label
var _perk_buttons: Dictionary[StringName, Button] = {}
var _stage_buttons: Dictionary[String, Button] = {}
var _chapter_buttons: Dictionary[int, Button] = {}
var _stage_row: HBoxContainer
var _stage_info: Label
var _deploy_button: Button
var _settings: SettingsMenu
var _archive: LoreArchive
var _difficulty_button: Button
var _archive_button: Button
var _stars: Label

const ENDING_SCENE: String = "res://scenes/ui/ending.tscn"
const TITLE_SCENE: String = "res://scenes/ui/title.tscn"


func _ready() -> void:
	_catalog = PlayerProfile.CATALOG
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	AudioManager.enter_menu(AudioManager.BANK.music_calm)
	_build()
	selected_weapon = PlayerProfile.primary_id
	for stage: StageData in _catalog.stages:
		if PlayerProfile.is_stage_unlocked(stage):
			selected_stage = stage
	if selected_stage != null:
		selected_chapter = selected_stage.chapter
	_rebuild_stage_buttons()
	PlayerProfile.changed.connect(refresh)
	refresh()
	_deploy_button.grab_focus()


# ---------- 동작 ----------

func select_weapon(id: StringName) -> void:
	selected_weapon = id
	refresh()


func buy_selected_weapon() -> void:
	if PlayerProfile.buy_weapon(selected_weapon):
		PlayerProfile.save()


func equip_selected_weapon() -> void:
	if PlayerProfile.equip_weapon(selected_weapon):
		PlayerProfile.save()


func upgrade_selected_weapon(track: StringName) -> void:
	if PlayerProfile.buy_upgrade(selected_weapon, track):
		PlayerProfile.save()


## 가지고 있지 않으면 사고, 가지고 있으면 장착/해제한다.
func use_perk(id: StringName) -> void:
	var done: bool = PlayerProfile.toggle_perk(id) if PlayerProfile.owned_perks.has(id) else PlayerProfile.buy_perk(id)
	if done:
		PlayerProfile.save()
	else:
		refresh()


func select_stage(stage: StageData) -> void:
	if PlayerProfile.is_stage_unlocked(stage):
		selected_stage = stage
		if stage.chapter != selected_chapter:
			selected_chapter = stage.chapter
			_rebuild_stage_buttons()
	refresh()


## 장을 바꾼다(그 장의 스테이지 버튼이 나온다).
func select_chapter(chapter: int) -> void:
	if chapter > PlayerProfile.chapters_unlocked():
		return
	selected_chapter = chapter
	_rebuild_stage_buttons()
	refresh()


func deploy() -> void:
	if selected_stage == null or selected_stage.scene_path == "":
		return
	PlayerProfile.save()
	get_tree().change_scene_to_file(selected_stage.scene_path)


## 난이도를 다음 단계로 바꾼다(쉬움 → 보통 → 어려움 → 악몽 → 쉬움). 저장된다.
func cycle_difficulty() -> void:
	var at: int = GameState.ORDER.find(GameState.difficulty)
	GameState.set_difficulty(GameState.ORDER[(at + 1) % GameState.ORDER.size()])
	PlayerProfile.save()
	refresh()


func open_archive() -> void:
	_archive.open()


# ---------- 화면 갱신 ----------

func refresh() -> void:
	_credits.text = "크레딧  %d" % PlayerProfile.credits
	_parts.text = "부품  %d" % PlayerProfile.parts
	_stars.text = "별  %d / %d" % [PlayerProfile.total_stars(), _catalog.stages.size() * 3]
	_difficulty_button.text = "난이도  ·  %s" % GameState.rules().display_name
	_difficulty_button.tooltip_text = GameState.rules().description
	_archive_button.text = "기록  %d / %d" % [PlayerProfile.lore_found.size(), _catalog.collectible_count()]

	for id: StringName in _weapon_buttons:
		var data: WeaponData = _catalog.weapon(id)
		var state: String = "%d 크레딧" % data.price
		if PlayerProfile.is_equipped(id):
			state = "장착 중"
		elif PlayerProfile.owns_weapon(id):
			state = "보유"
		elif not PlayerProfile.is_weapon_unlocked(data):
			state = "%s 클리어 시 해금" % data.unlock_stage
		_weapon_buttons[id].text = "%s   ·   %s" % [data.display_name, state]
		_weapon_buttons[id].set_pressed_no_signal(id == selected_weapon)

	_refresh_detail()

	_perk_caption.text = "특성   %d / %d 칸" % [PlayerProfile.equipped_perks.size(), PlayerProfile.perk_slots()]
	for id: StringName in _perk_buttons:
		var perk: PerkData = _catalog.perk(id)
		var state: String = "%d 크레딧" % perk.price
		if PlayerProfile.equipped_perks.has(id):
			state = "장착 중"
		elif PlayerProfile.owned_perks.has(id):
			state = "보유  ·  눌러서 장착"
		_perk_buttons[id].text = "%s  —  %s\n%s" % [perk.display_name, perk.description, state]
		_perk_buttons[id].set_pressed_no_signal(PlayerProfile.equipped_perks.has(id))
		_perk_buttons[id].disabled = not PlayerProfile.owned_perks.has(id) and PlayerProfile.credits < perk.price

	for chapter: int in _chapter_buttons:
		_chapter_buttons[chapter].disabled = chapter > PlayerProfile.chapters_unlocked()
		_chapter_buttons[chapter].set_pressed_no_signal(chapter == selected_chapter)
	for stage: StageData in _catalog.stages:
		if not _stage_buttons.has(stage.id):
			continue
		var stage_button: Button = _stage_buttons[stage.id]
		stage_button.disabled = not PlayerProfile.is_stage_unlocked(stage)
		stage_button.set_pressed_no_signal(stage == selected_stage)
	if selected_stage != null:
		var record: Dictionary = PlayerProfile.cleared.get(selected_stage.id, {})
		var info: String = "%s  %s  ·  %s" % [selected_stage.id, selected_stage.title, selected_stage.location]
		if not record.is_empty():
			var best: int = int(float(record["best_time"]))
			info += "\n클리어 %d회  ·  최고 기록 %d:%02d" % [int(record["clears"]), best / 60, best % 60]
		else:
			info += "\n아직 클리어하지 않음"
		info += "  ·  별 %d / 3" % PlayerProfile.star_count(selected_stage.id)
		var extra: StageExtraData = _catalog.extra(selected_stage.id)
		if extra != null:
			var challenge_done: bool = PlayerProfile.star_mask(selected_stage.id) & PlayerProfile.STAR_CHALLENGE != 0
			info += "  ·  도전: %s%s" % [extra.challenge_text, " (달성)" if challenge_done else ""]
		_stage_info.text = info
	_deploy_button.disabled = selected_stage == null


func _refresh_detail() -> void:
	var base: WeaponData = _catalog.weapon(selected_weapon)
	if base == null:
		return
	var built: WeaponData = PlayerProfile.build_weapon_data(selected_weapon)
	var owned: bool = PlayerProfile.owns_weapon(selected_weapon)
	var unlocked: bool = PlayerProfile.is_weapon_unlocked(base)
	_detail_name.text = base.display_name
	_detail_info.text = "%s  ·  %s" % [base.category, "주무기" if base.slot == WeaponData.Slot.PRIMARY else "보조무기"]
	var damage: String = "%d" % roundi(built.damage)
	if built.pellets > 1:
		damage += " × %d" % built.pellets
	_detail_stats.text = "데미지  %s\n연사  분당 %d발  ·  %s\n탄창  %d  /  예비 %d\n재장전  %.1f초%s" % [
		damage, roundi(built.fire_rate_rpm), "자동" if built.automatic else "단발",
		built.magazine_size, built.reserve_ammo_start,
		built.reload_time, " (한 발씩)" if built.reload_per_round else ""]

	_buy_button.visible = not owned
	_buy_button.disabled = not unlocked or PlayerProfile.credits < base.price
	_buy_button.text = "구매  ·  %d 크레딧" % base.price if unlocked else "%s 클리어 시 해금" % base.unlock_stage
	_equip_button.visible = owned
	_equip_button.disabled = PlayerProfile.is_equipped(selected_weapon)
	_equip_button.text = "장착 중" if PlayerProfile.is_equipped(selected_weapon) else "장착"

	var rules: UpgradeRules = _catalog.upgrade_rules
	for track: StringName in UpgradeRules.TRACKS:
		var level: int = PlayerProfile.upgrade_level(selected_weapon, track)
		_upgrade_labels[track].text = "%s   %d / %d" % [UpgradeRules.track_name(track), level, rules.max_level()]
		var cost: int = PlayerProfile.upgrade_cost(selected_weapon, track)
		var upgrade_button: Button = _upgrade_buttons[track]
		upgrade_button.text = "최대" if cost < 0 else "강화  ·  부품 %d" % cost
		upgrade_button.disabled = not owned or cost < 0 or PlayerProfile.parts < cost


# ---------- 조립 ----------

func _build() -> void:
	add_child(MenuBuilder.backdrop(1.0))
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 90)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 56)
	add_child(margin)
	var root: VBoxContainer = MenuBuilder.vbox(16)
	margin.add_child(root)

	var header: HBoxContainer = MenuBuilder.hbox(36)
	root.add_child(header)
	var title: Label = MenuBuilder.label("정비", 44, MenuBuilder.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_difficulty_button = MenuBuilder.button("", cycle_difficulty)
	_difficulty_button.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_difficulty_button)
	_archive_button = MenuBuilder.button("", open_archive)
	_archive_button.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_archive_button)
	_stars = MenuBuilder.label("", 24, MenuBuilder.TEXT, true)
	_stars.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_stars)
	_credits = MenuBuilder.label("", 24, MenuBuilder.ACCENT, true)
	_credits.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_credits)
	_parts = MenuBuilder.label("", 24, MenuBuilder.TEXT, true)
	_parts.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_parts)
	root.add_child(MenuBuilder.rule())

	var columns: HBoxContainer = MenuBuilder.hbox(48)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	_build_weapon_list(columns)
	_build_detail(columns)
	_build_perks(columns)

	root.add_child(MenuBuilder.rule())
	var footer: HBoxContainer = MenuBuilder.hbox(14)
	root.add_child(footer)
	var chapters: Array[int] = []
	for stage: StageData in _catalog.stages:
		if not chapters.has(stage.chapter):
			chapters.append(stage.chapter)
	for chapter: int in chapters:
		var chapter_button: Button = MenuBuilder.button("%d장" % chapter, select_chapter.bind(chapter))
		chapter_button.toggle_mode = true
		footer.add_child(chapter_button)
		_chapter_buttons[chapter] = chapter_button
	footer.add_child(MenuBuilder.spacer(10.0, 0.0))
	_stage_row = MenuBuilder.hbox(8)
	footer.add_child(_stage_row)
	_stage_info = MenuBuilder.label("", 18, MenuBuilder.DIM)
	_stage_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_stage_info)
	footer.add_child(MenuBuilder.button("설정", _on_settings_pressed))
	footer.add_child(MenuBuilder.button("타이틀로", _on_quit_pressed))
	_deploy_button = MenuBuilder.button("출격", deploy)
	_deploy_button.custom_minimum_size = Vector2(200.0, 0.0)
	_deploy_button.add_theme_font_override(&"font", MenuBuilder.BOLD)
	footer.add_child(_deploy_button)

	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.closed.connect(_deploy_button.grab_focus)
	_archive = LoreArchive.new()
	add_child(_archive)
	_archive.closed.connect(_deploy_button.grab_focus)
	_archive.ending_requested.connect(_on_ending_requested)


## 선택한 장의 스테이지 버튼을 다시 만든다.
func _rebuild_stage_buttons() -> void:
	for child: Node in _stage_row.get_children():
		_stage_row.remove_child(child)
		child.queue_free()
	_stage_buttons.clear()
	for stage: StageData in _catalog.stages:
		if stage.chapter != selected_chapter:
			continue
		var stage_button: Button = MenuBuilder.button(stage.id, select_stage.bind(stage))
		stage_button.toggle_mode = true
		_stage_row.add_child(stage_button)
		_stage_buttons[stage.id] = stage_button


func _build_weapon_list(parent: Control) -> void:
	var column: VBoxContainer = MenuBuilder.vbox(8)
	column.custom_minimum_size = Vector2(400.0, 0.0)
	parent.add_child(column)
	column.add_child(MenuBuilder.label("무기", 18, MenuBuilder.DIM))
	for data: WeaponData in _catalog.weapons:
		var weapon_button: Button = MenuBuilder.button("", select_weapon.bind(data.id))
		weapon_button.toggle_mode = true
		weapon_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(weapon_button)
		_weapon_buttons[data.id] = weapon_button


func _build_detail(parent: Control) -> void:
	var column: VBoxContainer = MenuBuilder.vbox(10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	column.add_child(MenuBuilder.label("선택한 무기", 18, MenuBuilder.DIM))
	_detail_name = MenuBuilder.label("", 34, MenuBuilder.TEXT, true)
	column.add_child(_detail_name)
	_detail_info = MenuBuilder.label("", 18, MenuBuilder.DIM)
	column.add_child(_detail_info)
	_detail_stats = MenuBuilder.label("", 20)
	_detail_stats.add_theme_constant_override(&"line_spacing", 8)
	column.add_child(_detail_stats)
	var actions: HBoxContainer = MenuBuilder.hbox(10)
	column.add_child(actions)
	_buy_button = MenuBuilder.button("", buy_selected_weapon)
	actions.add_child(_buy_button)
	_equip_button = MenuBuilder.button("", equip_selected_weapon)
	actions.add_child(_equip_button)
	column.add_child(MenuBuilder.spacer(0.0, 10.0))
	column.add_child(MenuBuilder.label("강화  (부품 사용)", 18, MenuBuilder.DIM))
	for track: StringName in UpgradeRules.TRACKS:
		var row: HBoxContainer = MenuBuilder.hbox(10)
		column.add_child(row)
		var track_label: Label = MenuBuilder.label("")
		track_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(track_label)
		var upgrade_button: Button = MenuBuilder.button("", upgrade_selected_weapon.bind(track))
		upgrade_button.custom_minimum_size = Vector2(190.0, 0.0)
		row.add_child(upgrade_button)
		_upgrade_labels[track] = track_label
		_upgrade_buttons[track] = upgrade_button


func _build_perks(parent: Control) -> void:
	var column: VBoxContainer = MenuBuilder.vbox(8)
	column.custom_minimum_size = Vector2(520.0, 0.0)
	parent.add_child(column)
	_perk_caption = MenuBuilder.label("", 18, MenuBuilder.DIM)
	column.add_child(_perk_caption)
	for perk: PerkData in _catalog.perks:
		var perk_button: Button = MenuBuilder.button("", use_perk.bind(perk.id))
		perk_button.toggle_mode = true
		perk_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		perk_button.add_theme_font_size_override(&"font_size", 18)
		column.add_child(perk_button)
		_perk_buttons[perk.id] = perk_button


func _on_settings_pressed() -> void:
	_settings.open()


func _on_quit_pressed() -> void:
	PlayerProfile.save()
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(TITLE_SCENE)


func _on_ending_requested() -> void:
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(ENDING_SCENE)
