class_name DifficultyData
extends Resource
## 난이도 한 단계의 규칙. data/difficulty/*.tres (GameState.RULES 에 등록한다: 쉬움 · 보통 · 어려움 · 악몽)

@export var display_name: String = ""
@export_multiline var description: String = ""
## 적 체력과, 플레이어가 받는 피해의 배율.
@export var enemy_health_multiplier: float = 1.0
@export var enemy_damage_multiplier: float = 1.0
## 예비 탄약(시작·최대) 배율.
@export var ammo_multiplier: float = 1.0
## 웨이브마다 나오는 적 수의 배율(올림).
@export var wave_count_multiplier: float = 1.0
## false 면 체력이 자동으로 회복되지 않는다.
@export var health_regen: bool = true
## 국면마다 체크포인트에서 다시 시작할 수 있는 횟수. 0이면 제한 없음. 다 쓰면 스테이지 처음부터.
@export var retries_per_phase: int = 0
## 이 난이도로 깨면 "어려움 이상" 별을 받는다.
@export var earns_hard_star: bool = false
## 클리어 크레딧 배율.
@export var reward_multiplier: float = 1.0
