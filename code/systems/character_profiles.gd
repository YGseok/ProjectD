class_name CharacterProfiles
extends RefCounted
## 플레이어블 캐릭터 정의 (INBOX.md [대형 기획 1] "플레이어블 캐릭터 4종 추가,
## 총 5종 중 선택 입장"의 첫 착수 조각).
##
## 아이디어 출처는 몬스터 다이스 특이 기믹(dice_bag.gd의 force_min_max_faces/
## force_fixed_value_for_die, combat_test.gd의 MONSTER_PROFILES와 같은 패턴) —
## "각 캐릭터가 전투에 들어갈 때 자기 다이스 풀에 특이 기믹 하나를 갖고 시작한다"는
## INBOX.md 방향을 그대로 따른다. 기믹은 RunState.reset_run()이 새 주머니를 만든
## 직후 한 번만 적용되고(몬스터와 동일한 "정적 적용" 방식), 이후 다이스 개조 아이템으로
## 주머니가 바뀌어도(add_die/replace_die 등) 재적용되지 않는다 — 시작 상태의 개성일
## 뿐, 게임 내내 강제되는 제약은 아니다.
##
## 이번 조각으로 5종 전부 구현(기존 1 + 신규 4). INBOX.md가 예시로 든 세 성격
## (극단형/안정형/폭발형) 중 "폭발형"(분노 스택 — 몬스터 "고블린"처럼 매 턴 상태를
## 추적하고 턴 로직 자체를 바꿔야 함)은 combat_test.gd의 anger_stack 분기를 플레이어
## 공격턴에도 그대로 적용하는 방식(player_dice_gimmick/player_explosive_stacks/
## player_explosive_pending, combat_test.gd 참고)으로 완성했고, 다섯 번째 컨셉
## "방패병"(guard_stack)은 같은 스택 추적 방식을 플레이어 방어턴에 대칭 적용해
## 완성함(둘 다 정적 다이스 개조가 아니라 턴 상태 추적이 필요) —
## run_state.gd._apply_character_gimmick()의 match 문에는 걸리지 않고, 대신
## combat_test.gd가 CharacterProfiles.get_profile(RunState.character_id)를 직접 읽어
## "explosive_stack"/"guard_stack"일 때만 턴 로직에서 분기한다. 캐릭터 5종 각각의
## 이름/컨셉/기믹 배정은 INBOX.md가 "AI가 제안해도 됨"이라고 허용한 것을 따름 —
## 사람이 다른 이름/배정을 원하면 이 배열만 고치면 됨.
##
## "attack_count"/"defense_count": INBOX.md 2026-09-14 "캐릭터별 현재 개성 및 스타일에
## 맞추어 시작 주사위를 다르게 한다" 반영. 기존에는 5종 전부 표준 D4x3/D4x3로 동일해서
## "기믹"만 다르고 시작 다이스 구성 자체는 차이가 없었다. 이제 각 캐릭터의 기믹 방향에
## 맞춰 공격/방어 다이스 개수 배분을 다르게 준다(면 개수는 DESIGN.md가 확정한 시작
## D4를 5종 전부 그대로 유지 — 면 개수까지 다르게 하는 건 별도 결정 필요). 값을 생략하면
## RunState.reset_run()이 기존 기본값(3/3)으로 폴백한다. DiceBag.MAX_DICE(=6)보다 항상
## 작게 잡아 캡에 안 걸림. 배분 근거(감으로 잡은 잠정값, 재조정 가능):
##   - 광전사(berserker, 극단형/하이리스크): 공격 4 / 방어 2 — "공격에 집중"
##   - 수호자(guardian, 안정형/방어): 공격 2 / 방어 4 — 광전사와 대칭
##   - 폭발병(explosive, 공격 다이스 최댓값 스택): 공격 4 / 방어 3 — 스택을 더 자주 쌓게
##   - 주술사(shieldbearer, 방어 다이스 최댓값 스택, 2026-09-24 리스킨 — 이름만
##     "방패병"→"침묵의 무녀"→"주술사", id/기믹/수치 불변): 공격 3 / 방어 4 — 폭발병과 대칭
##
## "event_die_sides": INBOX.md 2026-09-15 [미니 기획 B]-4 "공격/방어 주사위처럼 직업마다
## 특수 이벤트용 이벤트 주사위 1개가 있으면 어떨까" 반영의 첫 조각(4번 -> 1 -> 2+3 순서
## 권장 중 4번). 특수 이벤트 "위험을 감수하기" 판정에 쓸 별도 다이스의 면 개수 — 공격/
## 방어 주머니(DiceBag)와 무관한 독립 필드라 눈금 교환/승급 등 커스터마이징 대상에서
## 자동으로 제외된다. 실제 판정 로직([미니 기획 B]-2/3)과 로마 숫자 시각화 사용처는
## event.gd/event_die_visual.gd 참고.
## 2026-10-15 [대형 기획 14] N-5(a)(INBOX.md 사용자 결정 — "이벤트 특화 클래스는 기존
## 클래스 중에서 지정, 곡예사가 어울릴 듯")로 곡예사(juggler)만 12(=D12)로 올라갔다 —
## 나머지 7종은 여전히 6(=D6)으로 동일. D12는 "직업별로 다른 이벤트 주사위"라는 원
## 요청의 실제 첫 차등 부여 사례. DC 공식(event.gd의 difficulty_for_room(), 최대
## DC5)이 D6 기준으로 잡혀 있어 D12 그대로면 판정이 거의 항상 성공하는 문제가 있는데,
## 이건 INBOX.md가 명시한 대로 N-5(b)(판정 콘텐츠 확충 + "대성공" 단계 도입)에서
## 손보기로 미룬 것 — 이번 조각(a)은 다이스 면 개수 + 시작 스킬 교체까지만.
##
## "gimmick" 필드 값:
##   ""              : 기믹 없음 (기존 "견습 모험가")
##   "min_max_only"  : 공격+방어 다이스 전부 DiceBag.force_min_max_faces() 적용
##                     (중간값 없음, 하이리스크/로우리스크 — 몬스터 "오크"와 같은 기믹,
##                     2026-09-16 [미니 기획 A]-1로 "다크 나이트"에서 옮겨짐)
##   "fixed_defense_die": 방어 다이스 중 0번째 하나만 DiceBag.force_fixed_value_for_die()로
##                     고정값(굴리지 않는 것과 동일 효과) — 예측 가능한 안정적 방어 한 조각
##   "explosive_stack": 정적 다이스 개조 없음(run_state.gd에서는 아무 일도 안 함) — 대신
##                     공격 다이스가 최댓값 면을 보여줄 때마다 combat_test.gd가 전투 중
##                     상태로 스택을 쌓고, 3스택에서 다음 공격 한 턴만 1D20으로 굴림
##                     (몬스터 "고블린"의 anger_stack과 같은 메커니즘, 플레이어 공격턴에 적용)
##   "guard_stack"   : 정적 다이스 개조 없음(explosive_stack과 동일) — 대신 방어 다이스가
##                     최댓값 면을 보여줄 때마다 combat_test.gd가 전투 중 상태로 스택을
##                     쌓고, 3스택에서 다음 방어 한 턴만 1D20으로 굴림 (explosive_stack과
##                     완전히 같은 메커니즘을 플레이어 방어턴에 대칭 적용)
##   "charm_flip"    : 정적 다이스 개조 없음(explosive_stack/guard_stack과 동일) — 대신
##                     매 공격턴/방어턴마다 combat_test.gd가 DiceBag.apply_charm_flip()을
##                     호출해, 그 턴에 굴린 다이스들 중 가장 낮은 값을 보인 다이스 1개를
##                     그 다이스의 최댓값으로 바꾼다(INBOX.md 2026-09-24 [대형 기획 4]-B
##                     "매혹사" 전용, 스택/임계치 없이 매 턴 즉시 적용)
##   "juggle_swap"   : min_max_only/fixed_defense_die와 같은 "reset_run() 직후 1회 정적
##                     적용" 패턴 — run_state.gd._apply_character_gimmick()이 새 주머니를
##                     만든 직후 DiceBag.swap_random_dice(player_attack_bag,
##                     player_defense_bag)를 호출해, 공격 다이스 중 무작위 하나와 방어
##                     다이스 중 무작위 하나를 통째로(면 구성 전체) 맞바꾼다(개수는 불변).
##                     시작 상태는 전부 표준 D4라 겉보기엔 의미 없어 보일 수 있지만, 다이스
##                     개조 아이템으로 면 구성이 달라진 뒤에는 "어느 다이스가 어느 역할로
##                     굴러갈지 뒤섞여 있다"는 정체성이 체감된다(INBOX.md 2026-09-24
##                     [대형 기획 4]-C "곡예사" 전용, 런 시작 1회만 — 매 전투 재적용 아님)
##   "cannon_volley" : 정적 다이스 개조 없음(explosive_stack/guard_stack/charm_flip과
##                     동일) — 대신 combat_test.gd가 플레이어 공격턴 수를 전투마다 센다
##                     (player_attack_turn_count). CANNON_VOLLEY_CYCLE(기본 3)번째
##                     공격턴마다, 평소 데미지 계산과 별도로 ceil(그 턴 공격 합계 / 2)의
##                     고정 피해(몬스터 방어/armor/guard_up 무시)를 몬스터 HP에 바로
##                     적용한다 — 반응 공식은 combat_test.gd의 _cannon_volley_damage()
##                     순수 함수(INBOX.md 2026-10-08 [대형 기획 9] I-1 "해적" 전용,
##                     시간 기반 "주기형" 기믹 — 다른 기믹들의 "최댓값 스택형"과 축이
##                     다름). 전투가 끝나면 카운터가 초기화된다(_reset_player_battle_state()).
## GIMMICK_LABELS: 캐릭터 선택 화면의 상세 정보 패널(2026-09-15 신설, INBOX.md
## 2026-09-14 "패널 선택시 오른쪽에 상세 정보를 제공, 초기 제공 주사위/보유 스킬 등"
## 반영)에서 "보유 스킬" 줄에 쓸 짧은 이름표. gimmick 필드 값(위 주석 참고) ->
## 사람이 읽는 짧은 이름. "desc"의 긴 서술형 설명과 별개로, 목록에서 한눈에 훑어볼
## 짧은 라벨이 필요해 추가했다.
## [대형 기획 17] 캐릭터 선택 ③: 왼쪽 캐릭터 목록 한 줄(폭 약 200px, 12px)에 들어가도록 줄인 이름표.
## GIMMICK_LABELS를 그대로 쓰면 수호자·폭발병·주술사·매혹사·곡예사가 "…"로 잘렸다. 전체 문장은
## 상세 패널(고유 능력)에 그대로 있다. 없는 키는 GIMMICK_LABELS로 폴백.
const GIMMICK_LIST_LABELS := {
	"fixed_defense_die": "고정 방어 (방어 1개 고정값)",
	"explosive_stack": "폭발 스택 (최댓값 3회 → D20)",
	"guard_stack": "수호 스택 (최댓값 3회 → D20)",
	"charm_flip": "매혹 (최저값 1개 → 최댓값)",
	"juggle_swap": "저글링 (공격·방어 1개 맞교환)",
}

const GIMMICK_LABELS := {
	"": "없음 (표준 다이스)",
	"min_max_only": "극단 (Min/Max 전용, 중간값 없음)",
	"fixed_defense_die": "고정 방어 (방어 다이스 1개 항상 같은 값)",
	"explosive_stack": "폭발 스택 (공격 최댓값 3회 누적 → 1D20)",
	"guard_stack": "수호 스택 (방어 최댓값 3회 누적 → 1D20)",
	"charm_flip": "매혹 (매 턴 최저값 다이스 1개를 최댓값으로 전환)",
	"juggle_swap": "저글링 (런 시작 시 공격/방어 다이스 1개씩 맞교환)",
	"cannon_volley": "함포 (3번째 공격턴마다 고정 피해)",
}

## "ability_summary": INBOX.md [대형 기획 15] Q-3(9, 2026-10-17) "고유 능력 텍스트가
## 길어서 잘린다" 반영 — 기존엔 "concept"(캐릭터 플레이버+기믹 설명이 한 문장으로 섞인
## 긴 서술형 문구)를 글자 수로 그냥 잘라서(_truncate) 보여줬는데, 문장 어디서 잘릴지
## 예측할 수 없어 핵심 수치가 잘려 나가는 경우가 있었다(예: 곡예사의 "D12"가 32자
## 경계 근처라 운 좋게 살아남았을 뿐). 이 필드는 그 대신 캐릭터 선택 화면 "고유 능력"
## 섹션(③)에 그대로 전부 보이도록 처음부터 짧게(2줄 예산, 핵심 효과 + 숫자 한 가지)
## 손으로 쓴 문장이다 — concept는 여전히 존재하고 tooltip_text(헤더 한 줄 뽑기 + 전체
## 문장 보기)로만 쓰인다.

const PROFILES := [
	{
		"id": "novice",
		"name": "견습 모험가",
		"desc": "기본 캐릭터 (능력 차이 없음). 시작 다이스: 공격 D4x3 / 방어 D4x3 (표준형)",
		"concept": "기본 캐릭터 (능력 차이 없음).",
		"ability_summary": "기믹 없음 — 모든 능력 표준형.",
		"gimmick": "",
		"attack_count": 3,
		"defense_count": 3,
		"event_die_sides": 6,
		"hair_color": Color(0.78, 0.62, 0.86),
		"dress_color": Color(0.92, 0.55, 0.66),
	},
	{
		"id": "berserker",
		"name": "광전사",
		"desc": "극단형 — 공격/방어 다이스가 항상 최솟값 아니면 최댓값만 나옴 (중간값 없음, 하이리스크 하이리턴). 시작 다이스: 공격 D4x4 / 방어 D4x2 (공격 집중)",
		"concept": "극단형 — 공격/방어 다이스가 항상 최솟값 아니면 최댓값만 나옴 (중간값 없음, 하이리스크 하이리턴).",
		"ability_summary": "다이스가 항상 최소/최댓값만(중간값 없음).",
		"gimmick": "min_max_only",
		"attack_count": 4,
		"defense_count": 2,
		"event_die_sides": 6,
		"hair_color": Color(0.85, 0.25, 0.2),
		"dress_color": Color(0.35, 0.1, 0.1),
	},
	{
		"id": "guardian",
		"name": "수호자",
		"desc": "안정형 — 방어 다이스 하나가 항상 고정값으로만 나옴 (예측 가능한 안정적 방어). 시작 다이스: 공격 D4x2 / 방어 D4x4 (방어 집중)",
		"concept": "안정형 — 방어 다이스 하나가 항상 고정값으로만 나옴 (예측 가능한 안정적 방어).",
		"ability_summary": "방어 다이스 1개가 항상 고정값(안 굴림).",
		"gimmick": "fixed_defense_die",
		"attack_count": 2,
		"defense_count": 4,
		"event_die_sides": 6,
		"hair_color": Color(0.4, 0.55, 0.85),
		"dress_color": Color(0.25, 0.4, 0.55),
	},
	{
		"id": "explosive",
		"name": "폭발병",
		"desc": "폭발형 — 공격 다이스가 최댓값을 보여줄 때마다 폭발 스택이 쌓임 (3스택에서 다음 공격이 20면체 주사위로 터짐). 시작 다이스: 공격 D4x4 / 방어 D4x3 (스택을 더 자주 쌓음)",
		"concept": "폭발형 — 공격 다이스가 최댓값을 보여줄 때마다 폭발 스택이 쌓임 (3스택에서 다음 공격이 20면체 주사위로 터짐).",
		"ability_summary": "공격 최댓값 3회 누적 → 다음 공격 1D20.",
		"gimmick": "explosive_stack",
		"attack_count": 4,
		"defense_count": 3,
		"event_die_sides": 6,
		"hair_color": Color(0.95, 0.55, 0.15),
		"dress_color": Color(0.5, 0.18, 0.05),
	},
	{
		"id": "shieldbearer",
		"name": "주술사",
		"desc": "음침한 주술사 — 고통을 받아낼 때마다(방어 다이스가 최댓값을 보일 때마다) 저주 술식이 쌓여, 3번째에서 술식이 완성돼 다음 방어가 20면체 주사위로 화답함. 시작 다이스: 공격 D4x3 / 방어 D4x4",
		"concept": "음침하고 말이 없는 주술사 — 방어 다이스가 최댓값을 보일 때마다 저주 술식이 쌓임(기존 방패병 기믹과 완전히 동일, 이름/컨셉만 '방어형' 대신 저주·술식으로 재서술).",
		"ability_summary": "방어 최댓값 3회 누적 → 다음 방어 1D20.",
		"gimmick": "guard_stack",
		"attack_count": 3,
		"defense_count": 4,
		"event_die_sides": 6,
		"hair_color": Color(0.12, 0.08, 0.16),
		"dress_color": Color(0.18, 0.04, 0.1),
	},
	{
		"id": "enchantress",
		"name": "매혹사",
		"desc": "섹시하고 도발적인 매혹사 — 매 턴 가장 낮은 값을 보인 다이스 1개를 그 다이스의 최댓값으로 홀려 바꿔버린다(공격/방어 양쪽 모두). 시작 다이스: 공격 D4x3 / 방어 D4x3 (균형형)",
		"concept": "섹시하고 도발적인 매혹사 — 매 턴 가장 낮은 값을 보인 다이스 1개를 그 다이스의 최댓값으로 홀려 바꿔버린다(공격/방어 양쪽 모두 적용, 턴마다 1개만).",
		"ability_summary": "매 턴 최저값 다이스 1개를 최댓값으로 전환.",
		"gimmick": "charm_flip",
		"attack_count": 3,
		"defense_count": 3,
		"event_die_sides": 6,
		"hair_color": Color(0.75, 0.15, 0.45),
		"dress_color": Color(0.55, 0.05, 0.25),
	},
	{
		"id": "juggler",
		"name": "곡예사",
		"desc": "알록달록한 서커스 곡예사 — 던전 입장 직후 딱 한 번, 공격 다이스 중 하나와 방어 다이스 중 하나를 통째로 맞바꾼다(개수는 그대로). 이벤트 판정에 특화된 클래스로, 이벤트 주사위가 D12로 더 크다. 시작 다이스: 공격 D4x3 / 방어 D4x2 (가볍게 움직이는 느낌)",
		"concept": "알록달록한 서커스 곡예사 — 이벤트 주사위 D12(이벤트 판정 특화, 다른 캐릭터는 D6). 런 시작 시 1회, 공격 다이스 중 무작위 하나와 방어 다이스 중 무작위 하나를 서로 맞바꾼다(면 구성 전체가 이동, 개수는 불변).",
		"ability_summary": "이벤트 주사위 D12(기본 D6), 다이스 1개씩 교환.",
		"gimmick": "juggle_swap",
		"attack_count": 3,
		"defense_count": 2,
		"event_die_sides": 12,
		"hair_color": Color(0.95, 0.85, 0.25),
		"dress_color": Color(0.5, 0.15, 0.75),
	},
	{
		"id": "pirate",
		"name": "해적",
		"desc": "약탈과 함포의 해적 선장 — 3번째 공격턴마다 함포가 방어를 무시하고 공격 합계의 절반만큼 고정 피해를 준다. 시작 다이스: 공격 D4x2 / 방어 D4x3 (다이스는 적지만 함포가 보완)",
		"concept": "약탈과 함포의 해적 선장 — 3번째 공격턴마다 함포가 방어를 무시하고 공격 합계의 절반만큼 고정 피해를 준다.",
		"ability_summary": "3번째 공격턴마다 방어 무시 고정 피해.",
		"gimmick": "cannon_volley",
		"attack_count": 2,
		"defense_count": 3,
		"event_die_sides": 6,
		"hair_color": Color(0.055, 0.29, 0.31),
		"dress_color": Color(0.12, 0.65, 0.63),
	},
]


## id에 해당하는 프로필을 반환. 못 찾거나 빈 문자열이면 PROFILES[0](견습 모험가)로
## 폴백한다 — 기존 RunState.reset_run() 호출부(캐릭터 선택 없이 그냥 재시작하는
## 경로들)가 그대로 동작해야 하므로 항상 유효한 Dictionary를 반환해야 한다.
static func get_profile(id: String) -> Dictionary:
	for p in PROFILES:
		if p["id"] == id:
			return p
	return PROFILES[0]


## gimmick 필드 값 -> GIMMICK_LABELS의 짧은 사람 읽기용 이름표. 모르는 값이 들어오면
## (새 기믹을 추가하고 라벨을 깜빡한 경우) 원래 문자열을 그대로 반환해 완전히
## 빈 화면이 되는 대신 최소한 뭔가는 보이게 한다.
static func gimmick_list_label(gimmick: String) -> String:
	return GIMMICK_LIST_LABELS.get(gimmick, gimmick_label(gimmick))


static func gimmick_label(gimmick: String) -> String:
	return GIMMICK_LABELS.get(gimmick, gimmick)


## 방어 다이스 고정값 계산: 몬스터 "해골 전사"(fixed_value, 2026-09-16 [미니 기획 A]-1로
## "오크"에서 옮겨짐)와 같은 공식(면 개수 평균 반올림)을 재사용해 D4 기준 3(=ceil(5/2))이
## 되도록 한다 — 새 밸런스 상수를 따로 만들지 않음.
static func fixed_defense_die_value(sides: int) -> int:
	return ceili((sides + 1) / 2.0)
