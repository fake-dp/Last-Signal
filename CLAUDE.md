# Last Signal — 작업 지침 (Claude용)

1인용 실사풍 웨이브 생존 FPS. **Godot 4 + GDScript**, PC(Windows/macOS) 설치형, 완전 무료 개발.

## 먼저 읽을 문서
- `docs/PLANNING.md` — 스토리·스테이지·국면·성장·난이도
- `docs/DESIGN.md` — 아트 방향·적·무기·맵·사운드·UI·무료 에셋 계획
- `docs/DEVELOPMENT.md` — 구조·시스템 설계·성능·에셋 관리·**마일스톤(§7)**

기획과 다르게 구현해야 하면 해당 문서도 함께 고친다.

## 작업 방식
- `docs/DEVELOPMENT.md` §7 마일스톤 순서(M0 → M10)대로. 지시받은 마일스톤만 끝까지 완성한다.
- **그레이박스 먼저.** 재미 검증(M0~M4) 전에는 그래픽·에셋 작업을 하지 않는다. 임시 모형(캡슐·박스)으로 진행하고, 나중에 교체만 하면 되게 만든다.
- 마일스톤이 끝나면: 헤드리스 임포트·테스트 통과 확인 → `docs/PROGRESS.md`에 한 일·확인 방법·남은 이슈 기록.
- 브랜치는 마일스톤 단위 (`m1-player-shooting` 등). 커밋 메시지는 한국어로 간결하게.
- 기획서에 답이 없는 결정은 합리적으로 정하고 `docs/PLANNING.md` §8 결정 대기에 근거를 남긴다.

## 코드 규칙
- GDScript **정적 타입 필수** (`var hp: int`, `func f(x: float) -> void`).
- 게임 수치는 `data/`의 Resource(.tres)에만. 스크립트에 수치 하드코딩 금지.
- 시스템 간 통신은 시그널 / `EventBus`. 노드 경로 하드코딩 최소화.
- 매 프레임 객체 생성 금지, 탄피·데칼·파티클·적은 풀링.
- `.godot/`, `assets_src/`, `export/`는 커밋하지 않는다. `.import` 파일은 커밋한다.

## 환경 (클라우드 세션)
- Godot가 없으면 `tools/setup_godot.sh`로 설치 (export 템플릿까지는 `--with-templates`). 버전은 `tools/GODOT_VERSION`.
- 확인: `tools/run_tests.sh` — 헤드리스 임포트(스크립트 오류 검사) 후 GUT 테스트(`tests/unit`, `tests/integration`)를 돌린다.
  - 직접 실행: `godot --headless --path . --import` → `godot --headless --path . -s addons/gut/gut_cmdln.gd`
  - 일부만: `tools/run_tests.sh -gtest=res://tests/unit/test_weapon.gd`
- 화면을 볼 수 없으므로 시각 결과는 `tools/screenshot.sh <씬> artifacts/<이름>.png [--hold=aim,fire] [--pos=x,y,z] [--look=yaw,pitch]`로 남긴다 (xvfb + OpenGL 소프트웨어 렌더).
  - `--tap=ui_accept`로 브리핑을 넘긴 뒤의 화면을, `--call=_on_settings_pressed`처럼 씬 루트의 메서드를 불러 메뉴 화면을 찍을 수 있다.
  - 안개·SSAO·그림자 같은 Forward+ 효과는 `RENDERER=vulkan tools/screenshot.sh …`로 찍어야 보인다(소프트웨어 Vulkan: `apt-get install -y mesa-vulkan-drivers`, 장당 약 30초). `--preset=0`, `--set=gfx_ssao:false`로 그래픽 옵션을 바꿔 찍을 수 있다.
- 에셋: `python3 tools/fetch_assets.py` (목록은 `tools/assets_manifest.json`). 받은 뒤 임포트하고, 새 텍스처의 `.import`는 VRAM 압축·밉맵을 켠다(기존 것 참고). 클라우드 환경에는 `api.polyhaven.com`, `dl.polyhaven.org`가 허용돼 있어야 한다.
- 테스트는 `tests/gut_pre_run.gd`가 저장·설정 경로를 테스트용으로 돌린 뒤 시작한다(실제 저장 파일을 건드리지 않음). 프로필을 바꾸는 테스트는 끝에서 `PlayerProfile.reset()`.
- 테스트에서 `get_tree().paused = true`인 동안에는 `await`로 프레임을 기다리지 않는다(테스트 러너도 멈춘다).
- 그레이박스 맵은 `tools/greybox/gen_*.gd`로 만든다 (`godot --headless --path . -s tools/greybox/gen_ch1_1.gd`; 1-2~1-5·보스는 `gen_chapter1.gd`, 2장은 `gen_chapter2.gd`, 3장은 `gen_chapter3.gd`, 뒤에 `-- 1-3`처럼 붙이면 그 스테이지만). 지형·국면 배치·스테이지 데이터를 한 번에 생성하며, 다시 돌리면 씬과 `data/stages/`의 해당 파일을 덮어쓴다.
- `-s`로 실행하는 스크립트는 컴파일 시점에 오토로드 이름(EventBus 등)을 모른다 → 도구 스크립트에서는 오토로드·오토로드를 쓰는 클래스를 정적으로 참조하지 않는다.
- 소리는 `python3 tools/gen_audio.py`(음원 합성 + `data/audio/sound_bank.tres`), 도전 과제·수집품은 `python3 tools/gen_stage_extras.py`(`data/story/stage_extras.tres`)로 만든다. 맵을 다시 생성했으면 수집품 위치 때문에 뒤의 것도 다시 돌린다.
- 배포 빌드는 `tools/export.sh`(세 플랫폼 내보내기 → 리눅스 빌드로 모든 씬을 여는 점검 → `builds/*.zip`). 결과물은 커밋하지 않는다. itch.io 자료는 `store/`(Godot 이 임포트하지 않게 `.gdignore`가 있다).
- 적 모형은 상자 조각을 `BodyModel`이 둥글게 다듬고 `BodyAnimator`가 팔다리를 움직인다(수치는 `EnemyData`의 "모형 · 움직임"). 한눈에 보려면 `tools/screenshot.sh res://scenes/dev/enemy_lineup.tscn artifacts/models.png --frames=47`.
- 총기 모형과 총을 쥔 손은 `python3 tools/greybox/gen_weapon_scenes.py`(8종의 씬을 다시 쓴다 — 조준선 높이는 `viewmodel_ads_position.y`와 맞춘다). 이펙트는 `scenes/effects/*.tscn`(파티클) + `EffectsPool`(탄피·예광·착탄). 확인용: `scenes/dev/weapon_rack.tscn`, `scenes/dev/fx_showcase.tscn`, `scenes/dev/reload_preview.tscn`(재장전 손 동작 — 왼손 조각 `HandLeft*`·`WristLeft`·`ArmLeft`와 `Magazine`/`AmmoBox`/`Shell`을 `WeaponViewmodel`이 움직인다).
- 건물·트럭·컨테이너·탱크와 그 밖의 소품(천막·발전기·헬기·문·기둥 등)은 같은 단계에서 코드로 만든다(`greybox_builder.gd`의 `CODE_RULES` — 규칙의 이름이 곧 `_이름(body, size)` 함수). 화면 없이 도는 생성기에서는 `MultiMesh`의 내용이 씬에 저장되지 않으므로, 창문처럼 여러 개를 찍는 것은 `InstancedMesh`(자리만 저장하고 시작할 때 만든다)를 쓴다.
- 분위기: 맵 생성기가 저장할 때 바닥에 얼룩·웅덩이·잔해·종이를 흩뿌리고(`scatter_grime`, 밀도는 `GRIME_DENSITY`) 공중 입자(`AirParticles`, 수치는 `AIR_PARTICLES`)를 넣는다. 얼룩·핏자국·총알 자국은 `shaders/stain.gdshader`. 피격 시 붉은 가장자리는 `PostProcess`(수치는 `scenes/ui/post_process.tscn`).
- 난이도는 `data/difficulty/*.tres` + `GameState.RULES`(저장 호환 때문에 새 단계는 enum 뒤에 붙이고 화면 순서는 `GameState.ORDER`).
- 맵 소품: 맵 생성기가 저장할 때 상자 이름이 `greybox_builder.gd`의 `PROP_RULES`에 맞으면 `assets/models/`의 모형(Poly Haven CC0, manifest 의 `"type": "model"`)이나 `scenes/props/`의 나무로 바꾼다. 충돌·내비메시는 상자 그대로.
- 3장 실험체·최종 보스의 상자 모형 씬은 `python3 tools/greybox/gen_creature_scenes.py`로 만든다.
- 적 스크립트에서 플레이어 쪽 클래스(`PlayerFlashlight` 등)를 타입으로 참조하지 않는다(카탈로그를 거치는 순환 참조로 임포트가 깨진다). `target.get(&"flashlight")`처럼 값으로 읽는다.
- 전체 테스트는 약 7분 걸린다. 도구 호출 제한(10분)에 가까우므로 로그를 파일로 받고, 고치는 동안에는 `-gselect=test_creatures`처럼 일부만 돌린다.

## 에셋·라이선스
- CC0 우선. 모든 외부 에셋은 `ASSETS_LICENSE.md`에 출처·라이선스·작성자 기록. 불분명하면 쓰지 않는다.
- Mixamo·Sketchfab 등 로그인 필요한 에셋은 사람이 받아 넣는다 → 필요하면 `docs/PROGRESS.md`에 "사람이 할 일"로 요청.
- 실제 총기 상표명 사용 금지 (가상 이름). 레포는 비공개 유지.
- `assets/` 총량 800MB 이하 (Git LFS 무료 한도).

## UI
- 절제된 군용 HUD. **이모지 아이콘·템플릿 느낌 UI 금지.** 게임 내 텍스트 한국어, 폰트 Pretendard.
