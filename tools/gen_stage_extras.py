#!/usr/bin/env python3
"""스테이지별 도전 과제와 수집품(문서·녹음)을 data/story/stage_extras.tres 로 만든다:
    python3 tools/gen_stage_extras.py

수집품의 글은 여기에 있고, 놓이는 자리는 각 스테이지 씬의 적 생성 지점(구석) 중에서 고른다 —
국면마다 그 국면의 체크포인트에서 옆으로 가장 먼 지점. 맵을 다시 생성했으면 이 스크립트도 다시 돌린다.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC, REC = 0, 1
HEADSHOTS, NO_DETECTION, TIME_UNDER, NO_DEATHS, ACCURACY = range(5)

# 스테이지 → (도전 종류, 기준값, 문구, [(종류, 제목, 글), ...])
STAGES = {
    "1-1": (ACCURACY, 0.45, "명중률 45% 이상", [
        (DOC, "관리사무소 공지", "「단수 및 정전 안내 — 헬릭스 생명과학의 상수도 수질 검사에 협조 바랍니다. 검사원이 방문하면 문을 열어 주십시오.」\n\n날짜는 사태 사흘 전이다."),
        (REC, "주민의 음성 메모", "\"…옆집 아저씨가 검사 받고 나서 이틀을 못 일어났어. 오늘 밤에 문을 긁는 소리가 나. 경찰은 전화를 안 받아.\""),
        (DOC, "검사원의 출입증", "헬릭스 생명과학 · 현장 채취 3팀. 뒷면에 손글씨: 「표본은 물이 아니라 사람이다. 반응 시간만 적을 것.」"),
    ]),
    "1-2": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "검문 지침서", "「노스게이트 진출입로 봉쇄. 민간 차량은 회차시키지 말고 정차 유지.」 서명란에는 경찰이 아니라 아이언베일 경비대의 직인이 찍혀 있다."),
        (REC, "버스 기사의 무전", "\"본부, 여기 시외 9번. 검문소가 길을 막고 안 열어 줍니다. 뒤에서 뭔가 뛰어오는데— 문 좀 열어 달라고 해 주세요!\""),
        (DOC, "연료 수송 전표", "수취인: 헬릭스 북부 시설. 품목: 발전기용 경유 4만 리터. 도시가 무너지는 날에도 산 위로 가는 연료는 끊기지 않았다."),
    ]),
    "1-3": (HEADSHOTS, 30.0, "헤드샷 처치 30회", [
        (DOC, "응급실 차트", "「환자 다수, 동일 증상. 고열 → 발작 → 공격성. 물린 상처가 없는 환자도 있음. 경로 불명.」 마지막 줄은 휘갈겨 썼다: 「물이다.」"),
        (REC, "당직의의 녹음", "\"헬릭스에서 사람이 왔어요. 치료제가 아니라 채혈 키트를 들고요. 살아 있는 환자만 골라서 피를 뽑아 갔습니다.\""),
        (DOC, "반출 서약서", "「본 병원은 채취된 검체의 소유권을 헬릭스 생명과학에 양도하며, 본 건에 대해 외부에 발설하지 않는다.」 병원장의 서명이 있다."),
    ]),
    "1-4": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "역무 일지", "「03:10 화물 전용 열차 통과. 시간표에 없는 편성. 관제에 문의했으나 '확인 불가' 답변.」"),
        (REC, "선로 보수원의 통화", "\"터널 벽에 누가 표식을 그려 놨어. 화살표랑 숫자. 전부 항구 쪽이야. 밤마다 뭘 실어 나르는 거야?\""),
        (DOC, "화물 표식 사본", "H-7 / IV / PORT-3. 헬릭스의 화물을 아이언베일이 호송해 3번 부두로 보낸다는 뜻이다. 시그널이 무전으로 읽어 준 것과 같다."),
    ]),
    "1-5": (HEADSHOTS, 35.0, "헤드샷 처치 35회", [
        (DOC, "통관 기록 — 원본", "「품목: 살아 있는 표본 12. 발송: 헬릭스 북부 시설. 도착: 노스게이트 정수장.」 정수장으로 간 화물이다. 유출이 아니라 배송이었다."),
        (REC, "검문소장의 보고", "\"대령님, 컨테이너 하나가 비어 있습니다. 서류상으로는 처음부터 비어 있던 걸로 하라는 지시를 받았습니다.\""),
        (DOC, "아이언베일 근무 명령", "「목격자 처리 기준 — 감염 여부와 무관.」 서명: 현장 지휘관 카스텔 대령."),
    ]),
    "1-B": (TIME_UNDER, 420.0, "7분 안에 처치", [
        (DOC, "표본 인식표", "「B-RUTE / 3세대 / 폐기 대상.」 수문 옆 진흙에 박혀 있었다. 폐기했다던 것이 도시 한가운데서 자라고 있었다."),
    ]),
    "2-1": (ACCURACY, 0.4, "명중률 40% 이상", [
        (REC, "조종사의 마지막 교신", "\"엔진 피격— 아니, 피격이 아니야. 화물칸에서 뭔가 나왔어. 케이지가 열렸다. 추락한다.\""),
        (DOC, "수색대 명령서", "「추락 지점의 기록 장치 회수. 생존자가 있으면 기록과 함께 처리.」 아군 조종사에 대한 명령이다."),
        (DOC, "화물 적재표", "「케이지 4, 진정제 20, 수령인: 그레이포드 중계 거점.」 헬기는 산에서 내려오는 길이 아니라 올라가는 길이었다."),
    ]),
    "2-2": (NO_DETECTION, 0.0, "잠입 국면을 들키지 않고 통과", [
        (DOC, "주민 소개 명령", "「그레이포드 주민 전원을 임시 수용소로 이송한다. 사유: 방역.」 이송 명단의 도착 확인란은 전부 비어 있다."),
        (REC, "병사의 푸념", "\"우린 감염자 막으러 온 줄 알았지. 근데 명령은 전부 '아무도 내보내지 마라'야. 누굴 지키는 거냐고.\""),
        (DOC, "중계 일지", "「산 위 → 마을 → 통신 기지. 하루 두 번, 암호화 전송.」 연구소의 지시가 어디를 거쳐 도시로 내려가는지 적혀 있다."),
    ]),
    "2-3": (HEADSHOTS, 20.0, "헤드샷 처치 20회", [
        (DOC, "서버 접속 기록", "관리자 계정 「SY」가 사태 당일 새벽, 외부로 좌표 하나를 내보냈다. 수신자는 휴가 중이던 전직 수색대원 — 에코."),
        (REC, "통신병의 보고", "\"누가 안에서 우리 주파수를 쓰고 있습니다. 호출 부호도 없는 여자 목소리입니다. 내부자입니다.\""),
        (DOC, "예산 승인서", "「실전 자료 수집 2단계 — 도시 규모.」 승인자: 연구소장 A. 크로우. 도시 전체가 실험 항목 한 줄이었다."),
    ]),
    "2-4": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "열차 운행표", "「북부 시설행 — 주 3회. 화물: 검체, 장비, 인원.」 '인원'의 수는 올라가는 편에만 적혀 있다."),
        (REC, "기관사의 녹음", "\"뒤 칸에서 두드리는 소리가 납니다. 짐승이 아니에요. 사람 손으로 두드리는 소리예요.\""),
        (DOC, "유탄병 교범 쪽지", "「민간인 구역에서도 고폭탄 사용 승인. 근거: 방역 구역 내 재산권 소멸.」"),
    ]),
    "2-5": (NO_DETECTION, 0.0, "잠입 국면을 들키지 않고 통과", [
        (DOC, "카스텔의 메모", "「크로우는 우리를 경비견으로 안다. 좋다. 값을 올릴 때까지는 짖어 주지.」"),
        (REC, "위생병의 기록", "\"부상자를 산 위로 보내면 안 돌아옵니다. '후송'이라고 적지만 다들 압니다. 그래서 여기서 살려 놓으려는 겁니다.\""),
        (DOC, "지휘관 위치 통보", "「대령은 격납고에서 직접 지휘. 중장갑 착용. 드론 관제 연동.」 다음에 만날 상대의 준비물 목록이다."),
    ]),
    "2-B": (TIME_UNDER, 540.0, "9분 안에 처치", [
        (DOC, "카스텔의 단말기", "마지막 수신: 「자료는 충분하다. 도시는 정리해라. 목격자는 남기지 마라. — C.」\n좌표가 첨부돼 있다. 설산이다."),
    ]),
    "3-1": (NO_DETECTION, 0.0, "잠입 국면을 들키지 않고 통과", [
        (DOC, "수송대 운행 일지", "「정문 봉쇄로 진입 불가. 대기 지시. 6시간째 응답 없음.」 수송대는 문 앞에서 버려졌다."),
        (REC, "경비병의 무전", "\"안에서 문을 잠갔습니다! 우리를 밖에 두고요! 개 같은 것들이 눈 속에서 옵니다—\""),
        (DOC, "하운드 사육 기록", "「무리 단위 사냥 확인. 지휘 개체 없이도 포위 기동.」 여백에 다른 필체: 「이건 병기가 아니라 재앙입니다. — 서」"),
    ]),
    "3-2": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "격리 절차서", "작성자: 선임 연구원 서윤. 「잠금 해제는 두 사람의 인증이 필요하다. 한 사람이 결정할 수 없게 하기 위함이다.」"),
        (REC, "야간 근무자의 녹음", "\"7번 방이 비어 있는데 열 감지는 켜져 있어요. 안 보이는데 있습니다. 문 열지 마세요.\""),
        (DOC, "인증 기록", "사태 전날 22:14, 전 격리실 동시 개방. 인증자 1: 크로우. 인증자 2: 크로우(소장 권한 대리 인증). 절차는 한 사람에게 무너졌다."),
    ]),
    "3-3": (ACCURACY, 0.4, "명중률 40% 이상", [
        (DOC, "서윤의 사직서", "「저는 치료를 위해 이 일을 시작했습니다. 지금 우리가 만드는 것은 치료가 아닙니다.」 수리되지 않았다."),
        (REC, "크로우와의 대화", "크로우: \"실험실 수치는 의미가 없어. 도시 하나가 얼마 만에 무너지는지, 그게 고객이 묻는 숫자야.\"\n서윤: \"사람이 삽니다.\"\n크로우: \"그래서 정확한 거지.\""),
        (DOC, "하이브 배양 메모", "「폭발 충격에 취약. 총상은 외피에서 멎는다.」 서윤의 필체로 덧붙어 있다: 「누군가 이걸 부숴야 한다면, 이걸 읽기를.」"),
    ]),
    "3-4": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "설비 점검표", "「냉각 정지 시 하층 자동 봉쇄.」 봉쇄는 사고가 아니었다. 누군가 냉각기를 끄고 아래층을 잠갔다."),
        (REC, "설비 기사의 녹음", "\"벽 안에서 긁는 소리가 납니다. 콘크리트 30센티인데요. 소장님은 '관찰하라'고만 하십니다.\""),
        (DOC, "브리처 시험 보고", "「차단벽 관통까지 4.2초. 정면 장갑 유효, 배면 취약.」 약점까지 적어 둔 사람은 서윤이다."),
    ]),
    "3-5": (NO_DETECTION, 0.0, "잠입 국면을 들키지 않고 통과", [
        (DOC, "고객 명단", "나라 이름 대신 번호만 적힌 열두 줄. 줄마다 「도시 규모 시연 영상 요청」이 붙어 있다."),
        (REC, "크로우의 구술 기록", "\"노스게이트는 실패가 아니다. 견본이다. 다음 도시는 값을 받고 할 것이다.\""),
        (DOC, "송신기 사용 지침", "「비상 송신기는 최심부 관제실 뒤편. 외부 위성 직결. 소장 인증 없이도 물리 스위치로 작동.」 서윤이 표시해 둔 마지막 길이다."),
    ]),
    "3-F": (NO_DEATHS, 0.0, "한 번도 쓰러지지 않기", [
        (DOC, "알파 설계 초안", "설계자 서명란에 서윤의 이름이 있다. 그 위에 본인이 그은 줄: 「이것을 만든 것이 내 죄다. 멈추는 법도 내가 적는다 — 어깨와 등.」"),
    ]),
}


def spawn_points(scene_text):
    """국면 순서대로 [(국면, 체크포인트 x, [(x, y, z), ...])]. 전용 지점(지붕 등)은 뺀다."""
    phases = []
    blocks = re.split(r"\n(?=\[node )", scene_text)
    index = {}
    for block in blocks:
        head = re.match(r'\[node name="([^"]+)" type="(\w+)" parent="Phases/([^/"]+)(/SpawnPoints)?"', block)
        if not head:
            continue
        name, _kind, phase, in_spawns = head.groups()
        if phase not in index:
            index[phase] = len(phases)
            phases.append([phase, 0.0, []])
        entry = phases[index[phase]]
        xyz = re.search(r"transform = Transform3D\([^)]*?, ([-\d.e]+), ([-\d.e]+), ([-\d.e]+)\)\n", block)
        if not xyz:
            continue
        x, y, z = (float(v) for v in xyz.groups())
        if name == "Checkpoint" and not in_spawns:
            entry[1] = x
        elif in_spawns and "exclusive = true" not in block:
            entry[2].append((x, y, z))
    return [p for p in phases if p[2]]


def vec(v):
    return "Vector3(%s, %s, %s)" % tuple(("%g" % c) for c in v)


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    subs, extras = [], []
    for stage_id, (kind, value, challenge_text, items) in STAGES.items():
        slug = "ch" + stage_id.replace("-", "_").lower()
        scene = (ROOT / f"scenes/stages/{slug}/{slug}.tscn").read_text(encoding="utf-8")
        phases = spawn_points(scene)
        # 수집품 수만큼 국면을 고르게 고른다(처음 · 가운데 · 끝).
        picks = [phases[round(i * (len(phases) - 1) / max(len(items) - 1, 1))] for i in range(len(items))]
        used, ids = set(), []
        for letter, (item, (phase, checkpoint_x, points)) in zip("abc", zip(items, picks)):
            free = [p for p in points if p not in used]
            x, y, z = max(free, key=lambda p: (abs(p[0] - checkpoint_x), -p[2]))
            used.add((x, y, z))
            sub_id = f"c_{slug}_{letter}"
            subs.append(f'[sub_resource type="Resource" id="{sub_id}"]\nscript = ExtResource("2")\n'
                        f'id = &"{stage_id}-{letter}"\ntitle = {quote(item[1])}\nkind = {item[0]}\n'
                        f'text = {quote(item[2])}\nposition = {vec((x, round(y - 0.1, 3), z))}\n')
            ids.append(f'SubResource("{sub_id}")')
        subs.append(f'[sub_resource type="Resource" id="e_{slug}"]\nscript = ExtResource("3")\n'
                    f'stage_id = "{stage_id}"\nchallenge = {kind}\nchallenge_value = {value}\n'
                    f'challenge_text = {quote(challenge_text)}\n'
                    f'collectibles = Array[ExtResource("2")]([{", ".join(ids)}])\n')
        extras.append(f'SubResource("e_{slug}")')
    out = ['[gd_resource type="Resource" script_class="StageExtraSet" format=3]', "",
           '[ext_resource type="Script" path="res://scripts/stage/stage_extra_set.gd" id="1"]',
           '[ext_resource type="Script" path="res://scripts/stage/collectible_data.gd" id="2"]',
           '[ext_resource type="Script" path="res://scripts/stage/stage_extra_data.gd" id="3"]', "",
           "\n".join(subs),
           "[resource]", 'script = ExtResource("1")',
           f'extras = Array[ExtResource("3")]([{", ".join(extras)}])', ""]
    target = ROOT / "data/story/stage_extras.tres"
    target.write_text("\n".join(out), encoding="utf-8")
    print("wrote", target.relative_to(ROOT), "—", sum(len(v[3]) for v in STAGES.values()), "collectibles")


if __name__ == "__main__":
    main()
