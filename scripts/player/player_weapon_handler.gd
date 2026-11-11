class_name PlayerWeaponHandler
extends Node3D
## 플레이어 입력을 무기에 전달하고, 무기 상태를 카메라·HUD(EventBus)로 내보낸다.
## 카메라 아래에 두며, 자식 중 Weapon 을 현재 무기로 쓴다. 무기 교체는 M4에서 확장.

@export var player: PlayerController

var weapon: Weapon = null
var _viewmodel: WeaponViewmodel = null
var _last_aim_blend: float = -1.0


func _ready() -> void:
	# 플레이어의 @onready(카메라 등)가 준비된 뒤에 장착한다.
	if not player.is_node_ready():
		await player.ready
	for child: Node in get_children():
		if child is Weapon:
			equip(child as Weapon)
			break
	player.looked.connect(_on_player_looked)


func equip(new_weapon: Weapon) -> void:
	weapon = new_weapon
	weapon.aim_source = player.camera
	weapon.shooter = player
	_viewmodel = null
	for child: Node in weapon.get_children():
		if child is WeaponViewmodel:
			_viewmodel = child
	weapon.ammo_changed.connect(_on_ammo_changed)
	weapon.reload_started.connect(_on_reload_started)
	weapon.reload_finished.connect(_on_reload_finished)
	weapon.hit_landed.connect(_on_hit_landed)
	weapon.fired.connect(EventBus.weapon_fired.emit)
	# HUD 등 다른 노드의 _ready 가 끝난 뒤에 알린다.
	_broadcast_state.call_deferred()


func _broadcast_state() -> void:
	EventBus.weapon_equipped.emit(weapon.data)
	EventBus.weapon_ammo_changed.emit(weapon.ammo_in_magazine, weapon.reserve_ammo)


func _physics_process(_delta: float) -> void:
	if weapon == null:
		return
	weapon.move_factor = player.move_factor()
	weapon.airborne = not player.is_on_floor()
	weapon.blocked = player.is_sprinting
	var active: bool = player.controls_active
	weapon.set_trigger(active and Input.is_action_pressed(&"fire"))
	weapon.set_aiming(active and Input.is_action_pressed(&"aim"))
	if active and Input.is_action_pressed(&"reload"):
		weapon.request_reload()


func _process(_delta: float) -> void:
	if weapon == null:
		return
	var data: WeaponData = weapon.data
	player.aim_blend = weapon.ads_blend
	player.aim_move_multiplier = lerpf(1.0, data.ads_move_multiplier, weapon.ads_blend)
	player.camera_rig.recoil_offset = weapon.recoil_offset
	player.camera.fov = Settings.fov * lerpf(1.0, data.ads_fov_multiplier, smoothstep(0.0, 1.0, weapon.ads_blend))
	if not is_equal_approx(weapon.ads_blend, _last_aim_blend):
		_last_aim_blend = weapon.ads_blend
		EventBus.weapon_aim_changed.emit(weapon.ads_blend)


func _on_player_looked(delta_degrees: Vector2) -> void:
	if _viewmodel != null:
		_viewmodel.add_look_sway(delta_degrees)


func _on_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	EventBus.weapon_ammo_changed.emit(in_magazine, in_reserve)


func _on_reload_started(duration: float) -> void:
	EventBus.weapon_reload_started.emit(duration)


func _on_reload_finished() -> void:
	EventBus.weapon_reload_finished.emit()


func _on_hit_landed(zone: Hitbox.Zone, killed: bool) -> void:
	EventBus.hit_confirmed.emit(zone, killed)
