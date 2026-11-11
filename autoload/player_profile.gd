extends Node
## 플레이어의 영구 진행 상황: 크레딧·부품, 보유 무기와 강화, 장비(주/보조 무기, 특성), 클리어 기록.
## 상점(정비 화면)이 바꾸고, 스테이지가 읽는다. 저장은 SaveManager(JSON)를 거친다.

signal changed

const CATALOG: ArmoryCatalog = preload("res://data/economy/catalog.tres")
const SAVE_KEY: String = "profile"

var save_path: String = SaveManager.DEFAULT_PATH
var credits: int = 0
var parts: int = 0
var owned_weapons: Array[StringName] = []
## 무기 id → {강화 종류: 단계}.
var upgrades: Dictionary = {}
var primary_id: StringName = &""
var secondary_id: StringName = &""
var owned_perks: Array[StringName] = []
var equipped_perks: Array[StringName] = []
## 스테이지 id → {"clears": int, "best_time": float}.
var cleared: Dictionary = {}
## 스테이지 id → 별 비트(1 클리어, 2 어려움 이상 클리어, 4 도전 과제).
var stars: Dictionary = {}
## 주운 수집품 id.
var lore_found: Array[StringName] = []

const STAR_CLEAR: int = 1
const STAR_HARD: int = 2
const STAR_CHALLENGE: int = 4


func _ready() -> void:
	reset()
	load_profile()


## 새 게임 상태로 되돌린다(저장하지는 않는다).
func reset() -> void:
	credits = CATALOG.starting_credits
	parts = CATALOG.starting_parts
	primary_id = CATALOG.starting_primary
	secondary_id = CATALOG.starting_secondary
	owned_weapons = []
	for data: WeaponData in CATALOG.weapons:
		if data.id == primary_id or data.id == secondary_id:
			owned_weapons.append(data.id)
	upgrades = {}
	owned_perks = []
	equipped_perks = []
	cleared = {}
	stars = {}
	lore_found = []
	changed.emit()


# ---------- 저장 ----------

func save() -> bool:
	SaveManager.data[SAVE_KEY] = to_dict()
	return SaveManager.save_game(save_path)


func load_profile() -> bool:
	if not SaveManager.load_game(save_path):
		return false
	var stored: Variant = SaveManager.data.get(SAVE_KEY)
	if not (stored is Dictionary):
		return false
	from_dict(stored)
	return true


func to_dict() -> Dictionary:
	return {
		"credits": credits,
		"parts": parts,
		"owned_weapons": _names(owned_weapons),
		"upgrades": upgrades,
		"primary": String(primary_id),
		"secondary": String(secondary_id),
		"owned_perks": _names(owned_perks),
		"equipped_perks": _names(equipped_perks),
		"cleared": cleared,
		"stars": stars,
		"lore_found": _names(lore_found),
	}


func from_dict(data: Dictionary) -> void:
	reset()
	credits = int(data.get("credits", credits))
	parts = int(data.get("parts", parts))
	for name: Variant in data.get("owned_weapons", []):
		var id: StringName = StringName(str(name))
		if CATALOG.weapon(id) != null and not owned_weapons.has(id):
			owned_weapons.append(id)
	var stored_upgrades: Variant = data.get("upgrades", {})
	if stored_upgrades is Dictionary:
		for weapon_name: Variant in stored_upgrades:
			var levels: Dictionary = {}
			for track: Variant in stored_upgrades[weapon_name]:
				levels[StringName(str(track))] = int(stored_upgrades[weapon_name][track])
			upgrades[StringName(str(weapon_name))] = levels
	var stored_primary: StringName = StringName(str(data.get("primary", "")))
	if owned_weapons.has(stored_primary):
		primary_id = stored_primary
	var stored_secondary: StringName = StringName(str(data.get("secondary", "")))
	if owned_weapons.has(stored_secondary):
		secondary_id = stored_secondary
	for name: Variant in data.get("owned_perks", []):
		if CATALOG.perk(StringName(str(name))) != null:
			owned_perks.append(StringName(str(name)))
	var stored_cleared: Variant = data.get("cleared", {})
	if stored_cleared is Dictionary:
		cleared = stored_cleared
	var stored_stars: Variant = data.get("stars", {})
	if stored_stars is Dictionary:
		for stage_id: Variant in stored_stars:
			stars[str(stage_id)] = int(stored_stars[stage_id])
	# 별 기록이 없던 저장 파일: 클리어한 스테이지는 첫 별을 준다.
	for stage_id: Variant in cleared:
		stars[str(stage_id)] = int(stars.get(str(stage_id), 0)) | STAR_CLEAR
	for name: Variant in data.get("lore_found", []):
		if not lore_found.has(StringName(str(name))):
			lore_found.append(StringName(str(name)))
	for name: Variant in data.get("equipped_perks", []):
		var id: StringName = StringName(str(name))
		if owned_perks.has(id) and equipped_perks.size() < perk_slots():
			equipped_perks.append(id)
	changed.emit()


# ---------- 무기 ----------

func owns_weapon(id: StringName) -> bool:
	return owned_weapons.has(id)


func is_weapon_unlocked(data: WeaponData) -> bool:
	return data.unlock_stage == "" or cleared.has(data.unlock_stage)


func buy_weapon(id: StringName) -> bool:
	var data: WeaponData = CATALOG.weapon(id)
	if data == null or owns_weapon(id) or not is_weapon_unlocked(data) or credits < data.price:
		return false
	credits -= data.price
	owned_weapons.append(id)
	changed.emit()
	return true


## 보유한 무기를 그 무기의 칸(주/보조)에 장착한다.
func equip_weapon(id: StringName) -> bool:
	var data: WeaponData = CATALOG.weapon(id)
	if data == null or not owns_weapon(id):
		return false
	if data.slot == WeaponData.Slot.PRIMARY:
		primary_id = id
	else:
		secondary_id = id
	changed.emit()
	return true


func is_equipped(id: StringName) -> bool:
	return id == primary_id or id == secondary_id


func loadout_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in [primary_id, secondary_id]:
		if id != &"":
			ids.append(id)
	return ids


func upgrade_level(id: StringName, track: StringName) -> int:
	return int((upgrades.get(id, {}) as Dictionary).get(track, 0))


## 다음 강화 비용(부품). 최대 단계면 -1.
func upgrade_cost(id: StringName, track: StringName) -> int:
	return CATALOG.upgrade_rules.cost_for(upgrade_level(id, track))


func buy_upgrade(id: StringName, track: StringName) -> bool:
	var cost: int = upgrade_cost(id, track)
	if not owns_weapon(id) or cost < 0 or parts < cost:
		return false
	parts -= cost
	var levels: Dictionary = upgrades.get_or_add(id, {})
	levels[track] = upgrade_level(id, track) + 1
	changed.emit()
	return true


## 강화와 장착한 특성을 반영한 무기 데이터(사본).
func build_weapon_data(id: StringName) -> WeaponData:
	var base: WeaponData = CATALOG.weapon(id)
	if base == null:
		return null
	var data: WeaponData = CATALOG.upgrade_rules.apply(base, upgrades.get(id, {}))
	for perk: PerkData in equipped_perk_data():
		data.reload_time *= perk.reload_time_multiplier
		data.reload_time_empty *= perk.reload_time_multiplier
		data.reserve_ammo_start = roundi(data.reserve_ammo_start * perk.reserve_ammo_multiplier)
		data.reserve_ammo_max = roundi(data.reserve_ammo_max * perk.reserve_ammo_multiplier)
	var ammo: float = GameState.rules().ammo_multiplier
	data.reserve_ammo_start = roundi(data.reserve_ammo_start * ammo)
	data.reserve_ammo_max = roundi(data.reserve_ammo_max * ammo)
	return data


# ---------- 특성 ----------

## 열린 장 수. 1장은 처음부터, 그 뒤는 장 보스를 깰 때마다.
func chapters_unlocked() -> int:
	var chapter: int = 1
	for stage: StageData in CATALOG.stages:
		if stage.unlocks_chapter > 0 and cleared.has(stage.id):
			chapter = maxi(chapter, stage.unlocks_chapter)
	return chapter


func perk_slots() -> int:
	return mini(chapters_unlocked() * CATALOG.perk_slots_per_chapter, CATALOG.max_perk_slots)


func buy_perk(id: StringName) -> bool:
	var data: PerkData = CATALOG.perk(id)
	if data == null or owned_perks.has(id) or credits < data.price:
		return false
	credits -= data.price
	owned_perks.append(id)
	changed.emit()
	return true


## 장착/해제를 뒤집는다. 칸이 가득 차 있으면 장착하지 못한다.
func toggle_perk(id: StringName) -> bool:
	if not owned_perks.has(id):
		return false
	if equipped_perks.has(id):
		equipped_perks.erase(id)
	elif equipped_perks.size() < perk_slots():
		equipped_perks.append(id)
	else:
		return false
	changed.emit()
	return true


func equipped_perk_data() -> Array[PerkData]:
	var list: Array[PerkData] = []
	for id: StringName in equipped_perks:
		var data: PerkData = CATALOG.perk(id)
		if data != null:
			list.append(data)
	return list


## 특성을 반영한 플레이어 수치(사본).
func build_player_stats(base: PlayerStatsData) -> PlayerStatsData:
	var stats: PlayerStatsData = base.duplicate()
	for perk: PerkData in equipped_perk_data():
		stats.max_health += perk.max_health_bonus
		stats.start_armor_plates = mini(stats.start_armor_plates + perk.extra_armor_plates, stats.max_armor_plates)
	return stats


func build_player_movement(base: PlayerMovementData) -> PlayerMovementData:
	var movement: PlayerMovementData = base.duplicate()
	for perk: PerkData in equipped_perk_data():
		movement.sprint_speed *= perk.sprint_speed_multiplier
	return movement


func extra_throwables() -> int:
	var extra: int = 0
	for perk: PerkData in equipped_perk_data():
		extra += perk.extra_throwables
	return extra


# ---------- 스테이지 ----------

func is_stage_unlocked(stage: StageData) -> bool:
	var index: int = CATALOG.stages.find(stage)
	return index <= 0 or cleared.has(CATALOG.stages[index - 1].id)


func is_stage_cleared(stage_id: String) -> bool:
	return cleared.has(stage_id)


func star_mask(stage_id: String) -> int:
	return int(stars.get(stage_id, 0))


## 그 스테이지에서 딴 별 수(0~3).
func star_count(stage_id: String) -> int:
	var mask: int = star_mask(stage_id)
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


func total_stars() -> int:
	var total: int = 0
	for stage_id: String in stars:
		total += star_count(stage_id)
	return total


func has_lore(id: StringName) -> bool:
	return lore_found.has(id)


## 수집품을 기록하고 바로 저장한다. 새로 얻었으면 true.
func collect_lore(id: StringName) -> bool:
	if lore_found.has(id):
		return false
	lore_found.append(id)
	changed.emit()
	save()
	return true


## 클리어 보상을 지급하고 기록한 뒤 저장한다. 별(클리어 · 어려움 이상 · 도전 과제)도 여기서 매긴다.
func record_clear(stage_id: String, stats: StageStats) -> void:
	var earned: int = STAR_CLEAR
	if GameState.difficulty >= GameState.Difficulty.HARD:
		earned |= STAR_HARD
	var extra: StageExtraData = CATALOG.extra(stage_id)
	if extra != null and extra.challenge_met(stats):
		earned |= STAR_CHALLENGE
	var before: int = star_count(stage_id)
	stars[stage_id] = star_mask(stage_id) | earned
	stats.stars = star_mask(stage_id)
	stats.new_stars = star_count(stage_id) - before
	stats.parts += stats.new_stars * CATALOG.parts_per_star
	credits += stats.credits
	parts += stats.parts
	var record: Dictionary = cleared.get(stage_id, {"clears": 0, "best_time": 0.0})
	record["clears"] = int(record["clears"]) + 1
	var best: float = float(record["best_time"])
	record["best_time"] = stats.time if best <= 0.0 else minf(best, stats.time)
	cleared[stage_id] = record
	changed.emit()
	save()


func _names(list: Array[StringName]) -> Array[String]:
	var names: Array[String] = []
	for id: StringName in list:
		names.append(String(id))
	return names
