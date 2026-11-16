# itch.io 업로드 안내

## 1. 빌드 만들기
```bash
tools/export.sh
```
- `builds/LastSignal-v<버전>-{windows,macos,linux}.zip` 이 나온다(각 110~140 MB).
- 리눅스에서 돌리면 리눅스 빌드로 모든 스테이지·메뉴를 한 번씩 열어 보는 점검까지 한다(`SMOKE TEST OK`).
- 버전은 `project.godot`의 `config/version`. 타이틀 화면 오른쪽 아래에 `v버전 (커밋)`으로 표시된다.
- GitHub 에서 만들려면 `v0.9.0` 같은 태그를 푸시한다 → Actions "Release"의 아티팩트.

## 2. 올리기 전에 — 사람이 직접 확인할 것
자동 점검은 "열린다"까지만 본다. 올리기 전에 **실제 기기에서** 아래를 확인한다.
- [ ] Windows: 압축을 풀고 실행 → 타이틀 → 새 게임 → 1-1 을 끝까지. 소리가 난다.
- [ ] macOS: 오른쪽 클릭 → 열기로 열린다(Apple Silicon 과 Intel 둘 다 가능하면 둘 다).
- [ ] 전체 화면·창 전환, 해상도가 다른 모니터에서 HUD 가 잘리지 않는다.
- [ ] 그래픽 "중간"에서 F3 의 fps 가 60 근처다(안 되면 권장 사양 문구를 고친다).
- [ ] 저장 → 종료 → 다시 실행 → "이어하기"가 보인다.
- [ ] 3-F 를 깬 뒤 엔딩 화면으로 넘어간다.

## 3. itch.io 페이지 만들기 (처음 한 번)
1. itch.io 로그인 → Dashboard → **Create new project**.
2. `store/itch_page_ko.md`의 "기본 정보" 표대로 채운다. Pricing 은 **No payments**.
3. 본문은 같은 파일의 "본문" 아래를 붙여 넣는다(영어는 `itch_page_en.md`).
4. Cover image: `store/cover.png` (630×500). Screenshots: `store/screenshots/` 의 것을 순서대로.
5. Visibility 는 확인이 끝날 때까지 **Draft** 또는 **Restricted**.

### 스크린샷에 대해
`store/screenshots/` 의 7장은 클라우드에서 자동으로 찍은 것이라 **적과 싸우는 장면이 없다**(배경 4장 + 메뉴 3장).
페이지의 첫 스크린샷으로는 전투 장면이 훨씬 낫다. 올리기 전에 직접 플레이하면서 3~4장 찍어 앞쪽에 넣는다
(게임 중 F12 가 아니라 OS 의 화면 캡처를 쓴다 — macOS ⌘⇧3, Windows Win+PrtSc). 추천: 1-1 광장 방어, 2-1 숲의 교전, 3-4 증기 통로, 보스전.

## 4. 파일 올리기
### 웹에서
Uploads → 각 zip 을 올리고 플랫폼(Windows / macOS / Linux)에 체크.

### butler 로 (업데이트가 편하다)
```bash
butler login
```
```bash
butler push builds/LastSignal-v0.9.0-windows.zip <계정>/last-signal:windows --userversion 0.9.0
```
```bash
butler push builds/LastSignal-v0.9.0-macos.zip <계정>/last-signal:macos --userversion 0.9.0
```
```bash
butler push builds/LastSignal-v0.9.0-linux.zip <계정>/last-signal:linux --userversion 0.9.0
```
채널 이름에 `windows` / `macos` / `linux` 가 들어 있으면 itch 가 플랫폼을 알아서 붙인다.

## 5. 알아 둘 것
- **서명이 없다.** Windows SmartScreen, macOS Gatekeeper 경고가 뜬다. 페이지와 README.txt 에 여는 법을 적어 두었다. Apple 공증은 유료 개발자 계정(연 99달러)이 필요하다 — "완전 무료 개발" 원칙상 하지 않는다.
- macOS 빌드는 리눅스에서 임시(ad-hoc) 서명만 한 것이다. 내려받은 앱이 "손상되었다"고 뜨면 README 의 `xattr` 명령이 필요하다.
- Windows 실행 파일에는 아이콘이 들어가지 않는다(rcedit 가 필요하다). 창·작업 표시줄 아이콘은 정상이다.
- 레포는 비공개로 두고, 공개하는 것은 itch 의 빌드뿐이다.
- 이름 "Last Signal"의 중복·상표 확인(PLANNING §8)은 공개 전에 사람이 한다.
