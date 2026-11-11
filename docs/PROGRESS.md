# Last Signal — 진행 기록

마일스톤별로 한 일 · 확인 방법 · 남은 이슈를 적는다. 최신이 위.

---

## M1 — 플레이어 · 사격 (2026-11-11)

### 한 일
- **플레이어** (`scenes/player/player.tscn`, `scripts/player/`)
  - 걷기 / 질주 / 앉기 / 슬라이딩(질주 중 앉기) / 점프 / 기울이기(Q·E, 벽 가까이에서는 덜 기울어짐).
  - 가속·감속 값으로 묵직하게 움직이고, 머리 위가 막혀 있으면 일어서지 못한다.
  - 1인칭 카메라: 머리 흔들림, 착지 충격, 무기 반동. 흔들림·충격은 `Settings`에서 끌 수 있다(메뉴 UI는 M4).
  - 키보드·마우스와 게임패드(이동·시점·사격·조준·재장전·점프·앉기·질주) 입력 액션 등록.
  - 수치는 전부 `data/player/movement.tres`, `data/player/stats.tres`.
- **돌격소총 1종 — VK-4 소총** (`scenes/weapons/vk4_rifle.tscn`, `data/weapons/vk4_rifle.tres`)
  - 히트스캔, 자동 연사(700rpm), 탄창 30 / 예비 150, 재장전(일반 2.1초 · 빈 탄창 2.6초), 빈 탄창에서 쏘면 자동 재장전.
  - 반동: 30발 패턴 + 소량 무작위, 조준 시 감소, 사격을 멈추면 복귀.
  - 탄 퍼짐: 지향 > 조준, 이동·공중에서 증가. 거리별 데미지 감쇠. 부위 배수(머리 ×2.0 / 몸통 ×1.0 / 팔다리 ×0.75).
  - 조준(ADS): 시야각 축소, 감도·이동 속도 감소, 가늠자 정렬.
  - 그레이박스 총 모형 + 절차 애니메이션(사격 킥, 시점 흔들림, 재장전·질주 자세, 총구 화염).
- **피해 흐름** (`scripts/combat/`): 무기 → `Hitbox`(HEAD/BODY/LIMB) → `HealthComponent`. M2의 적이 그대로 쓴다.
- **사격장 맵** (`scenes/stages/shooting_range/shooting_range.tscn`, 프로젝트 기본 씬)
  - 10 / 20 / 35 / 50 / 75m 고정 표적 16개 + 좌우로 움직이는 표적 2개. 맞으면 번쩍이고, 체력이 다하면 쓰러졌다가 3초 뒤 다시 선다.
  - 사격선(엄폐용 카운터, 기울이기 연습용 벽·기둥), 서쪽 코스(질주→슬라이딩 통과 빔, 앉아서 지나는 낮은 터널), 동쪽 코스(점프 계단·틈·경사로).
  - 착탄 자국은 64개 풀을 돌려쓴다(`ImpactPool`).
- **최소 HUD** (`scenes/ui/hud.tscn`): 탄약(우하단, 25% 이하 주황), 체력(좌하단), 조준선(조준 시 점으로), 명중 표시(머리·처치는 주황), 재장전 표시. Pretendard, 한국어.
- 테스트 50개 (`tests/unit` 35 · `tests/integration` 15) — 무기 로직, 피해, 저장·설정, 그리고 사격장을 실제로 띄워 입력을 넣어 이동·사격·HUD를 검증.

### 확인 방법
- 클라우드/CI: `tools/run_tests.sh` → 임포트 오류 없음, **50/50 통과** (약 30초).
- 스크린샷: `tools/screenshot.sh res://scenes/stages/shooting_range/shooting_range.tscn artifacts/range.png --hold=aim`
  (이번 작업분: `artifacts/m1_range_hip.png`, `m1_range_ads.png`, `m1_range_fire.png`, `m1_course_west.png` — 커밋하지 않음)
- **로컬에서 직접 해봐야 하는 것 (사람이 할 일)** — 클라우드에서는 "체감"을 확인할 수 없다.
  1. Godot 4.7.2로 열고 F5 → 사격장.
  2. 반동이 너무 세거나 약한지, 조준 전환(0.22초)이 답답한지, 이동이 묵직한지 가벼운지.
  3. 슬라이딩 거리·속도, 점프 높이(계단 0.5m씩), 기울이기 각도.
  4. 고쳐야 할 느낌이 있으면 `data/weapons/vk4_rifle.tres`, `data/player/movement.tres` 값만 바꾸면 된다(에디터 인스펙터에서 수정 가능).

### 남은 이슈 · 다음에 할 것
- 수치는 전부 임시값. 실제 플레이 체감 후 조정 필요(위 "사람이 할 일").
- 소리 없음: 발사음·재장전음 자리는 `WeaponData`에 있고 `AudioManager`로 연결돼 있으나 음원이 없다(에셋은 M5 이후).
- 뷰모델이 카메라 자식 메시라 벽에 붙으면 총이 벽을 뚫고 보이고, 조준 시 시야각 변화에 같이 왜곡된다 → 별도 레이어·FOV 고정은 실제 모델이 들어오는 M5에서.
- 반동 복귀: 연사 중 마우스로 눌러 보정하면 복귀 후 조준점이 처음보다 아래에 남는다. 거슬리면 "보정분만큼 복귀량을 줄이는" 방식으로 바꾼다.
- 탄피 배출·재질별 착탄 파티클·예광 없음(그레이박스 범위 밖, M5). 표적(움직이는 대상)에는 착탄 자국을 남기지 않는다.
- 일시정지 메뉴가 없어 Esc는 마우스만 풀어준다(클릭하면 복귀). 메뉴는 M3~M4.
- 방탄판·체력 자동회복은 적이 들어오는 M2에서.
- 사격장 씬은 CSG 박스로 만든 그레이박스다. 실제 스테이지는 M3에서 같은 방식으로 시작해 M5에서 교체.
- 스크린샷은 OpenGL 소프트웨어 렌더라 실제 Forward+ 화면보다 그늘이 어둡게 나온다.

---

## M0 — 뼈대 (2026-11-11)

### 한 일
- Godot **4.7.2 stable** 프로젝트(`project.godot`): Forward+, Jolt 물리, 물리 보간, 1920×1080 기준 UI 스케일, 입력 액션, 물리·렌더 레이어 이름, 타입 없는 선언은 오류로 처리.
- 폴더 구조(DEVELOPMENT §2) 생성. 비어 있는 폴더는 `.gitkeep`.
- 오토로드 5종: `EventBus`(전역 시그널), `GameState`(장·스테이지·난이도), `SaveManager`(JSON 저장, 버전 필드), `Settings`(감도·시야각·흔들림·볼륨), `AudioManager`(풀링된 2D/3D 효과음, 버스 6개).
- `tools/setup_godot.sh`: 공식 릴리스에서 받아 SHA-512 대조 후 설치(리눅스·맥). `--with-templates`로 export 템플릿.
- 테스트 프레임워크 **GUT 9.7.1** 확정(`addons/gut`, `.gutconfig.json`), `tools/run_tests.sh`.
- `tools/screenshot.sh` / `screenshot.gd`: 클라우드에서 화면 캡처.
- CI: `.github/workflows/ci.yml` — main 푸시·PR에서 헤드리스 임포트 + 테스트.
- Pretendard(OFL) 폰트 추가(`assets/fonts/`, Git LFS), `ASSETS_LICENSE.md` 기록.
- 문서 갱신: `CLAUDE.md`(확인 명령), `DEVELOPMENT.md`(버전·구조·명령), `PLANNING.md` §8.1(구현하며 정한 것).

### 확인 방법
- `tools/setup_godot.sh` → `godot --version`이 `4.7.2.stable` 출력.
- `tools/run_tests.sh` → 임포트 오류 없음, 테스트 전부 통과.

### 남은 이슈
- **CI는 아직 실제로 돌려보지 못했다.** 이 브랜치가 PR이 되거나 main에 들어가야 처음 실행된다. 첫 실행에서 LFS 체크아웃·Godot 다운로드가 되는지 확인 필요.
- 브랜치: 지침은 마일스톤별 브랜치(`m0-…`, `m1-…`)지만 이번 세션은 지정된 브랜치 `claude/gifted-pasteur-t831hb` 하나에서 M0·M1을 함께 진행했다.
- `export_presets.cfg`(Windows/macOS 내보내기)는 M10에서 만든다. 그때 `addons/gut`, `tests/`를 내보내기에서 제외할 것.
- 클라우드 환경 메모: `godotengine.org` 다운로드 서버는 막혀 있고 GitHub 릴리스(godot-builds)만 열려 있다 — 설치 스크립트는 후자를 쓴다.
- 클라우드 환경 메모: 기본(Default) 환경은 `lfs.github.com`이 막혀 있어 LFS 푸시가 실패한다 → 이 레포용 클라우드 환경 **`last-signal`** 을 만들었다(`lfs.github.com` 허용, 세션 시작 시 `tools/setup_godot.sh` 자동 실행). 다음 세션부터 이 환경을 선택할 것. 설치 스크립트는 새 세션에서 아직 검증되지 않았다.
