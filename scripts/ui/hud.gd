class_name Hud
extends CanvasLayer
## 최소 HUD: 탄약(우하단), 체력(좌하단), 조준선, 명중 표시. 상태는 EventBus 로만 받는다.

@export var accent_color: Color = Color(1.0, 0.45, 0.1)
@export var text_color: Color = Color(0.92, 0.94, 0.94)
## 탄창이 이 비율 이하로 남으면 강조색으로 표시.
@export_range(0.0, 1.0) var low_ammo_ratio: float = 0.25

var _magazine_size: int = 0

@onready var _weapon_name: Label = %WeaponName
@onready var _magazine: Label = %Magazine
@onready var _reserve: Label = %Reserve
@onready var _reload: Label = %Reload
@onready var _health_value: Label = %HealthValue
@onready var _health_bar: ProgressBar = %HealthBar


func _ready() -> void:
	_reload.visible = false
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
