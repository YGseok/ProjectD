# INBOX_ARCHIVE.md — INBOX.md "처리됨" 오래된 기록 아카이브

> INBOX.md가 매 이터레이션 읽는 파일이라 크기를 관리하기 위해, 오래된 "처리됨"
> 항목을 여기로 옮겼다 (2026-09-09 정리). **이 파일은 매 이터레이션 읽지 않는다** —
> 특정 결정의 예전 경위가 궁금할 때만 사람이나 AI가 필요 시 열어본다. 내용은 옮겨
> 적었을 뿐 삭제/요약하지 않았다.

---

- [처리됨 - 2026-10-16] 2026-10-16 [미니 기획 ART-3] 스킬 아이콘 원화가 흰 사각형으로
  그려짐 (아트 스레드 "ProjectD Art"에서 전달, 우선순위 높음).
  현상: `resources/skills/` 37종 입고(커밋 196f0a2) 후 스킬 도감 등에서 원화 대신 흰
  사각형. 원인: `skill_icon.gd` `_draw()`가 매번 `_external_texture()`로 ImageTexture를
  새로 만들어 지역 변수로만 쥔 채 `draw_texture_rect()` → 함수 종료 시 텍스처 해제(RefCounted)
  → 기록된 RID 무효 → 흰색.

  → **완료(2026-10-16)**. 리포트가 제안한 수정안을 그대로 적용 — ① `_external_texture()`가
  텍스처를 멤버 변수(`_cached_external_texture`/`_cached_external_path`)로 캐시해 노드
  생명주기 동안 살아있게 한다(RID 무효화 원인 제거). 단, 파일 존재 여부는 매 호출마다
  가볍게 다시 확인해 dice_test.gd의 user:// 임시 경로 시나리오("같은 skill_id/base_dir인
  채로 파일이 생기거나 사라짐")가 그대로 즉시 반영되도록 함 — 비싼 디코드만 경로가 실제로
  바뀌었을 때로 제한. ② `load_external_art()`가 production 경로(`base_dir ==
  EXTERNAL_ART_DIR`)에서는 `character_art.gd`의 `load_face()`와 같은 패턴으로
  `ResourceLoader.exists()`+`load()`를 쓰도록 바꿨다(.import된 리소스를 export 안전하게
  읽음). user:// 테스트 경로는 기존 FileAccess+Image.load() 그대로 유지. `dice_test.gd`의
  "운영 경로 deep_breath 없음 → null" 가정(리포트가 지적한 부분, 세션 초반에 이미 한 번
  발견해 고쳤던 부분)도 존재하지 않는 id로 바꿔 "없음→null" 계약만 검증하고, 실제 입고된
  deep_breath로는 "있으면 로드됨" end-to-end를 별도로 검증하도록 정리했다.
  `bash scripts/qa_shot.sh dice_test` 전체 PASS(기존 `_check_k4c_skill_icon_external_art()`의
  "없음→있음→없음" 전환 시나리오가 캐시와 함께도 안 깨짐을 확인). 셀프 피드백:
  `qa_out/art3_skill_codex_check.png`(원래 버그가 보고됐던 스킬 도감 화면)를 직접 읽어
  확장/정예/임기응변/심호흡/여분 전부 흰 사각형이 아니라 실제 아이콘 아트로 보임을 확인.
  덤으로 `resources/backgrounds/`·`resources/ui/icon/` 반영도 dungeon_map/combat/shop/
  event 4개 화면 캡처로 전부 정상 렌더됨을 확인해 STATUS.md "알려진 이슈"의 관련 항목을
  제거했다. `resources/`·`docs/art/`는 읽기만 했고(아트 스레드가 이미 커밋한 자산을 그대로
  읽어 검증만 함) 전투 규칙/밸런스는 건드리지 않았다. docs/STATUS.md 완료 기록(217) 참고.


*(이보다 오래된 "처리됨" 항목은 `docs/INBOX_ARCHIVE.md`에 보관돼 있음 — 이 파일에는
최근 12개만 유지해 매 이터레이션 읽기 비용을 줄임. 2026-11-09 [대형 기획 18] 처리로 13개가
된 직후 가장 오래된 1개("[미니 기획 ART-1] 원화 적용에 따른 개선")를 그리로 옮겼다.)*

- [처리됨 - 2026-10-16] 2026-10-06 [미니 기획 ART-1] 원화 적용에 따른 개선 (아트
  스레드 "ProjectD Art"에서 전달) — ART-1a → ART-1b → ART-1c 전부 완료.
  배경: 캐릭터 선택 화면에 전신 원화 4장(견습 모험가/광전사/수호자/폭발병)이 적용됨
  (커밋 `0867fc6`, `code/scenes/character_art.gd`의 `CharacterArt` — 파일이 있으면 원화,
  없으면 기존 플레이스홀더). 원화 목록·발주·파일 규칙은 `docs/art/ART_RESOURCES.md`가
  원천이다. **Work 쪽은 `resources/`와 `docs/art/`를 수정하지 말 것**(경로를 읽기만 함).

  **ART-1a. 캐릭터 선택 목록 넘침/겹침 (버그, 원화 적용 전부터 있던 문제) — 완료됨**
  - 카드 패널 실제 높이가 `CARD_HEIGHT`(92)보다 커서 위아래 카드 테두리가 겹친다.
  - 캐릭터가 7종이 되면서 7번째(곡예사) 카드가 화면(720) 밖으로 밀려 **마우스로 선택 불가**
    (`CardsContainer` 높이 540 < 7 × 104). `qa_out/art_character_select.png` 참고.
  - 해결: 카드 실제 높이에 맞춰 간격을 잡고, 목록을 ScrollContainer(또는 VBoxContainer)로
    바꾸거나 카드를 2열로 배치 — 캐릭터가 더 늘어나도 깨지지 않는 방식으로.
    원화 썸네일 칸은 72×92 기준(`CharacterArt.load_thumb()`의 크롭 영역)이니 유지할 것.
  → `character_select.tscn`의 `CardsContainer`를 `ScrollContainer`(+내부 `CardsList`
    Control)로 바꾸고, `_build_cards()`가 각 카드의 `get_combined_minimum_size().y`를
    실측해 행 간격을 누적하도록 고쳤다(고정 `CARD_HEIGHT` 대신). `qa_out/character_
    select_art1a.png`(7종 겹침 없이 스크롤바 표시)/`character_select_juggler_select.png`
    (7번째 카드 실제 선택 동작 확인)로 검증.

  **ART-1b. 전투 화면 상반신 표정 컷 연결 — 완료(2026-10-15, 견습 모험가 기준)**
  - 견습 모험가(`novice`) face_* 5장이 입고돼 착수. `CharacterArt.has_all_faces(id)`
    (5장 전부 있는지)를 추가하고, `CharacterPortraitPlaceholder.set_character(id)`가
    5장 전부 있으면 내부 `_face_rect`(TextureRect, 240×240,
    `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`, `STRETCH_KEEP_ASPECT_CENTERED`)로 원화
    표정 컷을, 하나라도 없으면 기존 도형 플레이스홀더를 쓴다. 기존
    `set_expression()` 호출 지점은 전혀 안 바꾸고 그 함수 내부에서만 분기.
    `combat_test.gd`의 `_setup_combat_hud()`(캐릭터가 정해지는 지점)에
    `player_portrait.set_character(cid)` 한 줄만 추가해 배선.
  - `qa_out/art1b_novice_start.png`/`art1b_novice_after_exchange.png`로 HP바·다이스
    영역과 안 겹침 + 표정(happy) 실제 전환 확인, `art1b_pirate_fallback.png`로 face
    미입고 캐릭터는 기존 플레이스홀더 그대로(회귀 없음) 확인.
  - `dice_test.gd`의 `_check_art1b_combat_face_art()`로 "파일 없음 → 플레이스홀더
    유지" + "5장 있음 → 원화 + 표정별 텍스처 전환"을 단위/통합 양쪽에서 검증, 전체
    PASS. 나머지 7종은 아트 스레드가 face_*를 입고하는 대로 코드 변경 없이 자동
    적용된다(`has_all_faces()`가 범용 함수). 상세는 `docs/STATUS.md` 완료 기록(201).

  **ART-1c. 몬스터 원화 경로 — 완료(2026-10-16, 코드 경로만. 몬스터 원화는 아직
  입고 전)**
  - `MonsterPortraitPlaceholder.set_monster(monster_id)`를 ART-1b와 같은 구조로
    추가 — 새 경로-확인 클래스를 만들지 않고 `CharacterArt.has_all_faces()`/
    `load_face()`(범용 순수 함수)를 몬스터 전용 base_dir("res://resources/
    monsters/%s/")로 재사용해 `res://resources/monsters/<몬스터 id>/
    face_{neutral,happy,hurt,sad,angry}.png` 5장 유무를 확인한다(`<몬스터 id>`는
    `MonsterCatalog.MONSTERS`의 id 그대로). 5장 전부 있으면 `$MonsterPortrait`가
    ART-1b와 같은 방식(원화 표정 컷 + 하단 페이드 셰이더, ART-2 셰이더 상수 재사용)
    으로 전환되고, 하나라도 없으면 기존 플레이스홀더 유지. `combat_test.gd`의
    몬스터 구성 지점에 `monster_portrait.set_monster(monster_id)` 한 줄만 추가.
    MonsterPortrait가 화면 우측 끝(x=1170/1280) 근처라 ART-2(좌측 잘림)와 반대
    방향 잘림이 있어 신규 `FACE_ART_SHIFT`로 보정(일반/보스 배율 둘 다 화면 안에
    들어옴을 수치로 확인).
  - `dice_test.gd`의 `_check_art1c_monster_face_art()`로 "파일 없음/일부/5장 모두"
    전환 + 텍스처 교체 + production 인스턴스 일치 + 화면 우측 끝 좌표 + 하단 페이드
    셰이더 렌더 알파(SubViewport)까지 전부 수치로 검증, 전체 PASS.
  - 몬스터 쪽 아트가 아직 없어 production 화면으로는 원화 모드를 볼 수 없으므로
    QA 전용 0-arity 훅(`_debug_show_monster_face_art_normal/_boss()`, `user://`에
    가짜 face_* 생성 — `resources/`는 안 건드림)으로 셀프 피드백 캡처. 2라운드 —
    1라운드에서 이 환경의 QA 캡처 폭 잘림(1028px) 때문에 production 배치 좌표가
    캡처 밖으로 나가는 것을 발견해 디버그 전용으로 화면 중앙으로 옮겨 재확인,
    2라운드에서 그 디버그 좌표가 다이스 스테이지와 겹쳐 하단 페이드가 눈으로
    안 보이던 것을 셰이더 알파 수치 검증으로 확정(중간 1.000/바닥 0.000 — 정상
    작동, 디버그 좌표의 겹침 아티팩트였을 뿐 실제 버그 아님). G-9까지 끝나 있는
    신규 몬스터 목록(id/이름/계열/등급/성격/색, 아트 쪽 ID 대역: 일반 MO001~599 /
    정예 MO600~799 / 보스 MO800~999)을 아트 스레드로 넘기는 일은 실제 몬스터
    원화 발주가 시작될 때 처리. 상세는 `docs/STATUS.md` 완료 기록(216) 참고.


- [처리됨 - 2026-10-16] 2026-10-15 [대형 기획 14] 조작/선택 화면/이벤트 특화 클래스·전용 이벤트 (N-1 → N-6). 사용자 플레이 피드백 6건.
  사람이 설계해둔 항목이니 "사람 설계 결정 필요"로 보류하지 말 것. **한 이터레이션에 한 조각(또는 (a)(b)(c) 한 칸)만.**
  **순서/의존성: [대형 기획 13](M-1~M-5, ART-2 포함)과 [미니 기획 M-6](카드 프레임 스킨)이 모두 완료됐으므로 착수 조건 충족**
  (N-3은 M-5의 UIKit 버튼 팩토리를 반드시 사용). 우선 순서는 N-1 → N-2 → N-3 → N-4 → N-5(a→b→c). 테스트는 상태 플래그가 아니라 실제 동작
  결과(키 입력 후 포커스/콜백/상태, 렌더된 칩 개수·면 수, 계산된 값)를 검증. 화면은 qa_shot으로 눈으로 확인(셀프 피드백: 캡처→읽고 비평→수정→재캡처).

  → **N-1 완료(2026-10-15, STATUS.md 완료 기록(207))**. 전수 감사로 실제 버그 2개 + 불일치 1개를 찾아 고쳤다 — ① `character_select`의
  시작 스킬 슬롯(공격/방어 다이스 개수와 별개인 슬롯0~2)이 카드 목록(수직 체인)과 전혀 연결돼 있지 않아 마우스로만 닿을 수 있었음(`_link_cards_to_skill_slots()`
  신규로 연결) ② 그 슬롯을 스페이스로 고르거나 미리보면 `_rebuild_starting_skill_slots()`가 버튼을 전부 재생성하는데 아무도 새 포커스를 받지 않아
  방향키가 먹통이 됐음(`_restore_starting_skill_focus()` 신규로 복구) ③ shop의 기본 포커스가 "주 행동"(던전으로 돌아가기)이 아니라 첫 품목
  버튼이었음(`FocusNav.grab_default_focus()` 신규 + 배선). dungeon_map/combat_test/event/story_event는 이미 규칙을 만족하고 있었음을
  코드로 확인만 함(combat_test는 DESIGN.md대로 전투 진행 자체가 자동이라 "굴리기/교환 확정" 버튼이 원래 없음). 검증은 `code/qa/visual_qa.gd`의
  신규 `GAME_QA_KEY_RUN=1` 모드(dice_test 자신이 아니라 Autoload에서 실행 — 실제 `Input.parse_input_event()`로 캐릭터 선택→던전 맵→전투
  자동 승리→보상→다음 방을 2개 방 반복, 21개 검증 전부 OK, 약 32초) + `dice_test.gd` 신규 체크 2건(카드↔슬롯 교차 연결 4항목, shop 기본
  포커스 1항목) — `bash scripts/qa_shot.sh dice_test` 전체 PASS(FAIL 0건, 2회 재확인). 전수 감사 표는 STATUS.md 완료 기록(207) 참고,
  "부족" 항목 0건(test_battle_setup의 세부 설정 컨트롤 한 줄만 의도적 보류 — 숨김 개발용 화면이라 핵심 플레이 루프 밖).

  → **N-2 완료(2026-10-15, STATUS.md 완료 기록(208))**. 캐릭터 선택 상세 패널을 좌(전신 이미지 큰 컬럼, 홀더 300×560 — INBOX 테스트 기준 "높이 ≥560"을
  그대로 상수화)/우(정보 구역 컬럼, 폭 480) 2단으로 나누는 `_build_portrait_column()`을 신규 추가하고 기존 헤더 섹션에서 전신 이미지를 분리했다. 좁아진
  정보 컬럼 폭(840→480)에 맞춰 autowrap 폭 상수·고유 능력 설명 글자수 상한(70→40)·시작 스킬 슬롯 버튼 폭(150→140)을 비례 축소해 8명 전부 내용이 예산
  안에 들어오게 했다. 전신 컬럼 배경은 퍼스널 컬러 스포트라이트만(`CharacterTheme.get_portrait_spotlight_texture()` 신규, 기존 비네트 텍스처 재사용) —
  장식은 약하게 유지. `dice_test.gd` 신규 `_check_n2_full_art_column()`(홀더 rect 높이, 내용 높이 예산, 캐릭터 전환 시 텍스처/틴트 변화)으로 검증,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. qa_shot으로 8명 전부(확인해보니 `resources/characters/`에 이미 전원 full.png가 입고돼 있었음) + 시작
  스킬 3슬롯 전부 해금 상태를 직접 캡처해 겹침/잘림 없음을 눈으로 확인 — 1라운드로 종료. N-3~N-6은 여전히 미착수.

  → **N-3 완료(2026-10-15, STATUS.md 완료 기록(210))**. 전 `.tscn`/`.gd`의 Button 생성 지점을 전수 검색해 각 화면의 `UIKit.style_*_button()` 호출과
  대조한 결과, M-1~M-4가 이미 통일한 dungeon_map/combat_test/event/shop/story_event와 달리 스타일을 전혀 안 받던 버튼 9개를 찾았다 —
  `character_select.gd`의 "던전 시작"/"업적"/"테스트 전투"/"스킬 도감" 4개, `dungeon_map.gd`의 "스킬 도감"(`_style_action_buttons()`에서만 누락),
  `achievement_panel.gd`/`skill_codex_panel.gd`의 "닫기", `customize_panel.gd`의 "닫기"/"뒤로" 4개 + 다이스 승급·눈금 적용 단계의 가로 목록 행 버튼,
  `test_battle_setup.gd`의 "뒤로"/"전투 시작"/성장 프리셋 버튼. 전부 기존 `UIKit.style_primary_button()`/`style_secondary_button()` 한 줄 패턴으로
  통일했다(INBOX 지시대로 새 `make_button()` 팩토리는 만들지 않음). `character_select.gd`의 네 버튼은 DESIGN.md K-3 규칙("이 화면의 공용 버튼은
  캐릭터 퍼스널 컬러 대신 중립색 유지")을 지키려고 `FocusNav.ACCENT_DEFAULT`를 tint로 넘겼다(`style_primary_button()`에 tint 매개변수 신규 추가,
  `style_secondary_button()`에는 이미 있던 패턴). 검증은 `dice_test.gd` 신규 `_check_n3_button_styling()` — 정적 화면 7개(character_select/
  dungeon_map/combat_test/event/shop/story_event/test_battle_setup)와 오버레이 패널 3종(AchievementPanel/SkillCodexPanel은 `open()`으로,
  CustomizePanel은 5단계 `_show_*_picker()`를 전부 직접 호출해)을 실제로 인스턴스화해 모든 Button을 재귀 순회하고, "normal 스타일박스 override가
  있고 실제로 보이는 모습인가"(OptionButton/CheckBox 등 Button 서브클래스는 allowlist로 제외)를 검사하는 전수 테스트 — `bash scripts/qa_shot.sh
  dice_test` 전체 PASS(FAIL 0건, 10개 화면/패널 전부 "미스타일 버튼=[]"). 셀프 피드백 1라운드로 `qa_out/n3_*.png` 4장을 직접 읽어 던전 시작/업적/
  테스트 전투/스킬 도감/커스터마이징 닫기 전부 테두리+장식 있는 버튼 모양으로 바뀌었음을 확인 — "상" 수준 문제 없이 종료. N-4~N-6은 여전히 미착수.

  → **N-4 완료(2026-10-15, STATUS.md 완료 기록(211))**. "공격 D4×3" 같은 문자열 대신, 캐릭터 선택 상세 패널 "능력치" 섹션을 공격/방어/이벤트 3줄로 재구성해 각 줄에 `ShapeDieChip`
  (기존 `shape_die_chip.gd` 재사용, 새로 안 그림)을 attack_count/defense_count만큼 나열하고, 이벤트 줄은 `EventDieVisual` 옆에 "D%d"(event_die_sides) 텍스트를 붙였다. "시작 보너스"는
  칩 옆 "+n" 배지로 — 캐릭터 선택은 전투 상태(HP/골드/인벤토리 등)가 없는 "런 시작 전" 화면이라, RunState에 의존하는 시작 스킬 조건은 미리 계산할 수 없어 attack_count/defense_count
  "개수"만으로 정적으로 결정되는 4종(맹공/철벽/확장/정예)만 지원한다(`combat_test.gd`의 실전 적용 함수를 그대로 재사용, 공식 중복 없음). `dice_test.gd` 신규
  `_check_n4_dice_chip_stats()`로 8명 전부 칩 개수/모양/숫자, 이벤트 줄 텍스트, 보너스 공식 9개 조합, 광전사/견습 모험가 실제 화면 end-to-end(업적 오염 방지 리셋 포함)까지 검증,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. 셀프 피드백 1라운드로 `qa_out/n4_{novice,berserker,guardian,pirate}.png`를 직접 읽어 칩 개수/모양이 프로필과 일치하고 "+1" 배지가
  올바른 줄에만 뜨는 것을 확인 — "상" 수준 문제 없이 종료. N-5~N-6은 여전히 미착수.

  → **N-5(a) 완료(2026-10-15, STATUS.md 완료 기록(212))**. 곡예사 `event_die_sides`를 6→12로 올리고(나머지 7종은 D6 유지), 시작 스킬 사다리를 기존 전투 보너스형
  (맹공→수집가→잡화점)에서 **눈속임**(`start_sleight`, "위험을 감수하기" DC -1 — 매혹사 "승부사"와 효과는 같지만 별도 id로 분리)→**한탕**(`start_fortune`, 판정 성공 시
  골드+10)→**잡화점**(기존 전투 보조 유지) 순으로 재구성했다. 고유 스킬도 "곡예 흥행"/"곡예 흥행+"(`juggle_fortune`/`juggle_fortune_plus`, 이벤트 주사위 굴림 +1/+2 보정)
  1쌍을 추가해(기존 "곡예 앙코르"는 유지, 곡예사 고유 스킬이 2종이 됨) `event.gd`에 신규 순수 함수 `event_roll_bonus()`/`_effective_risky_roll()`로 배선했다. `chosen_
  starting_skill_id`가 사라진 id(start_aggro 등)를 가리켜도 기존 `_valid_or_default_starting_skill_id()`가 그대로 슬롯0(눈속임)으로 안전하게 폴백함을 테스트로 확인.
  `dice_test.gd` 신규 `_check_n5a_juggler_event_specialist()`(8단계) + 가정이 깨진 기존 테스트 4곳(이벤트 주사위 전수/UPGRADE_SKILLS 개수/시작 스킬 슬롯 순서/스킬 도감
  크기+순서) 갱신, `bash scripts/qa_shot.sh dice_test` 전체 PASS(FAIL 0건, 2회 재확인). 셀프 피드백 1라운드로 `qa_out/n5a_juggler_detail.png`를 직접 읽어 D12 칩과
  새 슬롯 순서/효과 설명이 겹침 없이 보임을 확인 — "상" 수준 문제 없이 종료. **DC 공식이 아직 D6 기준이라 D12 곡예사는 판정이 거의 항상 성공하는 불균형이 남아있음 —
  의도적으로 (b)로 넘김(INBOX 원문에도 명시돼 있던 사항).** N-5(b)(c), N-6은 여전히 미착수.

  → **N-5(b) 완료(2026-10-16, STATUS.md 완료 기록(213)).** 신규 `code/systems/
  event_challenge_pool.gd`(`EventChallengePool`)의 데이터 표 `CHALLENGES`에 보물
  (기존)/**도박**(골드)/**탐색**(눈금)/**함정 해체**(눈금→아이템) 4종을 등록해
  "이벤트 주사위 판정이 쓰이는 종류를 2~3종 늘린다"는 지시를 충족했다(보물 외
  신규 3종). `event.gd`의 `_ready()`가 스킬/스킬 강화 분기로 안 빠지면 이 4종 중
  1개를 무작위로 골라 제목·문구·보상만 바뀌고, 판정 로직(`EventChallengePool.
  tier_for_roll()`/`roll_reward()`)은 종류와 무관하게 공용 함수 하나가 전부
  처리한다(보상/패널티가 "type"(item_grade/gold/pips/gold_loss/none)으로만
  분기 — 종류별 하드코딩 없음). **"대성공"**(`roll >= DC + CRIT_MARGIN`,
  CRIT_MARGIN=3, 전종류 공통)을 신설해 success_reward보다 더 좋은 crit_reward를
  준다 — 문턱이 공통이라 D6 클래스는 방 4 이상(DC5)에서 대성공이 수학적으로
  불가능(최댓값 6<8)한 반면 D12 곡예사는 약 41.7% 확률로 대성공해(`success_
  probability()`/`crit_probability()`로 이론 계산) "같은 성공률로는 안 보이던"
  D12의 차등이 대성공률로 뚜렷해진다 — (a)가 남긴 "성공률만으로는 D12가 거의
  항상 성공해 체감 이득이 적다" 문제의 해법. 눈속임/승부사(DC -1)/곡예 흥행(+)
  (굴림 보정)/한탕(성공 시 골드 보너스) 4개 이벤트 스킬은 `_dc`/`_effective_
  risky_roll()`을 공유하는 구조 덕에 코드 변경 없이 새 챌린지 종류에도 그대로
  일관 적용됨을 확인했다. 실패 패널티는 온건하게(도박 골드 2~4 손실, 함정 해체
  골드 3~5 손실, 0 밑으로는 안 내려감, 보물/탐색은 패널티 없음 그대로).
  `dice_test.gd` 신규 `_check_n5b_event_challenge_variety()`(데이터 표 구조/
  tier_for_roll 경계/roll_reward type별 범위·등급/D6 vs D12 확률 비교/화면
  인스턴스화로 챌린지별 초기 화면·대성공 결과·패널티 실패가 실제 렌더되는지),
  `bash scripts/qa_shot.sh dice_test` 전체 실행 4회 반복 — N-5(b) 신규 체크 전부
  매번 OK(전체 "FAIL" 표시는 두 건 다 이번 변경과 무관한 기존 pre-existing
  노이즈로 교차 확인, 상세는 STATUS.md 완료 기록(213)). 셀프 피드백 루프로
  버그 1개 발견·수정 — 대성공 문구 추가로 길어진 `risky_button` 텍스트가
  `RiskyButton`의 고정 폭(event.tscn, 360px)을 넘어 버튼 테두리 밖/`DeckPanel`
  쪽으로 흘러넘치는 실제 레이아웃 버그를 `qa_out/n5b_*_initial.png`에서 발견,
  "위험을 감수하기 (D%d, %d+ 성공/%d+ 대성공)"로 축약해 고치고 재캡처로 겹침
  없음 확인. **DC 공식·밸런스 확인·캐릭터 선택 화면 D12 칩 반영·스킬 도감은
  (c)로 넘김(의도적 보류, INBOX 원문에도 명시돼 있던 사항).** N-5(c), N-6은
  여전히 미착수.

  → **N-5(c) 완료(2026-10-16, STATUS.md 완료 기록(214)) — [대형 기획 14] N-1~N-5
  전체 완료.** `bash scripts/qa_shot.sh balance_sim` 1회 실행 후 두 방식으로
  측정: 기존 F-4b/F-4c 81조합 평균 기준 juggler 13.98% vs novice 21.67% =
  -7.69%p(목표 -15%p 이내 통과, N-5 변경 전 -6.27%p 대비 +1.4%p만 악화)로
  "극단적으로 낮지 않다"를 확인했다. 균형 성장 정책의 "캐릭터당 슬롯0 하나만"
  고정해서 재는 J-계열 지표로는 juggler -44.37%p로 목표를 크게 벗어났지만,
  이 지표는 juggler 슬롯0(눈속임)이 N-5(a) 설계상 이벤트 전용이라 전투 보너스가
  구조적으로 0인 탓(explosive도 같은 지표에서 -16.92%p로 이미 밴드 밖이라 이
  축 자체의 노이즈가 큼을 교차 확인)임을 `docs/BALANCE_TUNING_LOG.md` "N-5(c)"
  절에 측정값·판단 근거와 함께 한계로 기록했다(INBOX "이벤트 보상은 시뮬 반영이
  어려우면 한계를 문서에 명시" 조항 적용) — **전투 보조 스킬 추가 강화는
  불필요하다고 판단해 손대지 않음**. 캐릭터 선택 "고유 능력" 설명(32자 예산)이
  곡예사의 긴 concept 문구에 가려 D12가 전혀 안 보이던 실제 버그를 발견해
  `character_profiles.gd`의 concept 문구를 재배치해 고쳤고, DeckPanel/event.gd
  "위험을 감수하기" 버튼/스킬 도감(juggle_fortune/juggle_fortune_plus 11항목
  포함)이 이미 D12를 정상 표시 중임을 화면(`qa_out/n5c_*.png`)과 `dice_test.gd`
  신규 `_check_n5c_juggler_wrapup()` 3건으로 확인. `DESIGN.md` "시작 스킬
  선택"(13→15종, 곡예사 슬롯 테이블 갱신)/"캐릭터 스킬 부여 이벤트"(매혹사/
  곡예사 고유 스킬 4종 — 이전까지 DESIGN.md에 전혀 기술돼 있지 않던 문서 공백도
  함께 메움) 절을 갱신했다. 새 스킬 아이콘 발주 목록(눈속임/한탕/곡예 흥행/곡예
  흥행+ 4종, 기존 event_check 모티프/색 재사용이라 새 모티프 디자인은 불필요)은
  STATUS.md 완료 기록(214)에 표로 정리해 뒀다 — 감독이 "ProjectD Art"에 전달할
  차례. 전투 규칙/밸런스 수치는 건드리지 않았고 `resources/`·`docs/art/`는
  읽기만 했다.

  → **N-6 완료(2026-10-16, STATUS.md 완료 기록(215)) — [대형 기획 14](N-1~N-6)
  전체 완료.** `code/systems/event_challenge_pool.gd`에 `only_characters`(이벤트
  수준)/`special_choice`(선택지 수준, `requires_character`+`label`+`description`+
  `reward`) 데이터 필드와 공용 순수 함수(`pick_challenge()`/
  `special_choice_active_for()`/`reward_expected_value()` 등)를 추가했다 —
  이벤트별/캐릭터별 하드코딩 없이 CHALLENGES 데이터 표만으로 처리. **전용
  이벤트 4종**(`treasure_map`/해적, `circus_master`/곡예사, `duel_arena`/광전사,
  `ancient_oath`/수호자 — 독립된 CHALLENGES 항목, `EXCLUSIVE_EVENT_CHANCE`=0.25
  확률로 소유 캐릭터의 "위험을 감수하기" 풀에 섞임, 다른 캐릭터는 절대 못 만남)와
  **특별 선택지 4종**(기존 보물/도박/탐색/함정 해체 각각에 1개씩 — 매혹사/견습
  모험가/주술사/폭발병 전용)을 추가해 **8명 전원이 전용/특별 콘텐츠를 최소
  1개씩 보유**하게 됐다. 선택은 `event.gd`의 신규 `challenge_seed(run_seed,
  room_index)`로 시드한 `RandomNumberGenerator`를 `pick_challenge()`에 넘겨
  결정적으로 고른다(기존 `randi() % size`를 대체 — 테스트 전투/QA 시드에서도
  재현 가능). UI는 safe/risky 버튼 아래 세 번째 선택지 — 잠김(비소유)은 회색
  테두리+"🔒 ○○ 선택 가능 — <효과>"+흐린 설명(방향키 포커스는 가지만 `pressed`를
  연결하지 않아 Space를 눌러도 실행 안 됨), 활성(소유)은 금색 테두리+"○○ 전용 —
  <효과>"로 즉시(굴림 없이) 보상 획득, 전용 이벤트는 제목 옆에 "(○○ 전용)" 배지.
  각 특별 선택지의 reward는 그 challenge의 safe_reward와 같은 type으로 설계해
  `reward_expected_value()`로 "같은 계열의 일반 선택지보다 분명히 크다"를
  수치로 검증(실측 2~4배). `dice_test.gd` 신규
  `_check_n6_character_events_and_special_choices()` — 8명 커버리지/분량(≥4·
  ≥4)/`pick_challenge()` 시드 100개 분포(소유자 10~40회, 비소유자 항상 0회)/
  `challenge_seed()` 결정성/잠긴 버튼을 실제로 눌러도 상태 불변/활성 버튼을
  실제로 눌러 보상이 적용되는지(`_row_ui`)/보상 기대값 비교/전용 이벤트 제목
  배지까지 플래그가 아니라 실제 버튼 클릭 결과로 검증. `bash scripts/qa_shot.sh
  dice_test` 3회 실행 — N-6 신규 체크 전부 OK, 전체 "FAIL"은 아래에서 고친
  ART-1b 회귀와 무관한 기존 QA 뷰포트 1028px 잘림 1건뿐. 같은 이터레이션에서
  감독이 추가 지시한 깨진 기존 테스트도 고쳤다 — `_check_art1b_combat_face_art()`
  가 "berserker는 face_*가 없다"를 하드코딩으로 가정했는데 아트 스레드가 실제로
  berserker/guardian face_*를 입고해 FAIL로 돌아선 것을(완료 기록(214)에서 발견만
  하고 범위 밖이라 안 고쳤던 것), `CharacterArt.has_all_faces()`/`load_face()`에
  테스트 주입용 `base_dir` 매개변수(production 경로는 기존과 동일하게
  ResourceLoader 사용, 테스트만 user:// 임시 경로+FileAccess)를 추가하고
  `CharacterPortraitPlaceholder.art_base_dir`로 연결해, 특정 캐릭터의 실제
  입고 상태에 의존하지 않고 "5장 모두/일부만/없음" 세 경우를 검증하도록 고쳤다.
  셀프 피드백 1라운드로 `qa_out/n6_special_locked.png`/`n6_special_active.png`/
  `n6_exclusive_event.png`를 직접 읽어 잠금/활성이 테두리 색으로 뚜렷이
  구분되고 세 버튼이 겹침 없이 정렬됨을 확인 — "상" 수준 문제 없이 종료.
  `docs/DESIGN.md` "특수 이벤트" 절에 N-6 단락을 추가했다. 전투 규칙/밸런스
  수치는 건드리지 않았고 `resources/`·`docs/art/`는 읽기만 했다.

- [처리됨 - 2026-10-15] 2026-10-15 [미니 기획 N-2b] 캐릭터 선택 전신 이미지를 **실제로** 더 크게 (감독 확인, N-2 직후 스크린샷 기준). N-2가 전신 컬럼 컨테이너를 300×560으로 만들었지만 원화(1181×1332)가 폭 300에 맞춰져
  **실제로 그려지는 캐릭터 높이는 ~330px**뿐이고 컬럼 위아래가 비어 있다 — 테스트(컨테이너 높이 ≥560)가 이 점을 못 잡았다. 목표: **그려지는 전신 이미지의 실제 높이 ≥ 520px**(1280×720, 머리~발끝 잘림 없음).

  → **완료(2026-10-15, 209)**. `Image.get_used_rect()`로 8명 전부 실측(novice 1108×1308 ~ shieldbearer 1181×1314, 세로 투명 여백 12~14px뿐)해보니 bbox 크롭 제안은 효과가 거의 없어 폐기하고, 홀더 폭을
  300→480으로 넓히는 해법을 택했다(8명 중 가로가 가장 넓은 shieldbearer 기준 필요 최소 폭 ≈467.4). 그 폭은 좌측 카드 목록을 360→280으로 줄여 확보(`DetailPanelContainer` 840→920, `INFO_COLUMN_WIDTH`
  480→400, 비례해 wrap 폭/글자수 상한/슬롯 버튼 폭도 축소). 구현 중 능력치 칩 4개(한 줄 HBoxContainer)가 좁아진 예산을 넘어 스킬 도감 버튼까지 화면 밖으로 밀리는 회귀를 발견해 2×2 GridContainer로
  고쳤다 — 기존 N-2 테스트가 세로 높이만 쟀을 뿐 가로 폭 초과를 못 잡았던 구멍. `dice_test.gd` 신규 `_check_n2b_full_art_rendered_height()`(컨테이너가 아니라 STRETCH_KEEP_ASPECT_CENTERED로 실제
  렌더되는 텍스처 높이를 계산 — 8명 전부 541.4~542.2px로 ≥520 충족, 정보 컬럼 실제 폭이 예산 안인지, 스킬 도감 버튼이 뷰포트 안인지, 던전 시작 버튼과 전신 컬럼이 안 겹치는지)로 검증,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. 셀프 피드백 1라운드로 `qa_out/n2b_{novice,shieldbearer,juggler,pirate,all_unlocked}.png`를 직접 읽어 전신 원화가 머리~발끝까지 크게 보이고 겹침/잘림이
  없음을 확인 — "상" 수준 문제 없이 1라운드로 종료. 전투 규칙/밸런스는 건드리지 않음. docs/STATUS.md 완료 기록(209) 참고.

- [처리됨 - 2026-10-15] 2026-10-15 [미니 기획 M-6] 카드 프레임 스킨 적용 (아트 스레드가 입고한 `resources/ui/panel/card_{base,accent}.png`, 128×160, 9-slice 마진 24 — M-5(a)에서 등급 색 신호와 충돌해
  보류했던 것을 해결). 해법: 카드 프레임은 `card_base`(무채색)를 그대로 쓰고, `card_accent`(흰색+알파 장식 레이어)는 퍼스널 컬러가 아니라 그 카드의 등급 색(S/A/B/C, `ItemCardStyle`이 이미 쓰는
  등급 색 상수)으로 modulate. 대상: 보상 선택 카드·상점 카드·이벤트 보상 카드(`item_card_style.gd` `build_card()` 공용 경로).

  → **완료(2026-10-15, 206)**. `ui_kit.gd`에 `apply_card_skin(panel, tint, base_dir)`(character_id가 아니라 호출부가 넘기는 tint Color를 직접 쓰는 패턴)를 신규 추가하고, `item_card_style.gd`의
  `build_card()`가 등급색/HIGHLIGHT_BORDER/CARD_BORDER_UNAFFORDABLE 중 상황에 맞는 색을 넘겨 쓰도록 바꿨다 — 파일이 없으면 기존 StyleBoxFlat 절차적 테두리로 폴백, 호출부(combat_test/shop/event)는
  수정 불필요. 골드 부족 카드는 테두리색은 유지한 채 전체를 신규 상수 `CARD_SKIN_UNAFFORDABLE_MODULATE`(회색 0.55)로 눌러 칠한다. 기존 하이라이트 테스트는 존재하지 않는 `base_dir`를 명시적으로
  넘겨 "스킨 없음 폴백 계약"을 계속 검증하도록 갱신했고, `dice_test.gd`에 신규 `_check_m6_card_frame_skin()`(없음→있음→없음 패턴, 등급별 합성 픽셀이 실제로 다름/highlight·unaffordable 틴트/
  production 자산 텍스처 정체성 6단계)을 추가해 전체 PASS. 셀프 피드백 1라운드로 `qa_out/m6_before_{reward,shop,event_item,event_skill,event_upgrade}.png` 5장을 직접 읽어 등급별 보석/체인
  장식이 실제로 해당 색으로 물들고 중앙(무채색)은 그대로라 등급 신호가 유지됨을 확인 — "하" 수준 문제도 없어 추가 라운드 없이 종료. 던전 맵 방 카드(MapStrip)는 원문이 "구현 판단"으로 남긴 대로
  등급 기반이 아니고 `build_card()`를 안 쓰는 별개 코드 경로라 이번 범위에서는 손대지 않았다. 전투 규칙/밸런스는 건드리지 않음. docs/STATUS.md 완료 기록(206) 참고.

- [처리됨 - 2026-10-15] 2026-10-14 [대형 기획 13] 던전 선택 ~ 전투 화면 UI 품질 개선 — **셀프 피드백 루프 방식** (M-1 → M-4, 전체 완료).
  사용자 평가: "선택창(캐릭터 선택)까진 좋은데, 던전 선택부터 전투까지의 UI가 구리다." 기준 화면은 캐릭터 선택
  화면(K-2/K-3: 구역 나뉜 패널, 테두리, 제목 라벨, 퍼스널 컬러, 정돈된 정보 위계)이다 — **나머지 화면을 그 수준으로 끌어올린다.**
  사람이 설계해둔 항목이니 "사람 설계 결정 필요"로 보류하지 말 것. **한 이터레이션에 한 조각만(M-1, M-2 ...).**
  전투 규칙/밸런스/키보드 조작(FocusNav)/기존 QA 훅·회귀 테스트는 유지(바꾸면 테스트를 함께 갱신하되 동작 의미는 보존).

  → **M-1 완료(2026-10-14, 198)** — 던전 맵 화면(`dungeon_map`)에 라운드/진행도(점)/골드 HUD 바, 테두리
  범례 띠, 주/보조 버튼 위계(`code/systems/ui_kit.gd`의 `UIKit`, M-2~M-4가 재사용할 공용 헬퍼)를 적용하고
  개발용 "(테스트 허브)" 문구를 제거했다. 5개 화면이 공유하는 `DeckPanel`도 구역 패널화 + 빈 공간을 메울
  신규 정보(이벤트 주사위/인벤토리) + ScrollContainer로 함께 개선됐다. 과정에서 `FocusNav.focus_style()`의
  불투명 배경이 커스텀 버튼색을 덮어버리는 전 화면 공통 버그를 발견해 수정. 셀프 피드백 2라운드, `dice_test`
  전체 PASS, `qa_out/m1_*.png` 6개 상태 육안 확인까지 완료. 상세는 `docs/UI_REVIEW.md` "M-1" 절 /
  `docs/STATUS.md` 완료 기록(198) 참고.

  → **M-2 완료(2026-10-14, 199)** — 전투 화면(`combat_test`)의 개발용 제목/상시 노출 디버그 줄을 걷어내고
  (디버그 줄은 `OS.is_debug_build()`일 때만 구석에 남김), 상단에 "좌=플레이어/중앙=턴·라운드/우=몬스터"
  3구역 HUD(M-1의 `UIKit` 재사용, HP 바 두껍게+숫자 겹침, 몬스터 계열 아이콘+일반/정예/보스 텍스트 배지+
  성격·스킬 요약 "특성" 줄)를 적용했다. 캐릭터/몬스터 포트레이트를 안쪽으로 당기고 키워 보스 몬스터도
  더는 화면 밖으로 안 나가고, 평문 로그는 "전투 기록" 구역 패널(+상태 요약 줄)이 됐다. `dice_test` 신규
  검증(`_check_m2_combat_hud`, 실제 `combat_test.tscn` instantiate 포함) 전체 PASS, `qa_out/m2_before_*.png`
  7개 상태 육안 확인까지 1라운드 만에 완료. 상세는 `docs/UI_REVIEW.md` "M-2" 절 / `docs/STATUS.md`
  완료 기록(199) 참고. **다음은 M-3(전투 화면 상태별 연출/결과/보상 UI)** — M-2에서 발견한 "승리 보상
  오버레이가 새 플레이어 HUD 패널 하단과 살짝 겹침"부터 Before 비평에 포함할 것.

  → **M-3 완료(2026-10-15, 200)** — 아래 "감독 추가 비평" 3가지를 먼저 반영했다: ① 디버그 줄 노출 조건을
  `OS.is_debug_build()`(에디터 실행이면 항상 true)에서 명시적 `GAME_QA_DEBUG_UI=1` 환경변수로 바꿔 일반
  플레이에선 항상 숨도록 ② 다이스 뷰포트(`DiceViewportContainer`)를 세로 316->340으로 키우고 `SubViewport`
  해상도를 컨테이너와 정확히 맞춰 있던 세로 스트레치 왜곡(25% 눌림)을 없앴으며 `Camera3D`도 18% 당겨
  체감 크기를 더 키움(물리 바닥/벽은 그대로) ③ 결과 칩을 화면 양 끝에서 "공격"/"방어" 라벨과 함께 화면
  중앙(x=640) 한 줄로 정렬. 승리 보상 오버레이가 HUD 패널과 겹치던 것은 직전 이터레이션이 이미
  `REWARD_FRAME_TOP=184`로 고쳐뒀고, 이번엔 다이스 스테이지 확대로 밀린 버튼 행/"전투 기록" 패널/보상
  프레임 좌표를 연쇄로 재조정해 여전히 안 겹침을 재확인. `dice_test` 신규 검증(`_check_m3_combat_dice_stage`,
  물리 없이 순수 UI 함수 직접 호출 + 렌더 노드 위치 검증) 전체 PASS, `qa_out/m3_*.png` 9개(Before 3 +
  After 4 + 보상/패배 2) 육안 확인까지 1라운드 만에 완료. 상세는 `docs/UI_REVIEW.md` "M-3" 절 / `docs/
  STATUS.md` 완료 기록(200) 참고. **다음은 M-4(이벤트/상점/스토리 이벤트 화면 통일)**.

  **셀프 피드백 절차 (각 조각에서 반드시 이 순서로, 한 이터레이션 안에서 2~3라운드 반복):**
  1. **Before 캡처**: 대상 화면을 `bash scripts/qa_shot.sh`로 여러 상태(아래 조각별 목록)에서 찍고 **이미지를 직접 읽어서 본다.**
  2. **비평 작성**: `docs/UI_REVIEW.md`(없으면 새로 만든다)에 화면별로 "보이는 문제"를 구체적으로 적는다. 체크 항목:
     정보 위계(가장 중요한 정보가 가장 눈에 띄나) / 정렬·여백·간격 일관성 / 빈 공간 낭비 또는 과밀 / 글자 크기·대비 /
     개발용 문구(파일명, "[QA]", "테스트", 영문 노드명) 노출 / 버튼 스타일 통일성과 눌릴 것 같은 느낌 / 캐릭터 선택 화면과의
     시각적 통일(패널 테두리·제목 라벨·퍼스널 컬러) / 화면 밖으로 잘림. 문제마다 심각도(상/중/하)를 붙인다.
  3. **수정**: 심각도 상 → 중 순으로 고친다. 공용 스타일은 화면마다 복붙하지 말고 **공용 컴포넌트/헬퍼**(예: 섹션 패널,
     상단 HUD 바, 버튼 스타일, HP 바)로 만들어 K-3 `CharacterTheme`와 연결한다.
  4. **After 캡처 + 재비평**: 같은 상태를 다시 찍어 이미지를 읽고, 고친 것/남은 것/새로 생긴 문제를 `UI_REVIEW.md`에
     "라운드 n" 로 이어 적는다. 상/중 문제가 남아 있으면 3으로 돌아간다. 남은 문제가 전부 "하" 수준이면 종료.
  5. UI_REVIEW.md에 조각 끝에 **Before/After 요약**(무엇이 어떻게 바뀌었나, 남은 하 수준 문제)을 남긴다.
  테스트는 "노드가 있는가"가 아니라 렌더 결과(디버그 문구가 화면 텍스트에 없는지, 노드 rect가 뷰포트 안인지, 텍스트가 비어있지
  않은지, 대비)를 검증. 스크린샷은 반드시 `qa_out/` 아래에만 저장.

  **내가(감독) 본 현재 상태의 문제 (1라운드 비평의 출발점으로 쓸 것, 더 찾아도 됨):**
  - 던전 맵(`dungeon_map`): 제목에 개발용 문구 "(테스트 허브)"가 노출됨 / "라운드 1/3 · 클리어한 방: 0 / 5", "보유 골드"가
    같은 크기의 평평한 글줄이라 위계가 없음 / 방 카드 스트립은 아래쪽 절반이 비어 있고 항목(전투/상점/이벤트) 표시가 작고
    빽빽함 / 입장 버튼 3개("전투 방 입장", "특수 이벤트 입장", "커스터마이징")가 밋밋한 회색 직사각형, 어느 것이 주 행동인지
    불분명 / 우측 캐릭터 패널은 빈 공간이 대부분이고 주머니 표시가 작음 / 범례(골드·눈금·다이스·미정·정예)가 떠 있는 느낌.
  - 전투(`combat_test`): 제목이 "combat_test.tscn — 플레이어 vs 테스트 몬스터"로 노출됨 / 몬스터 정보에 "[QA] 공격 2D4 · 방어 1D4"
    디버그 줄 노출 / HP 바가 얇고 단조로워 위협/잔량 전달이 약함 / 플레이어·몬스터 그림이 화면 가장자리에 붙어 잘리고 크기가
    작음 / 다이스 구역은 작고 화면 아래쪽 절반이 비어 있음 / 턴 표시("내 공격턴")가 단순 글자 / 몬스터 성격·기믹 설명이 작은
    노란 글줄 / 몬스터 계열 아이콘·정예/보스 구분이 눈에 덜 띔.

  **M-1. 던전 맵 화면 (`dungeon_map`)** — 캡처 상태: 1번 방(처음), 중간 방(2~3번 방 클리어 후), 정예 방 선택 가능한 방, 마지막 방,
  라운드 2 이상, 골드/스킬 보유 많은 상태, 캐릭터 3명(밝은 색/어두운 색/중간).
  - 상단: 개발용 문구 제거, 라운드/진행도/골드/HP를 한 줄 HUD 바(아이콘 + 큰 숫자 + 짧은 라벨)로 정리. 진행도는 진행 바나 칸.
  - 방 스트립: 카드 높이를 내용에 맞춰 조절, 현재 방 강조·완료 방 어둡게·정예/보스 방은 눈에 띄는 배지, 선택지 종류별 색/아이콘 통일.
    "다음에 무엇이 나오나"가 한눈에 읽히게.
  - 행동 버튼: 주 행동(전투 입장)은 크고 강조, 보조 행동(특수 이벤트/커스터마이징)은 작게. 버튼에 아이콘+설명 한 줄, 퍼스널 컬러
    accent 적용, 포커스/호버 상태 명확.
  - 우측 패널: 섹션 패널화(캐릭터 얼굴+이름, 보유 스킬 아이콘 줄, 주머니는 면 칩) 하고 빈 공간이 없게 배치. 스킬 도감/덱 진입 버튼 통일.
  - 개발용 문구(허브/테스트)는 `RunState.test_battle`일 때만 "테스트 전투" 표기로 보여도 됨.

  **M-2. 전투 화면 기본 레이아웃/HUD (`combat_test`)** — 캡처 상태: 전투 시작 직후, 내 공격턴 주사위 굴린 뒤, 몬스터 턴, 정예 방,
  보스 전투(2페이즈 포함), 계열 4종 몬스터, 캐릭터 3명.
  - 개발용 제목/문구 제거("combat_test.tscn", "[QA] ..." 등은 QA/디버그 플래그가 켜졌을 때만 표시).
  - 상단 HUD 재설계: 좌=플레이어(얼굴/이름/HP 바 두껍게+숫자), 우=몬스터(계열 아이콘+이름+티어 배지+HP 바), 중앙=턴/라운드 표시를
    눈에 띄는 배지로. HP 바는 잔량에 따라 색 변화(녹→주황→빨강)하고 숫자를 바 위에 겹쳐 표시.
  - 캐릭터/몬스터 그림은 화면 밖으로 잘리지 않게 안쪽으로 배치하고 크기를 키운다(원화 있으면 `CharacterArt` 사용, 없으면 placeholder).
  - 화면 구성 균형: 다이스 구역 중심, 아래쪽 절반의 빈 공간 활용(행동 로그/스킬 상태 요약/현재 효과 표시를 구역 패널로).
  - 몬스터 성격·기믹 설명은 작은 노란 글줄 대신 패널 안 구역("특성" 라벨 + 아이콘 칩)으로. 전투 중 가독성이 핵심이므로 퍼스널 컬러는
    테두리/배지에만 쓰고 다이스 영역 대비를 해치지 말 것.

  **M-3. 전투 화면 상태별 연출/결과/보상 UI** — 전투 승리 보상 선택(카드), 패배/종료 화면, 커스터마이즈 패널(눈금 교환), 덱 보기, 스킬
  도감 오버레이가 전투 위에 열린 상태, 다이스 굴림 중 안내 문구, 턴 전환 알림. 각 상태를 M-2의 HUD/구역/버튼 스타일과 통일하고
  가독성·정렬·잘림을 같은 셀프 피드백 절차로 고친다.

  **M-4. 이벤트/상점/스토리 이벤트 화면 통일** — event, shop, story_event를 던전 맵/전투와 같은 HUD·구역 패널·버튼 스타일로 맞춘다
  (같은 절차). 선택지 카드의 정보량/정렬, 가격·효과 표시 위계, 개발용 문구 제거. M-1~M-3에서 만든 공용 컴포넌트를 재사용하고 새로
  복붙하지 말 것. 마지막에 DESIGN.md UI 절에 "공용 UI 컴포넌트 목록과 사용처"를 정리하고 UI_REVIEW.md에 전체 Before/After 요약.

  **[감독 추가 비평 2026-10-14, M-2 직후 — M-3에서 가장 먼저 반영할 것] (M-3에서 반영 완료, 위 참고)**
  - **`[QA] 공격 2D4 · 방어 1D4` 노란 디버그 글줄이 여전히 화면 오른쪽에 보인다.** 원인: M-2가 `OS.is_debug_build()`로 가렸는데
    사용자는 에디터/디버그 바이너리로 실행하므로 항상 true다. → **디버그 문구 노출 조건을 `OS.is_debug_build()`가 아니라
    "명시적 QA 플래그"(예: 환경변수 `GAME_QA_DEBUG_UI=1` 또는 `RunState`/전용 const)로 바꿔라.** 일반 플레이(에디터 실행 포함)에선 개발용
    문구가 절대 보이면 안 된다. 전 화면에서 `[QA]`, `combat_test`, `테스트 허브`, 노드명 등 개발용 문구를 grep으로 찾아 같은 기준으로 정리하고,
    렌더된 텍스트에 이런 문구가 없는지 검증하는 테스트를 추가(QA 플래그 꺼진 상태).
  - 전투 화면의 **3D 다이스 구역이 작고**(화면 중앙 소형 발판), 주사위 결과 칩이 가운데/아래에 흩어져 있다 → 다이스 스테이지를 키우고
    굴림 결과 칩은 한곳(스테이지 아래 한 줄, 공격/방어 라벨 포함)으로 모아 위계를 만든다.
  - 모든 패널이 "얇은 테두리 사각형 + 어두운 단색"이라 질감이 없다. 코드로 가능한 범위(내부 그라데이션, 상단 하이라이트 라인,
    미세한 그림자, 코너 장식 없는 라운드 값 통일, 제목 줄 구분선)는 M-3/M-4에서 `UIKit`에 반영하되, **본격적인 질감/장식은 아트 스레드
    납품(M-5)으로 해결**한다.

  **M-5. UIKit 이미지 스킨 지원 (아트 스레드 `resources/ui/` 납품 대비)** — 사용자가 "패널 등 디자인이 너무 구리다, 필요한 건 art에 요청하라"고
  지시해서 ProjectD Art 스레드에 UI 키트를 발주했고(커밋 d27b2c2, `docs/art/ART_RESOURCES.md` 2-6 목록·3-6 규격), 납품 전이라도
  코드 구조를 먼저 만들어 둔다. **M-4 이후에 진행.**
  - 파일 규칙(아트 스레드 확정): `resources/ui/<종류>/<이름>.png`, 크기·9-slice 마진은 `docs/art/ART_RESOURCES.md` 3-6 표를 읽어 그대로 사용
    (`resources/`, `docs/art/`는 읽기만 하고 절대 수정/추가하지 말 것). **2026-10-15 U1 패널 4종 입고 완료(`resources/ui/panel/`) — 마진이 아래 요약
    값에서 바뀜: hud는 좌우 34/상하 20, overlay는 44 (표 3-6/2-6의 값이 최종).** accent는 흰색+알파 레이어(안쪽 트림 선·모서리 보석·주사위 눈)로 퍼스널
    컬러 modulate 후 base 위에 같은 9-slice로 겹침. **2026-10-15 현재 U1~U6 입고 완료(배경 U7만 미납품).** 최종 파일명/마진은 아트 스레드가
    확정한 `docs/art/ART_RESOURCES.md` 2-6/3-6 표를 읽어 사용 — 요약(변경점 포함): 버튼 `button/{primary,secondary}_{normal,hover,pressed,focus}_{base,accent}.png`
    + `_disabled_base.png`(accent 없음), 128×48, 마진 좌우 28/상하 16. **primary는 면 전체가 accent(퍼스널 컬러로 칠해짐)라 밝은 색(곡예사 노랑 등)에서 흰
    글자가 안 보일 수 있음 → 버튼 글자색을 accent 휘도에 맞춰(어두운/밝은) 고르는 대비 처리 필수(대비 4.5:1 테스트로 8명 전부 검증).** secondary는 면이 어두운
    차콜, accent는 트림/보석만. focus 상태는 바깥 밝은 링. HP 바 `bar/hp_frame_{base,accent}.png`(256×28, 마진 좌우 32/상하 10) + `hp_fill.png`(64×8, 흰~회색
    그라데이션, 좌우 2 — 코드가 녹→주황→빨강 착색), **채움 위치는 프레임 안쪽 좌22/상11/우22/하10px**. 배지 `badge/turn`(192×40, 좌우44/상하12)/`round`(96×40, 좌우40/
    상하12) base+accent, `codex_base`(96×28, 좌우18/상하8, 밝은 회색 → 상태색 modulate), `tier_{normal,elite,boss}`(64×64 풀컬러, 늘리지 않음). 장식 `deco/chip`
    (64×32, 좌우12/상하10), `divider_{base,accent}`(512×16, 가로 3분할 좌240/중32 고정/우240), `title_ornament_{left,right}_{base,accent}`(48×24). 아이콘
    `icon/{gold,pip,dice,hp,defense,attack,crown,skull,lock}.png` 64×64 흰색+알파 실루엣(코드가 착색). 순서: **패널/버튼/HP바부터 (a)로 적용, 배지/장식/아이콘은 (b)** 로
    나눠 한 이터레이션에 한 칸씩. 요약: 패널 section(128², 마진24)/hud(256×64, 20)/card(128×160, 24)/
    overlay(256², 32), 버튼 primary·secondary 각 normal/hover/pressed/disabled/focus(128×48, 마진16), bar/hp_frame(256×28, 마진12)+hp_fill,
    badge/turn·tier_{normal,elite,boss}·round·codex_base, deco/chip·divider(가로 3분할 고정 중앙)·title_ornament, icon/{gold,pip,dice,hp,defense,attack,crown,skull,lock},
    배경 `resources/backgrounds/{dungeon_map,event,shop,combat}.png`.
  - 규칙: `<이름>_base.png`(무채색)와 `<이름>_accent.png`(흰색+알파)는 같은 크기의 쌍 — **base는 그대로, accent는 `CharacterTheme` 팔레트 색으로 modulate**
    해서 겹쳐 그린다(`StyleBoxTexture` 2장 또는 TextureRect 겹침, 구현은 판단). 버튼 상태 5종은 **파일이 일부만 있어도 상태별로 폴백**(없는 상태는 절차적 스타일).
  - **파일이 하나도 없어도 지금과 똑같이 동작해야 한다(폴백 = 현재의 절차적 `UIKit` 스타일)**. `ResourceLoader.exists`/`FileAccess.file_exists`로
    확인, 없어도 에러·경고 없음. 아이콘 33종 스킬 아이콘의 `resources/skills/` override 구조(K-4c, `SkillIcon.load_external_art`)와 같은 패턴 + 밉맵
    (`generate_mipmaps` + LINEAR_WITH_MIPMAPS, 축소 시 계단 방지).
  - 적용 범위: `UIKit`의 구역 패널/HUD 띠/카드/오버레이/버튼/HP 바/배지/칩/구분선/제목 장식 팩토리 전부가 스킨을 우선 사용. 화면별 호출부 수정 최소화
    (팩토리 내부에서 처리). 배경은 `CharacterTheme.apply_background`가 `resources/backgrounds/<씬>.png`가 있으면 그것을 깔고 그 위에 퍼스널 컬러 비네트.
  - 테스트: 임시 `user://` 경로(또는 주입 가능한 base_dir)에 실제 PNG를 만들어 "없음→있음→없음"에서 팩토리가 돌려주는 StyleBox 종류/텍스처가 실제로
    바뀌는지, 버튼 5상태 중 일부만 있을 때 나머지는 폴백인지, accent의 modulate가 캐릭터를 바꾸면 달라지는지 검증. 납품된 파일이 있으면 qa_shot으로 눈으로 확인.

  → **M-5(a) 완료(2026-10-15, 202)** — 패널(section/hud/overlay 3종, "card"는 등급색 테두리와의 의미 충돌로 보류 —
  아래 참고)/버튼(primary/secondary)/HP 바를 `UIKit`에 이미지 스킨으로 연결했다. 패널/HP 프레임은 base+accent를
  캐릭터 accent색으로 틴트해 블렌딩한 뒤 하나의 텍스처로 구워(StyleBoxTexture/NinePatchRect) `body.get_parent()
  == panel` 등 기존 가정을 그대로 유지했고, 버튼은 상태(normal/hover/pressed/disabled)마다 따로 구워 **상태별
  폴백**(일부 상태 파일만 있어도 그 상태만 스킨, 나머지는 기존 절차적 StyleBoxFlat)을 보장한다. "focus"(5번째
  상태)는 `FocusNav.focus_style()`가 전담하는 별도 테마 슬롯(버튼 아닌 Control에도 범용으로 쓰여 kind별로 못
  묶음)이라 이번 범위 밖 — 의도적 보류. 글자색 대비는 기존 `contrasting_text_color()`를 그대로 재사용해 계속
  보장됨. 파일이 하나도 없으면 전과 동일하게 동작(전체 회귀 PASS로 확인). 실제 연결 전 `dice_test` M-3가
  "실제 자산의 버튼 패딩이 커져 전투 기록 패널과 12px 겹침"을 잡아내 발견 — 버튼 StyleBoxTexture의
  `content_margin`(레이아웃 여백)을 `texture_margin`(9-slice 비늘림 구간, 기본은 둘이 같음) 기본값에 맡기지 않고
  상하만 4px로 따로 줘서 기존 고정 좌표 레이아웃(M-3의 526~566 버튼 행 등)과 호환되게 했다 — "card"는 보류:
  `ItemCardStyle.build_card()`의 테두리색이 지금 등급(S/A/B/C) 신호로 쓰이고 있어, 캐릭터 퍼스널 컬러 accent로
  바꾸면 그 신호가 사라진다(설계 충돌) — 사람 결정 필요해 M-5(a) 범위에서 제외하고 그대로 둠. 오버레이 패널
  3종(CustomizePanel/AchievementPanel/SkillCodexPanel)은 `CharacterTheme.apply()` 직접 호출 지점을
  `UIKit.apply_panel_skin()` 우선 + 실패 시 폴백으로 1줄씩 바꿔 자동으로 스킨을 받는다. `dice_test`의
  신규 `_check_m5a_uikit_image_skin`(9단계: 패널 없음/base만/base+accent 캐릭터별 합성 픽셀 검증/삭제 후
  재폴백/hud 마진/버튼 상태별 폴백/시크릿 tint/HP 바 skinned·fallback/실제 production 자산 end-to-end)과,
  실제 production 자산이 입고돼 있어 이제 StyleBoxTexture가 되는 기존 테스트 5곳(L-3 오버레이 테두리, M-1/M-2
  버튼 위계)도 `_m5_style_fingerprint()` 헬퍼로 StyleBoxFlat/Texture 양쪽을 다 받게 고쳐 전체 PASS.
  `qa_out/m5a_*.png`(dungeon_map/combat_test 평시·승리/customize 오버레이/shop/event/character_select 6장)
  육안 확인 — 패널/버튼/HP 바 전부 모서리 보석 장식이 보이는 입체적인 스킨으로 바뀌었고 레이아웃 겹침/잘림
  없음. 상세는 `docs/STATUS.md` 완료 기록(202) 참고. **다음은 M-5(b)(배지/장식/아이콘)** — 순서는 INBOX
  M-4가 먼저 끝난 뒤가 원칙이었으나 이번엔 M-5(a)가 먼저 지시돼 순서를 바꿔 진행함(사용자 지시 우선).

  → **M-5(b) 완료(2026-10-15, 203)** — 배지(턴/라운드/몬스터 티어/도감 상태)/장식(칩 배경/구분선/제목 좌우 장식)/
  기능 아이콘 9종(gold/pip/dice/hp/defense/attack/crown/skull/lock)과 배경 사진(`resources/backgrounds/
  {dungeon_map,event,shop,combat}.png`, story_event는 event 공유)을 `UIKit`/`CharacterTheme`에 M-5(a)와 같은
  "base+accent 틴트 후 굽기, 없으면 절차적 폴백" 원칙으로 연결했다(직전 이터레이션이 한도로 중단돼 구현 자체는
  이미 작업 트리에 거의 다 돼 있었고, 이번 이터레이션은 그 상태를 감사해 테스트 버그 2개만 고침). 상세는
  `docs/STATUS.md` 완료 기록(203) 참고. **M-5(a)/M-5(b) 둘 다 완료됐지만 [대형 기획 13] 자체는 아직 미완료 —
  M-4(이벤트/상점/스토리 이벤트 화면 통일)가 유일하게 남은 조각이며, M-4가 끝나야 [대형 기획 13]을 "처리됨"으로
  옮길 수 있다.**

  → **M-4 완료(2026-10-15, 205) — [대형 기획 13] 전체 완료.** event/shop/story_event 세 화면을 dungeon_map/
  combat_test와 같은 HUD·구역 패널·버튼 스타일로 통일했다. dungeon_map의 "HUD 칩" 패턴을 그대로 재사용해 shop의
  평문 "보유 골드" 라벨을 숨기고 아이콘+큰 숫자+캡션 칩으로 바꿨다(`UIKit.make_bar`/`make_stat_chip` 재사용, 새로
  안 만듦). 세 화면의 모든 버튼(방 선택지에 대응하는 대등 선택지/카드 안 동적 구매·적용·획득 버튼/커스터마이징·
  스킬 도감 포함)이 `UIKit.style_primary_button`/`style_secondary_button`로 통일됐다 — Before는 전부 테두리 없는
  기본 Godot 버튼(포커스 시 핑크 테두리만 보임)이었던 것이, 던전 맵·전투 화면과 같은 코너 장식 있는 입체 버튼으로
  바뀌었다. 각 화면의 "유일한 진행 행동"(상점 "던전으로 돌아가기"/이벤트·스토리의 "계속")은 주 행동(primary)으로,
  그 외 선택지는 보조(secondary)로 위계를 나눴고, event의 안전/위험 선택지는 서로 다른 tint(초록/주황-빨강)로
  의미를 구분했다(dungeon_map 정예 전투의 빨간 tint와 같은 패턴). 신규 `UIKit.make_backdrop()`(제목/바디
  스캐폴딩이 없는 순수 배경 프레임 — `make_section()`에서 공용 로직만 뽑음)으로 event/story_event의 서사 텍스트
  (PromptLabel/Description) 뒤에 구역 패널 느낌의 배경을 깔았다 — 기존 Label 노드는 reparent하지 않고
  `move_child()`로 그 앞(화면엔 뒤)에 끼워 넣어 기존 @onready 참조/테스트 호환성을 그대로 유지했다. 아이템 카드
  (`ItemCardStyle`)의 등급색 테두리 신호는 손대지 않고 유지(M-5(a) 결정 그대로). `dice_test.gd`에 신규
  `_check_m4_event_shop_story_ui`(shop HUD 칩 실제 갱신/버튼 override 여부/안전·위험 tint 구분/카드 안 동적 버튼
  스타일/서사 텍스트 배경 프레임 존재까지 14개 항목)를 추가해 전체 PASS(과정에서 테스트 코드 자체의 버그 2개
  발견·수정 — 외부 스크립트에서 `Array[Dictionary]` 타입 매개변수에 배열 리터럴을 직접 넘기면 자동 변환되지 않는
  GDScript 타입 캐스팅 함정, 로그 문구의 불리언 출력 반전 — 둘 다 테스트 코드 안의 버그였고 게임 로직과는 무관).
  `qa_out/m4_after_shop.png`/`m4_after_event.png`/`m4_after_story.png`(+ event 안전 아이템/실패/스킬 제안, shop
  일부 구매 가능, story 선택 후 상태 등 추가 6장) 육안 확인 — 버튼이 전부 "눌릴 것 같은" 입체 스타일로 바뀌고
  서사 텍스트에 배경 프레임이 생겨 던전 맵/전투와 시각적으로 통일됨, 레이아웃 겹침/잘림 없음. 전투 규칙/밸런스는
  건드리지 않음. `docs/DESIGN.md` "UI" 절에 공용 UI 컴포넌트 목록과 사용처를 정리하고, `docs/UI_REVIEW.md`에
  M-4 Before/After 요약과 [대형 기획 13] 전체 Before/After 요약을 추가했다. 상세는 `docs/STATUS.md` 완료
  기록(205) 참고. **[대형 기획 13](M-1~M-5, ART-2 포함) 전체 완료 — "처리됨"으로 이동.**


- [처리됨 - 2026-10-15] 2026-10-15 [미니 기획 ART-2] 전투 화면 표정 컷 하단 잘림 처리 (아트 스레드 "ProjectD Art"에서 전달)
  - 현상: ART-1b 적용 후 `qa_out/art1b_novice_after_exchange.png`에서 상반신 표정 컷(240×240)의 아래 끝이 화면 중간(y≈448)에서
    일직선으로 뚝 잘려 떠 보이고, 왼쪽도 화면 끝(x=0)에 붙어 잘렸었다. 원화 face_*.png는 가슴께에서 끊긴 상반신 구도라 원본 자체가
    아래가 잘려 있음(아트 쪽 문제가 아니라 배치 문제) — 개선 방향 중 ①(아래 20~25% 그라데이션 마스크, "가장 간단"으로 제시된 쪽)을 택함.
  - 구현: `code/shaders/face_art_fade.gdshader`(신규, `shader_type canvas_item`) — `fade_start=0.76` 기준 `smoothstep(fade_start,
    1.0, UV.y)`로 텍스처 하단 ~24% 구간의 알파를 선형으로 0까지 줄인다. `character_portrait_placeholder.gd`의 `_ensure_face_rect()`가
    `_face_rect`에 이 셰이더를 `ShaderMaterial`로 입혀 아래쪽이 배경에 자연스럽게 녹아들게 했다. 왼쪽 잘림은 `FACE_ART_LEFT_SHIFT`(=40.0,
    로컬 기준) 상수를 신설해 `_face_rect.position`을 오른쪽으로 밀었다 — combat_test.tscn의 `PlayerPortrait` 위치(110,300)에
    `PORTRAIT_SCALE_NORMAL`(1.1)이 곱해지면 기존 중앙 정렬 오프셋(-120)이 화면 밖(음수 x)으로 나가던 것을, 보정 후 글로벌 왼쪽 끝이
    x=22(요구치 16px 이상)가 되도록 고정값으로 맞췄다. `set_character()`를 부르는 곳이 `combat_test.gd` 한 곳뿐이라(캐릭터 선택/
    덱 패널/테스트 전투 설정은 플레이스홀더만 쓰고 원화 모드로 전환하지 않음) 이 화면 전용 보정으로 다른 화면에 영향 없음. 프레임(②,
    UI 키트 패널) 방식은 몬스터 쪽 원화(ART-1c)가 아직 입고 전이라 좌우 대칭을 맞출 대상이 없어 채택하지 않음 — 몬스터 원화가 들어오면
    그때 프레임 방식 재검토 가능.
  - 검증: `dice_test.gd`에 신규 `_check_art2_face_crop_fix()` 추가 — "속성 존재" 대신 ① production `combat_test.tscn` 인스턴스에서
    표정 컷의 실제 글로벌 왼쪽 끝 좌표(≥16 기대, 실측 22.0) ② 셰이더가 실제로 `FACE_ART_FADE_SHADER`로 적용됐는지 ③ 그 셰이더를
    독립 SubViewport에 실제로 렌더해 중간 높이 알파(실측 0.992, 불투명)와 바닥 근처 알파(실측 0.000, 완전 투명)를 비교해 "일직선 절단이
    아니라 투명하게 사라짐"을 렌더 결과로 확인했다. `bash scripts/qa_shot.sh dice_test` 전체 PASS. `qa_out/art2_happy_check.png`
    (승리/happy 표정)·`qa_out/art2_lose_check.png`(패배/angry 표정) 육안 확인 — 둘 다 아래 끝이 부드럽게 사라지고 왼쪽에 여백이
    생겨 더는 "화면 끝에 붙어 잘린" 모습이 아님. 상세는 `docs/STATUS.md` 완료 기록(204) 참고.

- [처리됨 - 2026-10-14] 2026-10-14 [대형 기획 12] 캐릭터 선택/스킬 도감/전역 퍼스널 컬러 (L-1 → L-3). 사용자 플레이 피드백 3건.
  사람이 설계해둔 항목이니 "사람 설계 결정 필요"로 보류하지 말 것. **한 이터레이션에 한 조각(또는 (a)(b)(c) 한 칸)만.**
  순서는 L-1 → L-2(a→b→c) → L-3. 전투 규칙/밸런스 수치는 건드리지 말 것. 테스트는 상태 플래그가 아니라 실제
  동작 결과(클릭/키 입력 후 선택 상태, 저장 파일 내용, 렌더된 노드 상태)를 검증. 화면은 qa_shot으로 눈으로 확인.

  → **L-1 완료(2026-10-14, 193)** — 카드마다 있던 "선택" 버튼을 없애고 카드 패널
  (`CharacterCardPanel`) 전체를 클릭/스페이스 선택 영역으로 바꿨다. 상세는
  `docs/STATUS.md` 완료 기록(193) 참고.

  → **L-2(a) 완료(2026-10-14, 194)** — `SkillPool.codex_entries(character_id)`
  (순수 함수, 시작→전용→공용→강화 순, 8명 전부 9개씩)와 신규 Autoload
  `SkillCodex`(`code/systems/skill_codex.gd`, `user://skill_codex.json` 영구
  저장)로 캐릭터별 발견 기록을 저장한다. 기록 훅은 `event.gd`의
  `_show_skill_offer()`(스킬 후보 표시 시점)와 `character_select.gd`의 슬롯
  렌더링(해금 슬롯)/잠금 미리보기 클릭 세 지점에 직접 배선 — `SkillPool.grant()`/
  `RunState.reset_run()` 안에 넣지 않은 이유(테스트 전투 설정 화면의 호출 순서
  문제)는 `skill_codex.gd` 상단 주석 참고. 테스트 전투 중에는 기록되지 않음을
  확인(가드 테스트 포함). 상세는 `docs/STATUS.md` 완료 기록(194) 참고.

  → **L-2(b) 완료(2026-10-14, 195)** — 신규 `code/scenes/skill_codex_panel.gd`
  (`SkillCodexPanel`)가 `open(character_id, owned_skill_ids)`로 여는 재사용
  가능한 오버레이 패널. `codex_entries()`를 3열 격자(L-1의 `CharacterCardPanel`
  재사용)로 그리고, 보유/발견-미보유/미발견 3상태를 아이콘 알파·이름("???")·
  배지 텍스트("보유"/"발견"/"미발견")·테두리 네 겹으로 구분(색만으로 구분하지
  않음). 미발견인 시작 스킬 슬롯은 F-1 잠금 안내 문구를 재사용. 격자 포커스는
  패널 전용 `_chain_grid()`(모든 칸이 wrap으로 서로 연결돼 trap 없이도 밖으로
  못 나감)가 담당. `dice_test.gd`의 `_check_l2b_skill_codex_panel()`이 3상태
  조합을 실제로 만들어 배지/이름/아이콘/설명/요약/포커스/Esc를 전부 계산·렌더
  결과로 검증. 상세는 `docs/STATUS.md` 완료 기록(195) 참고.

  → **L-2(c) 완료(2026-10-14, 196)** — `SkillCodexPanel`을 6개 화면(캐릭터 선택
  + dungeon_map/shop/event/story_event/combat_test)에 실제 "스킬 도감" 버튼으로
  배선했다. 캐릭터 선택은 우측 상세 패널 헤더에서 열고 `owned_skill_ids`는
  항상 빈 배열(런 시작 전), 던전 진행 화면 5개는 `RunState.skill_flags`를
  그대로 넘겨 "이번 회차 보유"를 반영한다. 전부 토글(다시 누르면 닫힘) 패턴.
  `dice_test.gd`의 `_check_l2c_skill_codex_entry_points()`가 5개 화면(combat_test
  제외 — 물리 시뮬레이션 await 때문에 qa_shot 스크린샷으로만 확인)을 실제로
  인스턴스화해 버튼 클릭 후 패널의 character_id/owned 값과 토글 닫힘을 검증.
  상세는 `docs/STATUS.md` 완료 기록(196) 참고.

  → **L-3 완료(2026-10-14, 197) — [대형 기획 12] 전체(L-1~L-3) 완료**. K-3가
  캐릭터 선택 상세 패널/`DeckPanel`/포커스 강조색에만 적용했던 퍼스널 컬러를
  게임 전반으로 확장했다. `CharacterTheme`에 신규 `apply_background(scene_root,
  character_id, animate, duration)`(6개 전체화면 씬 공통 "Background" ColorRect를
  팔레트 `panel_bg`로, 그 자식 비네트 TextureRect를 `primary` 색으로 물들임 —
  character_select는 카드 전환마다 0.25초 Tween으로 부드럽게, 나머지는 즉시 적용)와
  `apply_label(label, character_id)`(화면 제목)을 추가했고, 오버레이 패널 3종
  (`CustomizePanel`/`AchievementPanel`/`SkillCodexPanel`)의 틀을 테두리 없는
  `ColorRect`에서 `Panel`+`StyleBoxFlat`로 바꿔 기존 `CharacterTheme.apply()`
  헬퍼로 테두리를 입혔다. `dice_test.gd`의 신규
  `_check_l3_personal_color_background()`가 헬퍼 단위 검증 + 실제 화면 5개의
  배경 전환(character_select는 Tween 완료를 `await`로 기다린 뒤 확인) + 오버레이
  패널 3종 테두리색 전환까지 PASS, `qa_shot`으로 요구된 3명(해적/주술사/견습
  모험가) × 3화면(선택/던전/전투) 비교도 완료(배경 틴트가 또렷하면서 텍스트
  가독성 유지, 레이아웃 겹침 없음). `docs/DESIGN.md`에 "퍼스널 컬러 적용 범위"
  절 신설. 상세는 `docs/STATUS.md` 완료 기록(197) 참고.

  **L-1. 캐릭터 카드 자체를 눌러 선택 (선택 버튼 제거)**
  - 현재 캐릭터 카드마다 "선택" 버튼이 따로 있다(`character_select.gd` `_make_card()`의 `select_button`). 이 버튼을
    없애고, **카드 패널(PanelContainer) 전체를 클릭하면 그 캐릭터가 선택**되게 한다. "던전 시작" 버튼은 그대로 둔다.
  - 마우스: 카드 전체가 클릭 영역(`gui_input`에서 좌클릭 처리, hover 시 살짝 밝아지는 피드백, 커서 손가락 모양).
    카드 안의 자식 컨트롤이 클릭을 가로채지 않게 `mouse_filter` 정리(IGNORE/PASS).
  - 키보드(K-1 FocusNav 유지): 카드 패널이 직접 포커스 가능(`focus_mode = FOCUS_ALL`)하고 스페이스/Enter로 선택.
    포커스 체인(카드들 ↑↓, 시작 스킬 슬롯, 시작/업적/테스트전투 버튼)이 끊기지 않게 `_shortcut_buttons`/체인 구성을
    버튼 대신 카드 패널 기준으로 바꾼다. 포커스 표시는 K-3의 accent 테두리 유지.
  - 현재 선택된 카드는 지금처럼 강조(퍼스널 컬러 테두리)된다. 잠긴/사용 불가 카드가 있다면 클릭 무시.
  - 테스트: 카드 패널에 실제 마우스 클릭 InputEvent(`InputEventMouseButton`)를 넣어 `RunState`/`selected` 상태가 바뀌는지,
    스페이스 키로도 바뀌는지, "선택" 텍스트의 버튼이 씬에 더는 없는지 확인. 기존 `_debug_select_*` QA 훅과 회귀 항목 정리.

  **L-2. 캐릭터별 스킬 도감 (선택 화면 + 던전 진행 화면)**
  - 목적: 캐릭터마다 **스킬 전체 목록(도감)** 을 볼 수 있는 공간을 만들어, ① 그 캐릭터의 보유 스킬 ② 보유 스킬 갯수
    ③ 스킬 도감(발견 현황) ④ 활성화된 스킬을 한 곳에서 보여준다. "전부 한번씩 봤다면" 그 시점부터는 도감이 곧 "이 캐릭터의
    스킬 활성화 여부 현황판" 역할을 한다. 해금/발견이 의미 있도록 **발견 전에는 내용이 가려지고, 발견하면 열린다.**
  - 한 캐릭터의 도감 목록 = 그 캐릭터가 런에서 만날 수 있는 모든 스킬: 공용 `SKILLS` + 그 캐릭터 전용 `UNIQUE_SKILLS` +
    강화 `UPGRADE_SKILLS`("+" 변형은 별개 항목으로 집계) + 그 캐릭터의 `STARTING_SKILLS`. 이 목록을 만드는 순수 함수
    `SkillPool.codex_entries(character_id)`를 두고(중복 제거, 결정론적 순서: 시작 스킬 → 전용 → 공용 → 강화), 총 개수를
    테스트로 고정한다.
  - **3상태**(캐릭터별로 따로 기록): ① **미발견**(한 번도 본 적 없음): 실루엣 아이콘 + "???" 이름 + 힌트 한 줄 없음
    (해금 조건이 있는 시작 스킬 슬롯은 기존 F-1 잠금 안내 문구를 그대로 사용) ② **발견했지만 이번 회차 미보유**: 아이콘/이름/
    효과 설명이 보이되 어둡게(흐림) ③ **이번 회차 보유 중**: 밝은 아이콘 + 퍼스널 컬러 테두리 + "보유" 배지(스택/강화 단계가
    있으면 표시). 상태는 아이콘만이 아니라 텍스트 배지로도 구분(색만으로 구분 금지).
  - 도감 상단 요약: `보유 N개 · 발견 M / 전체 K` (+ 전부 발견이면 "도감 완성" 표시). 완성된 도감은 미발견 상태가 없으므로
    ②③만으로 활성화 현황을 보여준다.
  - "발견"으로 기록하는 시점(캐릭터별, 영구 저장 — `user://skill_codex.json`, 업적 `achievement_manager.gd`의
    SAVE_PATH 패턴 참고해 별도 autoload 또는 AchievementManager 확장 중 더 단순한 쪽): 스킬이 보상/상점/이벤트 선택지로
    **화면에 표시된 순간**, 획득한 순간(`SkillPool.grant`/`grant_upgrade`), 시작 스킬로 고른 순간, 캐릭터 선택 화면에서 잠금
    미리보기로 상세를 본 순간. **테스트 전투 모드(`RunState.test_battle`)에서는 절대 기록하지 않는다**(업적/진행도와 같은 원칙).
  - **(a) 데이터/저장**: `SkillPool.codex_entries()`, 발견 기록 저장·로드(파일 없음/깨진 파일은 빈 상태로 안전하게),
    기록 훅 연결. 테스트: 선택지 표시/획득/시작스킬 선택 각각에서 실제 저장 파일에 해당 id가 들어가는지, 테스트 전투에서는
    안 들어가는지, 캐릭터 A에서 본 스킬이 캐릭터 B 도감에서 미발견으로 남는지, 잘못된 JSON 로드 시 크래시 없는지.
  - **(b) 도감 패널 UI**: 재사용 가능한 `SkillCodexPanel`(오버레이 패널, 격자형 카드: 아이콘 + 이름 + 상태 배지 +
    설명, 위쪽 요약, 닫기 버튼 + Esc). 방향키/스페이스로 탐색(FocusNav), 퍼스널 컬러 테마 적용(K-3 `CharacterTheme`).
    카드 수가 많으면 스크롤. 1280x720에서 잘리지 않게 qa_shot으로 확인(미발견/미보유/보유 3상태가 한 화면에 같이 보이는 경우
    포함). 테스트: 같은 패널에 상태가 다른 스킬을 넣어 실제로 배지 텍스트/아이콘 modulate가 3가지로 다르게 렌더되는지.
  - **(c) 진입점 연결**: 캐릭터 선택 화면(선택된 캐릭터의 도감을 여는 버튼/섹션 — 카드 선택 후 우측 패널의 "스킬 도감" 버튼,
    방향키로 접근 가능)과 던전 진행 화면들(dungeon_map, combat_test, shop, event, story_event — 기존 DeckPanel을 여는 곳과
    같은 위치에 "스킬 도감" 진입 버튼). 던전 진행 중에는 현재 런 기준 "이번 회차 보유"가 반영되고, 선택 화면에서는 보유 0개
    (전부 ①②). 기존 DeckPanel의 보유 스킬 섹션과 역할이 겹치면, DeckPanel은 "현재 보유" 요약으로 두고 도감으로 가는 링크
    버튼만 추가(중복 구현 금지, 공용 컴포넌트 재사용).

  **L-3. 캐릭터 퍼스널 컬러를 게임 전반의 배경 + 패널에 확장 (K-3 후속)**
  - K-3에서 `CharacterTheme`(primary/accent/panel_bg/text)는 캐릭터 선택 상세 패널·DeckPanel·포커스 색에만 적용됐다. 이를
    **게임 전반(캐릭터 선택 이후의 모든 화면)의 배경과 주요 패널**까지 넓힌다.
  - 배경: 각 씬 최하단에 캐릭터 팔레트 기반의 은은한 배경(어두운 `panel_bg` 단색 + primary 색조의 약한 그라데이션/비네트)을
    공용 헬퍼로 깐다(예: `CharacterTheme.apply_background(scene_root)` 한 줄). 캐릭터 선택 화면에서도 **카드를 고르면 배경이
    그 캐릭터 색으로 부드럽게 전환**(짧은 Tween, 과하지 않게). 선택 전/캐릭터 없음은 중립 색.
  - 패널: dungeon_map, combat_test, event, shop, story_event, customize_panel, achievement_panel 등의 주요 패널 테두리·상단
    HUD 띠·섹션 제목·강조 버튼을 `ui_palette` 기준으로 통일(화면별 하드코딩 금지, 공용 헬퍼 한 줄 적용). K-3에서 빠진 화면이
    있으면 이번에 채운다. 전투 중 다이스/몬스터 영역 등 **가독성이 핵심인 곳은 색을 입히되 대비를 해치지 않게** 한다.
  - 테스트: 8명 모두에서 배경색 위 본문 글자 대비 4.5:1 이상(계산), 캐릭터를 바꾸면 실제 배경/패널 StyleBox 색이 바뀌는지.
    qa_shot으로 최소 3명(밝은 색 해적, 어두운 색, 중간) × 3화면(선택/던전/전투) 비교, 글자가 읽히는지 눈으로 확인.
  - 이 항목이 끝나면 DESIGN.md UI 절에 "퍼스널 컬러 적용 범위"를 한 번에 정리.

- [처리됨 - 2026-10-13] 2026-10-13 [대형 기획 11] 조작/UI 개편 (K-1 → K-4). 사용자 플레이 피드백 5건을 4개 조각으로 묶은 것.
  사람이 설계해둔 항목이니 "사람 설계 결정 필요"로 보류하지 말 것. **한 이터레이션에 한 조각(또는 (a)(b)(c) 한 칸)만.**
  순서는 K-1 → K-2 → K-3 → K-4(a→b→c). (K-2가 K-3보다 먼저: 같은 화면을 두 번 갈아엎지 않기 위해.)
  공통 원칙: 테스트는 "플래그가 들어갔나"가 아니라 계산/동작 결과(포커스가 실제로 옮겨졌나, 버튼 콜백이 실제로
  불렸나, 색 대비 비율, 아이콘이 실제로 그려졌나)를 검증. 화면은 `bash scripts/qa_shot.sh`로 직접 보고 확인.

  **K-1. 방향키 + 스페이스 조작 (숫자 단축키 대체)**
  - 현재: `code/scenes/keyboard_shortcuts.gd`가 선택지 버튼에 `[1]`~`[9]` 접두어를 붙이고 숫자 키로 누른다.
    사용자 판단: "숫자 매핑이 의미가 없음". → 방향키로 이동, 스페이스(와 Enter)로 확정, Esc로 닫기/뒤로.
  - 방식: Godot 기본 포커스 이동(`ui_left/right/up/down`, `ui_accept`=스페이스/Enter)을 활용한다. 모든 선택 가능한
    버튼은 `focus_mode = FOCUS_ALL`, 화면 진입 시 첫 버튼에 `grab_focus()`, 격자/가로 배열은 `focus_neighbor_*`를
    명시해 시각적 위치와 이동 방향이 일치하게 한다. **포커스된 버튼은 눈에 띄는 테두리/하이라이트**(마우스 hover와
    구분되는 StyleBox)를 가져야 한다 — 포커스가 안 보이면 방향키 조작이 무의미.
  - 대상 화면 전부: character_select(캐릭터 카드 ←→↑↓, 시작 스킬 슬롯 3개, 시작/업적/테스트전투 버튼),
    dungeon_map(방 선택), combat_test(다이스/스킬/행동 버튼 — 현재 숫자 키로 다이스 선택하는 부분을 ←→ 이동 +
    스페이스 선택으로 교체. 기존 `_unhandled_input` 흐름을 먼저 읽고 전투 진행 규칙은 바꾸지 말 것), event,
    shop, story_event, customize_panel/deck_panel/achievement_panel(열려 있는 동안 포커스가 패널 안에 갇히고
    Esc로 닫힘), test_battle_setup.
  - 버튼의 `[1]` 표시 접두어는 제거(숫자 표시가 더는 의미 없음). 숫자 키 입력 자체는 숨은 보조로 남길지 완전히
    제거할지는 구현 판단에 맡기되, **화면에 숫자 힌트가 남아 있으면 안 됨**. `KeyboardShortcuts.apply_hints`
    호출부와 관련 dice_test 항목을 정리(제거/교체).
  - 테스트: 실제 `InputEventKey`(KEY_LEFT/RIGHT/UP/DOWN/SPACE)를 `_unhandled_input`/포커스 시스템에 넣어
    ① `get_viewport().gui_get_focus_owner()`가 기대 버튼으로 옮겨졌는지 ② 스페이스로 해당 버튼의 pressed 콜백이
    실제로 불려 상태(선택된 캐릭터/씬 전환/다이스 선택)가 바뀌는지 ③ 비활성/숨김 버튼은 건너뛰는지 확인.
  - 완료 시 DESIGN.md 조작 절 갱신(키 매핑 표).

  **K-2. 캐릭터 선택 화면 가독성 개편 (좌: 얼굴 중심 / 우: 구역 나눈 상세)**
  - 좌측 카드 목록: 지금은 카드가 큰 편이다. **얼굴 위주 정사각 썸네일 + 이름 + 한 줄 기믹 라벨**로 줄여서 8명이
    스크롤 없이(또는 최소한의 스크롤로) 한눈에 보이게 한다. 전신은 선택 시 우측 패널에 이미 크게 나오므로 좌측엔
    쓰지 않는다. 얼굴 이미지 소스 우선순위: ① `resources/characters/<id>/face_neutral.png`(아트 스레드가 납품하면)
    ② 없으면 `full.png`의 얼굴 영역을 `AtlasTexture`로 잘라 사용(프로필에 `face_crop: Rect2` 비율값을 두어 캐릭터별
    조정 가능, 기본값은 상단 중앙부) ③ 그것도 없으면 기존 placeholder. `resources/`는 읽기만 하고 절대 수정/추가
    하지 말 것.
  - 우측 상세 패널: 줄글 나열을 없애고 **구역(섹션) 단위**로 쪼갠다. 제안 구성(위→아래): ① 헤더(전신 이미지 + 이름 +
    컨셉 한 줄) ② 능력치 칩(주사위 면/개수, HP 등을 칩/아이콘 형태로, 숫자는 한눈에) ③ 고유 능력(SkillIcon + 이름 +
    최대 2줄 설명) ④ 시작 스킬 3슬롯(기존 F-1~F-4 구조 유지, 잠금 미리보기 포함) ⑤ 해금/참고 안내(작은 글씨).
    각 섹션은 제목 라벨 + 구분선/배경 패널로 시각적으로 분리하고, 한 섹션의 글은 짧게(긴 설명은 줄이거나 툴팁으로).
    줄글 한 덩어리 라벨(`_make_detail_body_label` 류)에 여러 정보를 줄바꿈으로 이어 붙이는 방식 금지.
  - 정보량/위치 조절이 핵심: 정보의 중요도 순(고유 능력 > 시작 스킬 > 능력치 > 부가 설명)으로 배치하고, 좌측 목록과
    우측 패널이 1280x720 기준 스크롤 없이 한 화면에 들어오는지 qa_shot으로 확인.
  - 테스트: 섹션 노드가 실제로 생성되고 각 섹션이 비어있지 않은지, 8명 모두에서 레이아웃이 화면 밖으로 넘치지 않는지
    (노드 rect가 뷰포트 안), 잠금 슬롯 미리보기 등 기존 회귀 항목이 그대로 PASS인지.

  **K-3. 캐릭터 퍼스널 컬러를 UI에 반영 (캐릭터 선택창 ~ 인게임)**
  - 프로필에 이미 `hair_color`/`dress_color`가 있다. 이것을 UI 팔레트로 쓴다: `CharacterProfiles`(또는 새 순수
    유틸)에 `ui_palette(id)`를 만들어 `primary`(패널 테두리/제목), `accent`(버튼 강조·포커스 테두리),
    `panel_bg`(어두운 톤으로 눌러준 배경), `text`(대비 확보된 글자색)를 반환. **원색을 그대로 쓰지 말고 어두운 배경과
    글자 대비(명도비 4.5:1 이상)를 보장하도록 보정**한다(예: 해적 청록 `dress_color (0.12,0.65,0.63)`처럼 밝은 색은
    배경으로 쓰지 말고 테두리/강조로).
  - 적용: ① 캐릭터 선택 우측 상세 패널(카드 선택하면 그 색으로 테두리·섹션 제목·포커스 색 전환, 선택 전 기본은 중립색)
    ② 런 시작 이후 모든 화면(dungeon_map, combat_test, event, shop, story_event 및 패널들)의 주요 패널 테두리·상단
    HUD 띠·강조 버튼 색을 `RunState` 선택 캐릭터 기준으로 통일. 캐릭터가 없는 화면/테스트 전투는 선택된 프로필 기준
    또는 중립. 구현은 화면별 하드코딩이 아니라 공용 헬퍼(`CharacterTheme.apply(panel)` 류)로 — 새 화면이 생겨도 한 줄로
    적용되게.
  - K-1의 포커스 하이라이트 색도 이 accent를 쓴다.
  - 테스트: 8명 전부 `ui_palette`의 text/panel_bg 대비비가 4.5 이상인지 계산으로 검증, 캐릭터를 바꾸면 실제 노드의
    StyleBox 색이 바뀌는지 확인. qa_shot으로 최소 3명(밝은 색 해적, 어두운 색, 중간) 화면 비교.

  **K-4. 스킬 아이콘 (던전앤파이터 스킬 아이콘 레퍼런스)** — (a) 도안/매핑 → (b) 전 화면 적용 → (c) 외부 아트 대체 경로+발주 목록
  - 현재: `code/scenes/skill_icon.gd`(SkillIcon)는 캐릭터 고유 기믹 8종만 절차적 도형으로 그린다. **일반 스킬
    (`SkillPool.SKILLS`), 고유 스킬(`UNIQUE_SKILLS`), 강화 `+` 변형(`UPGRADE_SKILLS`), 시작 스킬 13종
    (`STARTING_SKILLS`)에는 아이콘이 전혀 없다** — 이게 이번 항목의 대상.
  - 던파 레퍼런스에서 가져올 것(스타일 참고만, 실제 던파 에셋/그림 복제 금지): ① **정사각 아이콘 + 굵은 테두리 프레임**,
    프레임 색 = 희귀도/계열 구분 ② 안쪽은 어두운 그라데이션 배경 위에 **크고 단순한 실루엣 모티프**(칼·방패·불꽃·번개·
    하트·화살표·주사위 등) — 작은 크기(32~48px)에서도 의미가 읽히게 ③ 모서리 작은 배지(강화 `+` 변형은 금색 별/`+` 표식,
    잠금은 자물쇠) ④ 같은 계열은 색조를 공유해 아이콘만 봐도 계열이 구분.
  - **(a)** 모티프 분류표를 만든다: 스킬의 실제 효과(공격/방어/회복/리롤/다이스 수정/골드/저주 해소/스택 등)로부터 ~12종 내외의
    `icon_motif`를 정하고, **스킬 데이터에 `icon_motif`(+필요 시 `icon_tint`) 필드를 명시**하거나 효과 키에서 결정론적으로
    유도하는 함수를 둔다. `SkillIcon`(또는 별도 클래스)이 `_draw()`로 모티프를 그리게 확장. 기존 gimmick 8종은 호환 유지.
    **모든 스킬 id가 모티프를 반드시 가지고, 기본(빈) 아이콘으로 떨어지는 스킬이 0개**임을 테스트로 보장
    (누락 시 FAIL — 새 스킬 추가 시 자동으로 걸리게).
  - **(b)** 표시 위치 전부에 적용: 캐릭터 선택 시작 스킬 슬롯(잠금 상태는 어둡게 + 자물쇠 배지, 윤곽은 보이게),
    보상 선택, 상점, 덱/커스터마이즈 패널, 전투 중 보유 스킬/기믹 표시, 이벤트 보상. 아이콘 옆에 이름 라벨이 있으면 유지.
  - **(c)** 외부 아트 대체 경로: `resources/skills/<skill_id>.png`가 **존재하면 그 이미지를 쓰고 없으면 절차적 도안**을
    쓰는 구조(`ResourceLoader.exists` 확인, 없어도 에러 없이). `resources/`는 읽기만. 완료 후 **"ProjectD Art" 스레드로
    넘길 발주 목록**(스킬 id/이름/모티프/계열 색/설명 한 줄)을 STATUS.md에 정리해 둘 것 — 전달은 감독 세션이 SendMessage로 한다.
  - 테스트: 모든 스킬 id→모티프 매핑 완전성, 서로 다른 모티프가 실제로 서로 다른 그리기 결과(예: 렌더한 이미지가 다르다)를
    내는지, 강화 변형이 기본형과 구분되는 배지를 가지는지, 텍스처 override가 존재할 때 우선되는지(임시 파일로).

  → **전체 완료(K-1~K-4c, 2026-10-13)**. K-1(187, 방향키+스페이스 조작) → K-2(188,
  캐릭터 선택 화면 가독성 개편) → K-3(189, 캐릭터 퍼스널 컬러를 UI에 반영) →
  K-4a(190, 스킬 아이콘 모티프 분류표+그리기 함수) → K-4b(191, 전 화면 실제 적용) →
  K-4c(192, 외부 아트 override 경로 + 발주 목록 정리) 순으로 전부 완료. 상세는
  `docs/STATUS.md` 완료 기록(187)~(192) 참고. K-4c의 "ProjectD Art" 발주 목록(스킬
  33종 id/이름/모티프/계열 색/설명)은 `docs/STATUS.md` 완료 기록(192)에 표로 정리돼
  있다 — 전달 자체는 이 지시대로 감독 세션이 SendMessage로 한다.


- [처리됨 - 2026-10-13] 2026-10-08 [대형 기획 10] 몬스터 난이도 튜닝 (J-1 → J-4). 사용자 승인("그렇게 하자")된 목표
  곡선대로 진행 — 보류하지 말고 한 이터레이션에 한 조각씩.

  → **J-1 완료(2026-10-08)**: `code/qa/balance_target_check.gd`(+ `.tscn`)가
  `qa_out/balance_sim_growth_raw.tsv`를 읽어 "항목(일반 방0~2/방3/정예/보스) ×
  라운드별 vs 목표 밴드" 통과/미달/초과 표를 균형 정책 기준으로 만들어
  `docs/BALANCE_TUNING_LOG.md`에 기록(`bash scripts/qa_shot.sh
  balance_target_check`로 재실행 가능). 측정된 기준선: 일반
  방0~2 97.1%(통과) / 일반 방3 64.2%(미달) / 정예 39.3%(미달) / 보스
  1.5%(미달) — 아래 원문이 서술한 절벽이 숫자로 재현됨. 참고 지표(라운드
  경향/캐릭터 이상치)도 같은 표에 포함했다.

  → **J-2 진행 중(2026-10-08, 시도 0~7)**: 보스 공통 보정을 손잡이 하나씩
  완화 — 시도1 HP×2→×1.5(보스 전체평균 1.5%→2.5%), 시도2 공격 다이스 보정
  +2→+1(2.5%→5.7%), 시도3 다이스 면 승급 임계 idx>=4→idx>=5(5.7%→5.5%, R1
  보스는 여전히 0.0%), 시도4 보스 전용 방어 다이스 보정 +1→0 제거(5.5%→
  10.3%, **R1 보스가 처음 0.0%→1.8%로 움직임**). 시도4는 "손잡이를 더
  돌리기 전에 먼저 원인을 숫자로 진단하라"는 지시를 따라, R1 보스(고블린
  왕/점액 군주)가 시도 0~3 내내 0.0%였던 원인을 균형 성장 정책·8캐릭터
  평균 기준 EV(기대 공격/방어 합계)로 계산해 특정한 뒤(플레이어 기대 공격
  10.0이 보스 기대 방어 15.5/13.5를 밑돌아 평균적으로 피해를 줄 수 없는
  구조였음) 그 결론에 맞춰 고른 손잡이. 이어서 그 진단이 제시한 "다음
  손잡이"(보스 HP 추가 완화, 고블린 왕 armor/counter 완화)를 한 이터레이션
  (2026-10-08, 182)에 3개 적용 — 시도5 보스 HP 배율 ×1.5→×1.2(10.3%→
  15.5%), 시도6 고블린 왕 armor 2→1 + counter 2→1(15.5%→17.5%), 시도7
  보스 전용 HP 가산 완전 제거 ×1.2→×1.0(17.5%→24.1%, R1 19.0%/R2 27.7%/
  R3 25.5%) — 목표(35~55%)에 더 가까워졌지만 여전히 미달. TSV 원자료를
  직접 확인해 이 시뮬의 run_seed가 라운드마다 고정이라 각 라운드 보스
  자리는 후보 2종 중 한쪽만 실제로 측정됨(R1=고블린 왕, R2=광란의 마수,
  R3=공허의 눈)도 함께 밝혀둠. 상세 진단표는 `docs/BALANCE_TUNING_LOG.md`의
  "J-2 R1 보스 0% 원인 진단"/"J-2 시도 5~7" 섹션. 전부 여전히 목표(35~55%)
  미달(해석/추가 조정 판단 없이 숫자만 기록). 부수적으로 `balance_target_
  check.gd`가 "기준선" 섹션을 재실행마다 현재 상태로 덮어써 J-1 원본이
  사라질 뻔한 문제를 발견해 고침(섹션을 "고정 기록"/"최신 측정"/"J-2 R1
  보스 0% 원인 진단"/"J-2 시도 로그" 4개로 분리). 상세 표는 `docs/
  BALANCE_TUNING_LOG.md`, 상세 기록은 `docs/STATUS.md` 완료 기록 (181)/(182)
  참고.

  → **J-2 계속(2026-10-08, 183, 시도 8~9)**: (182)가 미커밋으로 남긴 "보스
  자리 라운드당 후보 2종 전부 측정" 시뮬 확장(시도8)을 검증·커밋하니, 시도7의
  전체평균 24.1%가 실은 run_seed 고정으로 더 쉬운 쪽 1종만 반영된 숫자였고
  2종 전부 재면 **17.2%**로 더 낮았다. 확장된 측정이 드러낸 보스 개별 6종
  승률(R1 고블린 왕 18.4%/점액 군주 11.2%, R2 광란의 마수 30.5%/해골 장군
  2.9%, R3 공허의 눈 27.0%/타락한 기사단장 13.3%)에서 **해골 장군이 목표
  (35~55%)에서 가장 크게(-32.1%p) 벗어나** 시도9로 `monster_catalog.gd`의
  `skeleton_general`에 `atk_dice_delta: 0→-1`을 적용(해골 장군 스킬 3종이
  전부 amount 파라미터 없는 종류라 고블린 왕처럼 수치를 못 깎아, 승인된
  "몬스터별 atk_dice_delta/def_dice_delta/hp_mult" 손잡이로 대체) — 해골
  장군 단독 2.9%→16.4%, 보스 전체평균 17.2%→**19.0%**. 여전히 목표 미달,
  다음으로 낮은 종은 R1 점액 군주(11.6%). 상세는 `docs/BALANCE_TUNING_LOG.md`
  "J-2 측정 범위 확장"/"J-2 시도 9" 섹션, `docs/STATUS.md` 완료 기록 (183).
  다음은 **J-2 열 번째 손잡이**(R1 점액 군주 atk_dice_delta 1→0 검토, 또는
  R3 타락한 기사단장 스킬 파라미터).

  → **J-2 완료(2026-10-08, 184)**: (183) 이후 미커밋으로 남았던 시도10~14를
  검증·재측정·커밋했다. 시도10(점액 군주 atk_dice_delta 1→0)/시도11(타락한
  기사단장 armor/counter 완화)로 개별 보정을 더 쌓았지만 전체평균은 20%대에
  머물렀고, **시도12(마지막 남은 보스 공통 차별화 — 공격 다이스 +1을 +0으로
  완전 제거)가 전환점**이 돼 20.8%→**39.9%로 단숨에 목표(35~55%) 통과**.
  시도13~14(타락한 기사단장 armor/counter 추가 완화 시험)는 거의 효과가
  없어 counter는 원복. 최종 재확인 결과 보스 전체평균 **39.3%**(R1 38.3%/
  R2 45.5%/R3 34.0%), 개별 6종 중 고블린 왕/점액 군주/광란의 마수/해골 장군/
  공허의 눈 5종은 밴드 내, **타락한 기사단장(27.8%)만 -7.2%p 미달**이지만
  전체 평균은 통과해 J-2를 완료로 처리. 미달로 남은 타락한 기사단장의
  `steady_guard`(amount 파라미터 없음)가 병목으로 의심되나 완화에는
  `MonsterSkills.modify_monster_roll()` 파라미터화가 필요해 다음 후보로
  남김. 상세는 `docs/BALANCE_TUNING_LOG.md` "J-2 시도 10~14 — 전체 통과
  도달" 섹션, `docs/STATUS.md` 완료 기록 (184). **다음은 J-3(방3 절벽 +
  정예 튜닝) → J-4(마무리)**.

  → **J-3 완료(2026-10-12, 185)**: `_monster_dice_sides_for_room()`(몬스터
  다이스 면 승급 임계, D4→D6→D8)만 건드려 3번 시도했다. 시도1(D6 임계
  idx>=2→3, D8 임계 idx>=5→6, "한 칸 늦춤")으로 정예가 먼저 45.2%→**55.7%
  통과**(방3 수정의 부수 효과, 정예 전용 손잡이는 안 건드림) — 일반 방3은
  65.2%→65.8%로 거의 안 움직임(원인: 라운드2 방3이 여전히 D8인데 플레이어는
  D6). 시도2(두 임계 모두 한 칸씩 더, idx>=3→4/idx>=6→7)로 방3을 고쳤지만
  R1 방3까지 덩달아 쉬워져 87.7%로 "초과"(목표 역전). **시도3(최종)**으로
  D6 임계만 시도1 값(idx>=3)으로 되돌리고 D8 임계는 시도2 값(idx>=7)을
  유지해 "R1은 그대로, R2만 고침" — 결과 **일반 방3 79.4%(통과) / 정예
  59.8%(통과) / 보스 39.6%(불변, 통과)** 4개 항목(방0~2 포함) 전부 목표 밴드
  통과. 라운드 가산(`room+(round-1)*3`의 3→2) probe는 보스까지 포함해 전부
  "초과"로 뒤집혀 즉시 되돌림(커밋 안 함). `dice_test.gd` 전체 PASS 확인.
  상세는 `docs/BALANCE_TUNING_LOG.md` "J-3 방3 절벽 + 정예 튜닝 시도 로그"
  섹션, `docs/STATUS.md` 완료 기록 (185). **다음은 J-4(마무리)뿐**. 아래는
  J-1~J-4 원문 전문(사용 규칙상 요약하지 않고 그대로 보존).

  배경: `docs/BALANCE_GROWTH_REPORT.md`
  (균형 성장 기준) — 일반 방0~2는 94~100%인데 **방3(4번째 일반)에서 50~70%대로 절벽**, **보스는 전
  라운드 0~4.5%**(사실상 불가), 정예는 라운드·방마다 0~98%로 들쭉날쭉.
  **목표(균형 성장 정책, 시작 스킬 슬롯0, 8캐릭터 평균, 100판 기준)**: 일반 방0~2 **85~100%** /
  일반 방3 **75~85%** / 정예 **55~70%** / 보스 **35~55%**. 추가 지표(참고, 통과 못 해도 실패 아님):
  라운드 R1≥R2≥R3 경향 유지(±5%p), 캐릭터별 평균이 전체 평균 ±15%p 이내.
  **전제/주의**: 이 시뮬은 다이스 개수·면 수 성장만 반영하고 아이템·골드·보유 스킬은 반영하지 않으므로
  실제 플레이어는 시뮬보다 강하다 — 그래서 보스 목표를 50% 위쪽이 아니라 35~55%로 보수적으로 잡았다.
  **시뮬에 과적합하지 말 것**: 이상치 한 칸을 맞추려고 몬스터 하나를 극단적으로 깎지 말고 먼저 **공통
  손잡이**를 움직일 것(아래), 몬스터 개별 보정(`atk_dice_delta`/`hp_mult`)은 마지막에 소폭만.
  **움직일 수 있는 것(몬스터/스케일링 쪽만)**: 보스 보정(공격 +2/방어 +1/HP ×2 — `_build_monster_config`
  류), 라운드 가산(`effective_difficulty = room + (round-1)*3`의 3), 몬스터 다이스 면 승급 구간
  (D4→D6→D8 임계 인덱스), 정예 보정(공격 +1/HP ×1.5), 스킬 파라미터(armor/counter/pounce 등 amount),
  몬스터별 `atk_dice_delta`/`def_dice_delta`/`hp_mult`. **건드리지 말 것**: 플레이어 캐릭터/시작
  스킬/성장 정책(F-5)/시뮬 규칙 자체 — 측정 도구를 바꿔 숫자를 맞추면 의미가 없다.
  - **J-1 목표 대비 체크 도구**: `code/qa/`에 목표 밴드를 상수로 들고 `qa_out/balance_sim_growth_raw.tsv`
    (또는 재실행 결과)를 읽어 "항목(일반 방0~2/방3/정예/보스) × 라운드별 실제 평균 vs 목표 밴드, 통과/
    미달/초과"를 표로 출력하는 생성기(`scripts/qa_shot.sh balance_target_check`) + 결과를
    `docs/BALANCE_TUNING_LOG.md`에 "튜닝 전 기준선" 섹션으로 기록. 균형 정책만 판정(몰빵은 참고용 열).
    시뮬 재실행이 오래 걸리면(수 분) 로그에 소요 시간을 적고, 튜닝 이터레이션이 "재실행→체크→로그 추가"를
    한 번에 할 수 있게 한 명령(`scripts/qa_shot.sh`의 기존 balance 시나리오 조합)으로 정리.
  - **J-2 보스 튜닝**: 목표 35~55%. 보스 공통 보정을 먼저 완화(예: HP ×2→×1.5, 공격 +2→+1 등 — 한 번에
    한 손잡이씩 바꿔 재측정하고 매 시도의 (바꾼 값, 균형 보스 평균 3라운드)를 TUNING_LOG에 표로 남김),
    2페이즈 보너스 스킬이 과한지도 같은 방식으로 점검. 라운드별 보스 격차(R1 보스가 R3 보스보다 어려우면
    안 됨)도 확인. 보스 도달 시 플레이어가 "한 번은 이길 만하다"가 기준.
  - **J-3 방3 절벽 + 정예 튜닝**: (a) 방3 절벽 원인 확인 — 몬스터 다이스 면 승급 임계 인덱스/개수 공식이
    방3에서 한꺼번에 뛰는지 숫자로 확인하고(방별 몬스터 공격/방어 다이스 수·면 수를 로그), 목표 75~85%가
    되도록 임계/공식을 완만하게(예: 면 승급을 방 단위가 아니라 한 단계 늦춤). (b) 정예 목표 55~70%:
    정예 공통 보정 완화 후, 풀 안에서 유독 약/강한 정예가 있으면(리포트의 정예 몬스터별 승률로 확인) 개별
    보정으로 ±소폭. 정예는 보스보다 쉽고 일반 방3보다 어려워야 함(순서 유지).
  - **J-4 마무리**: 최종 재측정 결과를 `BALANCE_TUNING_LOG.md` 맨 위 요약(전/후 표)과
    `docs/BALANCE_GROWTH_REPORT.md` 재생성으로 반영, 목표 밴드 통과/미달 현황을 한 표로. 미달이 남으면
    "무엇을 더 움직여야 하는지"가 아니라 숫자만 적고(조정 판단은 사람), `docs/DESIGN.md`의 몬스터 절에
    바뀐 공통 보정 수치(보스/정예/라운드 가산/면 승급 임계)를 갱신. 바뀐 수치가 `dice_test.gd`의 기존
    고정값 테스트(예: "보스 공격 +2")에 걸리면 **의도된 변경임을 주석으로 명시하고** 기대값을 갱신.

  → **J-4 완료(2026-10-13, 186) — [대형 기획 10] 전체(J-1~J-4) 완료**: 코드
  손잡이는 전혀 건드리지 않고 측정/문서 정리만 했다. `bash scripts/qa_shot.sh
  balance_sim` → `bash scripts/qa_shot.sh balance_target_check`를 포그라운드로
  재실행해 최종 수치 재확인(일반 방0~2 98.8%/방3 79.2%/정예 59.6%/보스
  40.3%, **4개 항목 전부 통과**, J-3 커밋 시점과 100판 샘플링 노이즈 범위
  안에서 일치). `docs/BALANCE_TUNING_LOG.md` 맨 위에 "J-4 최종 요약 — 전/후
  비교" 섹션을 신설해 J-1 기준선(방3/정예/보스 3개 미달)과 J-4 최종(4개 전부
  통과)을 표로 대조하고 결정적 손잡이(J-2 보스 공통 공격 보정 완전 제거,
  J-3 D6/D8 면 승급 임계 분리)를 기록. `bash scripts/qa_shot.sh
  balance_growth_report`로 `docs/BALANCE_GROWTH_REPORT.md` 재생성. `docs/
  DESIGN.md`의 "던전 몬스터" 절에 보스 전용 공통 보정(공격+2/방어+1/HP×2 →
  전부 제거, 공격+0/방어+0/HP×1.0)과 면 승급 임계 최종값(D6>=3/D8>=7, 최초값
  D6>=2/D8>=5)을 반영, 정예 공통 공식은 건드리지 않은 최초값 그대로임을
  명시. `dice_test.gd`의 누적된 "시도N차" 단계별 경위 주석(계산식은 안 바꿈)을
  최종 상태 설명 + `BALANCE_TUNING_LOG.md` 참조로 압축. `bash scripts/qa_shot.sh
  dice_test` 전체 **PASS** 재확인. **남은 미달(개별 단위, 추가 조정 판단
  없음)**: 보스 개별 6종 중 타락한 기사단장만 28.9%로 밴드(35~55%) 미달
  (`steady_guard`가 병목으로 의심되나 `MonsterSkills.modify_monster_roll()`
  파라미터화가 필요해 다음 후보로 남김) — 전체 평균은 밴드 안이라 완료 처리
  기준은 충족. 상세는 `docs/BALANCE_TUNING_LOG.md` "J-4 최종 요약" 섹션,
  `docs/STATUS.md` 완료 기록 (186) 참고. **[대형 기획 10] 끝.**

- [처리됨 - 2026-10-08] 2026-10-08 [대형 기획 7] F-5 "성장 정책" 밸런스 시뮬(측정만,
  수치 조정 금지). 사용자 지시 원문 요지: F-4 기준선 리포트가 보여준 후반 난이도
  절벽이 "런 중 실제로 강해지면 완화되는 정상적 절벽"인지 판단할 근거가 없으니,
  전투 직전 주머니를 성장 정책 3종(균형/공격 몰빵/방어 몰빵)으로 키운 뒤 같은 전투
  경로로 100판씩 돌려 승률 곡선을 측정하라 — (a)정책 구현+단위 검증 →
  (b)시뮬 실행+TSV 저장 → (c)리포트 생성기 3단계로 쪼개서 진행.

  **전체 완료(a~c, 2026-10-08).** (a) `code/qa/balance_sim.gd`에 `global_index_for`/
  `growth_sides_for`/`growth_counts_for`/`growth_config_for`/`apply_growth` 계산
  함수를 추가하고 `dice_test.gd`의 `_check_f5a_growth_policies()`로 실제 주머니
  개수/면 수가 기대대로 바뀌는지 검증(완료 기록 176). (b) `_run_growth_simulation()`/
  `_simulate_growth_combo()`로 캐릭터 8종(해적 포함) × 시작 스킬 슬롯 0 × 정책 3종 ×
  576개 조합 × 100판을 돌려 `qa_out/balance_sim_growth_raw.tsv`(576행)에 저장,
  라운드3 승률이 F-4 기준선(거의 0%)에서 극적으로 올라간 것을 원자료로 확인해
  성장이 실제 전투 결과를 바꿈을 검증(완료 기록 177). (c) 신규 `code/qa/
  balance_growth_report.gd`가 그 TSV를 읽어 `docs/BALANCE_GROWTH_REPORT.md`를
  생성 — "성장 가정" 문단 + 정책별 평균 곡선(글로벌 인덱스 0~14) + 정책×캐릭터별
  24개 상세 곡선 표 + 라운드 경계/보스 직전·직후 낙폭 표, 해석·조정 제안 없이
  숫자만(완료 기록 178). [대형 기획 7] 전체 완료 — 조정은 이 리포트를 보고 사람이
  다음 지시로 결정한다.

- [처리됨 - 2026-10-08] 2026-10-08 [대형 기획 9] 해적 컨셉 캐릭터 추가. 사용자 지시
  원문: "해적 컨셉 캐릭터도 추가하고 싶다". 이미 사람이 설계 결정까지 해둔 것이었다.

  **전체 완료(I-1~I-4, 2026-10-08).** 캐릭터 "해적"(id `pirate`, 8번째) — 컨셉: 약탈과
  함포 사격의 호쾌한 해적 선장, 평소엔 다이스가 적지만 함포가 터질 타이밍을 재며 싸우는
  "주기형"(쿨타임) 캐릭터(기존 "최댓값/최솟값 스택" 또는 "값 보정" 기믹들과 달리 "몇
  턴마다 발동"하는 시간 기반 기믹의 첫 사례). **I-1(캐릭터+기믹 플러밍)**: 기믹
  `cannon_volley`("함포 일제사격") — 플레이어 공격턴을 전투마다 세어 3번째 공격턴마다
  (3, 6, 9…) 평소 데미지와 별도로 `ceil(공격 합계/2)`의 방어 무시 고정 피해 추가
  (`combat_test.gd`의 `_cannon_volley_damage()`, 순수 함수로 분리해 계산 결과 직접 검증).
  `character_profiles.gd`: `attack_count:2`/`defense_count:3`, 청록빛 흑발 #0E4A4F /
  터콰이즈 코트 #1FA5A0(아트 스레드 퍼스널 컬러 결정, `docs/art/ART_RESOURCES.md` 참고).
  `skill_icon.gd`에 대포/포탄 모양 신규 아이콘 카테고리 추가. **I-2(업적+시작 스킬)**:
  업적 `r1_pirate`/`clear_pirate` 추가, `STARTING_SKILLS`에 슬롯0 선제→슬롯1 황금손→
  슬롯2 수집가 배정. **I-3(고유 스킬)**: `UNIQUE_SKILLS`에 `broadside`("일제 사격",
  함포 주기 3→2턴 단축), `UPGRADE_SKILLS`에 `broadside_plus`("일제 사격+", 주기 2
  유지 + 고정 피해를 공격 합계 전부로 강화) — 기존 "+" 우선순위 패턴 그대로. **I-4
  (마무리)**: `docs/DESIGN.md` 캐릭터 표/시작 스킬 표를 8종(8×3)으로 갱신, 밸런스
  시뮬(`balance_sim.gd`)/리포트(`balance_report.gd`)가 `CharacterProfiles.PROFILES`
  동적 순회 구조라 해적이 자동 반영됨을 코드로 확인(재실행 불필요), 테스트 전투 설정
  화면 QA로 해적이 8번째로 겹침 없이 나오고 보유 스킬(일제 사격/+) 체크박스도 정상
  노출됨을 확인. `bash scripts/qa_shot.sh dice_test` 전체 PASS.
  **아트 스레드 인계 필요**: 캐릭터 `pirate`(해적) 신규 — full + 표정 5종, 컨셉/색
  키워드는 위 프로필 참고.
  상세는 `docs/STATUS.md` 완료 기록(172)~(175) 참고.

- [처리됨 - 2026-10-08] 2026-10-08 [대형 기획 8] 테스트 전투("붙어보기") 기능.
  사용자 지시 원문: "무작위다보니까 테스트용으로 캐릭터(및 성장정도), 몬스터 세팅해서 …
  붙어볼 수 있는 기능을 만드는 게 좋을 것 같은데" (첫 문장이 "세팅해서"에서 끊겼으나
  "직접 골라 바로 전투"로 확정 확인함).
  지금은 몬스터/캐릭터가 런 시작 시 무작위로 정해져서 특정 조합(예: 광전사+정예 보스)을 직접
  플레이해 보기 어렵다 — 선택해서 바로 전투하는 화면을 만든다. 이미 사람이 설계 결정까지 해둔
  것이다 — 보류하지 말고 **H-1 → H-4 순서로 한 이터레이션에 한 조각씩** 진행(이 항목이 아래
  [대형 기획 7] F-5보다 우선). 진행 상황은 STATUS.md에 "H-n 완료"로 남기고 전부 끝나면
  "처리됨"으로 옮길 것.

  → **H-1~H-4 전체 완료(2026-10-08).** `RunState.test_battle`/`test_monster_id`/
  `test_difficulty`/`test_round_index`(H-1) + `test_character_id`/`test_starting_skill_id`/
  `test_room_index`(H-2) 필드 + `combat_test.gd`의 `_monster_config_for_test()`/승패·방진행
  가드(업적·골드·눈금·rooms_cleared·round_index·reset_run() 전부 스킵)/결과 화면 "다시 하기"·
  "설정으로 돌아가기" 버튼(H-1)에 이어, 신규 `code/scenes/test_battle_setup.gd/.tscn`(캐릭터/
  시작 스킬(잠금 무시)/몬스터 35종(필터+상세)/난이도 선택 → "전투 시작")으로 실제로 테스트
  전투를 돌릴 수 있게 됐다(H-2). H-3(2026-10-08)로 **성장**(공격/방어 다이스 개수·공통 면
  개수·골드·눈금/다이스 인벤토리, 프리셋 4종 + 직접 설정) + **보유 스킬**(공용 2종+캐릭터
  고유 스킬+"+"판 토글, 캐릭터 전환 시 안 맞는 항목 자동 해제) 섹션이 설정 화면에
  추가됐다 — 둘 다 `reset_run()` 이후 한 곳(`_apply_growth()`)에서만 적용되고, 효과는
  `dice_test.gd`의 `_check_h3_test_battle_growth()`가 실제 주머니 개수/면 개수/골드/
  인벤토리/skill_flags 값으로 검증(PASS). **H-4(2026-10-08)로 `character_select.tscn`에
  작고 흐린(폰트 축소+반투명) "테스트 전투" 버튼을 추가해 정식 플레이 흐름 중에도 진입
  가능해졌다** — `RunState.TEST_BATTLE_ENABLED`(단일 상수)로 버튼 노출을 끌 수 있고,
  `docs/DESIGN.md`에 "테스트 전투 모드" 절을 신설했다. 검증: `dice_test.gd`의
  `_check_h1_test_battle_mode()`/`_check_h2_test_battle_setup()`/
  `_check_h3_test_battle_growth()`(H-4는 새 계산 로직이 없어 단위 테스트 추가 없음) +
  QA 디버그 래퍼(`_debug_show_test_battle_win/lose()`, `_debug_start_boss_test_battle()`,
  `_debug_scroll_to_bottom()`, `_debug_open_test_battle()`). 상세는 `docs/STATUS.md`
  완료 기록(168)~(171) 참고.

  **원칙**: ① 테스트 전투는 **진짜 전투 씬/규칙을 그대로** 쓴다(시뮬/별도 규칙 복제 금지 —
  테스트하려는 대상이 실제 게임이므로). ② **진행도를 절대 건드리지 않는다**: 업적 해금
  (`AchievementManager.unlock`), `user://achievements.json` 저장, 런 진행(`rooms_cleared`/
  `advance_round`/보상 화면/골드 획득)이 일어나면 안 됨 — 테스트 중 보스를 잡아도
  "최종 클리어"나 `clear_<id>` 업적이 해금되면 실제 플레이 진행이 오염된다. ③ 시작 스킬
  잠금(해금 사다리)은 테스트에서는 **무시**(전 슬롯 선택 가능).

  **H-1. 테스트 전투 모드 플러밍 (UI 없음) — 완료**
  - `RunState`에 `test_battle: bool`(+ 필요한 설정 필드: `test_monster_id`, `test_difficulty`
    (effective_difficulty 정수), 선택적 `test_round_index`)를 추가하고 `reset_run()`이 항상
    false로 초기화. `combat_test.gd`는 `test_battle`이 true면 (a) 몬스터를 `monster_plan`이
    아니라 `test_monster_id`로 만든다(기존 `GAME_QA_MONSTER_ID` 경로를 재사용/일반화 — 카탈로그
    35종 전부, 보스/정예 포함, 보스면 2페이즈/왕관/확대 연출 그대로), 난이도는
    `test_difficulty`로 기존 스케일링 공식에 넣는다; (b) **승패 후**: 업적 unlock 전부 스킵,
    보상/골드/라운드 진행 스킵, 승리·패배 결과 문구를 보여준 뒤 "다시 하기"(같은 설정으로 재전투)
    와 "설정으로 돌아가기" 두 버튼을 제공(던전 맵으로 가지 않음).
  - **효과 단위 테스트(필수)**: 테스트 모드에서 보스를 강제 승리/패배시켜도 `AchievementManager`
    해금 상태가 전혀 안 바뀌는지(저장 파일 백업/복원 포함), `rooms_cleared`/`round_index`/
    `gold`가 안 바뀌는지, 일반 모드(`test_battle=false`)의 기존 동작이 그대로인지를 계산/상태
    결과로 검증(F-3 원칙: 플래그가 아니라 실제 결과).

  **H-2. 테스트 전투 설정 화면 (기본 선택: 캐릭터 / 시작 스킬 / 몬스터 / 난이도)**
  - 신규 `code/scenes/test_battle_setup.tscn/.gd`. 위에서부터: **캐릭터**(7종, 초상+이름 버튼),
    **시작 스킬**(선택한 캐릭터의 3슬롯 전부 선택 가능, 잠금 무시, 슬롯 이름+효과 한 줄 표시 —
    기존 `SkillPool.starting_skills_for_character()` 재사용), **몬스터**(계열 필터 4종+전체,
    등급 필터(일반/정예/보스), 선택 목록에 `FamilyIcon`+이름+등급 배지 — `MonsterCatalog`
    재사용, 선택한 몬스터의 스킬 설명 줄/성격 한 줄 표시), **난이도**(라운드 1~3 + 방 0~4
    스피너 → `effective_difficulty = room + (round-1)*3`을 숫자로도 보여줌, 직접 수치 입력도
    허용). 하단에 **"전투 시작"**: `RunState.reset_run(캐릭터)` 후 선택한 시작 스킬을
    `chosen_starting_skill_id`로 부여, `test_battle=true`와 몬스터/난이도를 세팅해 전투 씬으로.
    전투 후 "설정으로 돌아가기"가 이 화면으로 오고 **직전 선택이 유지**되어야 한다(반복 테스트
    편의). 숫자 키 단축키 규칙(`KeyboardShortcuts`)은 이 화면엔 전부 적용할 필요 없고 "전투
    시작"만 [1]로 둔다. 레이아웃은 1280×720에서 겹침 없게(몬스터 35종 목록은 스크롤 영역).

  **H-3. 성장 정도 + 보유 스킬 세팅**
  - 설정 화면에 **성장** 섹션 추가: 공격/방어 주머니 다이스 개수(각 1~6, `DiceBag.MAX_DICE`
    상한), 주머니별 다이스 면 개수(D4/D6/D8/D10/D12/D20 — 전부 같은 면으로 통일, 일부만 바꾸는
    세밀 조정은 불필요), 골드(0~200), 눈금 인벤토리 개수(0~12), 다이스 인벤토리 개수(0~6).
    **빠른 프리셋 버튼**: "시작 그대로"(캐릭터 기본), "R1 중반 정도"(주머니 +2개씩 D6), "R2 중반
    정도"(+3개씩 D8), "R3 중반 정도"(+4개씩 D10) — 정확한 수치는 구현자가 잠정값으로 정하고
    프리셋 옆에 실제 적용되는 구성을 텍스트로 보여줄 것.
  - **보유 스킬(런 중 획득 스킬)** 토글: 공용 2종 + 해당 캐릭터 고유 스킬 + 각각의 "+" 강화판을
    체크박스로 켜고 끄면 `RunState.skill_flags`에 반영(`SkillPool.UNIQUE_SKILLS`/
    `UPGRADE_SKILLS`의 `character_id` 필터 재사용, 캐릭터를 바꾸면 해당 캐릭터에 맞지 않는 항목은
    자동 해제). 강화판은 base가 켜져 있을 때만 켤 수 있게.
  - 설정을 `RunState.test_*`에 담아 전투 씬이 읽게 하되, 주머니 구성 적용은 `reset_run()` 이후
    한 곳에서만 수행(전투 재시작 시 같은 설정이 동일하게 재현되어야 함). 효과 테스트: 프리셋/
    직접 설정 후 `player_attack_bag.dice.size()`/면 개수/골드/skill_flags가 입력한 값 그대로인지.

  **H-4. 진입점 + 마무리 — 완료**
  - 캐릭터 선택 화면(`character_select`)에 눈에 띄지 않는 작은 "테스트 전투" 버튼(우상단 업적
    버튼 옆, 정식 플레이 흐름을 방해하지 않게)을 추가해 H-2 화면으로 진입, 설정 화면에서 "뒤로"
    로 돌아옴. (정식 빌드에서 숨길 수 있게 `RunState`나 상수 한 곳(`TEST_BATTLE_ENABLED`)으로
    on/off 가능하게.)
  - `docs/DESIGN.md`에 "테스트 전투 모드" 절 추가(무엇을 고를 수 있는지, 진행도를 안 건드린다는
    원칙, 진입 방법). QA 캡처: 설정 화면(스크롤 포함), 보스 전투 진행 화면, 결과 화면. 가능하면
    `scripts/qa_shot.sh`로 "설정 → 전투 시작 → 강제 승리 → 설정 복귀" 한 사이클을 자동 재현하고
    그 뒤 업적/진행도 불변을 확인.
  - (나중에, 이 항목 범위 밖) [대형 기획 7] F-5의 성장 정책이 구현되면 H-3 프리셋을 그 정책
    곡선과 일치시키면 좋음 — 지금은 잠정 프리셋.

- [처리됨 - 2026-10-08] 2026-10-06 [대형 기획 5] QA 보강 + 직업별 스킬 다양화 +
  잠금 정보 공개.
  사용자 지시 원문: "일감으로 기록해서 전부 순서대로 진행해줘. 그 밖에 직업별 보유
  스킬도 다양화할 필요가 있고, 잠긴 상태에서는 어떻게 해야 해금하는지, 잠겼어도 해당
  스킬이 뭔지는 알 수 있어야 함." (배경: 자체 QA가 "시작 스킬 수집가/강철 방비가 '정예'
  조건문 안에 중첩돼 영원히 발동 안 하던 버그"를 회귀 스위트 전체 PASS 상태에서
  놓쳤음 — 테스트가 "플래그가 들어갔는가"까지만 보고 "전투 계산 결과가 실제로
  바뀌는가"는 안 봤기 때문. 또 각 조각은 따로 검증했지만 "런 시작→최종 클리어→업적
  해금→다음 런에서 새 시작 스킬 선택"을 이어서 돌린 테스트는 없고, 7캐릭터 밸런스
  수치는 한 번도 측정한 적이 없음.)

  → **F-1~F-4 전체 완료.** F-1(2026-10-06)/F-2(a)/(b)/(c)(각각
  2026-10-06/2026-10-06/2026-10-07)/F-3(1~3번째 조각, 2026-10-07)에 이어,
  G-1~G-9([대형 기획 6])도 2026-10-07에 전체 완료돼 F-4 착수 조건이
  갖춰졌다. F-4a(헤드리스 시뮬 경로)는 2026-10-07, F-4b(시뮬 러너 —
  신규 `code/qa/balance_sim.gd`, 캐릭터 7종×시작 스킬 3슬롯×{라운드1~3×
  일반 방0~4(보스 포함)+정예 방1~3} 504개 조합×100판, 원자료
  `qa_out/balance_sim_raw.tsv`에 저장됨)는 2026-10-08, **F-4c(보고서 —
  신규 `code/qa/balance_report.gd`가 원자료를 읽어 `docs/BALANCE_REPORT.md`를
  생성: 전체 평균 승률/턴수/HP + 전체 평균 대비 ±15%p 이상치 목록 +
  캐릭터×시작 스킬×방 상세표, 해석·조정 제안 없이 숫자만)도 2026-10-08에
  완료됐다 — [대형 기획 5] 전체 완료.** 자세한 내용은 `docs/STATUS.md`
  완료 기록 (167) 참고.**
  F-3(1번째 조각): "맹공"/"철벽"/"심호흡"(+)의 보너스 계산을 `combat_test.gd`의
  정적 함수(`_aggro_bonus()`/`_wall_bonus()`/`_deep_breath_bonus()`)로 분리해
  `dice_test.gd`가 물리 없이 실제 계산 결과(조건 충족 시 보너스 값, 그 값을
  다이스 배열에 적용한 결과)를 직접 검증하게 했다 — 이전까지는 이 세 스킬의
  보너스 적용 로직이 `_do_exchange()` 안에 인라인돼 있어 "조건식이 맞는지"만
  손으로 재현해 테스트했을 뿐 실제 적용값은 검증 불가능했다(완료 기록 153).
  F-3(2번째 조각): 나머지 시작 스킬 9종(확장/정예/수집가/강철 방비/선제/대비/
  과적/오뚝이/잡화점)도 같은 방식으로 정적 함수 9개로 분리해 `dice_test.gd`가
  실제 계산 결과를 직접 검증하게 했다 — 이로써 시작 스킬 13종 전부가 "조건만
  손으로 재현"이 아니라 프로덕션 함수 호출로 검증됨(완료 기록 154).
  F-3(3번째이자 마지막 조각): 재굴림형 스택(광기/수호 심화, 연쇄 폭발/방어)의
  "스택 적립→보너스 턴 전환" 로직을 `_update_stack_progress()`로 순수
  함수화해 단위 테스트를 추가하고(spare_die(+)/charm_flip/juggle_swap 효과
  자체는 이미 더 이전 커밋에 검증이 있었음을 확인), 새 런 시작→라운드1 보스
  격파(r1/슬롯1 해금)→최종 클리어(clear/슬롯2 해금)→해금된 시작 스킬로 새
  런 시작까지 이어지는 전체 흐름(E2E) 테스트를 견습 모험가+곡예사 2종으로
  추가했다(완료 기록 155) — **F-3 전체 완료**, 상세는
  `docs/STATUS.md` "완료 기록 (155)" 참고.
  F-1: `SkillPool.unlock_requirement()` 신설 + `character_select.gd`가 잠긴
  슬롯도 클릭 가능하게(미리보기, chosen id는 불변) 바꿨다(완료 기록 149).
  F-2(a): 시작 스킬 슬롯 1의 해금 조건을 "최종 클리어"에서 "해당 캐릭터로
  첫 던전(라운드 1) 클리어"로 앞당기는 3단 사다리 1단계 — 업적 `r1_<id>` 7종
  신설, `unlock_requirement()`가 슬롯 번호로 분기, 기존 `clear_<id>` 해금
  세이브를 위한 마이그레이션은 신규 `SkillPool.is_slot_requirement_met()`에
  모았다(완료 기록 150). F-2(b): 신규 시작 스킬 원형 7종(선제/대비/황금손/
  과적/오뚝이/승부사/잡화점)을 `STARTING_SKILLS`에 데이터로 추가하고 캐릭터당
  슬롯 2로 배정, UI는 기존 동적 구조 덕분에 코드 수정 없이 3칸으로 늘어남
  (완료 기록 151). F-2(c): 원형 7종 전부 실제 전투/이벤트 효과 배선
  (`combat_test.gd`/`event.gd`) + 효과 단위 검증(`dice_test.gd`) — 배선 중
  "수집가"/"강철 방비" 블록 안에 신규 스킬 8개가 중첩돼 발동 안 하던 버그를
  발견해 수정했고(2026-09-17 (138) 버그와 같은 유형), "황금손"/"잡화점"/"승부사"
  조건 계산을 정적 함수로 분리해 물리 없이 계산 결과를 직접 검증한다(완료
  기록 152). `docs/DESIGN.md`의 시작 스킬 표도 7×3으로 갱신됨(F-2 원문 4번).
  자세한 내용은 `docs/STATUS.md` 완료 기록(149)/(150)/(151)/(152) 참고. 아래는
  F-1~F-4 원문 전문(사용 규칙상 요약하지 않고 그대로 보존).

  **실행 순서 = 번호 순서: F-1(잠금 정보) → F-2(스킬 다양화) → F-3(테스트 보강) →
  F-4(밸런스 시뮬).** 의도적으로 스킬 다양화(F-2)를 테스트/시뮬(F-3/F-4)보다 먼저
  한다 — 검증과 시뮬은 최종 설계(3단 사다리, 신규 스킬 7종)에 대해 돌려야 두 번
  일하지 않는다.

  **F-1 (실행 1번째, 완료됨). 잠긴 시작 스킬도 정체와 해금 조건이 보여야 한다**
  (`code/scenes/character_select.gd`의 `_make_starting_skill_slot()` 등)
  - 지금은 잠긴 슬롯이 `button.disabled = true`라 눌러도 아무 반응이 없고, 효과
    설명은 선택된 스킬 것만 보임 → **잠긴 슬롯도 클릭(포커스/숫자키 포함)하면
    "미리보기"로 효과 설명 + 해금 조건이 아래 설명란에 표시**되게 한다. 미리보기는
    `RunState.chosen_starting_skill_id`를 바꾸지 않는다(잠긴 스킬은 여전히 시작용으로
    선택 불가 — "던전 시작"은 항상 해금된 마지막 선택으로 진행). 잠긴 슬롯이 미리보기
    중이면 설명란 맨 위에 자물쇠 + "잠김" 배지, 해금 조건 줄은 눈에 띄는 색(노란 계열)
    으로 표시.
  - 해금 조건 텍스트는 **한 곳에서 만든다**: `skill_pool.gd`에 신규
    `static func unlock_requirement(character_id: String, slot_index: int) -> Dictionary`
    (반환 `{"achievement_id": String, "text": String}`, 슬롯 0은 `{"achievement_id":"",
    "text":"기본 해금"}`)를 두고, 지금은 슬롯 1 → `clear_<character_id>`,
    텍스트 "%s(으)로 최종 클리어(3라운드 전부)하면 해금" (캐릭터 이름은
    `CharacterProfiles.get_profile()`의 name). character_select.gd의 하드코딩된
    `"clear_" + id` 두 곳(285행/299행 근처)도 이 함수의 `achievement_id`를 쓰도록
    바꿔 단일 출처로 만든다 — F-2가 슬롯 규칙을 바꿀 때 이 함수 하나만 고치면 되게.
  - 업적 화면(`achievement_panel.gd`)에서도 해당 `clear_*` 업적 desc가 이미 조건을
    말해주지만, 거기에 "해금되는 시작 스킬: OOO" 한 줄을 덧붙여 양방향으로 연결(선택).
  - `dice_test.gd`: 잠긴 슬롯 클릭 시 chosen id가 안 바뀌는지, 미리보기 텍스트에
    스킬 effect 설명과 해금 조건 문구가 둘 다 들어있는지 검증 추가. QA 스크린샷
    `qa_out/character_select_starting_skill_locked_preview.png`로 겹침 없는지 확인.

  **F-2 (실행 2번째). 직업별 시작 스킬 다양화: 캐릭터당 3종 + 3단 해금 사다리**
  현재 캐릭터당 시작 스킬 2종(슬롯0 기본/슬롯1 최종 클리어 해금)이고, 6개 원형을
  여러 캐릭터가 돌려쓰다 보니 "직업별 개성"이 약하다. 아래로 확장한다.
  1. **해금 사다리를 3단으로**: 슬롯0 = 기본 해금 / **슬롯1 = 해당 캐릭터로 첫 던전
     (라운드 1) 클리어** — 신규 업적 `r1_<character_id>` 7종(`achievement_manager.gd`
     DEFINITIONS에 추가, title 예: "%s로 첫 던전 클리어", icon "milestone") /
     **슬롯2 = 해당 캐릭터로 최종 클리어** — 기존 `clear_<character_id>` 재사용.
     (사용자 원문이 "해당 캐릭터로 라운드 클리어하면 해금"이었으므로 이 배치가 원
     의도에 더 가깝다 — 슬롯1이 지금까지 최종 클리어에 걸려 있던 것을 라운드1
     클리어로 앞당기고, 최종 클리어는 새 슬롯2의 열쇠가 됨.)
     `r1_<id>` 해금은 `combat_test.gd`의 `_apply_room_advance()`에서 기존
     `round1_clear` 해금과 같은 시점(round_index==1일 때 보스 격파, advance_round() 전)에
     캐릭터 id별로 추가한다. **마이그레이션**: `clear_<id>`가 이미 해금돼 있는 기존
     세이브는 `r1_<id>`도 해금된 것으로 간주(최종 클리어는 라운드1 클리어를 포함) —
     `SkillPool.unlock_requirement()`/슬롯 해금 판정에서 "r1_<id> 또는 clear_<id>면
     슬롯1 해금"으로 처리하고, `unlock_requirement()`는 슬롯1 → r1_<id>(텍스트
     "%s(으)로 첫 던전(라운드 1)을 클리어하면 해금"), 슬롯2 → clear_<id>로 갱신.
     character_select.gd 슬롯 UI는 3칸으로 늘어나므로 3칸 가로 배치가 상세 패널
     폭(~600px)에서 겹치지 않는지 QA(좁으면 줄바꿈/축소).
  2. **신규 시작 스킬 원형 7종**(전부 기존 `DiceBag.apply_flat_bonus()`/RunState
     값만 쓰는 조건부 보너스 — 새 시스템 만들지 말 것, 배선 위치는 `combat_test.gd`
     `_do_exchange()`의 기존 시작 스킬 분기들 옆, `STARTING_SKILLS` 정의는
     `skill_pool.gd`, 기존 6원형과 같은 필드 패턴):
     - `start_vanguard` "선제"(광전사): **전투 첫 공격턴 한 번만** 공격 다이스 결과값 +2
       (`apply_flat_bonus(values, 2)`, 상한은 면 개수). 전투마다 초기화(기존 "심호흡"의
       1회성 플래그와 같은 방식 — 새 `player_vanguard_used` 변수).
     - `start_bulwark` "대비"(수호자): **전투 첫 방어턴 한 번만** 방어 결과값 +2 (선제와
       대칭, `player_bulwark_used`).
     - `start_wealth` "황금손"(견습 모험가): `RunState.gold` 30마다 공격 다이스 결과값
       +1, **최대 +2**(골드 60 이상이면 +2). 상점에서 골드를 아끼는 것 자체가 이득이
       되는 "골드 모으기" 축.
     - `start_overflow` "과적"(폭발병): 공격/방어 주머니 중 **MAX_DICE(6)에 꽉 찬 쪽**의
       결과값 +1 (두 쪽 다 꽉 차면 둘 다). "한쪽 주머니를 끝까지 채우는" 축(업적
       "가득 찬 주머니"와도 연결).
     - `start_second_wind` "오뚝이"(주술사): 전투 중 **플레이어 HP가 최대 HP의 절반
       이하**일 때 방어 다이스 결과값 +1 (고통을 받을수록 버티는 저주 컨셉).
     - `start_gambler` "승부사"(매혹사): 특수 이벤트 "위험을 감수하기"의 **DC를 1
       낮춘다**(`event.gd`의 DC 계산 지점에서 `max(2, dc-1)`, 최저 DC 2). 전투가
       아닌 이벤트 축 — "특수 이벤트 특화 직업" 아이디어 반영(2026-09-14 피드백).
     - `start_diverse` "잡화점"(곡예사): 공격+방어 다이스 중 **서로 다른 면 개수(D4/
       D6/D8 …)의 종류가 3종 이상**이면 공격/방어 결과값 전체 +1(곡예사의 "뒤섞기"
       컨셉 — 다이스 종류를 다양하게 모을수록 이득).
  3. **캐릭터별 최종 슬롯 배정(`character_ids` 필드로 표현, 순서 = 슬롯 순서)**:
     견습 모험가=[확장, 정예, 황금손] / 광전사=[맹공, 수집가, 선제] / 수호자=[철벽,
     강철 방비, 대비] / 폭발병=[맹공, 확장, 과적] / 주술사(shieldbearer)=[철벽, 정예,
     오뚝이] / 매혹사=[확장, 정예, 승부사] / 곡예사=[맹공, 수집가, 잡화점].
     `starting_skills_for_character()`가 이 순서를 보장하는지 확인하고, 필요하면
     원형 정의 배열 순서 또는 별도 `slot_order` 표로 명시적으로 고정할 것(암묵적
     배열 순서에 기대면 나중에 깨짐 — dice_test에 7캐릭터 × 3슬롯 정확한 id 검증 추가).
     한 이터레이션에 다 하기엔 크므로 (a) 업적 r1 7종+사다리/unlock_requirement 갱신,
     (b) 신규 원형 데이터 정의 + 슬롯 배정 + UI 3칸, (c) 원형 7종 전투/이벤트 배선을
     2~3개씩 나눠서 진행. 각 원형은 **효과 단위 검증(F-3 방식)** 까지 같이 추가.
  4. DESIGN.md의 시작 스킬 표(캐릭터×슬롯)를 7×3으로 갱신. 새 기믹/스킬 문구는
     전부 한글, 설명은 "조건 → 효과 (상한)" 형식으로 기존 문구와 맞춘다.

  **F-3 (실행 3번째). 테스트 보강: "플래그"가 아니라 "효과"를 검증 + 전체 흐름 테스트**
  - **효과 단위 테스트**: 시작 스킬 13종(기존 6+신규 7) 각각에 대해, `_do_exchange()`
    (또는 그 보정 부분을 순수 함수로 분리한 것)에 **고정된 주사위 값**을 넣고 "스킬
    없음 vs 스킬 있음(+조건 충족) vs 스킬 있음(+조건 미충족)" 세 경우의 최종 값이
    기대대로 달라지는지 검증. 핵심은 `skill_flags.has(...)` 확인이 아니라 **보정 후
    다이스 값/최종 데미지**를 비교하는 것 — 수집가/강철 방비 중첩 버그처럼 "플래그는
    들어갔지만 효과는 안 붙는" 유형을 잡기 위함. 같은 방식으로 기존 공용/고유/강화
    스킬(`deep_breath`/`spare_die`/`frenzy_deepen`… 및 "+" 판)도 효과 단위 검증이
    비어 있으면 같이 채울 것. 가능하면 `_do_exchange`의 보정 로직을 `DiceBag`/신규
    `code/systems/skill_effects.gd` 같은 순수 함수로 빼서 게임과 테스트가 같은 코드를
    쓰게 한다(테스트 전용으로 로직을 복붙하면 실제 게임과 어긋나므로 금지).
  - **전체 흐름(E2E) 테스트**: QA 훅/`GAME_QA_CALL`로 자동 재현 — 새 런 시작(캐릭터
    선택, 슬롯0) → 라운드1 보스 격파(r1 업적 해금 확인, 슬롯1 해금) → 최종 클리어(clear
    업적 해금, 슬롯2 해금) → 캐릭터 선택 화면 복귀 → 해금된 슬롯 선택 → 새 런 시작 →
    `RunState.skill_flags`에 그 시작 스킬이 들어갔고 실제 전투 한 판에서 효과가 적용되는지.
    7캐릭터 전부 돌릴 필요는 없고 **견습 모험가 + 곡예사(기믹이 런 시작 시 주머니를
    바꾸는 유형) 2종**이면 충분. 업적 저장 파일(`user://achievements.json`)은 테스트
    전후로 백업/복원해 사용자의 실제 진행도를 건드리지 않게 할 것(`_debug_reset_for_qa`
    사용 시 주의).
  - 결과는 `dice_test` 스위트의 새 섹션으로 추가하고 전체 PASS 유지.

  **F-4 (실행 4번째, 3개 이터레이션으로 쪼갤 것). 밸런스 자동 시뮬레이션**
  7캐릭터가 서로 비슷한 강도인지 측정한다 — **측정과 보고만 하고 수치 조정은 하지
  않는다**(조정은 보고서를 보고 사람이 결정).
  - F-4a: 전투 한 판을 **물리 다이스 없이** 계산하는 헤드리스 시뮬 경로 확보.
    실제 전투는 3D 물리로 다이스를 굴려 값을 얻으므로, 값 뽑기만 `randi()`(면 개수
    기준)로 대체하고 **나머지(기믹/스킬 보정/스택/몬스터 기믹/데미지 계산)는 게임과
    같은 코드**를 써야 한다 — F-3의 순수 함수 분리 결과를 재사용. 시뮬 전용으로 규칙을
    복붙하면 의미 없음. 신규 `code/qa/balance_sim.gd`(+ qa_shot.sh로 실행 가능한 방식,
    기존 dice_test처럼 `scripts/qa_shot.sh balance_sim`).
  - F-4b: 시뮬 러너. 캐릭터 7종 × **시작 스킬 슬롯 전부(해금 가정)** × 방 인덱스 0~4
    (라운드1, 기본 몬스터 5종 순서 그대로) × 각 200판 — 아이템/상점 없이 **시작
    구성 그대로**의 기준선 + (선택) "방마다 다이스 1개 추가" 같은 단순 성장 정책 1종.
    출력: 승률, 평균 남은 HP, 평균 전투 턴 수.
  - F-4c: 결과를 `docs/BALANCE_REPORT.md`에 표로 정리(캐릭터×스킬×방), 전체 평균 대비
    ±15%p 이상 벗어나는 조합을 "이상치"로 표시, 그리고 **해석은 쓰지 말고 숫자와
    이상치 목록만**(해석/조정 제안은 사람이 하거나 다음 지시로). 시뮬 재현 가능하게
    난수 시드를 고정/기록. STATUS.md에는 BALANCE_REPORT.md 위치와 요약 한 줄만.
  - 시뮬이 느리면 판 수를 줄여도 되지만(최소 100판) 줄였다면 보고서에 명시.

- [처리됨 - 2026-10-07] 2026-10-06 [대형 기획 6] 몬스터 대개편: 계열(패밀리) +
  대형 몬스터 풀 + 정예 방 + 라운드별 보스 2종.

  → **G-1~G-9 전체 완료(2026-10-07)**(상세는 `docs/STATUS.md` 완료 기록
  (156)/(157)/(158)/(159)/(160)/(161)/(162)/(163)/(164) 참고 — (155) 이하는
  `docs/STATUS_ARCHIVE.md`로 이동됨). G-6으로
  `MonsterCatalog.build_monster_plan()`이 라운드×방 몬스터를 런 시작마다
  미리 뽑아 `RunState.monster_plan`에 저장하고, `combat_test.gd`의 신규
  `_monster_config_for_plan()`이 이를 읽어 몬스터를 고르며 난이도 공식도
  `room_index+(round_index-1)*3`으로 라운드를 반영한다 — 이제 정상
  플레이(QA 환경변수 없이)에서 G-5가 채운 신규 16종을 포함한 일반 20종
  로스터 전체를 만날 수 있다(기존 `legacy_cycle_monster()` 5종 고정 순환은
  QA 훅(GAME_QA_ROOM_OVERRIDE/테스트 직접 호출) 전용으로 범위가 좁혀졌을
  뿐 동작은 그대로 보존됨). G-7로 정예 8종(`MonsterCatalog`에 `tier="elite"`
  로 추가, 전부 스킬 2개+hp_mult 1.5+공격 다이스+1 공식) +
  `RunState.elite_plan`(`build_elite_plan()`으로 라운드마다 방 1~3에 중복
  없이 배정) + 던전 맵 "정예 전투" 선택지(35% 확률, 빨간 테두리)를 추가해
  정상 플레이에서도 정예를 실제로 만날 수 있다. 원문의 "다크 나이트를
  정예로 재배정"은 기존 id(`dark_knight`)를 바꾸는 대신 같은 이름·같은
  1번째 스킬을 쓰는 새 id `dark_knight_elite`로 구현했다(레거시 QA 경로의
  이름 고정 회귀 테스트를 깨지 않기 위해 — 상세 이유는
  `code/systems/monster_catalog.gd` G-7 주석). 승리 보상은 골드 ×2 +
  `EliteRewardPool`(A급 이상 카드 중심)로 "일반 전투보다 크게" 구현했다.
  **G-8로 보스 6종(라운드당 2종, `tier="boss"`)을 추가하고
  `build_monster_plan()`의 마지막 방(보스) 자리를 "일반 풀에서 무작위"
  대신 "그 라운드의 보스 후보 2종 중 run_seed로 고정된 하나"로 바꿨다.
  각 보스는 전용 스킬 2~3개 + HP 절반 이하에서 1회 발동하는 2페이즈
  (순수 함수 `combat_test._boss_phase2_activation()` — 고블린 왕은 기존
  스킬 강화, 나머지 5종은 새 스킬 1개 추가) + 초상화 1.25배 확대를
  갖는다(계열 아이콘 왕관 오버레이는 G-1에서 이미 `is_boss`에 연동돼
  있어 추가 작업 불필요).**
  **G-9(2026-10-07)로 던전 맵의 "전투"/"정예 전투" 선택지(버튼 + MapStrip
  칩)에 다음 몬스터의 계열 아이콘을 미리 보여주고(`dungeon_map.gd`의
  `_monster_profile_for_room()`/`_elite_profile_for_room()`이
  `RunState.monster_plan`/`elite_plan`을 읽어 미리보기와 실제 결과가
  어긋나지 않음), `docs/DESIGN.md`의 몬스터 절을 계열×등급 카탈로그 표로
  갱신했다. 이로써 [대형 기획 6] G-1~G-9 전체 완료.**
  G-1:
  `code/systems/monster_catalog.gd`(`MonsterCatalog`)에 계열 4종(`FAMILIES`)과
  기존 몬스터 5종(`MONSTERS`)을 데이터로 옮기고, `code/scenes/family_icon.gd`
  (`FamilyIcon`)로 계열 아이콘을 그려 전투 화면 몬스터 HP 라벨 옆에 표시했다.
  G-2: 신규 `code/systems/monster_skills.gd`(`MonsterSkills`)에 훅 4개
  (on_combat_start/modify_monster_roll/modify_player_roll/on_damage)를 만들고
  기존 4종 기믹(anger_stack/fixed_value/min_max_only/steady_guard)을 그
  구조로 옮겼다. G-3: 인간형 프리미티브 armor(n)/guard_up/counter(n) +
  부정형 프리미티브 sticky/seal/dull/numb 7종을 `MonsterSkills`/`code/
  systems/dice_bag.gd`에 구현했다. G-4: 야수형 프리미티브 pounce(n)/
  bloodlust + 언데드형 프리미티브 drain/revive/chill 5종을 추가로
  구현했다(수치는 전부 잠정값 — F-4 시뮬로 조정). G-5: `monster_catalog.gd`
  `MONSTERS`에 신규 16종(인간형 아머 고블린/방패 고블린/산적/경비병, 부정형
  독 슬라임/유령/그림자/안개, 야수형 늑대/광견/멧돼지/독거미, 언데드형
  구울/좀비/해골 궁수/망령 병사)을 추가해 G-3/G-4가 만든 12종 프리미티브를
  INBOX.md G-5 표대로 실제 몬스터에 배정했다(계열당 5종 로스터 완성, 총
  21개 = 20종 로스터 + 아직 정예로 안 옮겨간 다크 나이트). **기존 5종
  (슬라임/고블린 포함)의 skills는 의도적으로 그대로 뒀다** — 원문은
  슬라임→sticky/고블린→armor(1) 재배정도 원했지만, 회귀 테스트와 실제
  던전 순환에 바로 영향을 줘 범위가 커서 G-6(던전 순환 로직 자체를
  "런 몬스터 계획"으로 교체하는 단계)으로 미뤘다(이유 상세는
  `monster_catalog.gd` 상단 주석). G-1~G-4까지는 지시대로 "전투 동작을
  바꾸지 않는다"를 지켜 기존 dice_gimmick 적용 로직/스케일링 공식/로그
  문구(수치)가 전혀 안 바뀌었다(G-3/G-4가 만든 12종은 그때까지 아무 몬스터도
  안 써서 전부 no-op) — 다만 G-4 작업 중 "몬스터 공격턴 값 보정은 데미지
  계산 전에 호출해야 실제 반영된다"는 잠재 버그를 발견해 고치면서, anger_
  stack 관련 로그("분노 스택 ...") 한 줄의 출력 **순서**만 데미지 로그보다
  앞으로 바뀌었다(수치는 그대로). G-5는 신규 16종에 한해 처음으로 "실제
  동작하는" 몬스터 데이터를 만들었지만, 던전 순환 자체는 여전히 기존 5종만
  쓰도록 `legacy_cycle_monster()`로 호환을 지켜(동작 보존) 신규 16종은
  G-6 전까지 `GAME_QA_MONSTER_ID` QA 훅으로만 확인 가능하다. `dice_test.gd`의
  신규 검증(각 단계별)으로 room 0~9 전부에서 기존과 동일한 결과가 나오는지
  + G-3/G-4 12종의 계산 결과(게이팅, 1회 제한, 동시 적용 시 중복 집계
  없음 포함) + G-5 카탈로그 규모/신규 프리미티브 적용 결과(amount
  파라미터가 실제 계산값을 바꾸는지)까지 확인했다. 다음은 **G-6**(런 시작
  몬스터 계획 + 라운드 스케일링 — `RunState.monster_plan` 신설, 20종
  풀에서 중복 없이 뽑기, `legacy_cycle_monster()` 순환 완전 제거, 보류해둔
  슬라임/고블린 재배정도 함께 처리하는 게 안전)부터 순서대로. 아래는 원문
  전문(사용 규칙상 요약하지 않고 그대로 보존 — G-1~G-9 전부 끝나면
  "처리됨"으로 옮기면서 정리).

  사용자 지시 원문: "몬스터가 각각 달라야지 않겠나. 몬스터가 좀 더
  다양해야 할 듯. 그 중에서도 계열은 어느 정도 맞춰서, 고블린 계열은 좀 비슷한 스타일의
  스킬(전투)을 갖도록. 같은 계열인지는 알아야 하니, 상대할 때 이름 쪽에 아이콘으로
  통일성을 갖추자. 예: [인간형 아이콘] 고블린, [인간형 아이콘] 아머 고블린 = 인간형은
  방어 관련 무언가를 함. [부정형 아이콘] 슬라임, [부정형 아이콘] 유령 = 이들은 주사위에
  무언가를 함. 계열을 만들고 거기에서 파생되는 몬스터를 여러 종 만들자. 목표로는
  스테이지마다 모두 다른 몬스터들이 등장해야 함. 다음 회차에서는 또 다른 몬스터들도
  있어야 하니 넉넉한 풀이 필요함. 보스도 보스 전용으로 별도 무언가가 필요할 듯. 각
  라운드마다 보스 2종, 보스 등장은 랜덤. 노멀 풀과 정예 풀에는 각각 몬스터들이 여러
  종류 필요함."
  (현재 상태: 몬스터는 5종뿐이고 `combat_test.gd`의 `MONSTER_PROFILES`를
  `rooms_cleared % 5`로 순서대로 돌려 쓴다 — 라운드 2·3도 같은 5종이 같은 순서/같은
  스탯으로 나오고 보스는 5번째 방 다크 나이트에 스탯만 얹은 것. 정예 전투는 없음.)
  이미 사람이 설계 결정까지 해둔 것이다 — "사람 설계 결정 필요"로 보류하지 말고 **G-1 →
  G-9 순서로 한 이터레이션에 한 조각씩** 진행. 진행 상황은 STATUS.md에 "G-n 완료"로 남기고
  전부 끝나면 "처리됨"으로 옮길 것. **실행 순서: [대형 기획 5]의 F-2, F-3을 먼저 끝낸 뒤
  G-1~G-9, 마지막에 F-4(밸런스 시뮬)** — F-4 시뮬은 최종 몬스터 풀/라운드 스케일링/정예/
  보스까지 포함해서 측정해야 의미가 있으므로 G가 끝난 뒤에 돌린다(F-4a~c의 "기본 몬스터
  5종 × 방 0~4"는 G 완료 후 "계획된 몬스터 + 정예 + 보스, 라운드 1~3"으로 범위를 넓힐 것).

  **원칙(전 단계 공통)**: 몬스터 수십 종을 각각 코드로 짜지 않는다 — **데이터 표 +
  재사용 가능한 "몬스터 스킬 프리미티브"** 로 만든다. 일반 몬스터 = 프리미티브 1개,
  정예 = 2개, 보스 = 3개 + 2페이즈. 몬스터 스킬 로직은 `combat_test.gd`에 흩어 넣지 말고
  **순수 함수**(입력 값 배열 → 출력 값 배열/상태 변화)로 `code/systems/monster_skills.gd`에
  모아 테스트가 같은 코드를 쓰게 한다(F-3의 "효과를 검증" 원칙 — 모든 새 스킬은 "스킬
  있음/없음의 계산 결과가 달라지는가" 테스트를 같이 추가).

  **G-1. 계열 + 몬스터 카탈로그 + 계열 아이콘 (동작 변경 없음)**
  - 신규 `code/systems/monster_catalog.gd`(`MonsterCatalog`): `FAMILIES`(id/이름/설명)와
    `MONSTERS`(id, name, family, tier("normal"|"elite"|"boss"), color, skills(스킬 id+
    파라미터 목록), hp_mult, personality 한 줄). 지금 `MONSTER_PROFILES` 5종을 여기로
    옮기되 **이 단계에서는 전투 동작을 바꾸지 않는다**(기존 gimmick 그대로 유지). 계열 배정:
    슬라임=부정형 / 고블린=인간형 / 해골 전사=언데드형 / 오크=야수형 / 다크 나이트=인간형.
  - 계열 4종: **인간형**(방어/장비 계열), **부정형**(플레이어 주사위를 건드림), **야수형**
    (공격/폭딜 계열), **언데드형**(흡수/부활/지속 계열). 5번째 계열은 만들지 않는다(필요해지면
    나중에).
  - 신규 `code/scenes/family_icon.gd`(`FamilyIcon`, `skill_icon.gd`/`reward_icon.gd`와 같은
    절차적 `_draw()` 패턴): 인간형=방패, 부정형=물방울, 야수형=발톱/송곳니, 언데드형=해골.
    보스는 아이콘 위에 작은 왕관 오버레이(보스 단계에서). 전투 화면의 몬스터 이름 라벨
    **앞**에 계열 아이콘 + 이름("[아이콘] 고블린") 표시. `dice_test.gd`에 "카탈로그의 모든
    family 값이 FamilyIcon.CATEGORIES에 존재" 검증(스킬 아이콘 검증과 같은 패턴).

  **G-2. 몬스터 스킬 프레임워크 + 기존 4종 이식 (동작 보존)**
  - `monster_skills.gd`에 훅 4개: `on_combat_start(state)`(전투당 1회 상태 초기화),
    `modify_monster_roll(values, state, ctx)`(몬스터 자신의 굴림 보정),
    `modify_player_roll(values, state, ctx)`(플레이어 굴림 보정 — 부정형 계열), 
    `on_damage(state, ctx)`(피해 확정 후: 흡수/반사/부활 등). 기존 `anger_stack`/`fixed_value`/
    `min_max_only`/`steady_guard`를 이 구조로 옮긴다(몬스터 쪽 `dice_bag.gd` 헬퍼는 그대로
    호출). **이식 전후 같은 입력이면 같은 결과**임을 효과 테스트로 보장.

  **G-3. 인간형 + 부정형 프리미티브**(수치는 전부 잠정값 — F-4 시뮬로 조정)
  - 인간형(방어): `armor(n)` 몬스터 방어 합계 +n / `guard_up` 몬스터 HP가 절반 이하이면
    몬스터 방어 다이스 결과 +1 / `counter(n)` 플레이어 공격이 몬스터 방어에 완전히 막혀
    데미지 0이면 플레이어가 n 반사 피해 / `steady_guard`(기존).
  - 부정형(플레이어 주사위): `sticky` 플레이어 공격 다이스 중 **가장 높은 1개 -1**(최소
    1) / `seal` 플레이어 공격 다이스 중 **가장 낮은 1개를 0으로** / `dull` 플레이어
    다이스 중 **최댓값 면이 나온 다이스는 전부 최댓값-1로**(폭발/수호 스택 캐릭터의 스택
    조건을 약화 — 의도된 카운터) / `numb` 플레이어 **방어** 다이스 중 가장 높은 1개 -1.
    (`modify_player_roll`은 "공격턴/방어턴" 구분 ctx를 받아 해당하는 턴에만 적용.)

  **G-4. 야수형 + 언데드형 프리미티브**
  - 야수형(공격): `anger_stack`/`min_max_only`(기존) / `pounce(n)` 전투 첫 몬스터 공격 +n /
    `bloodlust` 몬스터 HP 절반 이하부터 몬스터 공격 다이스 결과 +1.
  - 언데드형(지속): `fixed_value`(기존) / `drain` 몬스터가 입힌 피해의 절반(내림)만큼 HP
    회복(최대 HP 초과 불가) / `revive` **전투당 1회**, HP 0이 되면 최대 HP의 30%로 부활
    (부활 시 로그/연출 한 줄) / `chill` 플레이어 방어 다이스 중 가장 높은 1개 -1(부정형
    numb과 겹치므로 chill은 "공격 다이스 중 가장 높은 1개 -1"로 구분해도 됨 — 구현자가
    둘이 같은 효과가 되지 않게만 정할 것).

  **G-5. 일반 몬스터 20종 데이터 (계열당 5종)** — 이름 | 스킬 | 비고(수치는 잠정값)
  - 인간형: 고블린(armor 1) / 아머 고블린(armor 2) / 방패 고블린(guard_up) / 산적(counter 1)
    / 경비병(steady_guard). *고블린 일가는 전부 방어 스킬 — "같은 계열은 비슷한 스타일"*
  - 부정형: 슬라임(sticky) / 독 슬라임(sticky, 몬스터 공격 +1) / 유령(seal) / 그림자(dull) /
    안개(numb)
  - 야수형: 늑대(pounce 3) / 광견(anger_stack) / 오크(min_max_only) / 멧돼지(bloodlust) /
    독거미(pounce 2, 방어 낮음)
  - 언데드형: 해골 전사(fixed_value) / 구울(drain) / 좀비(HP ×1.4, chill) / 해골 궁수(공격
    다이스 +1, 방어 낮음) / 망령 병사(drain, 공격 낮음)
  - 몬스터별 `color`는 서로 구분되게 새로 배정, `personality` 한 줄씩. 초상화 placeholder
    (`monster_portrait_placeholder.gd`)에 `family` 매개변수를 추가해 계열별 실루엣 장식
    (인간형=투구/귀, 부정형=뿔 없이 물방울 하단, 야수형=귀+송곳니, 언데드=눈구멍) 최소 구분.
    **이 단계에서는 아직 풀 뽑기 로직 없이** 카탈로그만 채우고, 전투 화면 QA 캡처용 훅으로
    몬스터 id를 직접 지정해 몇 종을 실제로 띄워 보고 스킬이 효과 있는지 확인.

  **G-6. 런 시작 몬스터 계획 + 라운드 스케일링**
  - `RunState`에 `monster_plan` 신설: `reset_run()`에서 라운드(3) × 방(0~3, 전투 4칸)의
    일반 몬스터를 **일반 풀(20종)에서 한 판 안에서 중복 없이** 미리 뽑아 저장(12종 사용).
    가능하면 같은 계열 **연속 2번 금지**. 난수는 런 시작 시 시드를 `RunState.run_seed`로
    저장해 재현 가능하게(QA/시뮬용). `combat_test.gd`는 `rooms_cleared`/`round_index`로
    계획을 조회해 해당 몬스터를 만든다(`MONSTER_PROFILES % 5` 순환 제거).
  - **난이도 곡선**: `effective_difficulty = rooms_cleared + (round_index - 1) * 3`을 지금의
    `room_index` 대신 기존 스케일링 공식(공격/방어 다이스 개수, HP, 몬스터 다이스 면 수
    D4→D6→D8)에 넣는다. 개수는 MAX_DICE(6) 상한, 면 수는 D8 상한(필요 시 D10은 F-4 이후).
    몬스터 `hp_mult` 반영. 전부 잠정값 — F-4가 측정.
  - 기존 `GAME_QA_ROOM_OVERRIDE` QA 훅은 계획을 우회해 "그 난이도 인덱스의 임의 몬스터"를
    만들도록 호환 유지(기존 스크린샷/테스트 안 깨지게).

  **G-7. 정예 전투 방 + 정예 풀 8종**
  - 던전 맵에 새 방 종류 "정예 전투": 방 1~3에서 확률(잠정 35%)로 일반 전투 **옆에 추가
    선택지**로 노출(상점/이벤트 노출 로직과 같은 결정적 방식). 전용 아이콘(해골+불꽃 느낌,
    reward_icon/범례에 항목 추가 — 던전 맵 범례 문구도 갱신), 버튼에 빨간 테두리.
  - 정예 몬스터는 `monster_plan`에 방별로 같이 미리 뽑아 둠(정예 풀에서 중복 없이). 정예 =
    스킬 2개 + hp_mult 1.5 + 공격 다이스 +1. **보상은 일반 전투보다 커야 함**: 승리 보상
    카드 후보를 A급 이상 중심으로(기존 등급 시스템 재사용) + 골드 ×2. 전투 화면에 "정예"
    배지.
  - 정예 풀 8종: 인간형 — 다크 나이트(steady_guard + armor 2) / 고블린 족장(armor 2 +
    counter 1). 부정형 — 젤라틴 큐브(sticky + dull) / 망령(seal + numb). 야수형 — 오크 투사
    (min_max_only + bloodlust) / 암흑 늑대(pounce 3 + anger_stack). 언데드형 — 해골 기사
    (fixed_value + drain) / 리치 견습생(revive + chill).

  **G-8. 보스 6종 (라운드당 2종, 등장은 라운드 시작 시 랜덤)**
  - `monster_plan`이 라운드마다 보스 후보 2종 중 하나를 `run_seed`로 결정(런 안에서 고정).
    보스 = 해당 방(5번째 방)의 몬스터, 기존 보스 규칙(공격 +2/방어 +1/HP ×2)은 유지하되
    **전용 스킬 3개 + 2페이즈**(HP 50% 이하가 되는 순간 로그 "보스가 격노했다!" + 추가 스킬
    1개 활성화) + 전용 색/초상화 크기(일반의 1.25배) + 계열 아이콘에 왕관 오버레이.
  - 라운드1: **고블린 왕**(인간형: armor 2, guard_up, counter 2 / 2페이즈 armor +2) ·
    **점액 군주**(부정형: sticky, seal, 몬스터 공격 +1 / 2페이즈 dull)
  - 라운드2: **해골 장군**(언데드: fixed_value, drain, chill / 2페이즈 revive) ·
    **광란의 마수**(야수: anger_stack, pounce 3, bloodlust / 2페이즈 min_max_only)
  - 라운드3: **타락한 기사단장**(인간형: steady_guard, armor 3, counter 2 / 2페이즈 bloodlust류
    공격 +1) · **공허의 눈**(부정형: dull, seal, numb / 2페이즈 sticky)
  - 보스 승리 시 기존 라운드 진행/최종 클리어 로직 그대로. 업적 연동은 불필요.

  **G-9. 마무리: 맵 미리보기 + 문서**
  - 던전 맵의 "전투" 선택지 옆에 **다음 몬스터의 계열 아이콘**을 보여준다(어떤 계열을 상대할지
    알고 방을 고르게 — 이름까지 노출할지는 구현자가 정해도 됨, 정예는 정예 아이콘). 상점/이벤트
    와 달리 전투는 스포일링 문제가 없으므로 노출.
  - `docs/DESIGN.md`의 몬스터 절을 카탈로그 표(계열×등급: 이름/스킬/설명)로 갱신, 계열 의미
    ("인간형=방어, 부정형=주사위 조작, 야수형=공격, 언데드형=지속")를 명시.
  - STATUS.md에 풀 규모(일반 20/정예 8/보스 6)와 잠정 수치 목록을 남겨 F-4가 참조하게 함.
  - (참고: 몬스터별 아트/프롬프트는 이 항목 범위가 아님 — 사람이 따로 에셋 체크리스트를 갱신)

---

- [처리됨 - 2026-09-29] 2026-09-29 (기획자 결정) `docs/STATUS.md` "알려진
  이슈"의 "주술사(구 방패병)의 시작 스킬 슬롯 1 '정예'(`start_lean`)가
  이론상 절대 발동하지 않는 죽은 선택지" — 제시된 3가지 해결안 중 (a) 임계값
  완화로 결정: "정예"의 조건을 "공격+방어 다이스 합계 <= 6"에서 "<= 7"로
  한 단계 늘린다.

  → **완료됨.** `code/scenes/combat_test.gd`의 `_do_exchange()` 안 "정예"
  (`start_lean`) 분기 2곳(공격턴/방어턴)의 `<= 6` 비교를 `<= 7`로 바꾸고
  로그 문구("합계 6개 이하"→"합계 7개 이하")도 갱신했다.
  `code/systems/skill_pool.gd`의 `start_lean` 항목 `description`도 "6개
  이하"→"7개 이하"로 갱신. `code/scenes/dice_test.gd`의 (d) 회귀 테스트를
  새 임계값에 맞춰 다시 썼다 — 견습 모험가 기본(합계 6, 발동)에 이어
  다이스 1개 추가(합계 7, 여전히 발동 유지)/2개 추가(합계 8, 발동 꺼짐)
  두 단계로 나눠 검증하도록 확장(기존엔 1개 추가만으로 바로 꺼지는지
  검증했는데 이제 그 지점에서는 켜져 있어야 하므로 검증 지점 자체를
  다시 설계함). `docs/DESIGN.md`의 "시작 스킬 선택([미니 기획 E])" 절
  "정예" 설명을 7개 이하로 갱신하고, 해결된 "알려진 이슈" 단락 자체를
  삭제했다. `bash scripts/qa_shot.sh dice_test` 전체 PASS(신규 (d) 검증
  포함), `scripts/qa_shot.sh combat_test`로 전투 화면 크래시/겹침 없음도
  확인(순수 조건 분기 변경이라 레이아웃 영향 없음). `docs/STATUS.md`의
  해당 "알려진 이슈" 항목도 삭제했다. docs/STATUS.md 완료 기록(최신 항목)
  참고.

- [처리됨 - 2026-09-24] 2026-09-24 방패병이 수호자랑 겹치는데 빼고, 3개의
  캐릭터 아이디어를 더 내줄래? 이어서 스킬 작업까지 이터레이션으로 해주고,
  외형 프롬프트를 추가해줘. 컨셉이랑 어울리면 좋겠는데, 추가하면 좋겠는
  캐릭터는 음침 거유 캐릭터랑, 섹시하고 도발적인 캐릭터, 나머지 하나는
  적당히 비어있는 포지션에 재미요소 맞춰서 해봐.

  → **전체 완료(2026-09-24, A/B/C/D 1~7번).** A(방패병→주술사 리스킨)/
  B(매혹사)/C(곡예사)는 (140)/(141)/(142), D-1~2(업적)/D-3(시작 스킬
  배정)/D-4(고유 스킬)는 (143)/(144)/(145), **마지막 D-5~7은 (146)에서
  완료** — D-5(`scripts/qa_shot.sh character_select`로 `qa_out/
  character_select.png`/`character_select_juggler.png` 재확인, 7종
  목록·상세 패널 겹침/잘림 없음), D-6(`docs/DESIGN.md`의 "플레이어블
  캐릭터" 표를 5종→7종으로 갱신, 매혹사/곡예사 행 추가), D-7
  (`character_portrait_placeholder.gd`가 `set_palette()`로 색만 받는
  범용 구조라 코드 수정 없이 매혹사/곡예사 초상을 자동으로 얻음을 확인).
  이걸로 [대형 기획 4] 완료 기준(A~D 전부)을 전부 충족해 이 항목을
  "처리됨"으로 옮긴다. docs/STATUS.md 완료 기록(146) 참고.
  D-4(2026-09-24, (145)): `skill_pool.gd`의 `UNIQUE_SKILLS`에 매혹사
  "매혹 심화"(`charm_amplify`)/곡예사 "곡예 앙코르"(`juggle_encore`)를,
  `UPGRADE_SKILLS`에 각각의 "+" 강화판을 INBOX.md 원문 예시 그대로 추가했다
  (사람 결정 대기 없이 진행). 매혹 심화: `dice_bag.gd`의
  `apply_charm_flip(values)`에 `count: int = 1` 매개변수를 추가(기존 호출부
  호환 유지) — charm_flip이 매 턴 뒤집는 다이스 개수를 1개(기본)→2개(매혹
  심화)→3개(매혹 심화+)로 늘린다. 곡예 앙코르: `run_state.gd`의
  `advance_round()`(라운드 전환 시점)에 `skill_flags.has("juggle_encore")`
  조건으로 `DiceBag.swap_random_dice()`를 한 번 더 호출(런 시작 1회뿐이던
  juggle_swap을 라운드가 바뀔 때마다 재발동) — "+"는 같은 전환에서 2회
  호출. 둘 다 새 메커니즘 없이 기존 헬퍼(`apply_charm_flip`/
  `swap_random_dice`)만 재사용했다. `combat_test.gd`의 기존 `charm_flip`
  분기에 "+ > base > 미보유" 우선순위로 count를 계산하는 3줄만 추가해
  실전 배선을 마쳤다(spare_die/spare_die_plus와 같은 우선순위 패턴).
  `UPGRADE_SKILLS` 배열 맨 끝(인덱스 7/8)에 추가해 기존 `dice_test.gd`의
  `UPGRADE_SKILLS[6]` 하드코딩 검증이 안 깨지게 했다. `dice_test.gd`에
  캐릭터 필터(매혹사/곡예사 전용 확인)·`apply_charm_flip(count=1/2/3)`
  실제 효과·`advance_round()` 재발동 검증을 추가하고 `UPGRADE_SKILLS` 개수
  하드코딩을 7→9로 갱신, `bash scripts/qa_shot.sh dice_test` 전체 PASS.
  화면 레이아웃 변경은 없어 `scripts/qa_shot.sh character_select`로 기존
  7종 목록이 정상 로드됨만 재확인. D-5(character_select QA)/D-6(DESIGN.md
  표 갱신)/D-7(초상 확인)은 "한 이터레이션에 다 하지 말 것" 지시대로 다음
  이터레이션으로 남긴다.
  D-3(2026-09-24, (144)): `skill_pool.gd`의 `STARTING_SKILLS`에서
  기존 원형 6종 중 4개의 `character_ids`에 매혹사/곡예사를 추가했다(새 원형은
  만들지 않음, 지시대로). 매혹사(공격/방어 D4x3/D4x3, 균형형, 기믹이 공수
  양쪽에 작용)는 원문 예시 그대로 "확장"(`start_expand`, 합계 8+)/"정예"
  (`start_lean`, 합계 6 이하)에 추가 — 시작 합계가 6이라 "정예"가 런 시작부터
  바로 발동하는 상태다. 곡예사(공격/방어 D4x3/D4x2, 가볍게 움직이는 컨셉)는
  "맹공"(`start_aggro`, 공격>방어)/"수집가"(`start_hoard`, 눈금 5개 이상)에
  추가 — 시작 다이스 구성 자체가 공격(3)>방어(2)라 "맹공"이 런 시작부터
  바로 발동한다(캐릭터 컨셉과 우연히 잘 맞아 슬롯 0으로 배치). `STARTING_SKILLS`
  배열 안에서의 등장 순서가 곧 슬롯 순서라(주석 참고), 매혹사는
  [확장(슬롯0), 정예(슬롯1)], 곡예사는 [맹공(슬롯0), 수집가(슬롯1)]이 된다.
  `combat_test.gd`의 6개 조건 분기는 전부 `RunState.skill_flags`만 검사하고
  캐릭터 id를 하드코딩하지 않는 구조라 전투 배선은 코드 수정 없이 그대로
  작동한다(확인만 함). `dice_test.gd`의 `_check_starting_skills` 기대값
  맵에 enchantress/juggler 두 항목을 추가해 슬롯 순서를 검증하고,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. `qa_out/character_select_
  juggler_skills.png`(곡예사 상세 패널, `_debug_select_juggler` 훅 사용)로
  "맹공"(선택됨, 금테)/"수집가"(자물쇠, 미해금) 두 슬롯이 겹침 없이 정상
  표시됨을 확인. D-4(고유 스킬 신설)/D-5(character_select QA)/D-6(DESIGN.md
  표 갱신)/D-7(초상 확인)은 지시대로 다음 이터레이션으로 남긴다.
  D-1~2: `achievement_manager.gd`의 `DEFINITIONS`에 기존 5종과 같은 패턴으로
  `clear_enchantress`("매혹사로 첫 클리어")/`clear_juggler`("곡예사로 첫
  클리어") 업적 2종을 추가했다. `combat_test.gd`의 실제 unlock 호출부
  (`_apply_room_advance()`)는 정적 목록이 아니라 `_character_clear_
  achievement_id(RunState.character_id)`로 `"clear_%s" % char_id`를 즉석에서
  조합하는 구조라 이미 7종 전부를 자동으로 커버하고 있었음(코드 수정 불필요).
  대신 `dice_test.gd`의 회귀 검증용 하드코딩 목록 `all_clear_ids`(5종만
  있었음)에 두 id를 추가해 "업적 정의가 7종 다 있는지" 검증을 갱신했다.
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. D-3(STARTING_SKILLS 배정)/
  D-4(UNIQUE_SKILLS 고유 스킬)/D-5(character_select QA)/D-6(DESIGN.md 표
  갱신)/D-7(초상 확인)은 "한 이터레이션에 다 하지 말 것" 지시대로 다음
  이터레이션으로 남긴다.
  **추가 지시(2026-09-24, 사람이 직접): A의 이름을 "침묵의 무녀"에서
  "주술사"로 바꾸고, "방어형"이라는 컨셉 표현은 빼달라고 함** — id/기믹
  (`guard_stack`)/수치는 그대로 두고 `name`을 "주술사"로, `desc`/`concept`
  문구에서 "방어형"/"인내형" 같은 방어 아키타입 표현을 빼고 저주·술식
  컨셉으로 재서술(예: "방어 다이스가 최댓값을 보일 때마다 저주 술식이
  쌓여..."). `achievement_manager.gd`의 `clear_shieldbearer` title/desc,
  `docs/DESIGN.md`의 캐릭터 표·초기 다이스 구성 절도 "주술사"로 함께
  갱신함(사람이 직접 처리, 이터레이션 커밋 아님). 아래 B/C/D 원문 설계의
  "침묵의 무녀"라는 이름은 이제 전부 "주술사"로 읽을 것 — 기믹/수치/id는
  그대로이니 D를 이어갈 이터레이션은 이 이름만 바꿔서 진행하면 된다.
  A: `character_profiles.gd`의 `id: "shieldbearer"` 항목에서 id/기믹
  (`guard_stack`)/attack_count(3)/defense_count(4)/event_die_sides(6)는
  전혀 건드리지 않고 `name`("방패병"→"침묵의 무녀")/`desc`/`concept`/
  `hair_color`/`dress_color`만 아래 지시된 문구 그대로 교체했고,
  `achievement_manager.gd`의 `clear_shieldbearer` title/desc 문구도
  갱신했다(id는 유지). `docs/DESIGN.md`도 동기화.
  B: `character_profiles.gd` PROFILES에 `id: "enchantress"`(매혹사,
  `gimmick: "charm_flip"`, 공격/방어 D4x3/D4x3) 항목을 추가하고,
  `dice_bag.gd`에 신규 `apply_charm_flip(values)`(그 턴 최저값 다이스 1개를
  최댓값으로 교체) 헬퍼를 추가, `combat_test.gd`의 `_do_exchange()`에
  런타임 분기를 걸어 플레이어 공격/방어턴마다 적용되게 배선했다(보너스
  1D20 임시 주머니에는 적용 안 되게 방어적으로 처리). `skill_icon.gd`에
  하트 모양 전용 아이콘도 추가해 자동 검증(`dice_test.gd`의
  `_check_skill_icons`)을 통과시켰다.
  C: `character_profiles.gd` PROFILES에 `id: "juggler"`(곡예사, `gimmick:
  "juggle_swap"`, 공격/방어 D4x3/D4x2) 항목을 추가하고, `dice_bag.gd`에
  신규 static `swap_random_dice(bag_a, bag_b)`(두 주머니에서 무작위
  다이스 하나씩 골라 통째로 맞바꿈) 헬퍼를 추가했다. juggle_swap은
  min_max_only류와 같은 "reset_run() 직후 1회 정적 적용" 패턴이라
  combat_test.gd가 아니라 `run_state.gd`의 `_apply_character_gimmick()`
  match 문에 분기를 걸었다(지시된 위치 그대로). `skill_icon.gd`에 교차
  화살표 아이콘도 추가해 자동 검증을 통과시켰다.
  `bash scripts/qa_shot.sh dice_test` 전체 PASS(신규 검증 포함),
  `qa_out/character_select.png`/`character_select_juggler.png`로 목록에
  새 이름/색(방패병→침묵의 무녀, 매혹사, 곡예사)이 정상 표시됨을 확인.
  D(공통 후속)는 다음 이터레이션이 이어갈 차례 — 아래 원문 설계를 그대로
  남겨둔다.
  docs/STATUS.md 완료 기록(140, 141, 142)/다음 할 일 큐 -1번 참고.

  **(기획자 결정 — 구체적 설계, [대형 기획 4] 캐릭터 로스터 개편: 방패병 리스킨 +
  신규 2종)**

  **A. 방패병 리스킨(삭제가 아니라 재사용)** — `character_profiles.gd`의
  `id: "shieldbearer"` 항목은 **id/gimmick("guard_stack")/attack_count(3)/
  defense_count(4)/event_die_sides(6)를 전부 그대로 유지**하고 `name`/`desc`/
  `concept`/`hair_color`/`dress_color`만 바꾼다 — id를 바꾸면
  `achievement_manager.gd`의 `clear_shieldbearer`, `skill_pool.gd`의
  `chain_guard`/`chain_guard_plus`(character_id: "shieldbearer"), `start_wall`/
  `start_lean`(character_ids에 "shieldbearer" 포함) 등 이미 이 id를 참조하는
  모든 곳을 다 고쳐야 해서 위험하고 불필요하다 — **겉모습(이름/설명/색)만
  "음침 거유" 컨셉으로 바꾸고 내부 id/기믹/수치는 절대 건드리지 않는다.**
  새 이름: **"침묵의 무녀"**. concept: "음침하고 말이 없는 무녀 — 방어 다이스가
  최댓값을 보여줄 때마다 수호 스택이 쌓임(기존 방패병 기믹과 완전히 동일, 이름만
  교체)." `achievement_manager.gd`의 `clear_shieldbearer` title도 "침묵의 무녀로
  첫 클리어"로 문구만 갱신(id는 유지).

  **B. 신규 캐릭터 "매혹사"** (id: `enchantress`, 섹시·도발적 컨셉) — 신규 기믹
  `charm_flip`: "그 턴에 굴린 다이스들 중 가장 낮은 값을 보인 다이스 딱 1개를
  그 다이스의 최댓값으로 바꾼다(공격턴/방어턴 모두 적용, 턴마다 1개만)." 구현:
  `dice_bag.gd`에 신규 `apply_charm_flip(values)` 헬퍼를 `apply_flat_bonus()`/
  `apply_steady_guard()`와 같은 패턴(원본 배열 안 건드리고 보정된 새 배열 반환)
  으로 추가 — `adjusted` 배열에서 `dice.size()` 범위 내 최솟값의 인덱스를 찾아
  `adjusted[i] = dice[i].size()`(그 다이스의 면 개수, 즉 최댓값)로 교체. 이건
  `steady_guard`(다크 나이트 몬스터 기믹)처럼 **런타임 매 턴 보정**이므로,
  `combat_test.gd`에서 `player_dice_gimmick == "steady_guard"`류를 체크하는
  것과 같은 위치에 `"charm_flip"` 분기를 추가해 공격/방어 양쪽 값 계산 직후
  호출한다. attack_count/defense_count: 3/3(균형형 — 매혹은 공수 어디에나
  작용하므로 몰빵 배분 불필요, 잠정값). hair_color/dress_color: 자주/붉은
  계열, 기존 5종과 안 겹치는 톤으로 잠정 배정.

  **C. 신규 캐릭터 "곡예사"** (id: `juggler`, 빈 포지션+재미요소) — 신규 기믹
  `juggle_swap`: "런 시작 시 1회, 공격 다이스 중 무작위 하나와 방어 다이스 중
  무작위 하나를 서로 맞바꾼다(다이스 객체 전체 — 면 구성/눈금까지 통째로 이동,
  개수(attack_count/defense_count)는 안 바뀜)." 이건 min_max_only/
  fixed_defense_die와 같은 **"reset_run() 직후 1회 정적 적용"** 패턴이므로,
  `run_state.gd`의 기믹 적용 match 문(`_apply_character_gimmick()`류)에
  `"juggle_swap"` 분기를 추가해 `player_attack_bag.dice`/
  `player_defense_bag.dice` 배열에서 무작위 인덱스를 하나씩 골라
  `dice[i]`끼리 교환한다(면 개수 통일된 시작 상태에서는 사실상 의미 없어
  보일 수 있지만, 다이스 개조 아이템으로 나중에 눈금/면 개수가 달라지면 이
  캐릭터는 "언제 어떤 다이스가 어느 역할로 굴러갈지 뒤섞여 있다"는 정체성이
  체감됨 — 매 전투가 아니라 런 시작 1회이므로 한 런 안에서는 고정). attack_count/
  defense_count: 3/2(가볍게 움직이는 느낌, 잠정값). hair_color/dress_color:
  알록달록한 서커스풍 — 노랑/보라 등 대비되는 톤 잠정 배정.

  **D. 공통 후속 작업** (B/C 둘 다 적용, 한 이터레이션에 다 하지 말 것):
  1. `character_profiles.gd` PROFILES에 두 항목 추가(B/C 각각 desc/concept 문구
     포함, 기존 5종과 같은 필드 구조).
  2. `achievement_manager.gd`에 `clear_enchantress`/`clear_juggler` 업적 추가
     (기존 `clear_<id>` 5종과 완전히 같은 패턴 — "최종 클리어(3라운드 전부)").
     `combat_test.gd`의 `_apply_room_advance()`에서 이 두 id도 함께 unlock되게
     기존 캐릭터별 unlock 목록에 추가.
  3. `skill_pool.gd`의 `STARTING_SKILLS`(6원형: 맹공/철벽/확장/정예/수집가/강철
     방비)에서 매혹사/곡예사에게 각 2종씩 `character_ids`를 추가 배정(새 원형을
     만들 필요 없음 — 매혹사는 공수 겸용이니 "확장"+"정예" 같은 범용 축, 곡예사는
     "수집가"+"확장"처럼 재미있게 배정해도 됨, 정확한 배정은 구현하는 사람이 컨셉에
     맞게 정해도 됨).
  4. `skill_pool.gd`의 `UNIQUE_SKILLS`/`UPGRADE_SKILLS`에 매혹사/곡예사 전용
     고유 스킬 1종씩("+" 강화판 포함) 추가 — 기존 5종처럼 "자기 기믹과 시너지"
     방향으로(예: 매혹사는 charm_flip 대상 다이스 개수를 1개->2개로 늘리는 스킬,
     곡예사는 juggle_swap을 런 시작뿐 아니라 라운드가 바뀔 때마다 재발동하는
     스킬 등 — 정확한 효과는 구현하는 사람이 기존 패턴에 맞춰 정해도 됨).
  5. `character_select.gd`/`.tscn`: 캐릭터가 5->7종이 되므로 목록(왼쪽 세로
     목록, 2단 레이아웃)이 7줄에서도 겹침 없이 스크롤/축소되는지 QA 확인 —
     레이아웃이 깨지면 그때 고칠 것(미리 큰 구조를 바꾸지 말고, 실제로 깨질 때만).
  6. `docs/DESIGN.md`의 캐릭터 표를 7종으로 갱신.
  7. `character_portrait_placeholder.gd`는 코드 수정 없이(hair_color/dress_color
     매개변수만 새로 넘기면 그대로 재사용됨) 매혹사/곡예사 placeholder 초상을
     자동으로 얻는다 — 확인만 하면 됨.
  완료 기준: A~D 전부 끝나면 이 항목을 "처리됨"으로 옮길 것. 진행 중에는 STATUS.md
  에 A/B/C/D-N 중 몇 번까지 끝났는지 남길 것.

- [처리됨 - 2026-09-17] 2026-09-17 다음 할 거리로, 직업별 여러 스킬을 만들고,
  시작할 때 시작 스킬을 하나 정하도록 하자. 최초에는 하나밖에 못고름. 나머지는
  전부 lock 걸려있음. 캐릭터별 업적 보상(해당 캐릭터로 라운드 클리어)하면
  해금되어, 다음 회차에서 다른 스킬을 선택할 수 있도록 선택지를 늘린다. 아직
  변경된 스킬을 보진 못했지만, 시작 스킬에 따라 게임 플레이 경험이나, 선택해야
  하는 주사위 밸류가 달라지면 좋을 듯함. 공격 덱에 투자하면 이득이라던가, 방어
  덱에 투자하면 이득이라던가, 주사위가 많아지면 좋거나, 반대로 덜 늘리면 좋거나,
  특정 재질로 바꾸면 좋거나, 눈금을 모으면 좋거나 등등...

  **(기획자 결정 — 구체적 설계, [미니 기획 E] 캐릭터별 시작 스킬 선택)**
  이건 지금 있는 "캐릭터 스킬 부여 이벤트"([미니 기획 C], 런 중 무작위로
  얻는 스킬)와는 별개의 새 레이어다 — 런 "시작 시점"에 미리 정해두는 로드아웃
  선택. 기존 skill_flags/grant() 파이프라인을 그대로 재사용하되, "언제/어떻게
  얻는지"만 다르다(무작위 이벤트가 아니라 캐릭터 선택 화면에서 확정 선택).

  1. **해금 판정은 새 저장 시스템을 만들지 않는다** — 이미 있는
     `AchievementManager.is_unlocked("clear_" + character_id)`(캐릭터별
     "최종 클리어(3라운드 전부)" 업적, 이미 `user://achievements.json`에
     영구 저장됨)를 그대로 재사용한다. "라운드 클리어"라는 원 표현은 지금
     캐릭터별 업적이 라운드1이 아니라 "최종 클리어" 기준으로만 있어서, 그
     기존 업적을 해금 트리거로 쓴다는 뜻으로 해석했다(새 "라운드1 클리어
     캐릭터별" 업적을 따로 만들지 않음 — 이미 있는 것 재사용이 더 간단하고
     사용자 의도(진행하면 해금)와도 맞음).
  2. **시작 스킬 데이터** (`code/systems/skill_pool.gd`에 신규
     `STARTING_SKILLS: Array[Dictionary]` 상수): 아래 6개 원형을, 여러
     캐릭터가 공유할 수 있게 `character_ids: Array[String]` 필드로 표시한다
     (SKILLS/UNIQUE_SKILLS와 별개 상수 — 이 스킬들은 런 중 이벤트로는 절대
     나오지 않고 오직 시작 선택으로만 얻는다는 차이가 있어 섞지 않음). 전부
     `DiceBag.apply_flat_bonus(values, 1)`(이미 있는 "결과값 +1, 상한은 면
     개수" 헬퍼, "심호흡"이 쓰는 것과 동일)를 재사용해서 조건이 참일 때만
     적용하는 방식으로 통일 — 새 다이스 연산을 만들지 않는다.
     - `start_aggro`("맹공", character_ids: [berserker, explosive]): 공격
       다이스 개수 > 방어 다이스 개수이면 공격 다이스 결과값 전체 +1.
     - `start_wall`("철벽", character_ids: [guardian, shieldbearer]): 방어
       다이스 개수 > 공격 다이스 개수이면 방어 다이스 결과값 전체 +1.
     - `start_expand`("확장", character_ids: [novice, explosive]): 공격+방어
       다이스 합계 >= 8개이면 공격/방어 다이스 결과값 전체 +1.
     - `start_lean`("정예", character_ids: [novice, shieldbearer]): 공격+방어
       다이스 합계 <= 6개(초기값과 같거나 적게 유지)이면 공격/방어 다이스
       결과값 전체 +1.
     - `start_hoard`("수집가", character_ids: [berserker]): `RunState.
       pip_inventory.size() >= 5`이면 공격 다이스 결과값 전체 +1(눈금을 안
       쓰고 모아두는 것 자체가 이득이 되게 — 인벤토리 압박과 트레이드오프).
     - `start_ironclad`("강철 방비", character_ids: [guardian]): 보유
       다이스 중 `combat_test._material_for_sides(sides)`가 철제인 것(D12/
       D20)이 1개 이상이면 방어 다이스 결과값 전체 +1.
     캐릭터별 "선택 가능한 시작 스킬 목록" = 위 배열을 `character_ids`에 그
     캐릭터 id가 포함된 것만 순서대로 필터링한 결과 — 목록의 0번째가 "슬롯
     0"(항상 해금), 1번째가 "슬롯 1"(1번의 업적 해금 시에만 선택 가능)이다.
     결과적으로: 견습 모험가=[확장, 정예], 광전사=[맹공, 수집가], 수호자=
     [철벽, 강철 방비], 폭발병=[맹공, 확장], 방패병=[철벽, 정예] — 캐릭터당
     정확히 2종.
  3. **선택 UI** (`code/scenes/character_select.gd`): 캐릭터 상세 패널에
     "시작 스킬" 선택 줄을 추가한다. 슬롯 0은 항상 카드/버튼으로 눌러 선택
     가능. 슬롯 1은 `AchievementManager.is_unlocked("clear_" + id)`가 false이면
     자물쇠 아이콘(기존 `achievement_icon.gd`류 절차적 `_draw()` 패턴 재사용
     가능)과 함께 비활성화 표시, true이면 슬롯 0과 동일하게 선택 가능해진다.
     선택 상태는 새 `RunState.chosen_starting_skill_id: String` 필드에 저장
     (캐릭터를 바꾸면 그 캐릭터의 슬롯 0으로 리셋). 아무것도 안 눌러도 슬롯
     0이 기본 선택된 것으로 취급(원 요청 "최초에는 하나밖에 못 고름"과 일치).
  4. **적용 배선**: `RunState.reset_run()`이 새 런을 만들 때
     `SkillPool.grant(chosen_starting_skill_id)`를 호출해 skill_flags에
     즉시 넣는다(런 시작부터 적용, 기존 grant()/skill_flags 파이프라인
     재사용 — 새 필드 없이 끝남). `combat_test.gd`의 `_do_exchange()`(기존
     "심호흡"/"여분" 체크와 같은 위치)에 6개 조건 분기를 추가해 각각
     `apply_flat_bonus()`를 호출한다 — 한 이터레이션에 6개를 다 하지 말고
     2~3개씩 나눠 진행할 것(예: 맹공/철벽 먼저, 그 다음 확장/정예, 마지막
     수집가/강철 방비).
  5. **UI 강조 재사용**: [미니 기획 D]에서 만든 `ItemCardStyle.build_card()`의
     `highlight` 파라미터가 있으면, 슬롯 1(업적으로 해금된 스킬)에도
     재사용해도 좋다(필수는 아님 — 해금 자체가 이미 의미 전달이 되므로).
  완료 기준: 1~4번이 끝나면 이 항목을 "처리됨"으로 옮길 것(5번은 선택). 진행
  중에는 STATUS.md에 몇 번까지 끝났는지 남길 것.

  → **전체 완료(2026-09-17, 1~4번, 5번은 선택이라 미착수).** (134)에서
  `code/systems/skill_pool.gd`에 위 6개 원형 그대로 `STARTING_SKILLS` 상수와
  `starting_skills_for_character(character_id)` 필터 헬퍼를 추가했다(2번) —
  캐릭터별 슬롯 순서(견습=[확장,정예], 광전사=[맹공,수집가], 수호자=[철벽,
  강철 방비], 폭발병=[맹공,확장], 방패병=[철벽,정예])가 위 원문과 정확히
  일치함을 `dice_test.gd`의 `_check_starting_skills`로 검증. (135)에서
  1번(해금 판정)과 3번(선택 UI)을 함께 진행 — `character_select.gd` 상세
  패널에 "시작 스킬" 섹션을 추가해 슬롯 0/1을 버튼으로 보여준다. 슬롯 0은
  항상 클릭 가능, 슬롯 1은 지시대로 `AchievementManager.is_unlocked("clear_"
  + character_id)`가 false면 신규 `code/scenes/lock_icon.gd`(`LockIcon`,
  achievement_icon.gd류 절차적 `_draw()` 패턴 재사용)로 자물쇠 아이콘을
  붙이고 `disabled=true`로 클릭 자체를 막는다(true면 슬롯 0과 동일하게 선택
  가능). 선택 상태는 지시대로 신규 `RunState.chosen_starting_skill_id:
  String`에 저장하고, 캐릭터를 바꾸면 그 캐릭터 기준으로 여전히 유효한
  (잠기지 않은) 선택인지 재검증해 아니면 슬롯 0으로 되돌린다. **(136)에서
  4번(적용 배선)을 시작 — 지시대로 6개를 한 번에 하지 않고 맹공/철벽부터
  진행.** `RunState.reset_run()`이 `skill_flags`를 비운 직후
  `chosen_starting_skill_id`가 비어있지 않으면 `SkillPool.grant(chosen_
  starting_skill_id)`를 호출하도록 배선(이제 슬롯 선택이 "던전 시작"과
  동시에 실제 skill_flags에 들어감). `combat_test.gd`의 `_do_exchange()`에
  기존 "여분"(공격턴)/"심호흡"(방어턴) 분기 바로 뒤에 "맹공"(`start_aggro`:
  공격 다이스 개수 > 방어 다이스 개수면 공격 다이스 결과값 +1)과
  "철벽"(`start_wall`: 방어 다이스 개수 > 공격 다이스 개수면 방어 다이스
  결과값 +1) 조건 분기를 추가 — 둘 다 기존 `DiceBag.apply_flat_bonus()`
  재사용, 새 다이스 연산 없음. `dice_test.gd`의 신규 `_check_starting_skill_
  combat_wiring`(reset_run 배선 자체 + 광전사/수호자 기본 구성이 각 조건을
  실제로 만족하는지 검증)으로 확인, `bash scripts/qa_shot.sh dice_test`
  전체 PASS. `qa_out/combat_test.png`로 전투 화면 크래시/겹침 없음도 확인.
  **(137)에서 이어서 "확장"(`start_expand`: 공격+방어 다이스 합계 8개
  이상)/"정예"(`start_lean`: 같은 합계 6개 이하) 2개를 배선** — 맹공/철벽과
  같은 위치·같은 헬퍼 재사용, 다만 "합계"만 보는 조건이라 공격턴/방어턴
  양쪽에 각각 대칭으로 심었다(맹공/철벽은 공격턴엔 맹공만/방어턴엔 철벽만
  필요했던 것과 차이). `dice_test.gd`에 임계값을 넘나드는 지점(다이스 추가
  전/후) 검증을 추가, `bash scripts/qa_shot.sh dice_test` 전체 PASS.
  **구현 중 발견: 방패병의 "정예" 슬롯은 방패병 기본 다이스 합계(7개)가
  이미 조건(6개 이하)을 넘어섰고 다이스를 줄이는 수단이 게임에 전혀 없어
  이론상 절대 발동하지 않는 죽은 선택지다** — docs/STATUS.md "알려진 이슈"에
  기록, 임계값/슬롯 배정을 임의로 바꾸지 않고 사람 결정을 기다림(여전히
  미해결). **(138)에서 마지막 2개("수집가"/"강철 방비")를 배선해 4번(적용
  배선) 6개 전부 완료** — "정예" 분기 바로 뒤(공격턴)에 "수집가"
  (`start_hoard`: 눈금 인벤토리 5개 이상이면 공격 다이스 결과값 +1), "정예"
  분기 바로 뒤(방어턴)에 "강철 방비"(`start_ironclad`: 철제 재질(D12/D20)
  다이스를 1개 이상 보유하면 방어 다이스 결과값 +1) 조건 분기를 추가(기존
  `DiceBag.apply_flat_bonus()` 재사용, 새 다이스 연산 없음). `dice_test.gd`에
  두 조건이 임계값을 넘나드는 지점에서 켜지고 꺼지는지 검증 추가,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. 이걸로 6종 전부
  (맹공/철벽/확장/정예/수집가/강철 방비)가 실제 전투 보너스로 이어져
  [미니 기획 E] 완료 기준(1~4번)을 전부 충족했다. docs/STATUS.md 완료
  기록(134~138) 참고.


- [처리됨 - 2026-09-17] 2026-09-17 스킬을 강화시킬 수 있는 이벤트를
  추가해줘. 강화되는 스킬은 [스킬명+] 라고 네이밍 붙여서, 기존 스킬의
  강화판임을 직관적으로 알 수 있게 한다. 좋아보여야 하니까 아이콘 테두리를
  노란 색으로 두껍게 강조하면 좋을 듯 함.

  **(기획자 결정 — 구체적 설계, [미니 기획 D] 스킬 강화 이벤트)** — **전체
  완료(1~5번, 6번은 선택이라 미착수).** 지금 캐릭터 스킬은 공용 2종("심호흡"/
  "여분")+고유 5종(캐릭터별 1개씩)이 전부 `RunState.skill_flags`에 문자열
  id로만 쌓이고 강화 개념이 없던 것을, 아래 순서로 나눠 구현했다.

  1~3번은 (128)/(129)에서 완료 — `code/systems/skill_pool.gd`에
  `UPGRADE_SKILLS`(7종 강화판 데이터) + `available_upgrade_choices(n,
  character_id)`/`grant_upgrade(base_id)`, `code/scenes/event.gd`에
  `SKILL_UPGRADE_EVENT_CHANCE`(=0.2, 잠정값)로 특수 이벤트 방이 기존 스킬
  이벤트(30%)보다 먼저 "스킬 강화" 이벤트로 분기(강화 후보 없으면 항상 기존
  이벤트로 폴백, 카드 UI는 기존 스킬 획득 카드 재사용). **4번(전투 배선)은
  네 이터레이션에 걸쳐 7종 전부 완료** — `combat_test.gd`의 `_do_exchange()`가
  "`+` > base > 없음" 우선순위로 분기한다: (130) 공용 2종 "심호흡+"(매
  방어턴마다 적용, base는 첫 방어턴만)/"여분+"(여분 다이스 2개 굴려 최댓값,
  base는 1개) → (131) 광전사/수호자 페어 "광기 심화+"/"수호 심화+"(둘 다
  base의 "1D20 두 번 굴려 최댓값"을 "세 번 굴려 최댓값"으로, 공용 로직은
  신규 `_apply_bonus_reroll()` 순수 함수로 분리) → (132) 폭발병/방패병 페어
  "연쇄 폭발+"/"연쇄 방어+"(base는 임계치만 2로 낮췄을 뿐 보너스 턴 굴림은
  그대로였는데, "+"는 임계치 2 유지한 채 보너스 턴을 광기/수호 심화와 같은
  방식으로 강화, `_apply_bonus_reroll()` 재사용) → **(133)에서 마지막 남은
  "임기응변+"(견습 모험가 전용)를 배선** — 다른 4쌍과 달리 base(임기응변)가
  이미 "넓지만 얕게"(임계치·보너스 강화 없음)였으므로, "+"는 그 축("발동
  빈도")을 마저 강화 — chain_explosion/chain_guard와 같은 방식으로 공격/방어
  두 파이프라인의 임계치를 동시에 3에서 2로 낮췄다(신규
  `player_versatile_plus_active` 플래그, `_player_explosive_threshold()`/
  `_player_guard_threshold()`가 함께 확인). 이걸로 7종 전부 배선 완료.
  **(133)에서 5번(UI 강조)도 완료** — `ItemCardStyle.build_card()`에
  `highlight: bool = false` 매개변수를 추가해 true면 카드 테두리를 등급색
  대신 두껍고(4px) 노란색(`HIGHLIGHT_BORDER`)으로 그린다. `event.gd`의
  `_setup_skill_upgrade_event()`가 자기 자신을 부를 때
  `_is_skill_upgrade_event = true`로 세팅해(QA 훅처럼 `_ready()`를 거치지
  않고 직접 호출해도 항상 정확하도록 자기 완결적으로 만듦), `_show_skill_
  offer()`가 이 플래그를 `highlight` 인자로 넘긴다 — 새 스킬 획득 카드는
  이 플래그가 false라 기존 등급색 테두리 그대로. `qa_out/event_skill_
  upgrade_highlight.png`(노란 두꺼운 테두리 확인)/`qa_out/event_skill_
  offer_normal_recheck.png`(일반 스킬 카드는 기존 얇은 초록 테두리 유지)로
  검증. `dice_test.gd`에 임기응변+ 임계치 검증((7))과 highlight 파라미터
  검증(신규 `_check_skill_upgrade_card_highlight`)을 추가, `bash scripts/
  qa_shot.sh dice_test` 전체 PASS. 6번(DeckPanel 보유 스킬 목록)은 원문이
  "선택, 급하지 않음"이라 명시한 항목이라 미착수 — 완료 기준(1~5번)은 이걸로
  전부 충족돼 이 항목을 처리됨으로 옮긴다. docs/STATUS.md 완료 기록
  (128~133) 참고.
  **추가(2026-09-28, (147))**: 미뤄뒀던 6번도 마저 완료했다 — `DeckPanel`에
  "보유 스킬" 섹션을 추가해 `RunState.skill_flags`를 이름으로 풀어 나열한다
  (`SkillPool.find_skill()` 신규, 네 스킬 상수 전체에서 id로 이름 조회).
  docs/STATUS.md 완료 기록(147) 참고.

- [처리됨 - 2026-09-17] (기획자 결정) 견습 모험가("novice") 전용 고유 스킬 설계
  확정 — "임기응변" (id: `versatile_surge`).
  → 지시된 설계 그대로 구현했다. `code/systems/skill_pool.gd`의
  `UNIQUE_SKILLS`에 `character_id: "novice"` 항목을 추가하고, `code/scenes/
  combat_test.gd`에 `player_versatile_active`(다른 4개 스킬 플래그와 동일한
  위치·패턴, `RunState.skill_flags.has("versatile_surge")`) 변수를 신설해
  공격 스택 조건(`explosive_stack" or player_frenzy_active`)과 방어 스택
  조건(`guard_stack" or player_guard_deepen_active`) 각각에 지시대로
  `or player_versatile_active`를 추가했다 — 두 조건 문자열이 `_do_exchange()`
  안에 각각 2곳(보너스 1D20 사용 판단 + 스택 적립/초기화)씩 있어 4곳 모두
  동일하게 확장, 공격/방어 두 파이프라인이 함께 열리도록 했다. 지시대로
  임계치(`EXPLOSIVE_STACK_THRESHOLD`/`GUARD_STACK_THRESHOLD`, 둘 다 3)와
  보너스 턴(1D20 한 번 굴림)은 강화하지 않았다("넓지만 얕게"). `dice_test.gd`에
  캐릭터 필터 검증(novice=true, berserker=false, 다른 4개 스킬과 같은 패턴) +
  "임기응변 보유 시에도 임계치 함수 둘 다 기본값(3) 그대로인지" 검증을 추가,
  `bash scripts/qa_shot.sh dice_test` 전체 PASS. `event.gd`의 QA 훅
  `_debug_force_skill_event_as_novice()`로 `qa_out/event_skill_offer_novice.png`
  (카드 겹침 없음)를, `qa_out/combat_test.png`로 기본 전투 정상 진행을 확인했다.
  `docs/DESIGN.md`도 갱신 — **이제 5개 캐릭터 전원의 고유 스킬이 완성됨**.
  docs/STATUS.md 완료 기록(127)/다음 할 일 큐 17번 참고.

- [처리됨 - 2026-09-16] (기획자 결정) `docs/STATUS.md` "알려진 이슈"의 "특수 이벤트
  B급(D8) 아이템 사각지대" — 해결안 (b) 확정: 안전 풀을 "C 이하", 위험 성공 풀을
  "B 이상"으로 등급 경계를 겹치게 넓힌다.
  → `code/systems/event_item_pool.gd`의 `random_safe_item()`/`random_risky_item()`
  이 각각 grade="C"만/"A"·"S"만 걸러 뽑던 것을, `SAFE_GRADES=["C","B"]`/
  `RISKY_GRADES=["B","A","S"]`로 등급 경계를 B에서 겹치게 넓혔다. 지시대로 "안전은
  C가 훨씬 흔하고 B는 드묾"/"위험 성공은 상위 등급일수록 흔함"을 균등 추첨이 아닌
  가중치 추첨(`SAFE_GRADE_WEIGHTS={C:5.0,B:1.0}`, `RISKY_GRADE_WEIGHTS=
  {B:1.0,A:2.0,S:3.0}`, 신규 `_weighted_pick()` 룰렛 휠 헬퍼)으로 구현 — 정확한
  가중치 수치는 지시대로 잠정값. `dice_test.gd`의 `_check_event_safe_risky_choice`
  검증을 20→200회로 늘리고 "B급이 두 풀 모두에서 최소 1번 목격되는지" 검사를
  추가, `bash scripts/qa_shot.sh dice_test` 전체 PASS(B급 목격 "예" 확인). 순수
  드롭률 로직 변경이라 화면 레이아웃 영향은 없음. `docs/STATUS.md` "알려진
  이슈"에서 해당 항목을 삭제했다. docs/STATUS.md 완료 기록(121) 참고.

- [처리됨 - 2026-09-16] [미니 기획 C] 캐릭터 스킬 부여 이벤트 — 전체 완료 (원본:
  2026-09-14 "캐릭터에 스킬을 부여하는 이벤트를 추가한다. 직업별 공용 이벤트 및
  고유 이벤트가 각기 있다". [미니 기획 A]/[B]/[C] 세 갈래로 구체적 수치/구조를
  확정한 2026-09-15 기획자 결정 항목도, 이걸로 세 갈래 전부 완료됐으므로 함께
  처리됨으로 옮긴다). 두 이터레이션(119/120)에 걸쳐 5단계 전부 구현했다.
  (119)에서 기존 "특수 이벤트" 방이 30% 확률(`SKILL_EVENT_CHANCE`)로 아이템
  대신 스킬 이벤트가 되는 구조(1번) + `RunState.skill_flags` 배열(2번) +
  `code/systems/skill_pool.gd`(`SkillPool`)의 공용 스킬 2종("심호흡"/"여분")
  정의를 만들었고, **(120)에서 남은 3~5번을 마무리**: `combat_test.gd`의
  `_do_exchange()`가 `RunState.skill_flags`를 읽어 "심호흡"(이번 전투 첫
  방어턴 한정 방어 다이스 결과값 +1, 다이스별 면 개수가 상한 — 신규 `DiceBag.
  apply_flat_bonus()`)과 "여분"(폭발 보너스 턴이 아닌 매 공격턴마다 여분
  다이스로 이번 공격의 최저값을 advantage 방식으로 대체 — 신규
  `combat_test._apply_spare_die()`)의 실제 전투 보너스를 적용한다(3번).
  `SkillPool.UNIQUE_SKILLS`(`character_id` 필드로 필터링)에 광전사 전용 고유
  스킬 "광기 심화"(`frenzy_deepen`)를 추가해(4번), 광전사 본인 기믹
  (min_max_only)엔 원래 없는 explosive_stack류 스택 파이프라인을 열어주고
  (`player_frenzy_active`), 보너스 턴을 "1D20 두 번 굴려 더 높은 값 채택"으로
  강화했다. UI는 새 위젯 없이 (119)가 이미 재사용해둔 `ItemCardStyle`/
  `_show_skill_offer()`를 그대로 사용(5번, 지시대로 새로 안 만듦).
  `dice_test.gd`에 `_check_skill_effects`(apply_flat_bonus 계산, UNIQUE_SKILLS
  캐릭터 필터, `_apply_spare_die()`의 확률적 검증) 추가, `bash scripts/qa_shot.sh
  dice_test` 전체 PASS. 화면은 `qa_out/event_skill_offer_v2.png`(갱신된 스킬
  설명 카드)/`qa_out/combat_test_skill_smoke.png`(스킬 미보유 기본 전투가 새
  분기 추가 후에도 정상 진행)로 확인 — 광전사+광기 심화 실제 전투 장면은
  캐릭터 선택→확률적 스킬 획득이 필요해 한 번의 qa_shot으로 결정적 재현이
  어려워 로직은 단위 테스트로, 화면은 일반 회귀만 확인했다(사람이 실제 플레이로
  체감 확인하는 게 다음 단계). 나머지 4캐릭터 전용 고유 스킬은 "광기 심화가
  실제로 잘 동작/체감되는지 확인한 뒤" 다음 이터레이션이 이어갈 차례(미착수).
  docs/STATUS.md 완료 기록(119, 120) 참고.

- [처리됨 - 2026-09-16] [미니 기획 A] 몬스터별 성격 디자인 — 전체 완료 (원본:
  2026-09-01 "몬스터별 성격 디자인은 추후 기획한다", 2026-09-01 "몬스터별
  다이스에는 특이한 특징을 부여한다. 몬스터 외형이나 특성에 어울리면 좋을 것
  같다"). 2026-09-15에 확정한 5종 성격 + 기믹 재배정을 세 이터레이션(116/117/118)에
  걸쳐 전부 구현했다. (116) `combat_test.gd`의 `MONSTER_PROFILES`에서 기존 3개
  기믹을 성격에 맞게 스왑만 함 — `fixed_value`(고정값)를 오크→해골 전사로,
  `min_max_only`(극단)를 다크 나이트→오크로 옮김(슬라임/고블린은 그대로 유지).
  (117) 다크 나이트에게는 옮길 기존 기믹이 없어 신규 기믹 `steady_guard`를 새로
  구현 — `DiceBag.apply_steady_guard(values)`가 방어 다이스 굴림 "결과값"이 면
  개수 절반(올림) 미만이면 그 값을 절반값으로 끌어올림(면 값 자체는 안 바꾸고
  결과에만 사후 개입 — fixed_value의 "항상 완전히 같은 값"과 구조적으로 다름).
  `_do_exchange()`가 플레이어 공격턴(몬스터 방어턴)에만 적용, 이름에 "[철벽]"
  태그 + 디버그 정보 줄에 문구 추가. (118) 5종 각각에 `personality`(1줄 성격
  요약) 필드를 `MONSTER_PROFILES`에 추가하고 `_monster_config_for_room()`/
  `_monster_debug_info_text()`를 거쳐 몬스터 HP바 아래 디버그 정보 줄에 "성격:
  ..."로 노출. `docs/DESIGN.md`에 "던전 몬스터 (5종)" 표(이름/성격/기믹/기믹
  효과)를 신설해 반영. "몬스터 외형이나 특성에 어울리는" 배정 근거였던 성격
  기획이 이제 실제로 존재하므로, 2026-09-09에 "완전히 처리된 것은 아님"으로
  부분 처리됐던 관련 항목도 이번에 함께 완료 처리한다(아래 참고). `dice_test.gd`에
  room0/room4 디버그 문구 검증에 성격 문구 포함 여부를 추가, `bash scripts/
  qa_shot.sh dice_test` 전체 PASS. `GAME_QA_ROOM_OVERRIDE=4`로 실제 전투(다크
  나이트)를 캡처해 성격 문구가 디버그 정보 줄에 겹침 없이 표시됨을 확인
  (`qa_out/combat_test_personality.png`). [미니 기획 C](캐릭터 스킬 이벤트)는
  이번에도 손대지 않음 — 남은 유일한 미착수 미니 기획으로 당시 "남은 이슈"에
  그대로 있었음. `docs/STATUS.md` 완료 기록(116, 117, 118) 참고.

- [처리됨 - 2026-09-16] [미니 기획 B] 특수 이벤트 개편 — 전체 완료 (원본:
  2026-09-14 "특수 이벤트에서 얻어지는 보상이 너무 단순", "임의의 스토리를
  부여하고 리스크/리턴을 선택하도록", "D&D 난이도 체크처럼", "직업마다 이벤트
  주사위 1개", "이벤트 주사위는 커스터마이징되면 안 될 것 같다, 로마 숫자로").
  → 2026-09-15에 확정한 권장 순서(4 -> 1 -> 2+3)를 세 이터레이션에 걸쳐
  전부 구현했다. (113) `character_profiles.gd`/`run_state.gd`에
  `event_die_sides`(전부 D6) 필드, 신규 `code/scenes/event_die_visual.gd`
  (`EventDieVisual`)로 로마 숫자 육각 칩 시각화, 캐릭터 선택 상세 패널에
  샘플 표시. (114) `event_item_pool.gd`의 `ITEMS` 5종에 1문장짜리 "flavor"
  필드를 추가하고 `item_card_style.gd`가 카드 제목 아래에 표시(다른 화면의
  DiceItemPool 카드는 영향 없음). (115) `event.gd`를 "무작위 2개 중 1개
  무료 획득"에서 "안전하게 넘어가기(확정 C급)/위험을 감수하기(이벤트
  주사위 1회 굴려 `DC = min(5, 3 + room_index/2)`와 비교, 성공 시 A/S급
  무작위 획득·실패 시 보상 없음)" 2택으로 재구성, `EventItemPool`에 등급
  필터(`items_of_grade`/`random_safe_item`/`random_risky_item`) 추가.
  기존 아이템 적용 함수(`_apply_pick`/`_apply_pips`/`_apply_upgrade`)는
  시그니처를 바꾸지 않아 `dice_test.gd`의 기존 회귀 테스트가 그대로 통과.
  `dice_test.gd`에 `_check_event_die_sides`/`_check_event_item_flavor`/
  `_check_event_safe_risky_choice` 신규 검증 추가, 회귀 스위트 전체 PASS.
  구현 중 발견한 간극: 등급 배정상 B급 아이템("다면체 주사위 획득 (D8)")이
  안전(C만)/위험 성공(A/S만) 어느 풀에도 안 걸려 이 방에서는 다시 안 나오는
  사각지대가 됨 — `docs/STATUS.md` "알려진 이슈"에 기록, 사람 결정 필요.
  [미니 기획 A](몬스터 성격)/[미니 기획 C](캐릭터 스킬 이벤트)는 이번에도
  손대지 않음 — 위 "남은 이슈"에 그대로 남아있음. `docs/STATUS.md` 완료
  기록(113, 114, 115) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 캐릭터 스킬에 아이콘을 추가한다.
  → 신규 `code/scenes/skill_icon.gd`(`SkillIcon`)가 `achievement_icon.gd`/
  `reward_icon.gd`와 같은 절차적 `_draw()` 패턴으로 캐릭터의 "보유 스킬"
  (`character_profiles.gd`의 gimmick 필드 — 지금 유일한 캐릭터별 능력)을
  유형별 도형으로 그린다: 없음=빈 원, 극단(min_max_only)=빨간 다이아몬드,
  고정 방어(fixed_defense_die)=파란 방패, 폭발 스택(explosive_stack)=주황
  별, 수호 스택(guard_stack)=회색 겹방패. category는 gimmick 문자열을 그대로
  받아 재매핑 테이블 없이 1:1 대응시켰다. `character_select.gd`의 상세
  패널("보유 스킬" 줄 왼쪽)과 `deck_panel.gd`의 캐릭터 정보 섹션("캐릭터:
  이름" 줄 왼쪽) 둘 다에 붙여, 이전에 업적 아이콘(97)에서 "붙일 대상부터
  설계 필요"로 미뤄뒀던 지점을 기존 UI 두 곳(추가 화면 없이) 재사용으로
  해결했다. `dice_test.gd`에 신규 `_check_skill_icons`(PROFILES의 모든
  gimmick 값이 `SkillIcon.CATEGORIES`에 실제로 존재하는지 대조, "업적 아이콘
  검증"과 같은 패턴)를 추가해 회귀 스위트 전체 PASS.
  `qa_out/character_select_skill_icon.png`(견습 모험가, 빈 원)/
  `qa_out/character_select_skill_icon_berserker.png`(광전사, 빨간 다이아몬드)/
  `_guardian.png`(파란 방패)/`_explosive.png`(주황 별)/`_shieldbearer.png`
  (회색 겹방패)로 5종 전부 겹침 없이 다르게 표시됨을 확인, `qa_out/
  dungeon_map_skill_icon.png`(광전사, DeckPanel 캐릭터 정보 섹션)로 두 번째
  사용처도 확인. 텍스트 설명이 유일한 "스킬"이라 아이콘도 그 다섯 가지
  기믹 계열만 표현 — 이벤트로 얻는 별도 "고유 스킬"이 생기면 새 category를
  추가해야 함(다음 할 일 큐 "캐릭터 스킬 이벤트 신설"과 연결). docs/STATUS.md
  완료 기록(112) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 커스터마이징을 어떻게 하는지 모르겠다. ux가
  헷갈림. 정리하자면, 인벤토리 및 덱 구성이 우선적으로 보여야 한다. 내 덱에
  세팅된 주사위, 내가 보유한 여분 주사위, 내가 보유한 주사위 눈금이 있어야
  한다. 전투를 제외한 세팅 상황에서 아무때나 접근하고 교체할 수 있도록 한다.
  → "전투 제외 아무 때나 접근"은 이미 되고 있었으므로, 핵심이던 "인벤토리 및
  덱 구성이 먼저 한눈에 보이는 구조"만 반영했다. `CustomizePanel`을 열면
  이제 진입 화면이 곧 허브로, 공격/방어 주머니에 세팅된 다이스(면 구성까지
  읽기 전용 칩으로 두 열 표시)/여분 다이스 인벤토리/보유 눈금을 한 화면에
  같이 보여준다. 여분 다이스 칩을 누르면 바로 자리 선택으로, 눈금 칩을 누르면
  다이스 선택 → 면 선택으로 이어져 교환된다(교환 로직 자체는 변경 없음).
  구현 중 실제 렌더링 버그(내용이 반투명 배경보다 먼저 그려져 배경 밑에
  깔리던 것)를 하나 발견해 함께 고쳤다. `dice_test.gd` 회귀 스위트 전체 PASS,
  `qa_out/customize_overview_empty.png`/`customize_overview_with_pips.png`/
  `customize_overview_with_dice.png`/`combat_test_customize_overview.png`로
  던전맵·전투 화면 양쪽에서 겹침 없이 렌더링됨을 확인. 남은 것: 실제 교환
  인터랙션(칩 클릭 체인) 자체는 이번에 바꾸지 않았음 — 허브 화면만으로 충분히
  간결해졌는지는 사람 플레이 피드백 필요. docs/STATUS.md 완료 기록(111) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 상점 입장 시, 품목 카드와 던전으로 돌아가기
  버튼이 겹치지 않아야 한다.
  → STATUS.md에 "육안 확인상 지금은 겹침 없어 보이나 모든 카드 조합에서 재확인
  필요"로 남아있던 항목. 아래(바로 다음) "이미지 키우기" 작업 중 가장 콘텐츠가
  많은 조합(골드 0으로 4개 카드 전부 "골드 부족" 배지 표시 + boost_weak_face/
  uniform_faces 카드는 버튼마다 효과 미리보기까지 붙는 상태, `shop.gd`의 2행
  그리드 `row_step=235`)으로 실제 캡처해 카드 하단과 "던전으로 돌아가기"
  버튼(y=650) 사이에 겹침이 없음을 확인했다 — 이 조합이 지금 아이템 풀(4종)
  기준 카드가 가장 길어지는 경우라 사실상 "모든 카드 조합"을 커버한다(아이템
  종류가 늘어나면 재확인 필요). `qa_out/shop_card_image_preview2.png` 참고.
  docs/STATUS.md 완료 기록(110) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 보상 팝업의 설명 텍스트가 너무 길어, 잘 안읽힌다.
  이미지를 키우고 해당 이미지 위주로 설명해주어 직관성을 높힌다. / 2026-09-14 상점
  입장도 보상과 동일하게 정보를 인지하기 어렵다. 이미지를 키우고 해당 이미지 위주로
  설명해주어 직관성을 높힌다.
  → 전투 승리 보상/상점/특수 이벤트 3개 화면이 공유하는 `code/scenes/
  item_card_style.gd`(`ItemCardStyle.build_card()`)를 고쳐 두 요청을 한 번에
  반영했다(세 화면 다 같은 카드를 쓰므로). (1) 결과 다이스 면 미리보기 칩
  (`PREVIEW_CHIP_SIZE`)을 16→30px로 키워 이미지를 카드의 시각적 중심으로 만들고,
  (2) 카드 안 배치 순서를 "제목 → 설명 → 이미지"에서 "제목 → 이미지 → 설명"으로
  바꿔 이미지를 먼저 보게 했다(add_die/upgrade_die처럼 결과가 확정적인 아이템만
  이 미리보기가 있음 — boost_weak_face/uniform_faces는 화면마다 버튼 옆에 따로
  붙이는 `build_effect_preview()`를 그대로 재사용, 이쪽도 같은 칩 크기라 함께
  커짐), (3) 설명 텍스트는 글자 크기(13→11)와 최소 높이(40→22)를 줄여 이미지에
  종속되는 보조 정보로 격하시켰다(설명 문구 자체를 다시 쓰거나 요약하진 않음 —
  카드 레이아웃/배치만 바꿈).
  구현 중 두 가지를 추가로 발견·수정했다: (a) 이 변경으로 다이스 개수가 많은
  아이템(예: D20 추가, 미리보기 칩 20개)이 카드 안에서 겹치는지 확인하려고 기존
  QA 훅 `event.gd`의 `_debug_force_offer_d20()`을 썼는데, 이 훅이 "D20은
  EventItemPool.ITEMS의 마지막 항목"이라고 가정하고 있었던 게 이후 "눈금 주머니
  획득"(gain_pips) 아이템이 더 뒤에 추가되면서 깨져 있었다 — 실제로는 D20이 아니라
  gain_pips 카드가 뜨고 있었다(화면 크래시나 스크린샷 실패로는 안 드러나는 종류의
  버그). `_find_item_by_sides(sides)` 헬퍼로 kind+sides를 직접 찾도록 고쳐
  `_debug_force_offer_d20()`/`_debug_verify_d20_pickup()` 둘 다 다시 정확히 D20을
  가리키게 했다. (b) 고친 훅으로 실제 D20 카드(칩 20개, 3줄로 줄바꿈)를 캡처해
  카드 테두리/옆 카드/하단 버튼과 안 겹치는 것을 확인 — 상점의 2행 그리드(가장
  빡빡한 레이아웃, `row_step=235`)도 함께 재확인해 겹침 없음.
  `dice_test.gd` 회귀 스위트 전체 PASS(순수 UI 변경). `qa_out/
  shop_card_image_preview2.png`(상점 4종 카드, 이미지 확대+텍스트 축소)/
  `qa_out/event_card_image_preview_d20_fixed.png`(고친 훅으로 실제 D20 20칩
  카드가 겹침 없이 표시, 상점보다 여유 있는 이벤트 레이아웃까지 확인)/`qa_out/
  combat_reward_card_image_preview.png`(전투 승리 보상 화면도 함께 확인)로
  검증. 남은 것: 설명 문구 자체를 더 짧게 다시 쓰는 것(문구 내용 변경)과, 다이스
  면 개수가 많은 아이템(D12/D20)의 미리보기가 카드 폭 제약상 6-8칸마다 줄바꿈돼
  칸당 크기는 커졌어도 여전히 전투 화면의 44px 결과 칩만큼 크진 않은 점은 미해결
  — 실제로 더 커야/짧아야 하는지는 사람 플레이 피드백 필요. docs/STATUS.md 완료
  기록(110) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 캐릭터 선택 화면은 외형과 이름들만 간략하게
  나오고, 패널 선택시 오른쪽에 패널을 띄워, 상세 정보를 제공한다. 내용은 캐릭터
  관련 상세 정보 및 초기 제공 주사위, 보유 스킬등이다.
  → `code/scenes/character_select.gd`/`.tscn`을 "카드 하나에 초상+이름+설명+
  선택 버튼을 전부 담아 화면을 5등분"하던 방식에서, "왼쪽에 초상+이름+선택
  버튼만 있는 좁은 목록(세로 5줄) + 오른쪽에 선택된 캐릭터의 상세 정보 고정
  패널" 2단 레이아웃으로 개편. 오른쪽 패널은 이름/설명(`concept` 필드, 신규
  추가)/시작 다이스(`attack_count`/`defense_count`에서 직접 조립: "공격 D4
  x{n} / 방어 D4 x{n}")/보유 스킬(`CharacterProfiles.gimmick_label()`, 신규
  추가 — 예: "극단 (Min/Max 전용, 중간값 없음)") 4개 줄을 카드 선택 시마다
  즉시 갱신. 기존 `desc` 필드(전체 설명 문장, `deck_panel.gd`의 캐릭터 정보
  섹션이 그대로 재사용 중)는 건드리지 않고 `concept`(시작 다이스 문구를 뺀
  순수 컨셉 설명)을 새 필드로 추가해 중복 표시를 피함 — 기존 소비처는 영향
  없음. `qa_out/character_select_detail_panel.png`(기본 선택)/
  `qa_out/character_select_detail_berserker.png`(다른 캐릭터 선택 시 패널
  갱신)/`qa_out/character_select_start_flow.png`(선택→던전 시작까지 실제
  흐름 정상)로 확인. 이 2단 레이아웃이 실제로 "간결하다"고 느껴지는지는
  최종적으로 사람 플레이 피드백 영역. docs/STATUS.md 완료 기록(108) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 키보드로도 조작이 되도록 키매핑 및 단축키를
  추가한다. / 2026-09-14 단축키가 필요한 버튼이면, 어떤 단축키를 눌러야하는지 버튼에도
  표시한다.
  → 신규 `code/scenes/keyboard_shortcuts.gd`(`KeyboardShortcuts`, 씬 상태 없는 순수
  유틸리티)로 "화면에 보이는 선택지 버튼 목록에 숫자 1~9 키를 순서대로 배정 +
  버튼 텍스트 맨 앞에 "[n] " 접두어로 표시" 패턴을 만들고, 던전 맵/스토리 이벤트/
  특수 이벤트/캐릭터 선택/상점/전투(combat_test.gd, 버튼 구성이 시간에 따라
  바뀌어 `_rebuild_shortcuts()`로 재배정)/업적 패널(achievement_panel.gd, "닫기"
  버튼 하나) 7개 화면 전부에 적용해 **7/7화면으로 완료**됐다(2026-09-15
  (102)~(107), 자세한 구현/검증 내용은 각 화면별로 `docs/STATUS.md` 완료
  기록의 (102)/(103)/(104)/(105)/(106)/(107) 참고 — 특히 (105)에서 "씬을 바꾸는
  버튼에 단축키를 배정하면 크래시하는" 실제 버그를 발견해 5개 화면 모두 수정한
  경위가 별도 항목으로 아래에 있음). 마지막 (107)의 업적 패널은 스스로 씬을
  바꾸지 않는 패널이라 그 크래시 위험 자체가 없었고, 실제 숫자 키 "1" 입력으로
  패널이 크래시 없이 닫히는 것까지 `qa_out/character_select_achv_key_close.png`로
  확인했다. `_unhandled_input()`이 숫자 키를 받으면 그 순서의 버튼이 실제로
  클릭됐을 때와 동일한 `pressed` 시그널을 발생시킨다(클릭과 다른 경로를 타지
  않음). 커스터마이징/업적 패널이 열려있을 때는 뒤에 가려진 버튼이 함께 눌리지
  않도록 숫자 키를 무시한다. `dice_test.gd`에 순수 함수 검증(`apply_hints`
  재적용 시 접두어 누적 방지, `digit_index`의 눌림/뗌/비숫자 키 판별, `try_press`의
  비활성·범위 밖 버튼 무시)을 추가해 회귀 스위트 전체 PASS. **"전체 조작을
  키보드로도, 단축키 있는 버튼엔 표시도"라는 원 요청 전체가 이제 완료됨.**

- [처리됨 - 2026-09-15] (INBOX.md 요청이 아니라, 키보드 단축키 항목을 이어서 상점
  화면에 적용하다가 QA로 직접 재현·발견한 크래시 버그) 키보드 단축키가 씬을 바꾸는
  버튼(방 입장/상점 나가기/스토리 이벤트 "계속"/특수 이벤트 아이템 획득/던전
  시작)에 배정됐을 때, 숫자 키를 눌러 그 버튼을 누르면 `_unhandled_input()`의
  `KeyboardShortcuts.try_press(...)` 호출이 버튼의 `pressed` 콜백을 동기 실행해
  `change_scene_to_file()`이 그 자리에서 씬을 바꾸고, 그 직후 같은 함수의
  `get_viewport()`가 이미 트리에서 빠져나간 노드에서 호출되어 null을 반환 →
  `null.set_input_as_handled()` 호출로 스크립트 크래시가 나는 버그.
  → shop.gd에 신규 QA 훅 `_debug_press_shortcut_leave()`(8번 키로 "던전으로
  돌아가기" 버튼을 실제로 눌러보는 검증)를 추가해 실행하다가 실제로 재현·발견함
  (`SCRIPT ERROR: Cannot call method 'set_input_as_handled' on a null value.`).
  원인은 "버튼을 누르기 *전에* 뷰포트를 미리 받아두지 않고, 누른 *뒤에* 새로
  `get_viewport()`를 호출한 것" — 고치는 방법은 `get_viewport()` 호출을
  `try_press()` 앞으로 옮겨 노드가 아직 트리 안에 있을 때 참조를 받아두고,
  버튼을 누른 뒤에는 그 미리 받아둔 참조로 `set_input_as_handled()`를 부르는
  것(Viewport 객체 자체는 씬 전환과 무관하게 계속 살아있으므로 미리 받아둔
  참조는 씬이 바뀐 뒤에도 유효함). 이 패턴이 `_unhandled_input()`을 쓰는 5개
  화면(dungeon_map/shop/event/story_event/character_select) 전부에 동일하게
  복사돼 있었으므로(이전 이터레이션 102~104에서 커스터마이징/업적 패널처럼
  "씬을 안 바꾸는" 버튼만 실제 키 입력으로 검증했고, 씬을 바꾸는 버튼은
  이번이 처음으로 실제 키 입력 경로로 검증된 것), 5개 파일 모두 같은 방식으로
  수정했다. 던전 맵에도 신규 QA 훅 `_debug_press_shortcut_2()`(2번째 방으로
  강제 이동 후 2번 키로 상점 입장을 눌러보는 검증)를 추가해 방 입장 버튼
  경로에서도 크래시가 재현되지 않음을 `qa_out/dungeon_map_kb_key2.png`(정상적으로
  상점 화면으로 전환됨)로 확인. `dice_test.gd` 회귀 스위트 전체 PASS(순수 입력
  처리 순서 변경이라 로직 영향 없음). **이 버그는 실제 플레이에서도 재현
  가능했을 것으로 추정** — QA 훅이 아니라 사람이 직접 숫자 키로 상점을 나가거나
  방에 입장했다면 언제든 이 크래시를 겪었을 것(이전 이터레이션들은 씬 전환
  버튼을 실제 키 입력으로 검증한 적이 없어 발견되지 않았음). docs/STATUS.md
  완료 기록(105) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 캐릭터 정보 및 보유 스킬을 상시 볼 수 있도록 한다.
  → 새 버튼/패널을 따로 만들지 않고, 이미 "전투 제외 화면(던전맵/상점/특수 이벤트/
  스토리 이벤트)에서는 상시 표시, 전투 중에는 토글 한 번으로 열람"이라는 정확히
  요청된 동작을 하고 있던 `DeckPanel`(`code/scenes/deck_panel.gd`)을 재사용 —
  `_add_character_section()`을 신설해 덱 정보 위에 "캐릭터: <이름>" + 설명(기믹
  포함) 섹션을 추가했다. `CharacterProfiles.get_profile(RunState.character_id)`의
  `desc` 필드(캐릭터 선택 화면과 동일 텍스트)를 그대로 재사용해 두 화면 설명이
  어긋나지 않게 함. "보유 스킬"은 지금 `character_profiles.gd`의 기믹 설명 텍스트가
  유일한 캐릭터별 능력이라 그걸 그대로 보여준다 — 이벤트로 얻는 별도 "고유 스킬"
  시스템 자체는 여전히 없음(DESIGN.md에 이미 명시됨, "캐릭터 스킬 이벤트 신설"
  항목과 연결). 새 레이아웃 공간을 확보할 필요가 없어 기존 DeckPanel 사용처
  5개 화면(dungeon_map/shop/event/story_event/combat_test) 전부에 자동으로
  반영됨. `_signature()`에 `character_id`를 포함시켜 캐릭터가 바뀌면 패널도 다시
  그려지게 함. 이 세션 환경의 QA 스크린샷 폭 잘림(1280→1028px) 때문에 패널이 항상
  화면 오른쪽 끝(x>=980)에서 잘려 보이는 문제가 있어, `dungeon_map.gd`/
  `combat_test.gd`에 각각 `_debug_move_deck_panel_left()`류 QA 전용 훅을 추가해
  패널을 왼쪽으로 옮긴 뒤 캡처 — `qa_out/dungeon_map_char_info_left.png`(견습
  모험가, 정상)/`qa_out/dungeon_map_char_info_berserker.png`(광전사, 5줄 설명
  텍스트로 가장 긺 — 그래도 패널 안에 겹침 없이 다 들어감)/
  `qa_out/combat_test_charinfo_left.png`(전투 화면 토글 패널)로 확인. `dice_test.gd`
  회귀 스위트 전체 PASS(순수 UI 추가라 로직 영향 없음). docs/STATUS.md 완료 기록
  (101) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 현재 게임에 적용된 캐릭터를 확인해볼 수 있도록,
  캐릭터 관련 내용을 디자인md에 기술한다. 시작 스킬, 시작 주사위, 고유 스킬(이벤트에
  따라 추가), 필요에 따라 각종 정보들이 있을 것 같다. (기획자인 나에게 전달하는 용도)
  → `docs/DESIGN.md`에 "현재 구현 콘텐츠 (기획자 참고용)" 섹션을 신설, 그 아래
  "플레이어블 캐릭터 (5종)" 표를 추가해 `code/systems/character_profiles.gd`의
  `PROFILES`를 코드를 열지 않고도 볼 수 있게 옮겨 적었다(id/이름/컨셉/시작 다이스
  개수/시작 기믹). "시작 스킬"/"고유 스킬(이벤트로 획득)"은 실제로 아직 존재하지
  않는 시스템이라(캐릭터 차별화가 "시작 다이스 개수 배분"과 "시작 시 1회 적용되는
  다이스 기믹" 두 가지뿐) 표 아래에 "아직 없음"이라고 명시하고, 관련 미착수 항목
  ("캐릭터 스킬 이벤트 신설")을 가리키도록 적었다 — 없는 것을 있는 것처럼 꾸며
  적지 않음. 순수 문서화 작업이라 코드/씬 변경 없음. docs/STATUS.md 완료 기록
  (99) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 현재 게임에 적용된 이벤트를 확인해볼 수 있도록,
  특수 이벤트 관련 내용을 디자인md에 기술한다. 어떤 대상에게 나오는 이벤트인지,
  출력되는 내러티브(문구)는 어떤 것인지, 보상은 무엇인지, 필요에 따라 각종 정보들이
  있을 것 같다. (기획자인 나에게 전달하는 용도)
  → 같은 신설 섹션에 "던전 방 이벤트 콘텐츠" 하위로 "특수 이벤트"(`event.gd` +
  `event_item_pool.gd`, 아이템 5종 표 — 이름/효과/등급)와 "스토리 이벤트"
  (`story_event.gd` + `story_event_pool.gd`, 시나리오 8종 표 — 제목/내러티브/
  선택지 A·B와 각각의 확률·수치)를 둘 다 정리했다("특수 이벤트"라는 단어가
  실제 코드에서는 "다이스 아이템을 주는 방"(내러티브 없음)과 "텍스트
  선택지"(내러티브 있음) 두 개로 나뉘어 있어 요청한 정보(대상/내러티브/보상)가
  이 두 방 종류에 걸쳐 있음 — 둘 다 기술해 누락 없게 함). 특수 이벤트 쪽은
  실제로 "내러티브 문구가 아직 없다"는 현재 한계를 그대로 적었다(사실과 다르게
  꾸미지 않음, 관련 미착수 항목 "특수 이벤트 개편"을 가리킴). 순수 문서화
  작업이라 코드/씬 변경 없음. docs/STATUS.md 완료 기록(99) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 캐릭터별 현재 개성 및 스타일에 맞추어 시작
  주사위를 다르게 한다.
  → `code/systems/character_profiles.gd`의 `PROFILES` 5종 각각에
  `attack_count`/`defense_count` 필드를 추가해 시작 공격/방어 다이스 "개수"
  배분을 캐릭터 기믹 방향에 맞게 차별화(면 개수는 5종 전부 D4로 동일 유지):
  견습 모험가(기본값) 3/3, 광전사(극단형·공격 몰빵) 4/2, 수호자(안정형·방어
  몰빵) 2/4, 폭발병(공격 스택을 더 자주 쌓게) 4/3, 방패병(방어 스택을 더
  자주 쌓게) 3/4. `code/systems/run_state.gd`의 `reset_run()`이
  `DiceBag.new(4, 3)` 하드코딩 대신 이 필드로 주머니 크기를 정하도록 수정.
  캐릭터 카드 desc 텍스트에도 "시작 다이스: 공격 D4xN / 방어 D4xN" 문구를
  덧붙여 캐릭터 선택 화면에서 바로 차이를 알 수 있게 함. `dice_test.gd`에
  5종 전부의 시작 다이스 개수 검증을 신규 추가해 회귀 스위트 전체 PASS.
  `docs/DESIGN.md`의 "초기 다이스 구성" 절도 캐릭터별 배분표로 갱신.
  `qa_out/character_select_dice_desc.png`(카드 desc에 시작 다이스 문구가
  겹침 없이 표시)/`qa_out/dungeon_map_berserker_deck.png`(광전사로 실제 런
  시작 → 덱 패널에 공격 4줄/방어 2줄)로 확인. 배분 수치가 실제로 캐릭터
  개성 체감에 도움이 되는지/밸런스가 한쪽으로 쏠리진 않았는지는 사람 플레이
  피드백 필요. docs/STATUS.md 완료 기록(98) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 업적에 유형별 아이콘을 추가한다. 예를 들어
  골드 보유 업적이면 금화가 쌓인 아이콘. 다이스 관련이면 다이스 모양 아이콘.
  → 신규 `code/scenes/achievement_icon.gd`(`AchievementIcon`)가 category 9종
  (start/milestone/dice/gold/combat/pip/bag/shop/material)을 `reward_icon.gd`와
  같은 절차적 `_draw()` 패턴으로 그린다. `code/systems/achievement_manager.gd`의
  `DEFINITIONS` 12종 각각에 유형에 맞는 "icon" 필드를 배정(골드 관련 업적=gold,
  다이스 관련 업적=dice 등)하고, `achievement_panel.gd`의 `_make_row()`가 제목
  왼쪽에 36x36 아이콘을 붙인다(잠긴 업적은 아이콘도 반투명하게 흐림).
  `dice_test.gd`에 신규 검증 `_check_achievement_icons` 추가해 회귀 스위트
  전체 PASS. `qa_out/achievement_panel_icons.png`/`qa_out/
  achievement_panel_icons_bottom.png`(스크롤 상/하단)로 9종 아이콘 전부
  겹침 없이 표시됨을 확인. 같은 "아이콘 추가 2건" 중 캐릭터 스킬 아이콘은
  여전히 미착수(스킬 콘텐츠가 텍스트뿐이라 아이콘을 붙일 대상부터 설계
  필요) — "남은 이슈"에 별도 줄로 남아있음. docs/STATUS.md 완료 기록(97) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 보상 팝업의 밸류에 따라 보상 등급을 나눈다.
  보상 등급은 잠정적으로 S A B C. 4단계로 구분하여 이름붙인다. / 보상 카드에
  보상 등급을 표시하고, 보상 등급에 따라 녹색<파란색<보라색<노란색 색상을
  테두리 및 타이틀 텍스트에 적용한다.
  → `code/systems/dice_item_pool.gd`(4종)/`code/systems/event_item_pool.gd`
  (5종)의 아이템 딕셔너리에 "grade"(S/A/B/C) 필드를 추가(면 개수/효과 범위
  기준 잠정 배정 — 다이스 추가 D4=C/약한 면 강화=C/눈금 획득=C, 다이스 승급
  D6=B/모든 면 통일=B/D8 추가=B, D12 추가=A/D10 승급=A, D20 추가=S).
  `code/scenes/item_card_style.gd`에 `GRADE_COLORS`(C=초록/B=파랑/A=보라/
  S=노랑)와 `grade_color()`를 추가하고, `build_card()`가 카드 테두리·타이틀
  색을 등급색으로 칠하고 타이틀 옆에 등급 배지를 붙이도록 수정. 골드 부족
  카드도 배지만은 원래 등급색을 유지. `dice_test.gd`에 신규 검증
  `_check_item_grades` 추가해 회귀 스위트 전체 PASS. `qa_out/shop_grades.png`/
  `qa_out/event_grades.png`/`qa_out/combat_reward_grades.png`로 3개 화면 확인.
  이 항목의 "이미지를 키우고 이미지 위주로 설명" 부분은 별도 줄로 여전히
  "남은 이슈"에 남아있음(카드 레이아웃을 다시 짜야 하는 더 큰 작업이라 분리
  처리). docs/STATUS.md 완료 기록(96) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 전투 시, 몬스터 hp바 하단에 해당 몬스터에 대한
  스킬/전투 정보를 알려준다. 이는 개발용으로 추후 제거되거나 정보를 간소화시킬 수 있다.
  → `combat_test.gd`에 순수 함수 `_monster_debug_info_text(config)`를 추가해, 몬스터
  config(공격/방어 다이스 개수·면 개수, 기믹 종류/값, 보스 여부)를 사람이 읽을 수 있는
  문구로 변환한다(예: "[QA] 공격 2D4 · 방어 1D4" + 기믹이 있으면 "기믹: 분노 스택
  (공격 최댓값 3회 -> 다음 공격 1D20)" 등 + 보스면 "[보스] 공격+2 / 방어+1 / HP x2
  강화됨"). `combat_test.tscn`에 신규 `MonsterDebugInfoLabel`을 몬스터 HP 막대 바로
  아래에 배치하고(다이스 3D 뷰포트보다 트리상 나중에 두어 다이스 위에 항상 그려지게
  함), `_ready()`에서 텍스트를 1회 채운다. "개발용, 나중에 제거/간소화 가능"이라는
  요청대로 함수 하나 + 라벨 노드 하나로 최소한으로 구현 — 나중에 필요 없어지면
  `_ready()`의 호출 한 줄과 라벨 노드만 지우면 된다. `dice_test.gd` 신규 검증
  (`_check_monster_debug_info_text`, 기믹 없음/분노 스택/고정값/극단+보스 4개 방
  케이스) 추가해 회귀 스위트 전체 PASS. `qa_out/combat_test_monster_debug_info2.png`
  (고블린, 2줄)/`qa_out/combat_test_monster_debug_boss2.png`(다크 나이트, 3줄, 보스
  강화 줄까지 겹침 없이 표시)로 확인. docs/STATUS.md 완료 기록(95) 참고.
- [처리됨 - 2026-09-15] 2026-09-14 상점 품목에서 골드 부족이라는 버튼이 너무 많이
  나온다. 골드 부족 버튼 대신, 선택 불가능한 품목은 패널 색상을 다르게 하여,
  비활성된 선택지임을 알려주는게 좋을 듯 하다.
  → `code/scenes/item_card_style.gd`의 `build_card()`에 `unaffordable: bool` 매개변수를
  추가. true면 카드 배경/테두리를 어둡게(`CARD_BG_UNAFFORDABLE`/
  `CARD_BORDER_UNAFFORDABLE`) 칠하고, 가격 라벨과 같은 줄에 빨간 "골드 부족" 배지
  하나만 붙인다(버튼마다 "골드 부족" 텍스트를 반복하던 것 대신 카드당 한 번).
  `code/scenes/shop.gd`가 골드 비교 결과(`afford`)를 이 매개변수로 넘기고, 버튼
  텍스트는 이제 항상 정상 동작 문구("공격 주머니에 구매" 등)만 쓰고 골드 부족 시엔
  `disabled=true`로만 비활성화한다(주머니가 가득 차서 애초에 적용 불가능한 경우의
  `unavailable_reason` 문구는 그대로 유지 — 이건 "골드 부족"과 다른 사유라 남겨둠).
  구현 중 "골드 부족" 배지를 별도 줄로 추가하면 카드 자연 높이가 늘어나 2행
  그리드에서 아래 행 카드 상단과 겹치는 실제 회귀를 스크린샷으로 발견해, 가격
  라벨과 같은 HBoxContainer 줄에 배지를 붙이는 방식으로 고쳐 높이 증가를 없앴다.
  QA 검증용 0-인자 디버그 훅 `_debug_show_partial_gold()`(골드 12로 맞춰 4개 카드 중
  1개만 구매 가능하게 만듦) 신규 추가. `qa_out/shop_after_nogold2.png`(골드 0, 카드
  4개 모두 어둡게+배지, 겹침 없음)/`qa_out/shop_partial_gold.png`(골드 12, "약한 면
  강화" 카드만 밝은 테두리+정상 버튼, 나머지 3개는 어둡게+배지)로 확인.
  `dice_test.gd` 회귀 스위트 전체 PASS(순수 UI 변경이라 영향 없음). docs/STATUS.md
  완료 기록(94) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 골드가 없는데 골드 소모하는 선택지가 나오면,
  해당 선택지를 비활성화 시켜 반대쪽 선택지만 선택하도록 유도한다.
  → 상점 "구매" 버튼은 이전부터 이미 골드가 부족하면 `disabled=true`로 눌리지
  않았음(로직 자체는 기존에 있었음) — 다만 버튼 텍스트가 전부 "골드 부족"이라
  비활성 상태가 잘 안 드러났던 것을 위 항목에서 카드 색/배지로 시각적으로
  뚜렷하게 보강함. 스토리 이벤트(2택 선택지)는 애초에 "골드가 있어야 고를 수
  있는 선택지"라는 개념 자체가 없음(둘 다 항상 선택 가능, 결과로 골드가
  증감할 뿐이고 손실은 0 밑으로 안 내려가게 클램프됨) — 그래서 이쪽은 적용
  대상이 아님. docs/STATUS.md 완료 기록(94) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 상점은 현재 5개의 방 기준, 2번째 4번째 방에만
  추가한다.
  → `dungeon_map.gd`의 `_room_options_for_index(idx)`에서 상점 노출 판정을
  `rng.randf() < SHOP_CHANCE`(60% 확률 노출)에서 `SHOP_FIXED_ROOM_INDICES.has(idx)`
  (=[1, 3], 0부터 세므로 "2번째/4번째 방")로 바꿔 고정 노출로 변경. event/story는
  기존 확률 노출 그대로 유지. 라운드 마지막 방(5번째, idx=4)은 기존처럼 보스 전투만
  가능(상점 노출 대상 아님, 큐 16 라운드 진행 버그 수정과 무관하게 그대로 유지).
  신규 QA 훅 `_debug_show_room2()`/`_debug_show_room3()`(0-인자 래퍼)로 idx=1(상점
  있어야 함)/idx=2(상점 없어야 함)를 각각 직접 만들어
  `qa_out/dungeon_map_room2_shop.png`(상점 버튼 노출, "2번째 방" 표기)/
  `qa_out/dungeon_map_room3_noshop.png`(상점 버튼 없음)로 확인, 기본 진입(1번째 방)도
  `qa_out/dungeon_map_room1_shopfix.png`로 상점 없음을 재확인 — MapStrip 미리보기의
  방 타입 칩도 같은 함수를 공유하므로 2/4번째 방에만 "상점" 칩이 자동으로 반영됨.
  `dice_test.gd` 회귀 스위트 전체 PASS(결정성 검증은 값 자체가 아니라 "같은 idx는
  항상 같은 결과"만 확인하는 구조라 고정 노출로 바뀌어도 그대로 통과). 상점 위치를
  2/4번째로 고정한 것이 실제로 밸런스상 적당한지(너무 이르거나 늦은 건 아닌지)는
  여전히 사람 플레이 피드백 영역. docs/STATUS.md 완료 기록(93) 참고.
- [처리됨 - 2026-09-15] 2026-09-14 던전 맵에서 각 보상 아이콘이 무엇을 의미하는지
  아이콘 텍스트 또는 범례가 필요할 것 같다.
  → `dungeon_map.gd`에 `_setup_reward_legend()`를 추가해, 골드 라벨 오른쪽 빈 공간에
  RewardIcon(골드/눈금/다이스 3종) + 텍스트 라벨을 한 줄로 고정 표시하는 범례를 붙였다.
  방마다 바뀌는 게 아니라 "아이콘 자체의 뜻"이라 `_ready()`에서 한 번만 만들고 이후
  갱신 불필요. `qa_out/dungeon_map.png`로 골드 라벨/MapStrip과 겹치지 않고 표시됨을
  확인. docs/STATUS.md 완료 기록(92) 참고.

- [처리됨 - 2026-09-15] 2026-09-14 상점 입장 버튼 하단에 보유 골드량을 표시해준다.
  해당 선택지가 의미가 없음을 보여줘야 한다.
  → `dungeon_map.gd`에 `_shop_gold_label`을 추가해 "상점 입장" 버튼 바로 아래에 보유
  골드를 상시 표시한다. 상점 최저가 품목(`shop.gd`의 `boost_weak_face`=10골드,
  `MIN_SHOP_ITEM_COST`로 복제)조차 못 살 만큼 골드가 부족하면 "(구매 가능한 품목
  없음)" 문구 + 붉은색으로 그 선택지가 지금 의미 없음을 미리 알린다. 상점 버튼은
  방마다 노출 여부/순서가 바뀌어 위치가 고정이 아니므로, `_layout_visible_buttons()`
  에서 다른 버튼들과 함께 매번 위치를 다시 계산하고, 상점 버튼이 있을 때만 다음
  버튼과의 간격을 22px 늘려(`SHOP_GOLD_LABEL_GAP`) 라벨이 겹치지 않게 했다(버튼
  5개 + 라벨까지 있는 최악의 경우도 계산상 화면 높이 720 안에 들어옴, 확인 완료).
  `qa_out/dungeon_map.png`(0골드, 경고 문구)/`qa_out/dungeon_map_room2.png`(4개
  버튼 + 상점 라벨, 겹침 없음)/`qa_out/dungeon_map_boss_room.png`(상점이 없는 방에서
  라벨도 함께 숨겨짐)로 확인. `dice_test.gd` 회귀 스위트 영향 없음(순수 UI, 로직
  변경 없음). docs/STATUS.md 완료 기록(92) 참고.

- [처리됨 - 2026-09-14] 2026-09-14 던전 맵 1/3 라운드, 방 0/5 상태에서
  커스터마이징 팝업을 띄웠는데, 전투 방 입장 보상 아이콘이 팝업 창을 뚫고
  나온다.
  → 실제 버그로 확인, 수정 완료. `dungeon_map.gd`의 `_setup_reward_icons()`가
  방 선택 버튼 옆 보상 아이콘 줄을 `add_child()`로 런타임에 추가하는데, 이
  호출이 `dungeon_map.tscn`에서 씬 파일상 마지막 자식인 `CustomizePanel`보다
  늦게(= 트리상 뒤에) 실행되어, 그 아이콘들이 팝업보다 나중에 그려져(= 위에
  보여) 팝업의 90% 불투명 배경을 뚫고 나온 것처럼 보였다.
  `code/scenes/customize_panel.gd`의 `open()`에 `move_to_front()`를 추가해,
  패널이 열릴 때마다 스스로를 부모의 마지막 자식으로 옮겨(= 항상 최상단에
  그려지도록) 고침. 이 스크립트는 `dungeon_map`/`shop`/`event`/`story_event`/
  `combat_test` 5개 화면에서 공용으로 쓰여 다섯 곳 모두에 동일하게 적용됨.
  `git stash`로 수정 전/후 상태를 같은 조건(`scripts/qa_shot.sh dungeon_map 30
  <out> _debug_open_customize`)에서 각각 스크린샷으로 찍어 대조 — 수정 전에는
  "전투 방 입장" 버튼 줄의 금화/다이스/눈금 아이콘 3개가 팝업 위에 원래
  밝기 그대로 떠 있었고, 수정 후에는 다른 UI 요소들처럼 팝업 배경에 가려
  희미하게만 비침을 확인했다. docs/STATUS.md 완료 기록(91) 참고.

- [처리됨 - 2026-09-14] 2026-09-14 방 다섯개 클리어 하고, 새 런으로 돌게 되는데,
  라운드가 진행되어야 한다.
  → 실제 버그로 확인, 수정 완료. 라운드 마지막 방(보스 방, `rooms_cleared ==
  TOTAL_ROOMS - 1`)에도 다른 방과 똑같이 상점/특수 이벤트/스토리 이벤트가
  확률 노출되고 있었는데, 이 세 씬(`shop.gd`/`event.gd`/`story_event.gd`)은
  전투와 무관하게 `RunState.rooms_cleared += 1`만 할 뿐 보스나
  `RunState.advance_round()`를 전혀 모르는 구조였다 — 그래서 마지막 방에서
  전투 대신 이들 중 하나를 고르면 보스를 만나지 않고도 런이 "클리어" 상태가
  되어 `round_index`가 1에 머문 채 "새 런 시작"(`RunState.reset_run()`)으로
  이어지는 게 보고된 증상의 원인이었다. `code/scenes/dungeon_map.gd`의
  `_room_options_for_index(idx)`에서 `idx == RunState.TOTAL_ROOMS - 1`이면
  상점/특수 이벤트/스토리 이벤트를 전부 노출하지 않도록 고쳐, 라운드 마지막
  방은 전투만 가능하게(보스를 반드시 거쳐야 라운드가 넘어가게) 강제함.
  `dice_test.gd`의 기존 방 선택지 결정성 검증을 이 예외 케이스까지 포함하도록
  갱신해 회귀 스위트 전체 PASS, `qa_out/dungeon_map_boss_room_combat_only.png`
  (`_debug_show_boss_room()` 경로, 5번째 방에 "전투" 선택지만 노출)로 실제
  화면 확인. docs/STATUS.md 완료 기록(90) 참고.

- [처리됨 - 2026-09-10] 2026-09-09 **[대형 기획 2] 던전 마지막에 보스급
  몬스터, 3라운드(던전) 클리어해야 최종 클리어**. 지금은 던전(런) 하나에 5방이고
  끝나면 "던전 클리어!" 화면으로 끝나는데, 이를 "라운드"로 재정의: 각 라운드
  (던전) 마지막 방은 지금의 일반 전투 방보다 강한 "보스" 전투로 바꾸고, 보스를
  이기면 다음 라운드(새 던전 맵)로 넘어감. 3라운드(3개 던전)를 전부 클리어해야
  진짜 "최종 클리어"(게임 승리 엔딩). 보스는 일반 몬스터보다 HP/공격/방어가
  눈에 띄게 높거나, 위 캐릭터 기믹처럼 몬스터도 특이 기믹을 가질 수 있음(라운드가
  올라갈수록 더 강한/복잡한 보스). `RunState`에 현재 라운드 번호, 라운드 3개
  클리어 여부 등을 추가해야 할 것으로 보임.
  → **3/3 조각 전부 완료.** 첫 조각(2026-09-09 (83)): 라운드 반복 구조 없이,
  런의 마지막 방(room_index == `RunState.TOTAL_ROOMS - 1`)의 몬스터만 "보스"로
  취급해 스탯을 강화(공격 다이스 +2개/방어 다이스 +1개/최대 HP ×2, 이름 끝에
  "[보스]" 태그). `combat_test.gd`의 `_monster_config_for_room()`에서 판정.
  두 번째 조각(2026-09-09 (87)): `RunState`에 `round_index`/`TOTAL_ROUNDS`
  (=3)/`is_last_round()`/`advance_round()`를 추가(순수 데이터 계층). 세 번째
  조각(2026-09-10 (88)): 보스 처치 시 새 던전 맵(다음 라운드)으로 재진입하도록
  배선 — `combat_test.gd`의 `_apply_room_advance()`가 보스 방 승리 + 마지막
  라운드가 아닐 때 `RunState.advance_round()`를 호출(골드/다이스 주머니/
  인벤토리는 유지, `rooms_cleared`만 리셋), 곧이어 dungeon_map으로 전환되면
  자동으로 새 라운드의 1번째 방으로 이어짐(별도의 "다음 라운드로" 확인 화면
  없이 승리 -> 다음 버튼 -> 새 라운드 맵으로 한 번에 연결). 방 개수가 갑자기
  줄어드는 이유를 알 수 있도록 던전 맵에 "라운드 N/3" 표시도 추가. **마지막
  조각(2026-09-10 (89)):** 3라운드 전부 클리어 시 지금의 "던전 클리어!"
  문구를 `dungeon_map.gd`의 `_update_labels()`에서 `RunState.is_last_round()`로
  다시 나눠 "게임 클리어! 총 3라운드 완주 (마지막 라운드 %d / %d 방 격파)"
  전용 문구로 교체. `dice_test.gd` 신규 검증(83, 87, 88 각 조각 추가분) 전체
  PASS, `qa_out/combat_test_boss_room4.png`(보스 스탯 강화)/
  `qa_out/dungeon_map_round2.png`(라운드 2/3 재진입)/
  `qa_out/dungeon_map_final_clear.png`(게임 클리어! 문구)로 3개 핵심 화면
  전부 겹침 없이 표시됨을 확인. **여전히 사람 판단 필요**: 라운드가 올라갈수록
  몬스터/보스가 더 강해져야 하는지(INBOX.md 원문이 언급했던 부분)는 미반영 —
  지금은 라운드 2/3도 라운드 1과 완전히 같은 room_index 기반 스케일링을
  재사용. 보스 강화폭(+2/+1/×2)이 적당한지도 사람 플레이 피드백 필요.
  docs/STATUS.md 완료 기록(83, 87, 88, 89) 참고.

- [처리됨 - 2026-09-09] 2026-09-09 **[대형 기획 1] 플레이어블 캐릭터 4종
  추가 (총 5종 중 선택 입장)**. 아이디어는 몬스터 다이스 특이 기믹
  (`code/systems`의 min/max 전용, 고정값 다이스, 분노 스택→D20 등)에서
  착안해서 만들 것 — 즉 각 캐릭터가 전투에 들어갈 때 자기 다이스 풀에 특이
  기믹 하나(또는 조합)를 갖고 시작하는 방식으로 캐릭터 개성을 표현. 예시로
  참고할 것: 극단형(다이스가 min/max만 나옴, 하이리스크), 안정형(다이스
  하나가 항상 고정값), 폭발형(특정 값이 나올 때마다 스택이 쌓여 임계치에서
  강한 한 방). 구체적 캐릭터 5종의 기믹 배정과 이름/컨셉은 AI가 제안해도
  되고, 사람이 정해도 됨. 캐릭터 선택 화면(`character_select.tscn`)도 카드
  1개 "확인" 형태에서 5개 카드 중 1개를 고르는 형태로 바꿔야 함.
  → **5/5종 완료(2026-09-09 (84)+(85)+(86))**: 캐릭터 선택 화면을 카드 여러 개 중
  하나를 고르는 UI로 확장 완료(`character_select.gd`/`.tscn`, 카드 폭이
  캐릭터 수에 맞춰 동적으로 줄어들어 5종이 돼도 화면 밖으로 안 잘림 — 4종째로
  늘었을 때 실제로 화면이 잘리는 회귀가 있었고 (85)에서 고침). 신규
  `code/systems/character_profiles.gd`에 극단형("광전사" —
  `DiceBag.force_min_max_faces()`를 공격+방어 둘 다에 적용)/안정형("수호자"
  — 신규 `DiceBag.force_fixed_value_for_die()`로 방어 다이스 "하나만" 고정값,
  예시 문구가 "다이스 하나"라고 명시한 것을 그대로 반영해 몬스터 "오크"의
  주머니 전체 고정과 구분)/폭발형("폭발병" — 몬스터 "고블린"의 분노 스택
  (anger_stack)과 완전히 같은 구조를 플레이어 공격턴에 적용, `combat_test.gd`의
  `player_dice_gimmick`/`player_explosive_stacks`/`player_explosive_pending`
  전투 중 상태로 구현. 공격 다이스가 최댓값 면을 3번 보여주면 다음 공격 한
  턴만 1D20)을 등록, 기존 "견습 모험가"(기믹 없음)와 합쳐 4종. 마지막 다섯
  번째는 인내형("방패병" — 폭발병과 완전히 대칭 구조로, 방어 다이스가 최댓값
  면을 3번 보여주면 다음 방어 한 턴만 1D20으로 굴려 굳건해짐 — INBOX.md 원
  예시 3개가 전부 구현된 뒤 AI가 다섯 번째 컨셉으로 제안·구현, (86))를 등록해
  5종 완성. 광전사/수호자는 `RunState.reset_run(character_id)`가 선택된
  캐릭터의 기믹을 새 주머니에 정적으로 적용하고, 패배 후 재시작처럼 인자 없이
  부르는 기존 호출부는 직전 캐릭터를 유지함. 폭발병/방패병은 둘 다 정적 다이스
  개조가 없어(턴 상태 추적 방식이라) `run_state.gd`의 적용 로직에는 안 걸리고
  `combat_test.gd`가 직접 처리 — 덱 패널에는 표준 다이스 그대로 보이고 전투
  로그에서만 효과가 드러남. 초상화는 기존 `character_portrait_placeholder.gd`를
  색만 다르게 재사용(`set_palette()` — 새로 그리지 않음, 지시대로 도형 조립
  플레이스홀더 유지). docs/STATUS.md 완료 기록(84, 85, 86) 참고. 남은 것은
  5종 전체의 강화폭/체감 밸런스에 대한 사람 플레이 피드백뿐.

- [처리됨 - 2026-09-09] 2026-09-09 (몬스터별 다이스 특이 특징 관련 방향/예시)
  대략적인 방향/예시:
  - 주사위 값 x가 고정 데미지로 들어간다 (굴리지 않고 항상 같은 값).
  - 모든 주사위 눈이 min과 max로만 이루어져 있다 (중간값 없음, 하이리스크/로우리스크).
  - 주사위 x가 나올 때마다 "분노 스택"이 쌓여서, 몇 개 이상 쌓이면 다음 턴에
    20면체 주사위를 돌린다.
  → 예시 3개 전부 구현 완료(작은 단위로 나눠 순차 처리, 2026-09-09 (75)/(77)/(78)).
  "모든 주사위 눈이 min과 max로만 이루어져 있다"는 `DiceBag.force_min_max_faces()`
  (면 값을 절반은 최솟값·절반은 최댓값으로 강제)로 구현해 `combat_test.gd`
  `MONSTER_PROFILES`의 "다크 나이트"(room_index=4)에 `dice_gimmick: "min_max_only"`로
  시범 적용(이름에 "[극단]" 표시). "주사위 값 x가 고정 데미지로 들어간다"는
  `DiceBag.force_fixed_value(value)`(다이스의 모든 면 값을 하나로 통일 — 어느 면이
  뽑히든 결과가 항상 같아지므로 "굴리지 않고 고정값"과 동일한 효과, 별도 상태 추적
  불필요)로 구현해 "오크"(room_index=3)에 `dice_gimmick: "fixed_value"`로 시범
  적용(값은 면 개수 평균 반올림, D6은 4 — 이름에 "[고정값 4]" 표시). "주사위 x가
  나올 때마다 분노 스택이 쌓여서 몇 개 이상이면 다음 턴에 20면체를 돌린다"는
  `DiceBag.count_max_rolls(values)`(x를 "그 다이스의 최댓값 면"으로 해석) +
  `combat_test.gd`의 전투 중 상태(`monster_anger_stacks`/`monster_anger_pending`,
  씬이 끝나면 함께 사라짐)로 구현해 "고블린"(room_index=1)에
  `dice_gimmick: "anger_stack"`으로 시범 적용(3스택에 다음 공격 한 턴만 1D20,
  이름에 "[분노]" 표시). 어떤 몬스터가 각 특징을 가져야 하는지는 몬스터 성격
  기획(아래 항목, 여전히 미착수)이 먼저 정해져야 확정할 수 있어 "고블린"/"다크
  나이트"/"오크" 셋 다 근거 없는 임시 배정 — 성격 기획이 나오면 재배정 가능.
  `dice_test.gd` 회귀 검증(`force_min_max_faces`/`force_fixed_value`/
  `count_max_rolls` 각각의 면 구성·반복 굴림·room1/room3/room4/room0 config 상호
  독립성 대조) 추가로 82개 항목 전체 PASS,
  `qa_out/combat_test_dark_knight_gimmick.png`(room4, "다크 나이트 [극단]"),
  `qa_out/combat_test_orc_gimmick.png`(room3, "오크 [고정값 4]", 교환 결과 칩이 둘 다
  "4"만 표시), `qa_out/combat_test_anger_dice.png`(room1, "고블린 [분노]", 분노
  발동 시 D20 다이스 + 로그 문구)로 실제 전투 화면 겹침 없음을 확인.
  docs/STATUS.md 완료 기록(75, 77, 78) 참고.

- [처리됨 - 2026-09-09] 2026-09-09 다이스 승급 이벤트에서, 면 개수가 가장 작은것 교체가
  아닌 획득으로 바꾼다. 눈금 획득 또는 다이스 승급시, 인벤토리로 들어와서 교체하도록
  한다.
  → `RunState.die_inventory`(pip_inventory와 같은 패턴의 정수 "면 개수" 목록)를 신규
  추가. "다이스 승급" 아이템(kind=upgrade_die, 상점/특수 이벤트/전투 승리 보상 3곳
  공통)이 더 이상 `DiceItemPool.apply()`로 즉시 어느 주머니의 가장 작은 다이스를
  자동으로 골라 교체하지 않고, `apply_upgrade_gain()`으로 인벤토리에 새 다이스를
  쌓기만 함(3곳 모두 attack/defense 버튼 대신 단일 "획득" 버튼으로 UI도 변경).
  `CustomizePanel`(눈금 교환과 같은 오버레이)에 새 "다이스 인벤토리" 흐름을 추가 —
  기존 1단계(눈금 선택) 화면에 "다이스 인벤토리 (N개)" 버튼을 붙여 진입, 인벤토리
  다이스 선택 → 넣을 자리(공격/방어 주머니의 다이스 슬롯) 선택 → 즉시 교환(밀려난
  기존 다이스는 면 개수만 인벤토리로 복귀). 실제 승급이 되는 자리(면 개수가 더 작은
  자리)만 선택 가능하도록 막아 의도치 않은 다운그레이드도 방지함. `dice_test` 회귀
  스위트에 신규 검증 4종(apply_upgrade_gain, is_applicable 항상 true로 변경, 다이스
  인벤토리 교환 로직, 이중 실행 방지) 추가해 전체 68개 항목 PASS. `qa_out/
  shop_upgrade_die.png`/`event_upgrade_die.png`/`customize_die_inventory.png`/
  `customize_die_target.png`로 4개 화면 전부 겹침/크래시 없이 정상 표시됨을 확인.
  docs/STATUS.md 완료 기록(73) 참고.

- [처리됨 - 2026-09-09] 2026-09-09 눈금 이벤트가 잘 안뜨는 것 같다. 눈금은 주사위 교체보다 벨류가 낮으므로, 눈금 여러개 획득하는 이벤트를 넣어 이벤트간 밸런스를 맞춘다.
  → 원인 확인: 지금까지 "특수 이벤트" 방(`EventItemPool`)은 D8/D12/D20 획득, D10 대승급
  4종 다이스 아이템만 제공했고 눈금(pip)을 주는 항목이 아예 없었음(눈금은 전투 승리
  보상 1개뿐 — "잘 안 뜨는 게 아니라 애초에 이 이벤트에는 없었음"). `EventItemPool.ITEMS`에
  "눈금 주머니 획득"(`kind: gain_pips`, 3~5개를 한 번에 `RunState.pip_inventory`로 추가)
  아이템을 5번째로 추가. 공격/방어 주머니를 고르는 기존 아이템들과 달리 대상 주머니가
  없어서, `event.gd`에 `_on_pick_pips()`/`_apply_pips()`를 별도로 만들고 카드에는
  "눈금 획득" 버튼 하나만 표시하도록 분기함(기존 이중 실행 방지 `_picked` 플래그는
  그대로 공유). `dice_test` 회귀 스위트에 새 검증(아이템 존재, 개수 범위, 이중 실행
  방지) 추가, `qa_out/event_pips.png`로 카드 레이아웃 확인. 등장 확률(4종 중 1개,
  무작위 2개 노출)이나 3~5개 수치가 적당한지는 사람 피드백 필요(밸런스 수치 자체는
  "기능 개발 끝난 뒤 마지막에" 튜닝하기로 확인된 사항이라 우선순위 아님).

- [처리됨 - 2026-09-09] 2026-09-09 전투에서 이미지로 보여지는 부분이 덜한데, 주사위값 사이즈업. 체력바 추가 등 정보를 텍스트보다 이미지로 표현하는게 좋을 듯 하다.
  → `combat_test.tscn`에 플레이어/몬스터 HP 막대(배경+채움 ColorRect 2장씩)를 HP
  라벨 바로 아래에 추가. `combat_test.gd`의 `_update_hp_bar()`가 매 교환마다 hp/max_hp
  비율로 채움 너비를 줄이고, 비율 50% 초과=초록/25~50%=주황/25% 이하=빨강으로 색까지
  바꿔 위기감을 시각적으로 드러냄. 교환 결과 다이스 값 칩(`ShapeDieChip`)도 34px ->
  44px로 키움(라벨 폰트는 칩 크기에 비례해 자동으로 커짐). `qa_out/combat_test_hpbars.png`로
  겹침/크래시 없이 정상 표시됨을 확인(몬스터 HP 3/10 상태에서 주황색 막대 정상 표시).
  `dice_test` 회귀 스위트 56개 항목 전체 PASS. docs/STATUS.md 완료 기록(69) 참고.
- [처리됨 - 2026-09-09] 2026-09-09 (STATUS.md 큐 관련 답변) 진짜 분기형 던전 맵
  (선택에 따라 다음 방 구성이 달라지는 노드 그래프)은 만들지 않는다 — 지금의 선형
  구조를 유지한다. 다만 던전 맵에서 방 선택지(전투/상점/특수 이벤트/스토리 이벤트)를
  고를 때, 각 선택지가 어떤 리스크인지는 보이지만 어떤 리턴(보상)을 주는지는 미리
  알기 어렵다 — 선택지마다 예상 보상/효과를 미리 알려주는 표시를 추가한다. 텍스트
  보다 도형/기호/이미지(예: 골드면 동전 아이콘, 눈금 획득이면 눈금 칩, 다이스 승급이면
  주사위 모양 아이콘 등)로 표현할 것.
  → "분기형 맵을 만들지 않는다"는 결정 자체는 반영(더 이상 검토 대상 아님, docs/
  STATUS.md 큐 0번 관련 문구도 갱신함). "선택지마다 예상 보상/효과 아이콘 표시"도
  2026-09-09 (72)에 완료 — `code/scenes/reward_icon.gd`(`RewardIcon`)로 골드(동전
  원)/눈금(점 1개 주사위 면)/다이스(점 3개 주사위 면) 3종 카테고리를 도형으로 그려
  방 선택 버튼 옆과 MapStrip 방 타입 칩에 표시. 실제 수치/상점 판매 품목까지는
  아니고 "카테고리"만 보여줌. docs/STATUS.md 완료 기록(72) 참고.

- [처리됨 - 2026-09-09] 2026-09-09 던전 선택 화면에서 커스터마이징:눈금 교환 ui/ux를
  인지하기 어렵다. 내가 어떤 상태인지, 여기서 무엇을 어떻게 할 수 있는지 알 수 있어야
  한다.
  → `code/scenes/customize_panel.gd`의 3단계(눈금 선택 → 다이스 선택 → 면 선택)
  화면 각각에 "(1/3)", "(2/3)", "(3/3)" 단계 번호를 제목에 명시하고, 제목 아래
  회색 안내 문구를 한 줄씩 추가함 — 1단계는 "보유 눈금 N개 중 무엇을 고르는지 +
  다음에 뭘 하는지", 2단계는 "고른 눈금을 어디에 넣을지 + 아래 숫자가 각 다이스의
  현재 면 구성이라는 것(금색=최댓값)", 3단계는 "면을 고르면 즉시 어떤 값으로
  바뀌는지 + 밀려난 값이 인벤토리로 돌아온다는 것"을 문장으로 알려줌. 인벤토리가
  비어 "다음 단계로 못 가는" 상태에서도 "왜 못 가는지" 문구를 별도로 보여주도록
  분리함. 작업 중 부수적으로 발견한 버그(Label에 autowrap_mode보다 size를 먼저
  설정하면 Godot이 줄바꿈 전 전체 텍스트 폭으로 size를 고정해버려 2단계 안내
  문구가 패널 밖으로 흘러넘치던 문제)도 속성 설정 순서를 바꿔 함께 고침.
  `qa_out/customize_step1_empty.png`/`customize_step1_pips.png`/
  `customize_step2_die.png`/`customize_step3_face.png`로 3단계 전부 겹침/오버플로우
  없이 정상 표시됨을 확인. `dice_test` 회귀 스위트(로직 변경 없음, 순수 UI 텍스트/
  레이아웃) 전체 PASS. "인지하기 쉬워졌는지" 자체는 사람이 실제로 플레이해보고
  판단해야 하는 영역 — 여전히 어렵다면 3단계 흐름 자체를 더 줄이는 등 추가 조치가
  필요할 수 있음. docs/STATUS.md 완료 기록(71) 참고.
- [처리됨 - 2026-09-09] 2026-09-09 (STATUS.md 큐 관련 답변) 밸런스 수치(확률/골드 보상/
  상점 가격/난이도 곡선 등)는 전부 임의값으로 그대로 둔다. 밸런스 조정은 기능 개발이
  모두 끝난 뒤 마지막에 진행할 최종 작업이므로, 지금 단계에서 밸런스 수치 자체를
  다듬는 작업은 우선순위가 아니다.
  → 확인함. 앞으로의 이터레이션에서 확률/가격/HP 등 순수 수치 튜닝 작업은 보류하고
  기능/UX 작업을 우선함(단, "눈금 여러 개 획득 이벤트 추가"처럼 수치가 아니라
  콘텐츠 자체가 없는 항목은 별개로 취급 — docs/STATUS.md 큐 0-A 참고).
- [처리됨 - 2026-09-09] 2026-09-09 (STATUS.md 큐 관련 답변) 덱 상시 표시가 토글 방식인
  것은 충분하다 — 레이아웃을 바꿔가며 완전한 상시 노출로 만들 필요 없음.
  → 확인함. combat_test의 "덱 보기" 토글 방식을 그대로 유지, docs/STATUS.md 큐 0번의
  해당 항목을 완료로 확정.
- [처리됨 - 2026-09-09] 2026-09-09 전투 후 던전으로 돌아가기 버튼을 다음 버튼으로
  텍스트 교체한다.
  → `code/scenes/combat_test.gd`의 승리 시 `next_button.text`를 "던전으로 돌아가기"에서
  "다음"으로 교체(`combat_test.tscn`의 기본 텍스트도 동기화). docs/STATUS.md 완료
  기록(68) 참고.
- [처리됨 - 2026-09-09] 2026-09-09 덱보기 토글창 오픈 시, 기존 깔려있는 다른 ui나
  이미지보다 상단에 위치해야 한다.
  → `code/scenes/combat_test.tscn`의 `DeckPanel`에 `z_index=10`을 줘서, 보상 카드나
  다이스 결과 칩처럼 나중에 add_child()로 추가되는 다른 UI보다 항상 위에 그려지도록
  함. docs/STATUS.md 완료 기록(68) 참고.
- [처리됨 - 2026-09-09] 2026-09-09 결과 화면이 나왔을 때, 덱 보기 토글이 열려있다면
  닫힌다. 덱보기 토글 또는 결과 선택지의 위치를 조정해서, 각각의 정보를 한 눈에 볼 수
  있도록 하되, 겹치지 않도록 한다.
  → `combat_test.gd`가 전투 결과(승리/패배) 화면을 띄우는 시점에 덱 패널이 열려
  있으면 자동으로 닫도록 함. 또한 보상 카드/버튼 영역의 x 범위를 980px(DeckPanel
  왼쪽 끝) 앞에서 끝나도록 좁혀서(카드 폭 400→380, 카드 x좌표 [200,640]→[160,560],
  배경 프레임 폭 1000→820), 덱 패널을 다시 열어도 겹치지 않게 함. QA 디버그 훅
  `_debug_show_reward_with_deck_open()`으로 `qa_out/combat_test_reward_deck_
  overlap.png` 스크린샷 검증 완료. docs/STATUS.md 완료 기록(68) 참고.
- [처리됨 - 2026-09-03] 2026-09-03 커스터마이징은 전투 중에는 불가능해야 한다.
  → 이전 이터레이션이 "어디서든 커스터마이징 가능"을 위해 `combat_test.tscn`에도
  전투 중 언제든 여닫을 수 있는 "커스터마이징" 토글 버튼을 붙였는데, 사용자가 그
  방향을 되돌려 전투 중에는 접근 자체가 불가능해야 한다고 명확히 지시함(이전에
  [보류]로 남아있던 "재현 안 됨" 조사 항목을 사용자가 이 문장으로 다시 정정 — 애초에
  "안 열려야 하는데 열린다"는 버그 신고가 아니라 "안 열려야 한다"는 요구사항이었음).
  `code/scenes/combat_test.gd`의 `CustomizeToggleButton`을 `battle_over`가 true가
  되기 전까지 숨기도록 바꿈(`_ready()`에서 `visible=false`로 시작, `_do_exchange()`가
  승/패를 확정짓는 시점에 `customize_toggle_button.visible = battle_over`로 동기화).
  버튼을 숨기는 것만으로는 QA/코드에서 시그널을 직접 발생시키는 경로까지 막지 못해서,
  `pressed` 핸들러도 `_on_customize_toggle_pressed()`로 분리해 `battle_over`가 아니면
  아무 일도 하지 않도록 이중으로 막음. 승리 보상 화면 안의 "커스터마이징: 눈금 교환"
  버튼(전투가 끝난 뒤에만 뜸)과 던전맵/상점/특수 이벤트/스토리 이벤트 4개 화면의
  상시 커스터마이징은 전투 중이 아니므로 그대로 유지됨. QA로 battle_over=false일 때
  버튼이 안 보이고, 강제로 pressed 시그널을 발생시켜도 패널이 열리지 않는 것(콘솔
  검증)과, 전투가 끝난 뒤에는 버튼이 다시 보이고 정상적으로 열리는 것(스크린샷)을
  확인. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-03] 2026-09-03 주사위 눈금 바꾸는 방법을 인지하기 어렵다. 인벤토리 창에 눈금이 쌓이고, 해당 눈금과 주사위 눈금이 교환되는 형태여야할 것 같다.
  → `RunState.pip_inventory`(정수 "눈금" 배열)를 추가해 전투 승리 보상으로 눈금
  1개(잠정 범위 1..4+방번호, `combat_test.gd`의 `PIP_REWARD_*`)를 쌓는다.
  `code/scenes/customize_panel.gd`의 상호작용 모델을 기존 "다이스 선택 → 면 선택 →
  1..면개수 범위에서 원하는 값 자유 입력"에서 요청하신 "눈금 선택 → 적용할 다이스 선택
  → 면 선택 → 즉시 교환"으로 완전히 바꿈. 교환 시 밀려난 기존 면 값은 인벤토리로
  돌아와(사라지지 않음) 계속 다른 다이스에 쓸 수 있고, 다이스의 면 개수를 넘는 눈금은
  그 다이스의 면 개수로 잘려 적용된다(기존 "값 교체, 상한 있음" 규칙 유지).
  `combat_test.gd`의 승리 보상 화면 안에 있던 자체 다이스/면/값 선택 체인은 제거하고
  공용 `CustomizePanel` 오버레이를 그대로 열도록 통합함(5개 화면 모두 동일 로직).
  QA로 검증: 빈 인벤토리 안내 문구, 눈금-면 교환 로직(콘솔 검증, 밀려난 값이
  인벤토리로 정확히 돌아옴), 면 선택 화면에서 적용될 값이 금색으로 강조 표시,
  전투 승리 보상 흐름과의 연동(패널 닫으면 다음 버튼 복귀) 전부 확인. 골드/눈금
  보상량은 감으로 잡은 잠정값 — 실제 플레이해보고 밸런스가 적당한지 사람 피드백 필요.
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-03(완료)] 2026-09-03 선택지 등에서 내 덱을 항상 볼 수 있고, 커스터마이징도 가능해야할 것 같다.
  → "항상 볼 수 있고" 부분은 `code/scenes/deck_panel.gd`(`DeckPanel`)를 던전맵/상점/
  특수 이벤트/스토리 이벤트/전투(토글) 5개 화면에 붙여 반영됨. "커스터마이징도
  가능해야" 부분도 새 `code/scenes/customize_panel.gd`(`CustomizePanel`)를 던전맵에
  먼저 붙인 뒤(이전 이터레이션), 이번 이터레이션에 shop/event/story_event/combat_test
  4개 화면에도 마저 붙여 5개 화면 전부에서 언제든 열 수 있게 함(combat_test는
  "덱 보기"와 나란한 토글 버튼). docs/STATUS.md 큐 0번/완료 기록 참고.
- [처리됨 - 2026-09-03] 2026-09-03 내 공격 덱과 방어 덱이 어떤 눈금을 보유한 주사위들인지 항상 떠있으면 좋을 것 같다. (전투 중에도, 선택지 중에도)
  → 새 `code/scenes/deck_panel.gd`(`DeckPanel`)를 던전맵/상점/특수 이벤트/스토리
  이벤트 4개 화면 우측에 붙여 공격/방어 주머니의 다이스별 면 구성을 상시 표시.
  **"전투 중에도"도 반영 완료** (2026-09-03 이후 이터레이션) — `combat_test.tscn`은
  화면이 이미 다이스 뷰포트/초상화/로그로 꽉 차 있어 다른 4개 화면처럼 "상시 표시"는
  어려워서, 대신 우측 상단 "덱 보기" 토글 버튼으로 여닫는 오버레이 패널로 구현함
  (완전한 상시 노출은 아니지만 전투 중 언제든 클릭 한 번으로 확인 가능).
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-03] 2026-09-03 전투 시 어떤 주사위에서 어떤 값이 나왔는지, 이미지로 보이면 좋을 것 같다. (세모 안에 숫자 4, 세모 안에 숫자 3, 세모 안에 숫자 2, 네모 안에 숫자 5 등등) (사면체는 세모, 육면체는 네모..)
  → `systems/dice_bag.gd`에 `roll_detailed()`(다이스별 개별 결과 배열)를 추가하고,
  새 `scenes/shape_die_chip.gd`(`ShapeDieChip`)로 다이스 면 모양(D4/D8/D20=삼각형,
  D6=사각형, D10=연꼴 근사=사각형, D12=오각형)에 맞는 아이콘 안에 값을 표시. 전투
  중 매 교환마다 공격/방어 양쪽 다이스 결과를 화면 하단에 이 칩으로 나열함.
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-03] 2026-09-03 주사위 커스터마이징 등, 해당 주사위에서 최고 값을 보유한 상태일때는 다른 눈금과 다른 색상으로 표시해줘야 한다. (명확하게 MAX값임을 알도록 하기 위해)
  → 커스터마이징 3단계(다이스 미리보기 / 면 선택 / 값 선택) 모두에서 그 다이스의
  면 개수(=낼 수 있는 절대 최댓값)와 같은 값의 칩/버튼을 금색 배경+테두리로 강조하도록
  `_make_face_chip()`/`_style_die_face_button()`에 `is_max` 파라미터 추가.
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-02 프로젝트D 폴더가 개발하면서 많이 늘어났는데 정리하자. ProjectD가 루트폴더가 되서, 루트폴더에서는 간결하게 보고싶음. 내가 보면서 피드백해야하는 폴더(docs, qa_out), 리소스가 모여있는 폴더, 코드가 모여있는 폴더로 정리하면 될듯. 분류가 애매하면 Util 폴더를 만들어 몰아담되, 최대한 폴더를 루트에서는 많이 담고싶지 않음. 게임 실행기가 있다면, 루트 폴더에 넣어서 폴더 열면 바로 뭘 하면 될지 알수있게끔 하자.
  → 루트를 `docs/`(기획+피드백), `qa_out/`(스크린샷 산출물), `code/`(스크립트/씬),
  `resources/`(재질 등 리소스), `Util/loop/`(반복 루프 하네스), `scripts/`(QA 실행기,
  루트에 그대로 유지 — 아래 이유 참고), `project.godot` 로 재편했다. `scripts/qa_shot.sh`
  만 예외적으로 루트에 남긴 이유: `.claude/settings.json`의 자동 승인 허용 목록이
  `scripts/qa_shot.sh` 경로를 그대로 참조하고 있어(무인 반복 루프가 이 스크립트를
  사람 개입 없이 실행해야 함), 다른 코드처럼 옮기면 매번 수동 승인이 필요해져 루프가
  멈춘다 — 동시에 "폴더를 열면 뭘 해야 할지 바로 안다"는 요구사항도 이 배치로 충족됨.
  이동 후 `.tscn`/`.gd`의 `res://` 경로, `project.godot`의 autoload/main_scene 경로,
  `.gitignore`, 문서(`docs/AUTOLOAD_SETUP.md`, `Util/loop/loop.sh`, `Util/loop/README.md`)의
  경로 참조를 전부 새 위치에 맞게 수정. `docs/STATUS.md` 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-02 INBOX.md 이 부분을 정리하자. 남은 이슈, 부분 처리됨 이슈, 처리됨 이슈를 분류해서 정리할 것.
  → 이 파일을 "남은 이슈 (미처리)" / "부분 처리됨" / "처리됨" 세 섹션으로 재구성함
  (기존에는 날짜 역순 단일 목록이었음). 각 섹션 안에서는 여전히 최신 항목이 위로
  오도록 정렬. 항목 내용/이력은 그대로 보존하고 분류만 다시 함.
- [처리됨 - 2026-09-07] 2026-09-02 주사위 눈을 보여주는 방식을 텍스트가 아닌 이미지로 보여주도록 한다. 주사위가 펼쳐진 평면도 또는 면을 하나하나 뜯어서 나열한 형태로 보여주면 어떨까? 궁극적으로 하고싶은건 유저가 어떤 주사위의 어느 부분을 개조해야 이득이 될지. 완성하면 어떤 주사위가 될지 예상할 수 있게끔 하는 것.
  → "면을 하나하나 뜯어서 나열한 형태"로 구현 (전개도 방식 대신). `combat_test.gd`의
  커스터마이징 3단계(다이스 목록 → 면 목록 → 값 목록) 전부를 텍스트 버튼에서 주사위
  눈 모양 사각 칩(둥근 테두리 정사각형 + 큰 숫자)으로 교체. 다이스 목록 단계에서는
  각 다이스 옆에 전체 면 구성을 작은 칩으로 미리 보여줘서 "이 다이스가 지금 어떤
  모양인지" 한눈에 파악 가능. **2026-09-07 추가 반영**: 승리 보상/상점/특수 이벤트
  카드(`ItemCardStyle`)에도 결과 다이스가 확정적인 아이템(다이스 추가/승급)에 한해
  `ShapeDieChip` 면 미리보기를 넣어, "카드"에도 "완성하면 어떤 주사위가 될지" 예상
  가능하게 함 — 이전에는 카드 안에 다이스 면 이미지가 없어 텍스트 설명에만 의존했음.
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-02 주사위 눈으로 커스터마이징 할때는 특정 값을 더하는 방식이 아닌, 특정 값으로 교체하는 방식. (4면체는 4를 넘어갈 수 없다)
  → `combat_test.gd`의 커스터마이징 흐름을 3단계로 바꿈: 주사위 선택 → 면 선택 →
  값 선택(1..면 개수 범위에서 직접 골라 그 값으로 교체, 상한은 그 다이스의 면 개수).
  기존 `FACE_BOOST_AMOUNT`(+3 누적) 방식은 제거함. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 주사위 눈으로 주사위를 커스터마이징 할 수 있다.
- [처리됨 - 2026-09-02] 2026-09-01 커스터마이징 하면, 내 덱의 특정 주사위 1개의 한 면 눈금을 바꿀 수 있다.
  → `combat_test.gd` 승리 보상 화면의 "커스터마이징: 다이스 눈금 직접 강화" 버튼으로
  구현. 다이스 선택 → 면 선택 → 그 면 값 +3. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 중요 : 사기 주사위를 만드는 재미가 있도록 한다
  → 면 값 상승에 상한을 두지 않아 반복 강화 시 계속 누적되게 함. 실제로 "사기" 체감이
  적당한지(너무 쉽거나 어렵지 않은지)는 사람이 플레이해보고 추가 피드백 필요.
- [처리됨 - 2026-09-02] 2026-09-01 특수한 이벤트에서는 주사위를 늘리는 이벤트를 제공한다. 다면체 주사위가 나올 수 있다.
  → 던전 맵에 "특수 이벤트" 세 번째 선택지 추가. `scenes/event.gd`(+`.tscn`)에서
  `systems/event_item_pool.gd`(EventItemPool)의 D8/D10/D12급 아이템 중 무료로 하나를
  골라 공격/방어 주머니에 즉시 적용. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 전투에서는 나와 상대 스프라이트가 표시된다.
  → `combat_test.tscn`에 `PlayerPortrait`(기존 캐릭터 선택 화면과 같은 플레이스홀더
  실루엣)와 `MonsterPortrait`(신규 — 뿔 달린 블롭 실루엣, 몬스터별 색 반영) 추가.
  화면 좌우 여백(다이스 뷰포트 바깥)에 배치. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 공방을 주고받을 때는, 웃거나 찡그린다.
  → 매 교환마다 공격한 쪽은 "happy"(웃음), 데미지를 받은 쪽은 "hurt"(찡그림,
  데미지 0이면 표정 변화 없음)로 표정이 바뀜. docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 승리할 때는, 즐거워한다.
  → 승리 시 플레이어 "happy", 몬스터 "sad". docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 패배할 때는, 슬퍼하거나 분노한다.
  → 패배 시 플레이어 "angry" 또는 "sad" 중 무작위, 몬스터 "happy".
  docs/STATUS.md 완료 기록 참고.
- [처리됨 - 2026-09-02] 2026-09-01 승리하면 골드를 주며, 스테이지 대신 상점 이벤트를 갔을 때, 사용할 수 있다.
  → `RunState.gold` 추가, 전투 승리 시 `combat_test.gd`가 골드 지급, `scenes/shop.gd`
  (+`.tscn`)에서 골드로 기존 다이스 아이템(`DiceItemPool` 3종)을 구매해 공격/방어
  주머니에 적용 가능. 가격/보상량은 잠정값 — 사람 피드백 필요. docs/STATUS.md 완료
  기록 참고.
