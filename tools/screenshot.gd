extends SceneTree
## 씬을 띄워 뷰포트 이미지를 저장한다 (클라우드에서 시각 확인용).
## 헤드리스는 렌더링이 없으므로 가상 디스플레이 + OpenGL 로 실행한다 → tools/screenshot.sh 참고.
##
## 인자(-- 뒤): <씬 경로> <출력 png> [--frames=N] [--hold=액션,액션] [--tap=액션] [--pos=x,y,z] [--look=yaw도,pitch도]
##   --call=메서드  시작 0.5초 뒤 씬 루트의 메서드를 부른다 (예: 정비 화면의 _on_settings_pressed)
##   --preset=N  그래픽 프리셋(0 낮음 ~ 3 최고)으로 찍는다
##   --set=키:값  Settings 값을 바꾼다 (예: --set=gfx_volumetric_fog:false)
##   --tap   시작 0.5초 뒤 한 번 누르는 입력 액션 (예: ui_accept 로 브리핑 넘기기). --pos/--look 은 그 뒤에 적용
##   --hold  캡처 전까지 누르고 있을 입력 액션 (예: aim,fire)
##   --pos / --look  "Player" 노드를 옮기고 시점을 맞춘다

var _frames_left: int = 90
var _output: String = ""
var _started: bool = false
var _player: Node = null
var _pose_args: PackedStringArray = PackedStringArray()
var _tap_action: String = ""
var _call_method: String = ""
var _scene: Node = null
var _frame: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("사용법: -- <씬 경로> <출력 png> [--frames=N] [--hold=a,b] [--pos=x,y,z] [--look=yaw,pitch]")
		quit(1)
		return
	_output = args[1]
	var packed: PackedScene = load(args[0])
	if packed == null:
		printerr("씬을 열 수 없음: %s" % args[0])
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	_scene = scene
	_player = scene.get_node_or_null("Player")
	for i: int in range(2, args.size()):
		var arg: String = args[i]
		if arg.begins_with("--frames="):
			_frames_left = int(arg.trim_prefix("--frames="))
		elif arg.begins_with("--hold="):
			for action: String in arg.trim_prefix("--hold=").split(","):
				Input.action_press(action)
		elif arg.begins_with("--preset="):
			root.get_node("Graphics").call(&"use_preset", int(arg.trim_prefix("--preset=")))
		elif arg.begins_with("--set="):
			var pair: PackedStringArray = arg.trim_prefix("--set=").split(":")
			root.get_node("Settings").call(&"set_value", StringName(pair[0]), str_to_var(pair[1]))
		elif arg.begins_with("--call="):
			_call_method = arg.trim_prefix("--call=")
		elif arg.begins_with("--tap="):
			_tap_action = arg.trim_prefix("--tap=")
		elif arg.begins_with("--pos=") or arg.begins_with("--look="):
			_pose_args.append(arg)
	_started = true


## 씬의 _ready 가 끝난 첫 프레임에 플레이어 위치·시점을 맞춘다.
func _apply_pose() -> void:
	for arg: String in _pose_args:
		if _player == null:
			break
		if arg.begins_with("--pos="):
			var p: PackedStringArray = arg.trim_prefix("--pos=").split(",")
			_player.call(&"teleport", Vector3(float(p[0]), float(p[1]), float(p[2])))
		else:
			var l: PackedStringArray = arg.trim_prefix("--look=").split(",")
			_player.set(&"look_yaw", deg_to_rad(float(l[0])))
			_player.set(&"look_pitch", deg_to_rad(float(l[1])))
	_pose_args.clear()


func _process(_delta: float) -> bool:
	if not _started:
		return false
	_frame += 1
	if _call_method != "" and _frame == 30:
		_scene.call(_call_method)
	if _tap_action != "":
		if _frame == 30:
			var tap: InputEventAction = InputEventAction.new()
			tap.action = _tap_action
			tap.pressed = true
			Input.parse_input_event(tap)
		if _frame < 70:
			return false
	if not _pose_args.is_empty():
		_apply_pose()
	_frames_left -= 1
	if _frames_left > 0:
		return false
	var image: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_output.get_base_dir())
	var error: Error = image.save_png(_output)
	if error != OK:
		printerr("저장 실패: %s" % _output)
	else:
		print("저장: %s" % _output)
	quit(0 if error == OK else 1)
	return true
