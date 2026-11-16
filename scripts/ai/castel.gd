class_name Castel
extends Soldier
## 2장 보스 "카스텔 대령": 중장갑 + 미니건. 천천히 걸어오며 긴 연사를 퍼붓는다(쏘기 전 예열 시간이 피할 틈).
## 체력이 줄 때마다 장갑이 깨져 약점이 드러난다: 헬멧(머리) → 흉갑(가슴 코어). 드론과 병력을 부른다.

var phase: int = 0

var _summon_cooldown: float = 0.0


func _ready() -> void:
	super._ready()
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_boss_died)


func boss_data() -> CastelData:
	return data as CastelData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	phase = 0
	super.activate(spawn_position, new_target, idle, facing_yaw)
	_summon_cooldown = boss_data().summon_cooldown * 0.5
	_apply_armor()


func _process_chase(delta: float) -> Vector3:
	var boss: CastelData = boss_data()
	_summon_cooldown -= delta
	if _summon_cooldown <= 0.0 and phase >= boss.drones_from_phase:
		_summon_cooldown = boss.summon_cooldown
		if boss.drone_scene != null:
			EventBus.reinforcements_requested.emit(self, boss.drone_scene, boss.drone_count)
		if phase >= boss.squad_from_phase and boss.squad_scene != null:
			EventBus.reinforcements_requested.emit(self, boss.squad_scene, boss.squad_count)
	if phase >= boss.grenade_from_phase and is_instance_valid(target):
		_try_grenade()
	return super._process_chase(delta)


func _try_grenade() -> bool:
	return phase >= boss_data().grenade_from_phase and super._try_grenade()


## 현재 단계에 맞게 머리·가슴 코어의 피해 배율을 바꾼다(장갑 파괴).
func _apply_armor() -> void:
	var boss: CastelData = boss_data()
	var head: Hitbox = _visual.get_node_or_null("HeadHitbox") as Hitbox
	var core: Hitbox = _visual.get_node_or_null("CoreHitbox") as Hitbox
	if head != null and not boss.head_multiplier_by_phase.is_empty():
		head.damage_multiplier = boss.head_multiplier_by_phase[mini(phase, boss.head_multiplier_by_phase.size() - 1)]
	if core != null and not boss.core_multiplier_by_phase.is_empty():
		core.damage_multiplier = boss.core_multiplier_by_phase[mini(phase, boss.core_multiplier_by_phase.size() - 1)]
	# 깨진 장갑 조각은 모형에서도 사라진다.
	var helmet: Node3D = _visual.get_node_or_null("ArmorHelmet") as Node3D
	var plate: Node3D = _visual.get_node_or_null("ArmorPlate") as Node3D
	if helmet != null:
		helmet.visible = phase < 1
	if plate != null:
		plate.visible = phase < 2


func _on_health_changed(current: float, maximum: float) -> void:
	if state == State.INACTIVE:
		return
	EventBus.boss_health_changed.emit(data.display_name, current, maximum)
	var ratio: float = current / maximum if maximum > 0.0 else 0.0
	var new_phase: int = 0
	for threshold: float in boss_data().phase_thresholds:
		if ratio <= threshold:
			new_phase += 1
	if new_phase > phase:
		phase = new_phase
		_apply_armor()
		EventBus.boss_phase_changed.emit(phase)


func _on_boss_died(_info: DamageInfo) -> void:
	EventBus.boss_defeated.emit()
