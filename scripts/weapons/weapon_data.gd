class_name WeaponData
extends Resource
## 무기 한 종의 모든 수치. data/weapons/*.tres 로 저장한다.

enum Slot { PRIMARY, SECONDARY }

@export_group("기본")
@export var id: StringName = &""
@export var display_name: String = ""
## 상점에 보이는 분류 이름(예: 기관단총).
@export var category: String = ""
@export var slot: Slot = Slot.PRIMARY
## 이 무기의 씬(뷰모델 포함) 경로.
@export_file("*.tscn") var scene_path: String = ""
@export var automatic: bool = true
## 한 발에 나가는 탄 수(산탄총).
@export var pellets: int = 1
## 비어 있지 않으면 히트스캔 대신 이 투사체를 쏜다(유탄 발사기). 속도·폭발 수치는 ThrowableData.
@export var projectile: ThrowableData
## 쏠 때 탄피가 튀어나온다(유탄 발사기는 false).
@export var ejects_casing: bool = true

@export_group("상점")
## 0이면 처음부터 가지고 있다.
@export var price: int = 0
## 이 스테이지를 클리어해야 상점에 풀린다. 비우면 처음부터.
@export var unlock_stage: String = ""

@export_group("데미지")
@export var damage: float = 0.0
@export var head_multiplier: float = 2.0
@export var body_multiplier: float = 1.0
@export var limb_multiplier: float = 0.75
## 최대 사거리(m). 이 밖은 맞지 않는다.
@export var max_range: float = 0.0
## 이 거리부터 데미지가 줄기 시작한다(m).
@export var falloff_start: float = 0.0
## 이 거리에서 최소 배율에 도달한다(m).
@export var falloff_end: float = 0.0
@export_range(0.0, 1.0) var falloff_min_multiplier: float = 1.0

@export_group("연사 · 탄약")
## 분당 발사 수.
@export var fire_rate_rpm: float = 0.0
@export var magazine_size: int = 0
@export var reserve_ammo_start: int = 0
@export var reserve_ammo_max: int = 0
## 탄이 남은 상태의 재장전 시간(초).
@export var reload_time: float = 0.0
## 빈 탄창 재장전 시간(초). 더 길다.
@export var reload_time_empty: float = 0.0
## 한 발씩 넣는 방식(산탄총). reload_time 은 한 발당 시간, reload_time_empty 는 빈 상태에서 첫 발 시간.
@export var reload_per_round: bool = false
## 꺼내는 / 집어넣는 시간(초).
@export var equip_time: float = 0.0
@export var holster_time: float = 0.0

@export_group("반동")
## 발당 카메라 반동(도). x = 좌우(+가 오른쪽), y = 위쪽. 연사하면 순서대로 진행하고 끝에서는 마지막 값을 반복한다.
@export var recoil_pattern: PackedVector2Array = PackedVector2Array()
## 발마다 더해지는 무작위 반동 범위(도).
@export var recoil_random: Vector2 = Vector2.ZERO
## 조준 중 반동 배율.
@export var recoil_ads_multiplier: float = 1.0
## 목표 반동에 따라붙는 속도(클수록 날카롭다).
@export var recoil_snappiness: float = 0.0
## 사격을 멈춘 뒤 반동이 복귀하기 시작할 때까지의 시간(초).
@export var recoil_recovery_delay: float = 0.0
## 반동 복귀 속도(클수록 빨리 돌아온다).
@export var recoil_recovery_speed: float = 0.0
## 이 시간(초) 동안 쏘지 않으면 패턴이 처음으로 돌아간다.
@export var recoil_pattern_reset_time: float = 0.0

@export_group("탄 퍼짐")
## 지향 사격 퍼짐 원뿔 반각(도).
@export var spread_hip: float = 0.0
## 조준 사격 퍼짐(도).
@export var spread_ads: float = 0.0
## 최고 속도로 이동할 때 더해지는 퍼짐(도).
@export var spread_move_penalty: float = 0.0
## 공중에서 더해지는 퍼짐(도).
@export var spread_air_penalty: float = 0.0

@export_group("조준")
## 조준 전환 시간(초).
@export var ads_time: float = 0.0
## 조준 시 시야각 배율 (1보다 작으면 확대).
@export var ads_fov_multiplier: float = 1.0
## 조준 중 이동 속도 배율.
@export var ads_move_multiplier: float = 1.0

@export_group("뷰모델 (절차 애니메이션)")
@export var viewmodel_hip_position: Vector3 = Vector3.ZERO
@export var viewmodel_ads_position: Vector3 = Vector3.ZERO
## 발당 뒤로 밀리는 거리(m).
@export var viewmodel_kick_back: float = 0.0
## 발당 총구가 들리는 각도(도).
@export var viewmodel_kick_pitch: float = 0.0
## 킥 복귀 속도.
@export var viewmodel_kick_return: float = 0.0
## 시점 회전에 끌려오는 흔들림 양(m/도)과 한계(m).
@export var viewmodel_sway_amount: float = 0.0
@export var viewmodel_sway_limit: float = 0.0
@export var viewmodel_sway_return: float = 0.0
## 재장전 중 총을 내리는 거리(m)와 기울기(도).
@export var viewmodel_reload_drop: float = 0.0
@export var viewmodel_reload_tilt: float = 0.0
## 재장전 중 왼손: 탄창으로 옮겨 가는 빠르기(1/초), 탄창을 빼 내리는 거리(m),
## 재장전 시간 중 탄창을 빼서 다시 꽂는 구간(시작·끝 비율).
@export var viewmodel_reload_hand_speed: float = 0.0
@export var viewmodel_reload_hand_drop: float = 0.0
@export var viewmodel_reload_swap_window: Vector2 = Vector2.ZERO
## 질주 중 총을 내리는 자세.
@export var viewmodel_sprint_offset: Vector3 = Vector3.ZERO
@export var viewmodel_sprint_tilt: Vector3 = Vector3.ZERO
## 자세 전환 속도.
@export var viewmodel_pose_speed: float = 0.0
## 총구 화염이 보이는 시간(초).
@export var muzzle_flash_time: float = 0.0

@export_group("소리")
@export var fire_sound: AudioStream
@export var dry_fire_sound: AudioStream
@export var reload_sound: AudioStream
## AI가 듣는 총성 크기(m 반경).
@export var noise_radius: float = 0.0


func shot_interval() -> float:
	return 60.0 / fire_rate_rpm if fire_rate_rpm > 0.0 else 0.0


func zone_multiplier(zone: Hitbox.Zone) -> float:
	match zone:
		Hitbox.Zone.HEAD:
			return head_multiplier
		Hitbox.Zone.LIMB:
			return limb_multiplier
		_:
			return body_multiplier


## 거리 감쇠 배율 (1.0 → falloff_min_multiplier).
func falloff_multiplier(distance: float) -> float:
	if falloff_end <= falloff_start or distance <= falloff_start:
		return 1.0
	var t: float = clampf((distance - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0)
	return lerpf(1.0, falloff_min_multiplier, t)


func damage_for(zone: Hitbox.Zone, distance: float) -> float:
	return damage * zone_multiplier(zone) * falloff_multiplier(distance)


## 연사 중 n번째(0부터) 발의 기본 반동.
func recoil_at(shot_index: int) -> Vector2:
	if recoil_pattern.is_empty():
		return Vector2.ZERO
	return recoil_pattern[mini(shot_index, recoil_pattern.size() - 1)]
