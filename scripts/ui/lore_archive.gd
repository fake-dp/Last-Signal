class_name LoreArchive
extends Control
## 기록 보관함: 주운 수집품(문서·녹음)을 스테이지별로 다시 읽는다. 엔딩을 본 뒤에는 여기서 다시 볼 수 있다.

signal closed
signal ending_requested

var selected: CollectibleData = null

var _list: VBoxContainer
var _title: Label
var _meta: Label
var _body: Label
var _count: Label
var _ending_button: Button
var _buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	theme = MenuBuilder.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(MenuBuilder.backdrop(1.0))
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 90)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 60)
	add_child(margin)
	var root: VBoxContainer = MenuBuilder.vbox(16)
	margin.add_child(root)
	var header: HBoxContainer = MenuBuilder.hbox(24)
	root.add_child(header)
	var heading: Label = MenuBuilder.label("기록 보관함", 40, MenuBuilder.TEXT, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_count = MenuBuilder.label("", 22, MenuBuilder.DIM)
	_count.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_count)
	root.add_child(MenuBuilder.rule())

	var columns: HBoxContainer = MenuBuilder.hbox(48)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520.0, 0.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	_list = MenuBuilder.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var reader: VBoxContainer = MenuBuilder.vbox(14)
	reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(reader)
	_meta = MenuBuilder.label("", 18, MenuBuilder.ACCENT)
	reader.add_child(_meta)
	_title = MenuBuilder.label("", 34, MenuBuilder.TEXT, true)
	reader.add_child(_title)
	_body = MenuBuilder.label("", 24)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_constant_override(&"line_spacing", 12)
	reader.add_child(_body)

	root.add_child(MenuBuilder.rule())
	var footer: HBoxContainer = MenuBuilder.hbox(12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)
	_ending_button = MenuBuilder.button("엔딩 다시 보기", _on_ending_pressed)
	footer.add_child(_ending_button)
	footer.add_child(MenuBuilder.button("닫기", close))


func open() -> void:
	_rebuild()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func select(collectible: CollectibleData) -> void:
	if not PlayerProfile.has_lore(collectible.id):
		return
	selected = collectible
	_refresh_reader()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _rebuild() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var catalog: ArmoryCatalog = PlayerProfile.CATALOG
	var first_found: CollectibleData = null
	for stage: StageData in catalog.stages:
		var extra: StageExtraData = catalog.extra(stage.id)
		if extra == null or extra.collectibles.is_empty():
			continue
		_list.add_child(MenuBuilder.label("%s  %s" % [stage.id, stage.title], 18, MenuBuilder.DIM))
		for collectible: CollectibleData in extra.collectibles:
			var found: bool = PlayerProfile.has_lore(collectible.id)
			var text: String = "%s  ·  %s" % [collectible.kind_name(), collectible.title] if found else "—  미확보"
			var button: Button = MenuBuilder.button(text, select.bind(collectible))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.toggle_mode = true
			button.disabled = not found
			_list.add_child(button)
			_buttons[collectible.id] = button
			if found and first_found == null:
				first_found = collectible
	_count.text = "확보  %d / %d" % [PlayerProfile.lore_found.size(), catalog.collectible_count()]
	_ending_button.visible = _finale_cleared()
	if selected == null or not PlayerProfile.has_lore(selected.id):
		selected = first_found
	_refresh_reader()


func _finale_cleared() -> bool:
	for stage: StageData in PlayerProfile.CATALOG.stages:
		if stage.is_finale and PlayerProfile.is_stage_cleared(stage.id):
			return true
	return false


func _refresh_reader() -> void:
	for id: StringName in _buttons:
		_buttons[id].set_pressed_no_signal(selected != null and id == selected.id)
	if selected == null:
		_meta.text = ""
		_title.text = "아직 확보한 기록이 없다"
		_body.text = "스테이지 곳곳의 구석에 문서와 녹음이 놓여 있다. 주우면 여기서 다시 읽을 수 있다."
		return
	_meta.text = "%s  ·  %s" % [String(selected.id).left(3), selected.kind_name()]
	_title.text = selected.title
	_body.text = selected.text


func _on_ending_pressed() -> void:
	ending_requested.emit()
