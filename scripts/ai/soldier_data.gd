class_name SoldierData
extends EnemyData
## 아이언베일 병력 수치. data/enemies/soldier_*.tres
## 역할에 따라 쓰는 값이 다르다(쓰지 않는 값은 0으로 둔다).

enum Role {
	RIFLE,      ## 엄폐하며 사격, 일부는 측면으로 돈다
	ASSAULT,    ## 엄폐 없이 돌격(산탄병)
	SNIPER,     ## 자리를 지키며 레이저 조준 후 한 발
	SHIELD,     ## 방패를 앞세워 천천히 전진
	GRENADIER,  ## 엄폐하며 유탄을 던진다
	MEDIC,      ## 엄폐하며 쓰러진 아군을 되살린다
	DRONE,      ## 공중에서 맴돌며 사격
	HEAVY,      ## 보스: 천천히 걸어오며 긴 연사
}

@export_group("역할 · 교전 거리")
@export var role: Role = Role.RIFLE
## 이 거리 사이에서 싸우려 한다(m).
@export var engage_min: float = 0.0
@export var engage_max: float = 0.0
## 사격이 닿는 최대 거리(m).
@export var weapon_range: float = 0.0

@export_group("사격")
@export var shot_damage: float = 0.0
## 한 번 몸을 내밀고 쏘는 발 수와 발 사이 간격(초).
@export var burst_size: int = 0
@export var shot_interval: float = 0.0
## 쏘기 전 조준 시간(초). 저격수는 이 동안 레이저가 보인다.
@export var aim_time: float = 0.0
## 연사 사이에 숨어 있는 시간(초).
@export var hide_time: float = 0.0
## 탄 퍼짐(도)과, 목표가 최고 속도로 움직일 때 더해지는 퍼짐.
@export var spread: float = 0.0
@export var spread_moving: float = 0.0
@export var magazine: int = 0
@export var reload_time: float = 0.0
## 총구 화염이 보이는 시간(초).
@export var muzzle_flash_time: float = 0.0

@export_group("엄폐 · 분대")
## 이 반경 안의 엄폐 지점만 고려한다(m).
@export var cover_search_radius: float = 0.0
## 숨을 때 몸을 낮추는 높이(m).
@export var crouch_drop: float = 0.0
## 동료가 적을 발견하면 이 반경 안의 병사도 함께 경계한다(m).
@export var alert_radius: float = 0.0
## 이 비율의 병사는 측면 엄폐 지점을 고른다(0~1).
@export_range(0.0, 1.0) var flank_ratio: float = 0.0

@export_group("수류탄")
@export var grenade: ThrowableData
@export var grenade_cooldown: float = 0.0
@export var grenade_min_range: float = 0.0
@export var grenade_max_range: float = 0.0
## 목표가 이 시간(초) 동안 거의 움직이지 않으면 던진다. 0이면 조건 없이 던진다(유탄병).
@export var grenade_stationary_time: float = 0.0

@export_group("저격수")
## 조준을 시작한 뒤 목표가 이만큼 움직이면 빗나간다(m).
@export var dodge_distance: float = 0.0

@export_group("위생병")
@export var revive_radius: float = 0.0
@export var revive_time: float = 0.0
## 되살아난 아군의 체력 비율.
@export_range(0.0, 1.0) var revive_health_ratio: float = 0.5

@export_group("드론")
@export var hover_height: float = 0.0
@export var orbit_radius: float = 0.0
