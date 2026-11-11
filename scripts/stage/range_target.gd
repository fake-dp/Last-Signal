class_name RangeTarget
extends Node3D
## 사격장 표적. 머리/몸통 Hitbox를 가지며, 체력이 다하면 쓰러졌다가 잠시 뒤 다시 선다.

@export var data: TargetData
@export var base_color: Color = Color(0.55, 0.55, 0.55)
@export var hit_color: Color = Color(1.0, 0.45, 0.1)

var is_down: bool = false

var _material: StandardMaterial3D
var _origin_x: float = 0.0
var _move_phase: float = 0.0
var _tween: Tween

@onready var health: HealthComponent = $HealthComponent
@onready var _pivot: Node3D = $Pivot


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = base_color
	for child: Node in _pivot.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = _material
	_origin_x = position.x
	health.setup(data.max_health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	set_physics_process(data.move_speed > 0.0 and data.move_distance > 0.0)


func _physics_process(delta: float) -> void:
	if is_down:
		return
	_move_phase += data.move_speed * delta
	position.x = _origin_x + pingpong(_move_phase, data.move_distance) - data.move_distance * 0.5


func _on_damaged(_info: DamageInfo) -> void:
	_material.albedo_color = hit_color
	var flash: Tween = create_tween()
	flash.tween_property(_material, ^"albedo_color", base_color, data.flash_time)


func _on_died(_info: DamageInfo) -> void:
	is_down = true
	_set_hitboxes_enabled(false)
	EventBus.target_destroyed.emit(self)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_pivot, ^"rotation:x", -PI * 0.5, data.fall_time).set_ease(Tween.EASE_IN)
	_tween.tween_interval(data.reset_delay)
	_tween.tween_property(_pivot, ^"rotation:x", 0.0, data.fall_time)
	_tween.tween_callback(_stand_up)


func _stand_up() -> void:
	is_down = false
	health.reset()
	_set_hitboxes_enabled(true)


func _set_hitboxes_enabled(enabled: bool) -> void:
	for child: Node in _pivot.get_children():
		if child is Hitbox:
			(child as Hitbox).set_enabled(enabled)
