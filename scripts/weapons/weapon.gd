class_name Weapon
extends Node3D
## 히트스캔 총기 한 자루의 로직: 연사, 탄약, 재장전, 반동, 탄 퍼짐, 조준 전환.
## 수치는 전부 WeaponData. 입력은 바깥(PlayerWeaponHandler 등)에서 set_trigger/set_aiming/request_reload 로 넣는다.
## 씬 트리 밖에서도 tick() 으로 돌릴 수 있다(테스트).

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/throwable_projectile.tscn")

signal fired
signal dry_fired
signal ammo_changed(in_magazine: int, in_reserve: int)
signal reload_started(duration: float)
signal reload_finished
## 사격이 Hitbox에 맞았다.
signal hit_landed(zone: Hitbox.Zone, killed: bool)
## 탄 한 발이 날아간 끝점(착탄점, 아무것도 안 맞았으면 사거리 끝) — 예광용.
signal shot_traced(to: Vector3)

@export var data: WeaponData

var ammo_in_magazine: int = 0
var reserve_ammo: int = 0
var is_reloading: bool = false
## 0 = 지향, 1 = 완전 조준.
var ads_blend: float = 0.0
## 0 = 집어넣음, 1 = 꺼내 든 상태. 무기 교체 중에는 바깥(PlayerWeaponHandler)에서 움직인다.
var equip_blend: float = 1.0
## 현재 카메라 반동 오프셋(도). x = 오른쪽, y = 위쪽.
var recoil_offset: Vector2 = Vector2.ZERO
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# --- 사용자(플레이어/AI)가 넣어주는 맥락 ---
## 탄이 나가는 기준(카메라). 위치에서 -Z 방향으로 쏜다.
var aim_source: Node3D = null
## 자기 자신은 맞지 않게 제외할 몸체.
var shooter: CollisionObject3D = null
## 이동 속도 비율(0~1), 공중 여부 — 탄 퍼짐에 반영.
var move_factor: float = 0.0
var airborne: bool = false
## true면 쏠 수도 조준할 수도 없다(질주 중).
var blocked: bool = false

var _trigger_held: bool = false
var _trigger_fresh: bool = false
var _wants_aim: bool = false
var _cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration: float = 0.0
var _shot_index: int = 0
var _time_since_shot: float = INF
var _recoil_target: Vector2 = Vector2.ZERO
var _ray_query: PhysicsRayQueryParameters3D
var _shot_hit: bool = false
var _shot_zone: Hitbox.Zone = Hitbox.Zone.LIMB
var _shot_killed: bool = false
var _projectiles: Array[ThrowableProjectile] = []


func _ready() -> void:
	initialize()


## 탄약을 초기 상태로 채운다.
func initialize() -> void:
	if data == null:
		return
	ammo_in_magazine = data.magazine_size
	reserve_ammo = data.reserve_ammo_start
	is_reloading = false
	_cooldown = 0.0
	_shot_index = 0
	_time_since_shot = INF
	_recoil_target = Vector2.ZERO
	recoil_offset = Vector2.ZERO
	ads_blend = 0.0
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)


func _physics_process(delta: float) -> void:
	tick_logic(delta)


func _process(delta: float) -> void:
	tick_smooth(delta)


func tick(delta: float) -> void:
	tick_logic(delta)
	tick_smooth(delta)


func set_trigger(held: bool) -> void:
	if held and not _trigger_held:
		_trigger_fresh = true
	_trigger_held = held


func set_aiming(aiming: bool) -> void:
	_wants_aim = aiming


func is_aiming() -> bool:
	return _wants_aim and not is_reloading and not blocked


func can_reload() -> bool:
	return data != null and not is_reloading and ammo_in_magazine < data.magazine_size and reserve_ammo > 0


func request_reload() -> bool:
	if not can_reload():
		return false
	is_reloading = true
	_reload_timer = data.reload_time_empty if ammo_in_magazine == 0 else data.reload_time
	_reload_duration = _reload_timer
	AudioManager.play_2d(data.reload_sound, AudioManager.BUS_GUNFIRE)
	reload_started.emit(_reload_timer)
	return true


## 탄약을 지정 값으로 되돌린다(체크포인트 복귀). 재장전·반동도 초기화한다.
func set_ammo(in_magazine: int, in_reserve: int) -> void:
	var was_reloading: bool = is_reloading
	initialize()
	ammo_in_magazine = clampi(in_magazine, 0, data.magazine_size)
	reserve_ammo = clampi(in_reserve, 0, data.reserve_ammo_max)
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)
	if was_reloading:
		reload_finished.emit()


## 지금 재장전(한 발씩 넣는 총은 그 한 발)이 얼마나 진행됐는가 (0~1).
func reload_progress() -> float:
	if not is_reloading or _reload_duration <= 0.0:
		return 0.0
	return clampf(1.0 - _reload_timer / _reload_duration, 0.0, 1.0)


## 진행 중인 재장전을 취소한다(무기 교체).
func cancel_reload() -> void:
	if is_reloading:
		_end_reload()


func add_reserve_ammo(amount: int) -> int:
	var added: int = clampi(amount, 0, data.reserve_ammo_max - reserve_ammo)
	if added > 0:
		reserve_ammo += added
		ammo_changed.emit(ammo_in_magazine, reserve_ammo)
	return added


## 현재 탄 퍼짐 원뿔 반각(도).
func current_spread() -> float:
	var spread: float = lerpf(data.spread_hip, data.spread_ads, ads_blend)
	spread += data.spread_move_penalty * move_factor
	if airborne:
		spread += data.spread_air_penalty
	return spread


## 사격·재장전 타이머 (물리 틱).
func tick_logic(delta: float) -> void:
	if data == null:
		return
	_time_since_shot += delta
	if _time_since_shot >= data.recoil_pattern_reset_time:
		_shot_index = 0

	if is_reloading:
		# 한 발씩 넣는 총은 쏘려고 하면 장전을 끊는다.
		if data.reload_per_round and _trigger_fresh and ammo_in_magazine > 0:
			_end_reload()
		else:
			_reload_timer -= delta
			if _reload_timer <= 0.0:
				_finish_reload()

	_cooldown -= delta
	var wants_fire: bool = _trigger_held and (data.automatic or _trigger_fresh) and not blocked and not is_reloading
	if not wants_fire:
		_cooldown = maxf(_cooldown, 0.0)
	elif ammo_in_magazine <= 0:
		_cooldown = maxf(_cooldown, 0.0)
		if _trigger_fresh:
			AudioManager.play_2d(data.dry_fire_sound, AudioManager.BUS_GUNFIRE)
			dry_fired.emit()
			request_reload()
	else:
		while _cooldown <= 0.0 and ammo_in_magazine > 0:
			_fire_shot()
			_cooldown += data.shot_interval()
			if not data.automatic:
				_cooldown = maxf(_cooldown, 0.0)
				break
	_trigger_fresh = false


## 반동·조준 전환 보간 (렌더 프레임).
func tick_smooth(delta: float) -> void:
	if data == null:
		return
	var aim_target: float = 1.0 if is_aiming() else 0.0
	ads_blend = move_toward(ads_blend, aim_target, delta / data.ads_time) if data.ads_time > 0.0 else aim_target

	if _time_since_shot >= data.recoil_recovery_delay:
		_recoil_target = _recoil_target.lerp(Vector2.ZERO, 1.0 - exp(-data.recoil_recovery_speed * delta))
	recoil_offset = recoil_offset.lerp(_recoil_target, 1.0 - exp(-data.recoil_snappiness * delta))


func _fire_shot() -> void:
	ammo_in_magazine -= 1
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)

	if aim_source != null and aim_source.is_inside_tree():
		_shot_hit = false
		_shot_killed = false
		_shot_zone = Hitbox.Zone.LIMB
		EventBus.noise_emitted.emit(aim_source.global_position, data.noise_radius)
		if data.projectile != null:
			_launch_projectile()
		else:
			for i: int in maxi(data.pellets, 1):
				_cast_shot()
		if _shot_hit:
			hit_landed.emit(_shot_zone, _shot_killed)

	var kick: Vector2 = data.recoil_at(_shot_index)
	kick.x += rng.randf_range(-data.recoil_random.x, data.recoil_random.x)
	kick.y += rng.randf_range(-data.recoil_random.y, data.recoil_random.y)
	_recoil_target += kick * lerpf(1.0, data.recoil_ads_multiplier, ads_blend)
	_shot_index += 1
	_time_since_shot = 0.0

	AudioManager.play_2d(data.fire_sound, AudioManager.BUS_GUNFIRE)
	fired.emit()


## 투사체 무기: 조준 방향으로 유탄을 쏜다. 던져진 물체는 쏜 사람 아래에 두고 돌려쓴다(무기를 바꿔도 사라지지 않게).
func _launch_projectile() -> void:
	var direction: Vector3 = _spread_direction(aim_source.global_transform.basis)
	var projectile: ThrowableProjectile = null
	for candidate: ThrowableProjectile in _projectiles:
		if not candidate.is_active:
			projectile = candidate
			break
	if projectile == null:
		projectile = PROJECTILE_SCENE.instantiate()
		projectile.top_level = true
		var host: Node = shooter if shooter != null else self
		host.add_child(projectile)
		_projectiles.append(projectile)
	var launch_velocity: Vector3 = direction * data.projectile.throw_speed + Vector3.UP * data.projectile.throw_lift
	projectile.launch(data.projectile, aim_source.global_position + direction * 0.8, launch_velocity, shooter)


func _cast_shot() -> void:
	var origin: Vector3 = aim_source.global_position
	var direction: Vector3 = _spread_direction(aim_source.global_transform.basis)

	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.new()
		_ray_query.collide_with_areas = true
		_ray_query.collide_with_bodies = true
		_ray_query.collision_mask = PhysicsLayers.BULLET_MASK
	_ray_query.from = origin
	_ray_query.to = origin + direction * data.max_range
	if shooter != null:
		_ray_query.exclude = [shooter.get_rid()]

	var hit: Dictionary = aim_source.get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if hit.is_empty():
		shot_traced.emit(_ray_query.to)
		return
	var hit_position: Vector3 = hit["position"]
	shot_traced.emit(hit_position)
	var hit_normal: Vector3 = hit["normal"]
	var collider: Object = hit["collider"]
	var surface: StringName = &"default"

	if collider is Hitbox:
		var hitbox: Hitbox = collider
		surface = hitbox.surface
		var info: DamageInfo = DamageInfo.new()
		info.distance = origin.distance_to(hit_position)
		info.amount = data.damage_for(hitbox.zone, info.distance)
		info.hit_position = hit_position
		info.hit_normal = hit_normal
		info.direction = direction
		info.source = shooter
		var killed: bool = hitbox.apply_hit(info)
		# 산탄처럼 여러 탄이 맞아도 한 발로 센다. 가장 좋은 부위(머리 우선)를 알린다.
		_shot_hit = true
		_shot_killed = _shot_killed or killed
		if _zone_rank(hitbox.zone) < _zone_rank(_shot_zone):
			_shot_zone = hitbox.zone
	elif collider is Node and (collider as Node).has_meta(&"surface"):
		surface = (collider as Node).get_meta(&"surface")

	EventBus.bullet_impact.emit(hit_position, hit_normal, surface)


## 조준 기준의 -Z 를 중심으로 퍼짐 원뿔 안에서 균일하게 뽑는다.
func _spread_direction(aim_basis: Basis) -> Vector3:
	var half_angle: float = deg_to_rad(current_spread())
	if half_angle <= 0.0:
		return -aim_basis.z
	var angle: float = half_angle * sqrt(rng.randf())
	var roll: float = rng.randf() * TAU
	var local: Vector3 = Vector3(sin(angle) * cos(roll), sin(angle) * sin(roll), -cos(angle))
	return (aim_basis * local).normalized()


func _zone_rank(zone: Hitbox.Zone) -> int:
	match zone:
		Hitbox.Zone.HEAD:
			return 0
		Hitbox.Zone.BODY:
			return 1
		_:
			return 2


func _finish_reload() -> void:
	var wanted: int = 1 if data.reload_per_round else data.magazine_size
	var moved: int = mini(mini(wanted, data.magazine_size - ammo_in_magazine), reserve_ammo)
	ammo_in_magazine += moved
	reserve_ammo -= moved
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)
	if data.reload_per_round and ammo_in_magazine < data.magazine_size and reserve_ammo > 0:
		_reload_timer = data.reload_time
		_reload_duration = _reload_timer
		return
	_end_reload()


func _end_reload() -> void:
	is_reloading = false
	reload_finished.emit()
