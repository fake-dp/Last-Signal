class_name ThrowableProjectile
extends RigidBody3D
## 던져진 투척물(수류탄·화염병). 신관 시간이 지나거나(또는 닿는 순간) 터지고, 불길을 남길 수 있다.
## PlayerThrower 가 풀링한다: launch → (터짐/불길) → finished 시그널 → 재사용.

signal finished(projectile: ThrowableProjectile)

var data: ThrowableData
var is_active: bool = false

var _thrower: Node3D = null
var _fuse: float = 0.0
var _exploded: bool = false
var _burn_left: float = 0.0
var _burn_tick: float = 0.0
var _flash_left: float = 0.0
var _sight_query: PhysicsRayQueryParameters3D
var _explosion_fx: FxBurst
var _burn_fx: FxBurst

const EXPLOSION_FX: PackedScene = preload("res://scenes/effects/explosion.tscn")
const BURN_FX: PackedScene = preload("res://scenes/effects/flames.tscn")

@onready var _body_mesh: MeshInstance3D = $BodyMesh
@onready var _flash: MeshInstance3D = $Flash
@onready var _fire: MeshInstance3D = $Fire
@onready var _collision: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_on_body_entered)
	_sight_query = PhysicsRayQueryParameters3D.new()
	_sight_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	_flash.top_level = true
	_fire.top_level = true
	_explosion_fx = EXPLOSION_FX.instantiate()
	_explosion_fx.top_level = true
	add_child(_explosion_fx)
	_burn_fx = BURN_FX.instantiate()
	_burn_fx.top_level = true
	add_child(_burn_fx)
	_set_idle()


func launch(throwable: ThrowableData, origin: Vector3, launch_velocity: Vector3, thrower: Node3D) -> void:
	data = throwable
	_thrower = thrower
	_fuse = data.fuse_time
	_exploded = false
	_burn_left = 0.0
	_flash_left = 0.0
	is_active = true
	(_body_mesh.material_override as StandardMaterial3D).albedo_color = data.color
	(_flash.material_override as StandardMaterial3D).albedo_color = data.effect_color
	var fire_color: Color = data.effect_color
	fire_color.a = 0.45
	(_fire.material_override as StandardMaterial3D).albedo_color = fire_color
	_body_mesh.visible = true
	_flash.visible = false
	_fire.visible = false
	freeze = false
	_collision.set_deferred(&"disabled", false)
	global_position = origin
	linear_velocity = launch_velocity
	angular_velocity = Vector3(4.0, 0.0, 2.0)
	reset_physics_interpolation()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _exploded:
		_fuse -= delta
		if _fuse <= 0.0:
			_explode()
		return
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash.visible = false
	if _burn_left > 0.0:
		_burn_left -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = data.burn_tick
			_damage_area(_fire.global_position, data.burn_radius, data.burn_damage, data.burn_damage, false)
		if _burn_left <= 0.0:
			_fire.visible = false
			_burn_fx.set_flowing(false)
	if _flash_left <= 0.0 and _burn_left <= 0.0:
		_set_idle()
		finished.emit(self)


func _on_body_entered(_body: Node) -> void:
	if is_active and not _exploded and data.detonate_on_impact:
		_explode.call_deferred()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var center: Vector3 = global_position
	freeze = true
	_collision.set_deferred(&"disabled", true)
	_body_mesh.visible = false
	EventBus.noise_emitted.emit(center, data.noise_radius)
	AudioManager.play_at(data.sound, center)
	_damage_area(center, data.radius, data.damage, data.edge_damage, true)

	_flash_left = data.flash_time
	_flash.global_position = center
	_flash.scale = Vector3.ONE * data.radius
	_flash.visible = not Settings.reduce_flashes
	_explosion_fx.tint(data.effect_color)
	_explosion_fx.play(center)
	if data.burn_duration > 0.0:
		_burn_left = data.burn_duration
		_burn_tick = data.burn_tick
		_fire.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(data.burn_radius, 1.0, data.burn_radius)), center)
		_fire.visible = true
		_burn_fx.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(data.burn_radius, 1.0, data.burn_radius)), center)
		_burn_fx.tint(data.effect_color)
		_burn_fx.set_flowing(true)


## 반경 안의 적과 플레이어에게 피해를 준다. 던진 사람은 배율만큼만 받는다. 벽 뒤는 맞지 않는다.
func _damage_area(center: Vector3, radius: float, center_damage: float, edge_damage: float, check_walls: bool) -> void:
	var targets: Array[Node] = get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP)
	targets.append_array(get_tree().get_nodes_in_group(&"player"))
	for node: Node in targets:
		var body: Node3D = node
		var amount: float = _damage_at(center, body.global_position + Vector3(0.0, 1.0, 0.0), radius, center_damage, edge_damage, check_walls)
		if amount <= 0.0:
			continue
		if body == _thrower:
			amount *= data.self_damage_multiplier
		var info: DamageInfo = _make_info(center, body.global_position, amount)
		if body is Enemy:
			(body as Enemy).health.apply_damage(info)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", info)


func _damage_at(center: Vector3, point: Vector3, radius: float, center_damage: float, edge_damage: float, check_walls: bool) -> float:
	var distance: float = center.distance_to(point)
	if distance > radius:
		return 0.0
	if check_walls:
		_sight_query.from = center + Vector3(0.0, 0.3, 0.0)
		_sight_query.to = point
		if not get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty():
			return 0.0
	return lerpf(center_damage, edge_damage, distance / radius)


func _make_info(center: Vector3, target: Vector3, amount: float) -> DamageInfo:
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	info.zone = Hitbox.Zone.BODY
	info.hit_position = target
	info.direction = (target - center).normalized()
	info.distance = center.distance_to(target)
	info.source = _thrower
	return info


func _set_idle() -> void:
	is_active = false
	freeze = true
	_body_mesh.visible = false
	_flash.visible = false
	_fire.visible = false
	if _burn_fx != null:
		_burn_fx.set_flowing(false)
	_collision.set_deferred(&"disabled", true)
	set_physics_process(false)
