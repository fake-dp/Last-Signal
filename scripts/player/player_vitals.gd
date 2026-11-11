class_name PlayerVitals
extends Node
## 플레이어 생존 규칙: 방탄판이 먼저 피해를 막고, 피격 후 일정 시간이 지나면 체력이 일부 자동회복된다.
## 악몽 난이도에서는 자동회복이 없다(PLANNING §5).

var armor_plates: int = 0
## 맨 바깥 방탄판의 남은 내구도.
var top_plate_health: float = 0.0

var _stats: PlayerStatsData
var _health: HealthComponent
var _time_since_damage: float = 0.0


func setup(stats: PlayerStatsData, health: HealthComponent) -> void:
	_stats = stats
	_health = health
	armor_plates = mini(stats.start_armor_plates, stats.max_armor_plates)
	top_plate_health = stats.armor_plate_health if armor_plates > 0 else 0.0
	_time_since_damage = 0.0
	_emit_armor()


## 피해를 받는다. 방탄판 → 체력 순서. 이 피해로 죽었으면 true.
func apply_damage(info: DamageInfo) -> bool:
	if not _health.is_alive() or info.amount <= 0.0:
		return false
	_time_since_damage = 0.0
	EventBus.player_damaged.emit(info)
	var remaining: float = info.amount
	while remaining > 0.0 and armor_plates > 0:
		var absorbed: float = minf(remaining, top_plate_health)
		top_plate_health -= absorbed
		remaining -= absorbed
		if top_plate_health <= 0.0:
			armor_plates -= 1
			top_plate_health = _stats.armor_plate_health if armor_plates > 0 else 0.0
	_emit_armor()
	if remaining <= 0.0:
		return false
	info.amount = remaining
	return _health.apply_damage(info)


## 방탄판을 더한다. 실제로 더해진 장수를 돌려준다.
func add_armor_plates(count: int) -> int:
	var added: int = clampi(count, 0, _stats.max_armor_plates - armor_plates)
	if added > 0:
		armor_plates += added
		top_plate_health = _stats.armor_plate_health
		_emit_armor()
	return added


## 방탄판 상태를 되돌린다(체크포인트 복귀).
func restore(plates: int, plate_health: float) -> void:
	armor_plates = clampi(plates, 0, _stats.max_armor_plates)
	top_plate_health = plate_health if armor_plates > 0 else 0.0
	_time_since_damage = 0.0
	_emit_armor()


func broadcast() -> void:
	_emit_armor()


func _process(delta: float) -> void:
	if _health == null or not _health.is_alive():
		return
	_time_since_damage += delta
	if GameState.difficulty == GameState.Difficulty.NIGHTMARE:
		return
	var cap: float = _stats.max_health * _stats.regen_cap_ratio
	if _time_since_damage >= _stats.regen_delay and _health.current_health < cap:
		_health.heal(minf(_stats.regen_rate * delta, cap - _health.current_health))


func _emit_armor() -> void:
	var ratio: float = top_plate_health / _stats.armor_plate_health if _stats.armor_plate_health > 0.0 else 0.0
	EventBus.player_armor_changed.emit(armor_plates, ratio)
