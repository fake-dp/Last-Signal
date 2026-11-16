class_name HealthComponent
extends Node
## 체력 보관·피해 처리. 반응(휘청·사망 연출)은 시그널을 받은 쪽이 한다.

signal health_changed(current: float, maximum: float)
signal damaged(info: DamageInfo)
signal died(info: DamageInfo)

var max_health: float = 0.0
var current_health: float = 0.0
## true 인 동안은 어떤 피해도 받지 않는다(보호막 뒤의 대상).
var invulnerable: bool = false


## 최대 체력을 정하고 가득 채운다. 수치는 data/ 의 Resource에서 받아 넘긴다.
func setup(maximum: float) -> void:
	max_health = maximum
	reset()


func reset() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


## 체력을 지정 값으로 되돌린다(체크포인트 복귀).
func set_health(value: float) -> void:
	current_health = clampf(value, 0.0, max_health)
	health_changed.emit(current_health, max_health)


func is_alive() -> bool:
	return current_health > 0.0


## 피해를 적용한다. 이 피해로 죽었으면 true.
func apply_damage(info: DamageInfo) -> bool:
	if not is_alive() or info.amount <= 0.0 or invulnerable:
		return false
	current_health = maxf(current_health - info.amount, 0.0)
	health_changed.emit(current_health, max_health)
	damaged.emit(info)
	if current_health <= 0.0:
		died.emit(info)
		return true
	return false


func heal(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	current_health = minf(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)
