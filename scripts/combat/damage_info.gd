class_name DamageInfo
extends RefCounted
## 한 번의 피해에 대한 정보. 무기 → Hitbox → HealthComponent 로 전달된다.

var amount: float = 0.0
var zone: Hitbox.Zone = Hitbox.Zone.BODY
var hit_position: Vector3 = Vector3.ZERO
var hit_normal: Vector3 = Vector3.UP
var direction: Vector3 = Vector3.FORWARD
var distance: float = 0.0
## 피해를 준 주체(플레이어·적). 없을 수 있다.
var source: Node = null
