class_name StageKit
extends Node
## 모든 스테이지가 공통으로 쓰는 것들(적 풀, 웨이브 디렉터, 착탄 풀, HUD, 브리핑·결과·일시정지 화면)을 묶은 씬.
## 맵 씬에는 지형 + Phases + Player + 이 씬만 넣으면 된다.

@onready var pool: EnemyPool = $EnemyPool
@onready var director: WaveDirector = $WaveDirector
@onready var effects: EffectsPool = $EffectsPool
@onready var hud: Hud = $Hud
@onready var briefing: BriefingScreen = $BriefingScreen
@onready var result: ResultScreen = $ResultScreen
@onready var pause_menu: PauseMenu = $PauseMenu


func _ready() -> void:
	pause_menu.blockers = [briefing, result]
	pause_menu.show_restart = true
