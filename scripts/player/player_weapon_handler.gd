class_name PlayerWeaponHandler
extends Node3D
## 플레이어의 무기들(주무기·보조무기)을 들고, 입력을 현재 무기에 전달하고, 상태를 카메라·HUD(EventBus)로 내보낸다.
## 장비는 PlayerProfile 에서 읽는다. PlayerController.loadout_override 가 있으면 그 무기들을 대신 쓴다.

@export var player: PlayerController

var weapons: Array[Weapon] = []
var index: int = 0
## 현재 든 무기. 교체 중에는 아직 이전 무기일 수 있다.
var weapon: Weapon = null

var _viewmodels: Array[WeaponViewmodel] = []
var _pending: int = -1
var _raising: bool = false
var _last_aim_blend: float = -1.0
var _aim_latched: bool = false
var _aim_was_held: bool = false
var _held: Dictionary[StringName, bool] = {}


func _ready() -> void:
	# 플레이어의 @onready(카메라 등)가 준비된 뒤에 장착한다.
	if not player.is_node_ready():
		await player.ready
	player.looked.connect(_on_player_looked)
	var ids: Array[StringName] = player.loadout_override
	if ids.is_empty():
		ids = PlayerProfile.loadout_ids()
	set_loadout(ids)


## 든 무기를 전부 바꾼다. 첫 번째 무기를 꺼내 든다.
func set_loadout(ids: Array[StringName]) -> void:
	for old: Weapon in weapons:
		old.queue_free()
	weapons.clear()
	_viewmodels.clear()
	weapon = null
	_pending = -1
	_raising = false
	for id: StringName in ids:
		var data: WeaponData = PlayerProfile.build_weapon_data(id)
		if data == null or data.scene_path == "":
			push_warning("무기를 찾을 수 없음: %s" % id)
			continue
		var instance: Weapon = (load(data.scene_path) as PackedScene).instantiate() as Weapon
		instance.data = data
		instance.aim_source = player.camera
		instance.shooter = player
		add_child(instance)
		var viewmodel: WeaponViewmodel = null
		for child: Node in instance.get_children():
			if child is WeaponViewmodel:
				viewmodel = child
		weapons.append(instance)
		_viewmodels.append(viewmodel)
		instance.ammo_changed.connect(_on_ammo_changed.bind(instance))
		instance.reload_started.connect(_on_reload_started.bind(instance))
		instance.reload_finished.connect(_on_reload_finished.bind(instance))
		instance.hit_landed.connect(_on_hit_landed)
		instance.fired.connect(EventBus.weapon_fired.emit)
		_set_weapon_active(instance, false)
	if not weapons.is_empty():
		_make_current(0)
		weapon.equip_blend = 1.0
	# HUD 등 다른 노드의 _ready 가 끝난 뒤에 알린다.
	_broadcast_state.call_deferred()


## 번호로 무기를 바꾼다(집어넣고 → 꺼낸다).
func switch_to(new_index: int) -> void:
	if new_index < 0 or new_index >= weapons.size():
		return
	if new_index == index and _pending == -1:
		return
	_pending = new_index
	if _raising:
		_raising = false
	weapon.cancel_reload()


## 마우스 휠은 누른 상태가 유지되지 않아 이벤트로 받는다.
func _unhandled_input(event: InputEvent) -> void:
	if weapons.size() < 2 or not player.controls_active or not (event is InputEventMouseButton):
		return
	if event.is_action_pressed(&"weapon_next"):
		switch_to((index + 1) % weapons.size())
	elif event.is_action_pressed(&"weapon_prev"):
		switch_to((index - 1 + weapons.size()) % weapons.size())


func is_switching() -> bool:
	return _pending != -1 or _raising


func _physics_process(delta: float) -> void:
	if weapon == null:
		return
	var active: bool = player.controls_active
	if active:
		if _just_pressed(&"weapon_1"):
			switch_to(0)
		elif _just_pressed(&"weapon_2"):
			switch_to(1)
		elif _just_pressed(&"weapon_next"):
			switch_to((index + 1) % weapons.size())
		elif _just_pressed(&"weapon_prev"):
			switch_to((index - 1 + weapons.size()) % weapons.size())
	_process_switch(delta)

	weapon.move_factor = player.move_factor()
	weapon.airborne = not player.is_on_floor()
	weapon.blocked = player.is_sprinting or is_switching()
	weapon.set_trigger(active and Input.is_action_pressed(&"fire"))
	weapon.set_aiming(active and _wants_aim())
	if active and Input.is_action_pressed(&"reload") and not is_switching():
		weapon.request_reload()


## 조준 입력. 설정에 따라 누르고 있는 동안, 또는 한 번 눌러 켜고 끈다.
func _wants_aim() -> bool:
	var held: bool = Input.is_action_pressed(&"aim")
	if not Settings.aim_toggle:
		_aim_latched = false
		_aim_was_held = held
		return held
	if held and not _aim_was_held:
		_aim_latched = not _aim_latched
	_aim_was_held = held
	# 질주·재장전·교체로 조준이 풀리면 토글도 꺼진다.
	if player.is_sprinting or is_switching():
		_aim_latched = false
	return _aim_latched


func _process_switch(delta: float) -> void:
	if _pending != -1:
		var holster: float = weapon.data.holster_time
		weapon.equip_blend = move_toward(weapon.equip_blend, 0.0, delta / holster) if holster > 0.0 else 0.0
		if weapon.equip_blend <= 0.0:
			_set_weapon_active(weapon, false)
			_make_current(_pending)
			_pending = -1
			_raising = true
			weapon.equip_blend = 0.0
			_broadcast_state()
	elif _raising:
		var equip: float = weapon.data.equip_time
		weapon.equip_blend = move_toward(weapon.equip_blend, 1.0, delta / equip) if equip > 0.0 else 1.0
		if weapon.equip_blend >= 1.0:
			_raising = false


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


func _make_current(new_index: int) -> void:
	index = new_index
	weapon = weapons[index]
	_set_weapon_active(weapon, true)


func _set_weapon_active(target: Weapon, active: bool) -> void:
	target.visible = active
	target.set_trigger(false)
	target.set_aiming(false)
	target.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _broadcast_state() -> void:
	if weapon == null:
		return
	EventBus.weapon_equipped.emit(weapon.data)
	EventBus.weapon_ammo_changed.emit(weapon.ammo_in_magazine, weapon.reserve_ammo)
	if weapon.is_reloading:
		EventBus.weapon_reload_started.emit(weapon.data.reload_time)
	else:
		EventBus.weapon_reload_finished.emit()


func _just_pressed(action: StringName) -> bool:
	var held: bool = Input.is_action_pressed(action)
	var was: bool = _held.get(action, false)
	_held[action] = held
	return held and not was


func _on_player_looked(delta_degrees: Vector2) -> void:
	if weapon != null and _viewmodels[index] != null:
		_viewmodels[index].add_look_sway(delta_degrees)


func _on_ammo_changed(in_magazine: int, in_reserve: int, source: Weapon) -> void:
	if source == weapon:
		EventBus.weapon_ammo_changed.emit(in_magazine, in_reserve)


func _on_reload_started(duration: float, source: Weapon) -> void:
	if source == weapon:
		EventBus.weapon_reload_started.emit(duration)


func _on_reload_finished(source: Weapon) -> void:
	if source == weapon:
		EventBus.weapon_reload_finished.emit()


func _on_hit_landed(zone: Hitbox.Zone, killed: bool) -> void:
	EventBus.hit_confirmed.emit(zone, killed)
