class_name UpgradeRules
extends Resource
## 무기 강화 규칙. 부품을 써서 데미지·반동·탄창을 단계별로 올린다. data/economy/upgrades.tres

const TRACK_DAMAGE: StringName = &"damage"
const TRACK_RECOIL: StringName = &"recoil"
const TRACK_MAGAZINE: StringName = &"magazine"
const TRACKS: Array[StringName] = [TRACK_DAMAGE, TRACK_RECOIL, TRACK_MAGAZINE]

## 단계별 부품 비용. 길이가 곧 최대 단계.
@export var part_costs: PackedInt32Array = PackedInt32Array()
## 단계당 데미지 증가 비율.
@export var damage_per_level: float = 0.0
## 단계당 반동 감소 비율.
@export var recoil_per_level: float = 0.0
## 단계당 탄창 증가 비율.
@export var magazine_per_level: float = 0.0


func max_level() -> int:
	return part_costs.size()


## 다음 단계 비용. 이미 최대면 -1.
func cost_for(current_level: int) -> int:
	return part_costs[current_level] if current_level < part_costs.size() else -1


static func track_name(track: StringName) -> String:
	match track:
		TRACK_DAMAGE:
			return "데미지"
		TRACK_RECOIL:
			return "반동 제어"
		_:
			return "탄창"


## 강화 단계를 반영한 무기 데이터 사본을 만든다. levels: {track: level}.
func apply(base: WeaponData, levels: Dictionary) -> WeaponData:
	var data: WeaponData = base.duplicate()
	var damage_level: int = int(levels.get(TRACK_DAMAGE, 0))
	var recoil_level: int = int(levels.get(TRACK_RECOIL, 0))
	var magazine_level: int = int(levels.get(TRACK_MAGAZINE, 0))
	data.damage = base.damage * (1.0 + damage_per_level * damage_level)
	var recoil_scale: float = maxf(1.0 - recoil_per_level * recoil_level, 0.0)
	var pattern: PackedVector2Array = PackedVector2Array()
	for kick: Vector2 in base.recoil_pattern:
		pattern.append(kick * recoil_scale)
	data.recoil_pattern = pattern
	data.recoil_random = base.recoil_random * recoil_scale
	data.magazine_size = roundi(base.magazine_size * (1.0 + magazine_per_level * magazine_level))
	return data
