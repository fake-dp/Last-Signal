extends SceneTree
## 방어 훈련 맵(M2의 5웨이브 방어)을 생성한다: godot --headless --path . -s tools/greybox/gen_greybox_defense.gd

const Builder: Script = preload("res://tools/greybox/greybox_builder.gd")

var _done: bool = false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_build()
		quit()
	return false


func _build() -> void:
	var b: RefCounted = Builder.new()
	b.begin()
	b.floor_slab(-33, 33, -33, 33)
	b.rect("WallNorth", -33, 33, -33, -32, 6, b.wall())
	b.rect("WallSouth", -33, 33, 32, 33, 6, b.wall())
	b.rect("WallWest", -33, -32, -32, 32, 6, b.wall())
	b.rect("WallEast", 32, 33, -32, 32, 6, b.wall())
	# 네 모서리 건물 → 가운데 마당 + 북·동·서 진입로 + 바깥 순환로
	b.rect("BlockNW", -28, -6, -28, -6, 6, b.block())
	b.rect("BlockNE", 6, 28, -28, -6, 6, b.block())
	b.rect("BlockSW", -28, -6, 6, 28, 6, b.block())
	b.rect("BlockSE", 6, 28, 6, 28, 6, b.block())
	b.rect("BlockSouth", -6, 6, 13.5, 28, 6, b.block())
	# 남쪽: 높은 곳(1.6m 데크)과 올라가는 경사로
	b.rect("Deck", -6, 6, 8.5, 13.5, 1.6, b.prop())
	b.box("DeckRamp", Vector3(-4.2, 0.72, 6.25), Vector3(3.2, 0.2, 5.0), b.prop(), Vector3(-19.0, 0, 0))
	b.box("DeckCoverA", Vector3(1.5, 2.05, 8.8), Vector3(3.0, 0.9, 0.4), b.marker())
	b.box("DeckCoverB", Vector3(-1.5, 2.05, 8.8), Vector3(1.6, 0.9, 0.4), b.marker())
	b.box("BarrierNorth", Vector3(0, 0.5, -5), Vector3(4, 1.0, 0.5), b.prop())
	b.box("BarrierWest", Vector3(-5, 0.5, -1), Vector3(0.5, 1.0, 3.5), b.prop())
	b.box("BarrierEast", Vector3(5, 0.5, -1), Vector3(0.5, 1.0, 3.5), b.prop())
	b.box("WreckNorth", Vector3(2.6, 0.7, -17), Vector3(1.9, 1.4, 4.2), b.prop())
	b.box("WreckNorth2", Vector3(-2.8, 0.7, -24), Vector3(1.9, 1.4, 4.2), b.prop(), Vector3(0, 25, 0))
	b.box("WreckEast", Vector3(17, 0.7, -2.6), Vector3(4.2, 1.4, 1.9), b.prop())
	b.box("WreckWest", Vector3(-17, 0.7, 2.6), Vector3(4.2, 1.4, 1.9), b.prop())
	b.crate_table(Vector3(4.6, 0, 7.9))
	b.bake(root)

	var hold := PhaseData.new()
	hold.id = &"hold"
	hold.kind = PhaseData.Kind.HOLD
	hold.objective = "마당을 지켜라"
	hold.start_delay = 2.0
	hold.wave_set = load("res://data/stages/greybox_defense_waves.tres")
	hold.radio_on_start = [b.line("시그널", "방어 훈련이다. 다섯 번 몰려온다. 전부 막아라.")] as Array[RadioLine]
	hold.radio_on_complete = [b.line("시그널", "훈련 종료. 나쁘지 않군.")] as Array[RadioLine]
	var stage := StageData.new()
	stage.id = "T-0"
	stage.chapter = 0
	stage.title = "방어 훈련"
	stage.location = "그레이박스 훈련장"
	stage.briefing = "가운데 마당을 지킨다. 적은 북·동·서 진입로로 들어온다.\n남쪽 데크는 높은 곳이고, 그 앞 보급 상자는 웨이브를 막아낼 때마다 다시 열린다."
	stage.phases = [hold] as Array[PhaseData]
	var stage_res: Resource = b.save_resource(stage, "res://data/stages/greybox_defense.tres")

	b.make_root("GreyboxDefense", stage_res)
	var anchor: Node3D = b.phase("hold")
	b.checkpoint(anchor, Vector3(0, 0, 1))
	b.spawns(anchor, &"north", [Vector3(-30, 0, -30), Vector3(-15, 0, -30), Vector3(0, 0, -30), Vector3(15, 0, -30), Vector3(30, 0, -30)])
	b.spawns(anchor, &"east", [Vector3(30, 0, -15), Vector3(30, 0, 0), Vector3(30, 0, 15)])
	b.spawns(anchor, &"west", [Vector3(-30, 0, -15), Vector3(-30, 0, 0), Vector3(-30, 0, 15)])
	b.spawns(anchor, &"south", [Vector3(-30, 0, 30), Vector3(-15, 0, 30), Vector3(15, 0, 30), Vector3(30, 0, 30)])
	b.crate(anchor, Vector3(4.6, 0, 7.9), "res://data/stages/supply_ammo.tres", true)
	b.add_player_and_kit(Vector3(0, 0, 1))
	b.save("res://scenes/stages/greybox_defense/greybox_defense.tscn")
