class_name Crow
extends Soldier
## 최종 암살 대상 "크로우": 방호 캡슐 안에서 실험체를 풀어놓고 지켜본다.
## 캡슐이 있는 동안은 어떤 피해도 받지 않는다. 알파가 쓰러지면 캡슐이 풀리고(expose), 권총을 들고 엄폐하며 저항한다.
## 크로우가 죽으면 보스전이 끝난다.

const GROUP: StringName = &"final_target"

var is_protected: bool = true

var _shield_material: StandardMaterial3D


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	_shield_material = StandardMaterial3D.new()
	_shield_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_material.albedo_color = Color(data.accent_color, 0.28)
	for child: Node in _visual.get_children():
		if child is MeshInstance3D and child.name.begins_with("ArmorShield"):
			(child as MeshInstance3D).material_override = _shield_material
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_target_died)


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	rotation = Vector3(0.0, facing_yaw, 0.0)
	is_protected = true
	health.invulnerable = true
	_set_shield(true)


func deactivate() -> void:
	super.deactivate()
	if health != null:
		health.invulnerable = false


func alert() -> void:
	if not is_protected:
		super.alert()


## 방호 캡슐이 풀린다. 이때부터 피해를 받고 움직인다.
func expose() -> void:
	if not is_protected or not is_alive():
		return
	is_protected = false
	health.invulnerable = false
	_set_shield(false)
	state = State.CHASE
	EventBus.boss_health_changed.emit(data.display_name, health.current_health, health.max_health)
	EventBus.announcement.emit("방호 캡슐 해제  ·  %s 사살" % data.display_name)


func _physics_process(delta: float) -> void:
	if is_protected and state != State.DEAD:
		return
	super._physics_process(delta)


func _set_shield(on: bool) -> void:
	for child: Node in _visual.get_children():
		if not child.name.begins_with("ArmorShield"):
			continue
		if child is Hitbox:
			(child as Hitbox).set_enabled(on)
		elif child is Node3D:
			(child as Node3D).visible = on


func _on_health_changed(current: float, maximum: float) -> void:
	if state != State.INACTIVE and not is_protected:
		EventBus.boss_health_changed.emit(data.display_name, current, maximum)


func _on_target_died(_info: DamageInfo) -> void:
	EventBus.boss_defeated.emit()
