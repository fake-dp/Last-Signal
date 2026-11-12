class_name AreaHazard
extends Node3D
## 바닥에 남아 일정 간격으로 피해를 주는 구역(블로터의 독가스). HazardPool 이 재사용한다.

var is_active: bool = false

var _data: HazardData
var _time_left: float = 0.0
var _tick: float = 0.0
var _material: StandardMaterial3D
var _fx: FxBurst

const GAS_FX: PackedScene = preload("res://scenes/effects/gas.tscn")

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _material
	_fx = GAS_FX.instantiate()
	add_child(_fx)
	_fx.position = Vector3(0.0, 0.3, 0.0)
	visible = false
	set_physics_process(false)


func start(data: HazardData, at: Vector3) -> void:
	_data = data
	_time_left = data.duration
	_tick = data.tick
	_material.albedo_color = data.color
	global_position = at
	_mesh.scale = Vector3(data.radius, 1.0, data.radius)
	_fx.scale = Vector3(data.radius, 1.0, data.radius)
	_fx.tint(data.color)
	_fx.set_flowing(true)
	is_active = true
	visible = true
	set_physics_process(true)


func stop() -> void:
	is_active = false
	if _fx != null:
		_fx.set_flowing(false)
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time_left -= delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = _data.tick
		_hurt()
	if _time_left <= 0.0:
		stop()


func _hurt() -> void:
	var targets: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if _data.hurts_enemies:
		targets.append_array(get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP))
	for node: Node in targets:
		var body: Node3D = node
		var offset: Vector3 = body.global_position - global_position
		if Vector2(offset.x, offset.z).length() > _data.radius or absf(offset.y) > 2.5:
			continue
		var info: DamageInfo = DamageInfo.new()
		info.amount = _data.damage
		info.direction = Vector3.DOWN
		info.hit_position = body.global_position
		if body is Enemy:
			(body as Enemy).health.apply_damage(info)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", info)
