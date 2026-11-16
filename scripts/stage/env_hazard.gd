class_name EnvHazard
extends Node3D
## 환경 위험 구역: 상자 모양 범위 안에서 주기적으로 켜져 플레이어와 적에게 피해를 준다(증기·전기).
## 노드 원점이 바닥 중심이고, size 는 범위의 가로·높이·세로.

enum State { IDLE, WARNING, ACTIVE }

@export var data: EnvHazardData
@export var size: Vector3 = Vector3(4.0, 3.0, 4.0)
## 주기 시작을 이만큼 늦춘다(초) — 여러 개가 엇갈려 켜지게.
@export var cycle_offset: float = 0.0

var state: State = State.IDLE

var _timer: float = 0.0
var _tick: float = 0.0
var _material: StandardMaterial3D
var _fx: FxBurst


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	instance.position = Vector3(0.0, size.y * 0.5, 0.0)
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if data.effect != null:
		_fx = data.effect.instantiate()
		add_child(_fx)
		_fx.position = Vector3(0.0, 0.1, 0.0)
		_fx.set_box(Vector3(size.x * 0.5, 0.05, size.z * 0.5))
	EventBus.checkpoint_restored.connect(_on_checkpoint_restored)
	restart()


## 주기를 처음(대기)부터 다시 시작한다.
func restart() -> void:
	_enter(State.IDLE)
	_timer += cycle_offset


func is_active() -> bool:
	return state == State.ACTIVE


## 지점이 범위 안인가.
func contains(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 and local.y >= -0.2 and local.y <= size.y


func _physics_process(delta: float) -> void:
	_timer -= delta
	match state:
		State.IDLE:
			if _timer <= 0.0:
				_enter(State.WARNING)
		State.WARNING:
			if _timer <= 0.0:
				_enter(State.ACTIVE)
		State.ACTIVE:
			_tick -= delta
			if _tick <= 0.0:
				_tick = data.tick
				_hurt()
			if _timer <= 0.0:
				_enter(State.IDLE)


func _enter(next: State) -> void:
	state = next
	if _fx != null:
		_fx.set_flowing(next == State.ACTIVE)
	match next:
		State.IDLE:
			_timer = data.idle_time
			_material.albedo_color = data.idle_color
		State.WARNING:
			_timer = data.warn_time
			_material.albedo_color = data.warn_color
		State.ACTIVE:
			_timer = data.active_time
			_tick = 0.0
			if is_inside_tree():
				AudioManager.play_at(data.sound, global_position)
			_material.albedo_color = data.active_color


func _hurt() -> void:
	var targets: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if data.hurts_enemies:
		targets.append_array(get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP))
	for node: Node in targets:
		var body: Node3D = node
		if not contains(body.global_position + Vector3(0.0, 0.5, 0.0)):
			continue
		var info: DamageInfo = DamageInfo.new()
		info.amount = data.damage
		info.direction = Vector3.UP
		info.hit_position = body.global_position
		if body is Enemy:
			(body as Enemy).health.apply_damage(info)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", info)


func _on_checkpoint_restored(_phase_index: int) -> void:
	restart()
