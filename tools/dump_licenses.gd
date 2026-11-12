extends SceneTree
## 배포 꾸러미에 넣을 엔진·서드파티 라이선스 고지를 출력한다(tools/export.sh 가 LICENSES.txt 로 받는다).
##   godot --headless -s tools/dump_licenses.gd


func _initialize() -> void:
	var out: PackedStringArray = PackedStringArray()
	out.append("Last Signal — 라이선스 고지 / Third-party notices")
	out.append("=".repeat(72))
	out.append("")
	out.append("This game uses Godot Engine, available under the following license:")
	out.append("")
	out.append(Engine.get_license_text())
	out.append("")
	out.append("=".repeat(72))
	out.append("Godot Engine third-party components")
	out.append("=".repeat(72))
	for component: Dictionary in Engine.get_copyright_info():
		out.append("")
		out.append("- %s" % component["name"])
		for part: Dictionary in component["parts"]:
			for line: String in part["copyright"]:
				out.append("    (c) %s" % line)
			out.append("    License: %s" % part["license"])
	var licenses: Dictionary = Engine.get_license_info()
	for name: String in licenses:
		out.append("")
		out.append("-".repeat(72))
		out.append(name)
		out.append("-".repeat(72))
		out.append(licenses[name])
	print("\n".join(out))
	quit()
