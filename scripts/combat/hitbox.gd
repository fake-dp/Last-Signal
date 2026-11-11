class_name Hitbox
extends Area3D
## 부위별 피격 판정 영역. 히트스캔 레이가 이 Area에 맞으면 연결된 HealthComponent로 피해를 넘긴다.
## 충돌 레이어는 hitbox(4)만 쓴다.

enum Zone { HEAD, BODY, LIMB }

@export var zone: Zone = Zone.BODY
@export var health: HealthComponent
## 착탄 이펙트 선택용 표면 태그.
@export var surface: StringName = &"flesh"


## 피해를 전달한다. 이 피격으로 대상이 죽었으면 true.
func apply_hit(info: DamageInfo) -> bool:
	if health == null:
		return false
	info.zone = zone
	return health.apply_damage(info)


func set_enabled(enabled: bool) -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", not enabled)
