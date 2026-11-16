extends GutHookScript
## 테스트가 실제 저장 파일·설정을 건드리지 않게 테스트용 경로로 돌리고 새 게임 상태로 시작한다.

const TEST_SAVE: String = "user://test_profile_save.json"


func run() -> void:
	PlayerProfile.save_path = TEST_SAVE
	SaveManager.delete_save(TEST_SAVE)
	PlayerProfile.reset()
	SaveManager.data = {}
	Settings.save_path = "user://test_settings_menu.cfg"
