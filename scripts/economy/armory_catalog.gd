class_name ArmoryCatalog
extends Resource
## 상점·정비에서 다루는 전체 목록과 시작 상태. data/economy/catalog.tres

@export var weapons: Array[WeaponData] = []
@export var perks: Array[PerkData] = []
## 투척물 2종: [0] = 수류탄 키(G), [1] = 보조 투척 키(4).
@export var throwables: Array[ThrowableData] = []
@export var upgrade_rules: UpgradeRules
## 플레이 순서대로의 스테이지.
@export var stages: Array[StageData] = []

## 스테이지별 도전 과제와 수집품.
@export var extra_set: StageExtraSet
## 수집품 하나를 주울 때의 크레딧, 별 하나를 새로 딸 때의 부품.
@export var credits_per_collectible: int = 0
@export var parts_per_star: int = 0

@export_group("시작 상태")
@export var starting_credits: int = 0
@export var starting_parts: int = 0
@export var starting_primary: StringName = &""
@export var starting_secondary: StringName = &""
## 특성 칸 수: 1장에서 1칸, 장이 열릴 때마다 1칸씩(최대 3).
@export var perk_slots_per_chapter: int = 1
@export var max_perk_slots: int = 3


func weapon(id: StringName) -> WeaponData:
	for data: WeaponData in weapons:
		if data.id == id:
			return data
	return null


func perk(id: StringName) -> PerkData:
	for data: PerkData in perks:
		if data.id == id:
			return data
	return null


func extra(stage_id: String) -> StageExtraData:
	for data: StageExtraData in extra_set.extras:
		if data.stage_id == stage_id:
			return data
	return null


## 전체 수집품 수.
func collectible_count() -> int:
	var count: int = 0
	for data: StageExtraData in extra_set.extras:
		count += data.collectibles.size()
	return count


func stage(id: String) -> StageData:
	for data: StageData in stages:
		if data.id == id:
			return data
	return null
