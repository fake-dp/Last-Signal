class_name Hud
extends CanvasLayer
## HUD: 탄약(우하단), 체력·방탄판(좌하단), 조준선, 명중·피격 방향 표시, 목표(상단), 안내 문구, 무전 자막(하단 중앙).
## 상태는 EventBus 로만 받는다.

@export var accent_color: Color = Color(1.0, 0.45, 0.1)
@export var text_color: Color = Color(0.92, 0.94, 0.94)
## 탄창이 이 비율 이하로 남으면 강조색으로 표시.
@export_range(0.0, 1.0) var low_ammo_ratio: float = 0.25
## 체력이 이 비율 이하면 강조색으로 표시.
@export_range(0.0, 1.0) var low_health_ratio: float = 0.3
## 중앙 안내 문구가 떠 있는 시간과 사라지는 시간(초).
@export var announcement_hold: float = 2.5
@export var announcement_fade: float = 0.6

var _magazine_size: int = 0
var _announcement_tween: Tween
var _subtitle_style: StyleBoxFlat
var _last_health: Vector2 = Vector2(1.0, 1.0)
var _last_ammo: Vector2i = Vector2i.ZERO

@onready var _root: Control = $Root

@onready var _weapon_name: Label = %WeaponName
@onready var _magazine: Label = %Magazine
@onready var _reserve: Label = %Reserve
@onready var _reload: Label = %Reload
@onready var _throwables: Label = %Throwables
@onready var _boss_panel: Control = %BossPanel
@onready var _boss_name: Label = %BossName
@onready var _boss_bar: ProgressBar = %BossBar
@onready var _health_value: Label = %HealthValue
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _objective: Label = %Objective
@onready var _objective_detail: Label = %ObjectiveDetail
@onready var _subtitle: Control = %Subtitle
@onready var _speaker: Label = %Speaker
@onready var _line: Label = %Line
@onready var _announcement: Label = %Announcement
@onready var _interact: Label = %InteractPrompt


func _ready() -> void:
	_reload.visible = false
	_objective.visible = false
	_objective_detail.visible = false
	_subtitle.visible = false
	_announcement.visible = false
	_interact.visible = false
	EventBus.objective_changed.connect(_on_objective_changed)
	EventBus.radio_line_changed.connect(_on_radio_line_changed)
	Settings.changed.connect(_on_settings_changed)
	_apply_subtitle_size()
	_subtitle_style = StyleBoxFlat.new()
	_subtitle_style.content_margin_left = 20.0
	_subtitle_style.content_margin_right = 20.0
	_subtitle_style.content_margin_top = 8.0
	_subtitle_style.content_margin_bottom = 8.0
	_subtitle.add_theme_stylebox_override(&"panel", _subtitle_style)
	_apply_subtitle_background()
	_apply_accent()
	get_viewport().size_changed.connect(_apply_hud_scale)
	_apply_hud_scale()
	EventBus.announcement.connect(_on_announcement)
	EventBus.interact_prompt_changed.connect(_on_interact_prompt_changed)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.weapon_ammo_changed.connect(_on_ammo_changed)
	EventBus.weapon_reload_started.connect(_on_reload_started)
	EventBus.weapon_reload_finished.connect(_on_reload_finished)
	EventBus.throwables_changed.connect(_on_throwables_changed)
	_boss_panel.visible = false
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	EventBus.boss_defeated.connect(_on_boss_gone)
	EventBus.checkpoint_restored.connect(_on_checkpoint_restored)
	EventBus.player_health_changed.connect(_on_health_changed)


func _on_weapon_equipped(weapon_data: WeaponData) -> void:
	_weapon_name.text = weapon_data.display_name
	_magazine_size = weapon_data.magazine_size


func _on_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	_last_ammo = Vector2i(in_magazine, in_reserve)
	_magazine.text = str(in_magazine)
	_reserve.text = "/ %d" % in_reserve
	var low: bool = _magazine_size > 0 and float(in_magazine) / float(_magazine_size) <= low_ammo_ratio
	_magazine.add_theme_color_override(&"font_color", accent_color if low else text_color)


func _on_boss_health_changed(boss_name: String, current: float, maximum: float) -> void:
	_boss_panel.visible = current > 0.0
	_boss_name.text = boss_name
	_boss_bar.max_value = maximum
	_boss_bar.value = current


func _on_boss_gone() -> void:
	_boss_panel.visible = false


func _on_checkpoint_restored(_phase_index: int) -> void:
	_boss_panel.visible = false


func _on_throwables_changed(primary_name: String, primary_count: int, secondary_name: String, secondary_count: int) -> void:
	_throwables.text = "%s %d   ·   %s %d" % [primary_name, primary_count, secondary_name, secondary_count]


func _on_reload_started(_duration: float) -> void:
	_reload.visible = true


func _on_reload_finished() -> void:
	_reload.visible = false


func _on_health_changed(current: float, maximum: float) -> void:
	_last_health = Vector2(current, maximum)
	_health_value.text = str(ceili(current))
	_health_bar.max_value = maximum
	_health_bar.value = current
	var low: bool = maximum > 0.0 and current / maximum <= low_health_ratio
	_health_value.add_theme_color_override(&"font_color", accent_color if low else text_color)


func _on_objective_changed(title: String, detail: String) -> void:
	_objective.text = title
	_objective.visible = title != ""
	_objective_detail.text = detail
	_objective_detail.visible = detail != ""


func _on_settings_changed(key: StringName) -> void:
	match key:
		&"subtitle_size":
			_apply_subtitle_size()
		&"subtitle_background":
			_apply_subtitle_background()
		&"hud_scale":
			_apply_hud_scale()
		&"hud_accent":
			_apply_accent()


func _apply_subtitle_background() -> void:
	_subtitle_style.bg_color = Color(0.0, 0.0, 0.0, clampf(Settings.subtitle_background, 0.0, 1.0))


## HUD 전체를 키운다: 화면보다 작은 가상 크기로 배치한 뒤 확대해 화면을 채운다(가장자리 기준 배치가 유지된다).
func _apply_hud_scale() -> void:
	var factor: float = clampf(Settings.hud_scale, 1.0, 2.0)
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.position = Vector2.ZERO
	_root.size = Vector2(get_viewport().get_visible_rect().size) / factor
	_root.scale = Vector2(factor, factor)


## 강조색(설정의 색각 보정)을 HUD 의 강조 요소에 적용한다.
func _apply_accent() -> void:
	accent_color = Settings.accent_color()
	_speaker.add_theme_color_override(&"font_color", accent_color)
	_on_health_changed(_last_health.x, _last_health.y)
	_on_ammo_changed(_last_ammo.x, _last_ammo.y)


func _apply_subtitle_size() -> void:
	_speaker.add_theme_font_size_override(&"font_size", Settings.subtitle_size)
	_line.add_theme_font_size_override(&"font_size", Settings.subtitle_size)


func _on_radio_line_changed(speaker: String, text: String) -> void:
	_subtitle.visible = text != ""
	_speaker.text = speaker
	_line.text = text


func _on_announcement(text: String) -> void:
	_announcement.text = text
	_announcement.visible = true
	_announcement.modulate.a = 1.0
	if _announcement_tween != null:
		_announcement_tween.kill()
	_announcement_tween = create_tween()
	_announcement_tween.tween_interval(announcement_hold)
	_announcement_tween.tween_property(_announcement, ^"modulate:a", 0.0, announcement_fade)


func _on_interact_prompt_changed(prompt: String) -> void:
	_interact.visible = prompt != ""
	_interact.text = "F  %s" % prompt

