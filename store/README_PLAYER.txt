LAST SIGNAL  (미리보기 버전)
============================

감염된 도시에서 시작해, 감염을 일으킨 자를 끝까지 추적하는 1인용 웨이브 생존 FPS.

실행
----
Windows  LastSignal.exe 를 실행한다.
         "Windows의 PC 보호" 창이 뜨면  [추가 정보] → [실행] 을 누른다.
         (서명되지 않은 무료 게임이라 처음 한 번 뜬다.)

macOS    "Last Signal.app" 을 응용 프로그램 폴더로 옮긴 뒤,
         마우스 오른쪽 버튼(또는 Control + 클릭) → [열기] → [열기].
         그래도 열리지 않으면 시스템 설정 → 개인정보 보호 및 보안 → 아래쪽의 [그래도 열기].
         "손상되었기 때문에 열 수 없습니다"가 뜨면 터미널에서:
             xattr -dr com.apple.quarantine "/Applications/Last Signal.app"

Linux    chmod +x LastSignal.x86_64 && ./LastSignal.x86_64

조작
----
이동 W A S D          시점 마우스           사격 / 조준  마우스 왼쪽 / 오른쪽
재장전 R              상호작용 F            질주 Shift   앉기 Ctrl (질주 중 = 슬라이딩)
기울이기 Q / E        점프 Space            무기 교체 1 · 2 / 휠
수류탄 G              화염병 4              손전등 T     일시정지 Esc     성능 표시 F3
키는 설정에서 바꿀 수 있다. 게임패드는 전투 조작을 지원한다(메뉴는 마우스·키보드 권장).

권장 사양
---------
GTX 1060 / Apple M1 급 이상 (1080p, 그래픽 "중간").
내장 그래픽은 그래픽 "낮음" + 설정의 해상도 배율을 낮춰서.
저장 공간 약 400 MB.

알아 둘 것
----------
- 개발 중인 미리보기다. 캐릭터·무기·적은 임시 모형(상자)이고, 소리는 임시 합성음이다.
- 진행 상황은 자동으로 저장된다.
    Windows  %APPDATA%\Godot\app_userdata\Last Signal\
    macOS    ~/Library/Application Support/Godot/app_userdata/Last Signal/
    Linux    ~/.local/share/godot/app_userdata/Last Signal/
- 끊기면: 설정 → 그래픽 프리셋 "낮음", 해상도 배율 낮추기, 볼류메트릭 안개 끄기.

라이선스
--------
엔진: Godot Engine (MIT) — LICENSES.txt
글꼴: Pretendard (SIL OFL 1.1) — Pretendard-LICENSE.txt
텍스처·하늘: Poly Haven (CC0) — ASSETS_LICENSE.txt
