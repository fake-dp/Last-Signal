class_name Hud
extends CanvasLayer
## HUD: 탄약(우하단), 체력·방탄판(좌하단), 조준선, 명중·피격 방향 표시, 웨이브 현황(상단), 안내 문구, 결과.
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

@onready var _weapon_name: Label = %WeaponName
@onready var _magazine: Label = %Magazine
@onready var _reserve: Label = %Reserve
@onready var _reload: Label = %Reload
@onready var _health_value: Label = %HealthValue
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _wave: Label = %Wave
@onready var _remaining: Label = %Remaining
@onready var _announcement: Label = %Announcement
@onready var _interact: Label = %InteractPrompt
@onready var _result: Control = %Result
@onready var _result_title: Label = %ResultTitle


func _ready() -> void:
	_reload.visible = false
	_wave.visible = false
	_remaining.visible = false
	_announcement.visible = false
	_interact.visible = false
	_result.visible = false
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemies_remaining_changed.connect(_on_enemies_remaining_changed)
	EventBus.announcement.connect(_on_announcement)
	EventBus.interact_prompt_changed.connect(_on_interact_prompt_changed)
	EventBus.stage_result.connect(_on_stage_result)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.weapon_ammo_changed.connect(_on_ammo_changed)
	EventBus.weapon_reload_started.connect(_on_reload_started)
	EventBus.weapon_reload_finished.connect(_on_reload_finished)
	EventBus.player_health_changed.connect(_on_health_changed)


func _on_weapon_equipped(weapon_data: WeaponData) -> void:
	_weapon_name.text = weapon_data.display_name
	_magazine_size = weapon_data.magazine_size


func _on_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	_magazine.text = str(in_magazine)
	_reserve.text = "/ %d" % in_reserve
	var low: bool = _magazine_size > 0 and float(in_magazine) / float(_magazine_size) <= low_ammo_ratio
	_magazine.add_theme_color_override(&"font_color", accent_color if low else text_color)


func _on_reload_started(_duration: float) -> void:
	_reload.visible = true


func _on_reload_finished() -> void:
	_reload.visible = false


func _on_health_changed(current: float, maximum: float) -> void:
	_health_value.text = str(ceili(current))
	_health_bar.max_value = maximum
	_health_bar.value = current
	var low: bool = maximum > 0.0 and current / maximum <= low_health_ratio
	_health_value.add_theme_color_override(&"font_color", accent_color if low else text_color)


func _on_wave_started(index: int, total: int) -> void:
	_wave.text = "웨이브 %d / %d" % [index, total]
	_wave.visible = true


func _on_enemies_remaining_changed(remaining: int) -> void:
	_remaining.text = "남은 적 %d" % remaining
	_remaining.visible = true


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


func _on_stage_result(success: bool, text: String) -> void:
	_result_title.text = text
	_result_title.add_theme_color_override(&"font_color", text_color if success else accent_color)
	_result.visible = true
