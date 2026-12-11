extends Node2D
## 전투 씬 (플레이어 vs 몬스터).
## 플레이어 HP는 DESIGN.md 확정 그대로 하드코딩(20)이며 매 전투 시작 시 풀피로
## 초기화된다. 공격/방어 다이스 주머니(RunState.player_attack_bag/player_defense_bag)는
## 초기값은 DESIGN.md 확정 수치(D4x3)지만, 승리 보상으로 얻는 다이스 개조 아이템에 따라
## 런이 진행되는 동안 계속 바뀔 수 있다 (_show_reward_ui() 참고).
## 몬스터는 DESIGN.md에 1번째 방(공격 D4x2/방어 D4x1·HP10)만 확정되어 있고, 그 이후
## 방의 몬스터 구성은 아직 미정이라 RunState.rooms_cleared를 기반으로 잠정적인 난이도
## 스케일링(_monster_config_for_room())을 적용한다 (아래 "몬스터 스케일링" 참고).
##
## 판정은 기존 systems/dice_bag.gd(DiceBag), systems/combat_math.gd(CombatMath)를
## 그대로 재사용한다. 물리적으로 굴러가는 dice/die_d4.tscn(Die)은 "손맛" 연출용이며,
## 실제 합계는 DiceBag.roll()의 RNG 결과를 쓴다 (물리 다이스의 착지 면을 읽어 판정하는
## 기능은 아직 없음 — 알려진 이슈로 STATUS.md에 남김). 다만 다이스 "모양"(면 개수)은
## 각 다이스의 실제 face 배열 길이(bag.dice[i].size())에 맞춰 스폰하므로, 개조 아이템으로
## D6/D8 등으로 승급/추가된 다이스는 굴러갈 때도 그 모양으로 보인다.
##
## 교환 결과가 나오면 다이스별 개별 값(DiceBag.roll_detailed())을 면 모양(삼각/사각/
## 오각) 칩(ShapeDieChip)으로 화면에 표시한다 (INBOX.md 2026-09-03: "어떤 주사위에서
## 어떤 값이 나왔는지 이미지로 보이면 좋겠다"). 다만 이 칩도 여전히 RNG 결과를 보여줄
## 뿐, 물리적으로 굴러가는 다이스가 실제로 그 면으로 착지한 것을 읽어오는 것은 아니다.
##
## 다이스가 완전히 멈췄는지 실제로 감지한다 (linear/angular velocity가 임계값 밑으로
## SETTLE_MIN_FRAMES 프레임 연속 유지되면 정지로 판단). **다이스별로 독립적으로
## 판정한다** — 전체 다이스를 하나의 공용 카운터로 묶으면, 다이스 개수가 많을 때
## 서로 맞닿은 접촉 잔진동으로 어느 한 다이스라도 순간적으로 임계값을 넘기면 전체
## 카운터가 리셋되어 사실상 절대 정지 판정을 못 받는 문제가 있었다 (STATUS.md 알려진
## 이슈: 14개 이상에서 항상 SETTLE_MAX_WAIT로 강제 종료). 다이스마다 자기 카운터가
## SETTLE_MIN_FRAMES에 도달하면 그 다이스는 이후 다시 흔들려도 재검사하지 않으므로,
## 다이스 개수가 늘어도 "다른 다이스의 잔진동 때문에 이미 멈춘 다이스까지 계속
## 기다려야 하는" 상황이 없다. 물리 이상 등으로 끝내 멈추지 않는 경우를 대비해
## SETTLE_MAX_WAIT 초과 시 강제로 진행한다 (안전장치).

const DieScene := preload("res://code/dice/die_d4.tscn")

## 다이스 면 개수(sides)에 따른 잠정 재질 배정. 아직 재질을 직접 고르는 획득 시스템이
## 없어서 "개조로 다이스가 커질수록 더 고급 재질처럼 보인다"는 감으로 매핑함(사람
## 피드백 필요, die_d4.gd 클래스 주석 참고). D4/D6은 시작 재질(plastic) 그대로 둔다.
const MATERIAL_WOOD := preload("res://resources/materials/wood.tres")
const MATERIAL_GLASS := preload("res://resources/materials/glass.tres")
const MATERIAL_METAL := preload("res://resources/materials/metal.tres")

static func _material_for_sides(sides: int) -> DiceMaterial:
	match sides:
		8:
			return MATERIAL_WOOD
		10:
			return MATERIAL_GLASS
		12, 20:
			return MATERIAL_METAL
		_:
			return null # null이면 die_d4.tscn 기본값(plastic)을 그대로 씀

## "황금손"([대형 기획 5] F-2(c), 견습 모험가 시작 스킬) 보너스 계산 — 보유 골드
## 30마다 +1, 최대 +2(골드 60 이상). 순수 함수로 분리해 dice_test.gd가 물리 다이스
## 스폰 없이 직접 호출해 "계산 결과가 실제로 바뀌는가"를 검증할 수 있게 한다.
static func _wealth_bonus(gold: int) -> int:
	return min(2, gold / 30)

## "잡화점"([대형 기획 5] F-2(c), 곡예사 시작 스킬) 조건 계산 — 공격+방어 두
## 주머니를 합쳐 서로 다른 면 개수(D4/D6/D8 …) 종류가 몇 종인지 센다. _wealth_bonus()와
## 같은 이유로 순수 함수 분리.
static func _diverse_dice_type_count(attack_bag: DiceBag, defense_bag: DiceBag) -> int:
	var sides_seen: Dictionary = {}
	for die_faces in attack_bag.dice:
		sides_seen[die_faces.size()] = true
	for die_faces in defense_bag.dice:
		sides_seen[die_faces.size()] = true
	return sides_seen.size()

## "심호흡"/"심호흡+" 보너스 계산 — INBOX.md 2026-10-06 [대형 기획 5] F-3이 지목한
## 미검증 지점(이 함수가 분리되기 전에는 _do_exchange() 안에 인라인돼 있어 물리
## 시뮬레이션 없이는 "적용될 보너스 값"을 단위 테스트할 수 없었음). "+" > base >
## 없음 우선순위, base는 1회성(consume=true일 때 호출부가 player_deep_breath_used를
## 올려야 함)이고 "+"는 매 방어턴 적용(consume=false)이라 플래그를 건드리지 않는다.
static func _deep_breath_bonus(skill_flags: Array, already_used: bool) -> Dictionary:
	if skill_flags.has("deep_breath_plus"):
		return {"bonus": 1, "consume": false}
	if skill_flags.has("deep_breath") and not already_used:
		return {"bonus": 1, "consume": true}
	return {"bonus": 0, "consume": false}

## "맹공"(광전사 등, 공격 다이스 개수 > 방어 다이스 개수) 보너스 계산. "철벽"과
## 완전히 대칭이라 두 함수를 나란히 둔다 — F-3이 지목한 또 다른 미검증 지점(위
## _deep_breath_bonus와 같은 이유로 분리).
static func _aggro_bonus(attack_count: int, defense_count: int) -> int:
	return 1 if attack_count > defense_count else 0

## "철벽"(수호자 등, 방어 다이스 개수 > 공격 다이스 개수) 보너스 계산 — _aggro_bonus와
## 대칭.
static func _wall_bonus(attack_count: int, defense_count: int) -> int:
	return 1 if defense_count > attack_count else 0

## F-3(2번째 조각, 2026-10-07): 여기부터 아래 6개 함수는 "나머지 시작 스킬들"
## (확장/정예/수집가/강철 방비/선제/대비/과적/오뚝이/잡화점)의 보너스 계산을
## _do_exchange() 인라인에서 분리한 것 — 위 _aggro_bonus/_wall_bonus/_deep_breath_bonus와
## 같은 이유(물리 없이 "적용될 보너스 값"을 dice_test.gd가 직접 검증할 수 있게).
## 지금까지는 조건식만 테스트 코드에 손으로 재현해 "조건이 맞는지"만 봤을 뿐, 이
## 함수들이 실제로 호출돼 나온 숫자를 검증하진 않았다(STATUS.md "완료 기록 (153)"
## 참고).

## "확장"/"정예"(견습 모험가 등, 공격+방어 다이스 합계 기준) 보너스 계산 — 두 조건이
## 반대 방향(합계가 크면 확장, 작으면 정예)이라 나란히 둔다. 정예 임계값 7은
## 2026-09-29 기획자 결정(주술사 기본 합계 7이 발동 가능하도록 완화).
static func _expand_bonus(attack_count: int, defense_count: int) -> int:
	return 1 if attack_count + defense_count >= 8 else 0

static func _lean_bonus(attack_count: int, defense_count: int) -> int:
	return 1 if attack_count + defense_count <= 7 else 0

## "수집가"(광전사 등, 눈금 인벤토리 5개 이상) 보너스 계산.
static func _hoard_bonus(pip_count: int) -> int:
	return 1 if pip_count >= 5 else 0

## "강철 방비"(수호자 등, 철제 재질(D12/D20) 다이스 보유) 보너스 계산 — 재질 판정은
## 기존 _material_for_sides()를 그대로 재사용해 두 주머니 중 어느 쪽에든 철제 다이스가
## 있으면 true.
static func _has_metal_die(attack_bag: DiceBag, defense_bag: DiceBag) -> bool:
	for die_faces in attack_bag.dice:
		if _material_for_sides(die_faces.size()) == MATERIAL_METAL:
			return true
	for die_faces in defense_bag.dice:
		if _material_for_sides(die_faces.size()) == MATERIAL_METAL:
			return true
	return false

static func _ironclad_bonus(has_metal_die: bool) -> int:
	return 1 if has_metal_die else 0

## "선제"/"대비"(광전사/수호자, 전투당 1회성 +2) 보너스 계산 — "심호흡"과 같은
## 1회성 패턴이지만 "+" 강화판이 없어 _deep_breath_bonus보다 단순한 int 반환으로 둔다.
## 플래그를 1회만 소모하는 쪽(player_vanguard_used/player_bulwark_used 올리기)은
## 호출부(_do_exchange)가 그대로 담당한다.
static func _vanguard_bonus(already_used: bool) -> int:
	return 0 if already_used else 2

static func _bulwark_bonus(already_used: bool) -> int:
	return 0 if already_used else 2

## "과적"(폭발병, 주머니가 MAX_DICE(6)에 꽉 찼을 때) 보너스 계산.
static func _overflow_bonus(bag_full: bool) -> int:
	return 1 if bag_full else 0

## "오뚝이"(주술사, 플레이어 HP가 최대 HP의 절반 이하) 보너스 계산.
static func _second_wind_bonus(player_hp: int, max_hp: int) -> int:
	return 1 if player_hp * 2 <= max_hp else 0

## "잡화점"(곡예사, 다이스 종류 3종 이상) 보너스 계산 — 종류 집계 자체는 기존
## _diverse_dice_type_count()를 그대로 쓰고, 임계값 판정만 여기서 분리한다.
static func _diverse_bonus(diverse_type_count: int) -> int:
	return 1 if diverse_type_count >= 3 else 0

## "함포 일제사격"(cannon_volley, 해적 전용 기믹, INBOX.md 2026-10-08 [대형 기획 9] I-1)
## 고정 피해 계산 — turn_count(이번 공격이 전투 중 몇 번째 플레이어 공격턴인지, 1부터
## 시작)가 cycle의 배수일 때만 고정 피해를 돌려주고, 그 외에는 0(아직 장전 중). 호출부
## (_resolve_exchange)가 반환값이 0이면 아무 일도 하지 않는다 — 다른 시작 스킬들과 같은
## 이유(물리 없이 dice_test.gd가 직접 호출해 "조건별 결과 숫자"를 검증할 수 있게)로
## 순수 함수 분리. full_damage(기본 false)는 "일제 사격+"(broadside_plus, [대형 기획 9]
## I-3) 전용 — false면 ceil(attack_sum/2.0)(기본/"일제 사격" 공통), true면 attack_sum
## 전부. cycle 자체(3 기본 -> "일제 사격"/+ 보유 시 2)는 호출부가 결정해서 넘긴다.
static func _cannon_volley_damage(attack_sum: int, turn_count: int, cycle: int, full_damage: bool = false) -> int:
	if cycle <= 0 or turn_count % cycle != 0:
		return 0
	if full_damage:
		return attack_sum
	return ceili(attack_sum / 2.0)


## 전설 스킬([대형 기획 15] Q-8(c) 1/4, 2026-10-19) 순수 계산 헬퍼 — 위 _wealth_bonus()
## 등과 같은 이유(dice_test.gd가 물리/RNG 없이 "계산 결과"를 직접 검증할 수 있게)로
## 분리했다.

## "만물의 조화"(견습 모험가 전용 전설) — 그 턴에 굴린 values 중 가장 낮은 값을 보인
## 다이스 1개를 그 턴 가장 높았던 값으로 교체한다. DiceBag.apply_charm_flip()과 달리
## "교체 대상 다이스 자신의 면 최댓값"이 아니라 "그 턴 실제로 나온 최고값"을 그대로
## 쓰므로(상한 없음) — 공격/방어 주머니에 서로 다른 면 개수의 다이스가 섞여 있으면
## 작은 다이스가 더 큰 다이스의 최댓값까지 올라갈 수 있다(DESIGN.md가 전설 스킬 예시로
## 든 "주사위 결과 합산 방식 변경" — 전설다운 강도를 위해 의도적으로 상한을 두지 않음).
## values가 1개 이하면(비교 대상이 없음) 그대로 돌려준다. 동률(여러 다이스가 함께
## 최솟값)이면 먼저 나온(인덱스가 작은) 다이스를 바꾼다(apply_charm_flip과 같은 관례).
static func _apply_harmonize_lowest(values: Array) -> Array:
	if values.size() < 2:
		return values.duplicate()
	var adjusted: Array = values.duplicate()
	var highest: int = adjusted[0]
	for v in adjusted:
		highest = max(highest, v)
	var min_index := 0
	var min_value: int = adjusted[0]
	for i in adjusted.size():
		if adjusted[i] < min_value:
			min_index = i
			min_value = adjusted[i]
	adjusted[min_index] = highest
	return adjusted


## "결의의 반격"(견습 모험가 전용 전설) — 방어 데미지가 0(완전 방어)일 때만 이번 방어
## 합계(def_total)만큼 반격 피해를 돌려주고, 그 외에는 0(아무 일도 없음). 방어 무시
## 고정 피해라 몬스터 방어력과 무관 — cannon_volley/broadside가 이미 쓰는 패턴.
static func _perfect_block_counter_damage(dmg: int, def_total: int) -> int:
	return def_total if dmg == 0 else 0


## "광전 돌격"(광전사 전용 전설) — 폭발 스택 보너스 공격턴(1D20)일 때만 그 결과값을
## max_value(=20)로 강제하고, 평소 공격턴에는 입력값을 그대로 돌려준다(적용 범위를
## 호출부가 is_bonus_turn으로 넘겨 제한).
static func _ragenuke_bonus_value(rolled_value: int, max_value: int, is_bonus_turn: bool) -> int:
	return max_value if is_bonus_turn else rolled_value


## "유혈광란"/"불굴의 보복"(광전사 전용 전설 2종) 공용 계산식 — 최댓값(유혈광란)/
## 최솟값(불굴의 보복)을 보인 다이스 개수(hits)에 비례한 방어 무시 고정 피해. 둘 다
## 같은 "다이스 개수 x 고정값" 공식이라 하나의 순수 함수로 공유한다(per_die 기본값 2 —
## 전투 수치가 아니라 밸런스 감으로 잡은 잠정값, 사람 플레이 피드백 필요).
static func _legend_hits_bonus_damage(hits: int, per_die: int = 2) -> int:
	return hits * per_die


## HP가 "절반 이하"인지 판단하는 공용 조건 — "최후의 보루"(수호자 전설)/"최후의 폭발"
## (폭발병 전설, [대형 기획 15] Q-8(c) 2/4)이 공유하는 위기 상황 판정. MonsterSkills.
## modify_monster_roll()의 guard_up/bloodlust가 쓰는 "hp <= max_hp / 2.0"와 같은 공식.
static func _is_hp_half_or_below(hp: int, max_hp: int) -> bool:
	return hp <= max_hp / 2.0


## "반격의 벽"(legend_guardian_overguard, 수호자 전용 전설) — 방어 합계가 몬스터 공격
## 합계를 초과한 만큼(과잉 방어분)을 방어 무시 반격 피해로 돌려준다. "결의의 반격"
## (_perfect_block_counter_damage)과 달리 완전 방어(dmg==0)를 요구하지 않는다 — 방어가
## 공격보다 "많이" 셌으면 그 차이가 그대로 반격 피해가 된다(부족하면 0).
static func _overguard_counter_damage(atk_total: int, def_total: int) -> int:
	return max(0, def_total - atk_total)


## "절대 폭발"(legend_explosive_absolute, 폭발병 전용 전설) — 폭발 스택 보너스 공격턴
## (1D20)일 때만, 몬스터 방어에 막혀 줄어든 피해량(atk_total - dmg)을 방어 무시 고정
## 피해로 그대로 돌려줘 보너스 턴 피해가 사실상 방어를 완전히 무시하게 만든다. 보너스
## 턴이 아니거나 이미 방어를 전부 뚫었으면(atk_total == dmg) 0.
static func _absolute_detonation_bonus_damage(atk_total: int, dmg: int, is_bonus_turn: bool) -> int:
	return max(0, atk_total - dmg) if is_bonus_turn else 0


## [대형 기획 15] Q-8(c) 3/4(2026-10-20) 전설 스킬(주술사/매혹사) 순수 계산 헬퍼 — 위
## 1/4·2/4 헬퍼와 같은 이유로 분리.

## "저주의 흡수"(legend_shieldbearer_lifecurse, 주술사 전용 전설) — 수호 보너스
## 방어턴(1D20)에서만, 방어 합계가 몬스터 공격 합계를 초과한 만큼(_overguard_
## counter_damage()와 같은 공식)을 반격 피해 대신 플레이어 체력 회복량으로
## 돌려준다. 보너스 턴이 아니면(평소 방어턴) 0 — "1D20 방어 특화" 정체성대로
## 보너스 턴에만 발동한다.
static func _curse_absorb_heal(atk_total: int, def_total: int, is_bonus_turn: bool) -> int:
	return max(0, def_total - atk_total) if is_bonus_turn else 0


## "저주의 전이"(legend_shieldbearer_curseseal, 주술사 전용 전설) — 저주 각인
## (marks, 이 전투에서 수호 보너스 방어턴이 발동한 횟수) 1개당 몬스터 공격 합계를
## per_mark만큼 영구히 깎는다. per_mark 기본값은 다른 전설 고정 피해 공식
## (_legend_hits_bonus_damage())과 같은 잠정값 2.
static func _curse_seal_reduction(marks: int, per_mark: int = 2) -> int:
	return marks * per_mark


## "매혹 심화"/"매혹 심화+"가 올리는 charm_flip 대상 다이스 개수(1->2->3) 계산을
## 공용 순수 함수로 뽑았다 — 기존에는 _resolve_exchange() 안 if 블록에만 인라인돼
## 있어 "매혹의 응보"(legend_enchantress_retribution) 같은 다른 지점에서 같은 값을
## 재사용할 수 없었다(동작은 완전히 동일, 순수 함수 분리만 — charm_flip 블록도 이
## 함수를 호출하도록 함께 바꿈).
static func _charm_amplify_count(skill_flags: Array) -> int:
	if skill_flags.has("charm_amplify_plus"):
		return 3
	elif skill_flags.has("charm_amplify"):
		return 2
	return 1


## [대형 기획 15] Q-8(c) 4/4(2026-10-20) 전설 스킬(곡예사/해적) 순수 계산 헬퍼 — 위
## 1/4~3/4 헬퍼와 같은 이유로 분리. 곡예사는 "이벤트 판정 D12·라운드 전환 공격/방어
## 다이스 교환" 정체성, 해적은 "3턴 주기 함포 고정 피해·쿨타임" 정체성과 시너지를 갖도록
## 설계했다.

## "완벽한 묘기"(legend_juggler_balance, 곡예사 전용 전설) — 이번 턴에 "쓰는" 주머니의
## 합계(used_total)와 "쓰지 않는 손"(반대 주머니)의 합계(alt_total) 중 더 높은 쪽을
## 이번 턴 실제 합계로 채택한다(DESIGN.md가 전설 예시로 든 "굴림 결과 합산 방식 변경" —
## 다이스 값 자체는 그대로 두고 어느 쪽 총합을 쓸지만 바꾼다).
static func _juggle_balance_total(used_total: int, alt_total: int) -> int:
	return max(used_total, alt_total)


## "운명의 보정"(legend_juggler_fatecorrect, 곡예사 전용 전설) — 캐릭터의 이벤트
## 주사위(event_die_sides, 곡예사는 1D12)를 전투에도 추가로 굴려, 이번 턴 가장 낮은
## 다이스 값보다 높으면 그 자리를 대체한다. _apply_spare_die()와 같은 "여분 다이스로
## 최저값 대체" 패턴이지만, 대체용 다이스가 자기 주머니 타입이 아니라 이벤트 주사위로
## 고정된다는 점이 다르다(이벤트 D12 특화를 전투로 끌어들이는 새 메커니즘). bag은
## 대체 대상 다이스가 속한 주머니(호출부가 atk_bag/def_bag 중 그 턴에 맞는 쪽을
## 넘김) — [대형 기획 15] Q-8(d) 밸런스 조정(2026-10-20): 대체값을 "그 다이스 자신의
## 면 최댓값"으로 상한한다(_apply_spare_die()가 "여분 다이스 자체를 bag.dice[0]과
## 같은 면 개수로 만든다"는 같은 원칙을 "다른 방식(대체용 주사위 자체가 아니라 결과값
## 상한)"으로 적용한 것 — 여기서는 대체용 다이스가 이벤트 주사위(캐릭터 고정, 곡예사는
## D12)여야 "이벤트 D12 특화"가 전투에서 보이므로, 다이스 종류 자체는 못 바꾸고 결과값만
## 상한한다). 상한이 없던 최초 구현은 D12(평균 6.5)가 곡예사 기본 주머니(D4, 평균 2.5)의
## 최저값을 "매 턴 공격/방어 양쪽" 대체해 balance_sim 격리 측정에서 곡예사 자체 전설
## 3종 중 압도적 1위(+18.7%p, 다른 2종은 각각 -0.6%p/+5.8%p)로 확인됐다 — 상한을
## 두면 "이벤트 주사위로 최저값을 대체한다"는 정체성은 그대로 유지하면서 대체 가능한
## 최댓값만 자기 주머니 다이스 수준으로 낮아진다(docs/BALANCE_TUNING_LOG.md 참고).
## logs는 호출부(_resolve_exchange) 책임 — 이 함수는 값만 계산한다.
static func _apply_fate_die(bag: DiceBag, values: Array, sides: int, logs: Array = []) -> Array:
	if values.is_empty():
		return values
	var fate_bag := DiceBag.new(sides, 1)
	var fate_value: int = fate_bag.roll_detailed()[0]
	var adjusted: Array = values.duplicate()
	var min_index := 0
	for i in adjusted.size():
		if adjusted[i] < adjusted[min_index]:
			min_index = i
	var cap: int = fate_value
	if min_index < bag.dice.size():
		cap = bag.dice[min_index].size()
	var capped_value: int = min(fate_value, cap)
	if capped_value > adjusted[min_index]:
		logs.append("운명의 보정: 이벤트 주사위(1D%d) 결과 %d(자기 주머니 면 상한 %d 적용 -> %d)로 최저 다이스 값 %d 대체" % [sides, fate_value, cap, capped_value, adjusted[min_index]])
		adjusted[min_index] = capped_value
	return adjusted


## "무한 장전"(legend_pirate_overload, 해적 전용 전설) — 함포 일제사격이 발동할 때마다
## 다음 발동까지 필요한 주기를 1턴씩 줄인다(최소 min_cycle=1, 그 아래로는 안 내려감).
## cycle 자체가 아니라 "다음에 쓸 cycle"을 돌려주는 순수 함수라, _cannon_volley_cycle()
## 의 "cycle 결정은 호출부 책임" 관례를 그대로 따른다.
static func _overload_next_cycle(current_cycle: int, min_cycle: int = 1) -> int:
	return max(min_cycle, current_cycle - 1)


## "처형자의 포격"(legend_pirate_execute, 해적 전용 전설) — 몬스터 HP가 절반 이하일
## 때만 함포 고정 피해(cannon_dmg)와 같은 크기의 추가 피해를 돌려줘 사실상 2배로
## 만들고, 그 외에는 0(배율 없음). _is_hp_half_or_below()(2/4부터 있던 공용 조건,
## 원래 플레이어 HP 전용이었지만 hp/max_hp 두 숫자만 받으므로 몬스터 HP에도 그대로
## 재사용 가능)를 그대로 쓴다.
static func _execute_cannon_bonus(cannon_dmg: int, monster_hp: int, monster_max_hp: int) -> int:
	return cannon_dmg if _is_hp_half_or_below(monster_hp, monster_max_hp) else 0


const SETTLE_LIN_THRESHOLD := 0.08
const SETTLE_ANG_THRESHOLD := 0.5
const SETTLE_MIN_FRAMES := 10
const SETTLE_MAX_WAIT := 4.0
const EXCHANGE_PAUSE_TIME := 0.8
## [대형 기획 17] S-7(b)(2026-10-28) — 예전엔 고정 높이 패널(스크롤 없음)이라 6줄로
## 제한해야 화면 밖으로 안 넘쳤다. 이제 _log_clip이 내부 스크롤을 지원하므로(아래
## _setup_log_panel() 참고) 더 긴 기록을 유지해도 패널 자체는 화면 밖으로 안 나간다 —
## 다만 끝없이 쌓이진 않게 넉넉한 상한만 유지한다.
const MAX_LOG_LINES := 200

## 다이스 개수가 아이템(다이스 추가/승급)으로 늘어나도 바닥 벽(x ±2.45 부근) 밖으로
## 스폰되지 않도록, 한 줄에 최대 이만큼만 놓고 그 이상은 z축으로 다음 줄에 놓는다
## (알려진 이슈: 큐 2 "다이스 개수가 늘어나면 재검증 필요" 반영).
const DICE_SPAWN_PER_ROW := 4
const DICE_SPAWN_COL_SPACING := 0.45
const DICE_SPAWN_ROW_SPACING := 0.5

## [대형 기획 13] M-2(2026-10-14): 아래 HUD 관련 변수들은 더는 tscn에 미리 박힌 노드를
## @onready로 받지 않는다 — 캐릭터 퍼스널 컬러 테두리가 패널마다 필요해 dungeon_map.gd의
## _setup_hud_bar() 패턴처럼 _setup_combat_hud()가 런타임에 직접 만든다. 변수 자체는
## 그대로 남겨 기존 _update_labels() 등 호출부의 텍스트/색 갱신 로직을 건드리지 않는다.
var player_hp_label: Label
var monster_hp_label: Label
var monster_family_icon: FamilyIcon
## [대형 기획 13] M-5a(2026-10-15): UIKit.make_hp_bar()가 이미지 스킨(resources/ui/
## bar/hp_frame_*.png + hp_fill.png)이 있으면 NinePatchRect를, 없으면 기존 ColorRect를
## 돌려준다 — 둘 다 받을 수 있게 타입을 Control로 완화했다(_update_hp_bar()가
## `fill is ColorRect`로 분기해 .color/.modulate 중 맞는 쪽을 칠한다).
var player_hp_bar_fill: Control
var monster_hp_bar_fill: Control
## 스킨이 있으면 프레임 안쪽 홈만큼 PLAYER/MONSTER_HP_BAR_WIDTH보다 작다 — hp 비율
## 계산의 실제 기준폭(UIKit.make_hp_bar()의 "fill_full_width" 반환값).
var player_hp_bar_full_width: float
var monster_hp_bar_full_width: float
var turn_label: Label
var monster_name_label: Label
var monster_tier_label: Label
## [대형 기획 13] M-5(b) — badge/tier_{normal,elite,boss}.png가 있으면 보이는 아이콘
## (없으면 숨김, _apply_monster_tier_badge() 참고).
var monster_tier_icon: TextureRect
var monster_trait_label: Label
var player_status_label: Label
## _setup_combat_hud()가 만든 패널 3개(좌/중앙/우) — QA 캐릭터 전환 훅이 다시 그릴 때
## 이전 패널을 지우는 용도로만 쓴다(로그 패널은 log_label을 재사용해야 해서 별도
## _log_panel로 관리 — _setup_log_panel() 참고).
var _hud_panels: Array[Node] = []
var _log_panel: PanelContainer
## [대형 기획 17] S-7(b)(2026-10-28) — 전투 기록 패널이 화면(720px) 밖으로 삐져나가던
## 버그(_setup_log_panel() 주석 참고) 수정용. customize_panel.gd의 "Container 레이아웃에
## 기대지 않는 수동 스크롤"(ScrollContainer가 Node2D 루트 씬에서 NOTIFICATION_SORT_
## CHILDREN 계산이 신뢰할 수 없었던 전례)과 같은 이유로 실제 ScrollContainer 대신
## clip_contents=true인 평범한 Control(_log_clip, 높이 고정) 안에서 log_label을 수동
## position.y로 밀어 올리는 방식을 쓴다 — _scroll_log_to_bottom() 참고.
var _log_clip: Control
@onready var monster_debug_info_label: Label = $MonsterDebugInfoLabel
@onready var log_label: Label = $LogLabel
@onready var dice_root: Node3D = $DiceViewportContainer/DiceViewport/DiceRoot
@onready var next_button: Button = $NextButton
@onready var player_portrait: CharacterPortraitPlaceholder = $PlayerPortrait
@onready var monster_portrait: MonsterPortraitPlaceholder = $MonsterPortrait
@onready var deck_toggle_button: Button = $DeckToggleButton
@onready var deck_panel: DeckPanel = $DeckPanel
@onready var customize_toggle_button: Button = $CustomizeToggleButton
@onready var customize_panel: CustomizePanel = $CustomizePanel
@onready var skill_codex_button: Button = $SkillCodexButton
@onready var skill_codex_panel: SkillCodexPanel = $SkillCodexPanel
## [대형 기획 8] H-1(2026-10-08) — 테스트 전투 결과 화면 전용 버튼 2개(평소 NextButton
## 자리를 대신함). RunState.test_battle일 때만 보인다.
@onready var test_retry_button: Button = $TestRetryButton
@onready var test_back_button: Button = $TestBackButton

var player_hp := 20
const PLAYER_MAX_HP := 20

## INBOX.md 피드백(2026-09-09) "체력바 추가 등 정보를 텍스트보다 이미지로 표현하는게
## 좋을 듯" — HP를 텍스트 라벨뿐 아니라 채워진 정도로 보여주는 막대(ColorRect 2장)로
## 함께 보여준다. [대형 기획 13] M-2(2026-10-14)로 HUD가 전부 런타임 생성으로 바뀌면서
## 너비는 _setup_combat_hud()가 만드는 HP 바 Control의 custom_minimum_size와 맞춰뒀고,
## 두께도 16 -> HP_BAR_HEIGHT(28)로 키워 "두껍게"(INBOX M-2 원문) 요구를 반영했다.
const PLAYER_HP_BAR_WIDTH := 310.0
const MONSTER_HP_BAR_WIDTH := 330.0
const HP_BAR_HEIGHT := 28.0
## [대형 기획 13] M-2(2026-10-14) — INBOX M-2 "캐릭터/몬스터 그림... 크기를 키운다".
## 기존 기준 배율 1.0(플레이어)/1.25(보스)보다 전반적으로 키우되, tscn의 새 portrait
## position(안쪽으로 당김)과 함께 화면 밖으로 잘리지 않는 선으로 맞춘 값.
## 플레이어 포트레이트 전용(아래 MONSTER_PORTRAIT_SCALE_BY_TIER와 분리 — [대형 기획 15]
## Q-1(24) 전까지는 몬스터 "일반" 배율도 이 상수를 같이 썼으나, 정예/보스와 위계 차이를
## 분명히 벌리려고 몬스터 쪽만 분리했다. 이 상수는 플레이어 쪽 동작 보존을 위해 그대로 둠).
const PORTRAIT_SCALE_NORMAL := 1.1

## [대형 기획 15] Q-1(17, 24, 2026-10-16) — 몬스터 포트레이트 배율을 일반/정예/보스
## 티어별로 데이터 표(하드코딩 분기 대신 Dictionary)로 분리한다. 사용자 피드백(24):
## "보스가 다른 몬스터와 사이즈가 비슷해 위상이 안 높아 보인다" — 기존엔 일반/정예가
## 둘 다 PORTRAIT_SCALE_NORMAL(1.1)을 그대로 썼고 보스도 1.3배뿐이라 세 티어가 거의
## 구분되지 않았다. 제안 범위(일반 1.0/정예 1.15/보스 1.6~1.8) 안에서, 보스를
## BOSS_PORTRAIT_POSITION_SHIFT로 왼쪽(화면 안쪽)으로 당겨 커진 크기가 화면 밖(1280)
## 으로 안 나가게 했다 — 아래 _check_q1_monster_portrait_bounds() 계산 검증 참고.
const MONSTER_PORTRAIT_SCALE_BY_TIER := {
	"normal": 1.0,
	"elite": 1.15,
	"boss": 1.6,
}
## combat_test.tscn의 MonsterPortrait 기본 position과 반드시 일치해야 한다(그 값을
## 코드에서 다시 읽지 않고 상수로 복제 — _ready()가 매번 이 상수 기준으로 재설정하므로
## tscn 쪽 값은 에디터에서 보일 초기값일 뿐 실제로는 항상 이 상수로 덮어써진다).
const MONSTER_PORTRAIT_BASE_POSITION := Vector2(1170.0, 300.0)
## 보스만 배율(1.6)이 커진 만큼 오른쪽 화면 경계에 닿지 않도록 왼쪽으로 당기는 보정.
## [미니 기획 ART-1c-5](2026-10-19) y=130 추가 — BOSS_FACE_CROP_RATIO가 크롭을 왕관
## 꼭대기까지 올리면서, 보스 포트레이트 박스 상단(y=133.6, 기존 x 보정만 있었을 때
## 실측값)이 몬스터 HUD 패널(우측 상단, 실측 바닥 y≈243)보다 한참 위라 왕관이 패널에
## 가려 안 보였다(겹침이 아니라 "패널이 왕관 위에 그려짐" — _hud_panels가 런타임에
## 나중에 추가돼 z-order가 더 위). y=130을 더해 박스 상단을 패널 바닥+여백(약 20px)
## 아래로 내린다 — 박스 하단은 "전투 기록" 로그 패널 상단(y=572)과 약간 겹치지만
## face_art_fade 셰이더의 기존 하단 페이드(fade_start=0.76, 모든 티어 공통)가 박스
## 하단 24%를 이미 점점 투명하게 만들어 그 구간이라 시각적으로 거의 안 걸린다(셀프
## 피드백 캡처로 확인). 셀프 피드백으로 확정한 값, dice_test.gd의
## _check_art1c5_boss_crop()가 패널 하단 y + 여백 이상인지 실제 계산으로 검증.
const BOSS_PORTRAIT_POSITION_SHIFT := Vector2(-60.0, 130.0)

## [미니 기획 ART-1c-6](2026-10-21) — 보스만 있던 위 HUD 패널 회피 보정을 일반/정예
## 티어에도 적용한다. ART-1c-5 당시엔 "일반/정예는 요구사항이라 손대지 않는다"였지만,
## 아트 스레드 재확인 결과 일반/정예도 보스와 똑같이 몬스터 HUD 패널(우측 상단,
## _setup_combat_hud()가 "특성" 줄 텍스트 길이에 따라 런타임에 높이를 정함)에 머리가
## 가려지고 있었다 — `_debug_print_boss_rects()`로 실측한 값:
##   - 일반(스케일 1.0, 예: shadow/skeleton — personality 1줄, 스킬 0~1개):
##     패널 바닥 y=243, 보정 전 포트레이트 상단 y=196(패널보다 47px 위, 완전히 가려짐).
##   - 정예(스케일 1.15, 예: skeleton_knight/dark_wolf — personality 2줄 + 스킬 2개로
##     일반보다 패널이 더 큼): 패널 바닥 y=262, 보정 전 포트레이트 상단 y=180.4.
## 카탈로그 전수(일반 20종 personality 최장 104자/스킬 최대 1개, 정예 8종 전부
## personality 2줄 wrap + 스킬 정확히 2개 공식)로 패널 높이가 각각 187px/206px에서
## 수렴하는 것까지 확인(전수 personality 길이가 더 늘어나면 이 상수도 다시 재야 함 —
## dice_test.gd의 _check_art1c6_portrait_hud_margin()이 매 이터레이션 카탈로그 전수로
## 재검증). 보스와 같은 방식(고정 상수 + 여백 ~20px)으로 패널 바닥 + 20px 아래에
## 포트레이트 상단이 오도록 역산: 일반 shift.y=70(상단 196->266, 여백 23px),
## 정예 shift.y=105(상단 180.4->285.4, 여백 23.4px) — x는 둘 다 화면 오른쪽 경계
## (1280) 안에 이미 들어와 보정이 필요 없어 0(보스만 배율이 훨씬 커서 x 보정이 필요).
const MONSTER_PORTRAIT_POSITION_SHIFT_BY_TIER := {
	"normal": Vector2(0.0, 70.0),
	"elite": Vector2(0.0, 105.0),
	"boss": BOSS_PORTRAIT_POSITION_SHIFT,
}
## [대형 기획 13] M-3 — 감독 추가 비평(2026-10-14) 전까지 승리 보상 화면
## (_show_reward_ui/_add_reward_frame)이 쓰던 y=120 기준값은 M-2 이전(다이스 뷰포트가
## offset_top=120이던 시절)의 값이 그대로 남은 것이었다. M-2가 다이스 뷰포트를 184로
## 내렸지만(위 HUD 패널과 안 겹치게) 보상 화면 좌표는 따라가지 못해, 새 플레이어/몬스터
## HUD 패널 하단과 보상 화면 반투명 배경이 살짝 겹치는 회귀가 생겼다(STATUS.md 199
## 인수인계 기록). REWARD_FRAME_TOP을 다이스 뷰포트와 같은 184로 맞추고, 그 안에서
## 카드/버튼이 "전투 기록" 패널 위에서 끝나도록 REWARD_FRAME_BOTTOM/REWARD_CARD_HEIGHT를
## 함께 조정했다 — 이후 다이스 스테이지 확대(아래 EXCHANGE_* 주석 참고)로 "전투 기록"
## 패널이 552->572로 20px 더 내려가면서 이 값들도 같이 20px(356->376, 230->250)
## 늘어났다.
const REWARD_FRAME_TOP := 184.0
const REWARD_FRAME_BOTTOM := 560.0
const REWARD_CARD_HEIGHT := 250.0
## 보상 프레임 위쪽에서 카드 시작까지의 거리. 2026-10-28 감독 수정: 65 -> 58로 올려
## 카드가 내용으로 길어져도 아래 "커스터마이징"/"건너뛰기" 줄과 겹치지 않게 여유를 둠.
const REWARD_CARD_TOP_OFFSET := 58.0
## [대형 기획 17] 감독 캡처 검수(2026-10-28) ② — 보상 프레임 오른쪽 끝이 x=960이라
## 오른쪽 몬스터 정보 패널(x≈903~)의 아래쪽(설명·특성 줄)을 덮었다. 프레임을 몬스터
## 패널 왼쪽 끝 앞에서 끝나게 좁히고, 카드 두 장과 아래 버튼 줄을 이 폭 안에서 같은
## 열로 맞춘다(③ 정렬). dice_test가 실제 몬스터 패널 rect와 겹치지 않는지 잰다.
const REWARD_FRAME_LEFT := 140.0
const REWARD_FRAME_RIGHT := 888.0
const REWARD_INNER_PAD := 20.0
const REWARD_CARD_GAP := 16.0
## ③ — 아래 버튼 줄과 프레임 아래 테두리 사이 최소 여백(기존 2px -> 12px).
const REWARD_ACTION_BOTTOM_PAD := 12.0
const REWARD_ACTION_HEIGHT := 36.0
## 체력 비율에 따라 초록(넉넉) -> 주황(경고) -> 빨강(위험)으로 막대 색이 바뀐다 —
## "쪼이는 맛"(위기감)을 색으로도 드러내기 위함.
const HP_BAR_COLOR_HIGH := Color(0.35, 0.85, 0.35)
const HP_BAR_COLOR_MID := Color(0.95, 0.75, 0.25)
const HP_BAR_COLOR_LOW := Color(0.9, 0.25, 0.25)

## [미니 기획 ART-1c-4] 교환 결과 줄의 "공격"/"방어" 라벨 전용 고정 색. 예전엔
## _add_exchange_group_label()이 atk_color/def_color(= 몬스터 색/기본값)를 그대로
## 텍스트에 썼는데, 어두운 몬스터(그림자 등)의 monster_color가 거의 검정이라 전투
## 배경(어두운 돌바닥)과 겹쳐 라벨이 안 보이는 문제가 감독 캡처로 확인됐다
## (qa_out/art1c4_shadow_attack_before.png). 라벨은 "이번 교환에서 누가 때리고
## 누가 막는가"라는 역할 표시일 뿐 "그 다이스가 누구 색인가"와는 무관한 정보이므로,
## 다이스 3D 색/칩 테두리(atk_color/def_color, _layout_dice_chip_row()에서 그대로
## 유지)와 분리해 텍스트 전용 고정 팔레트를 쓴다 — "공격"은 능동적으로 때리는 쪽이라
## 금색으로 눈에 띄게, "방어"는 어두운 패널 배경에서도 WCAG AA(4.5:1) 이상 대비를
## 보장하는 밝은 회백색(기존 폴백값 그대로, 몬스터 색과 무관하게 항상 이 색).
const ATTACK_LABEL_COLOR := Color(1.0, 0.82, 0.3)
const DEFENSE_LABEL_COLOR := Color(0.85, 0.85, 0.85)

var monster_hp: int
var monster_max_hp: int
var monster_attack_bag: DiceBag
var monster_defense_bag: DiceBag
var monster_name := "몬스터"
var monster_color := Color(1, 1, 1, 0)
## G-2(MonsterSkills) 이후로는 실제 분기 로직에는 더 안 쓰이고(그건 monster_skill_ids/
## monster_skill_state가 담당) 디버그 정보 줄/QA 훅 표시용 라벨로만 남아있다.
var monster_dice_gimmick := ""
## 이번 방의 몬스터가 "보스"였는지([대형 기획 2] 조각 (b)) — _monster_config_for_room()의
## is_boss를 _ready()에서 그대로 저장해두고, _apply_room_advance()가 승리 시 이 방이
## 라운드의 마지막(보스) 방이었는지 판단해 RunState.advance_round() 호출 여부를 정하는 데 쓴다.
var monster_is_boss := false
## 이번 방이 "정예 전투"였는지(INBOX.md [대형 기획 6] G-7) — monster_is_boss와 같은
## 패턴. RunState.pending_elite_fight를 _ready()에서 소비한 결과를 그대로 저장해
## _apply_room_advance()(골드 x2)/_show_reward_ui()(A급 이상 중심 보상)가 분기에 쓴다.
var monster_is_elite := false
## G-8(2026-10-07) — 이번 몬스터의 MonsterCatalog id(보스 2페이즈 조회용)와, _ready()가
## 만든 config 전체(디버그 텍스트 재생성용으로 보관 — 2페이즈가 활성화되면
## _maybe_activate_boss_phase2()가 skill_ids/skill_params/phase2_active를 다시 써넣는다).
var monster_id := ""
var monster_config: Dictionary = {}
## 보스가 HP 절반 이하로 떨어져 2페이즈(전용 스킬 1개 추가 활성화)에 들어갔는지 — 전투당
## 1회만 발동(_maybe_activate_boss_phase2() 참고).
var monster_boss_phase2_active := false

## 몬스터 스킬 프레임워크(G-2, `code/systems/monster_skills.gd`의 `MonsterSkills`) 전용
## 상태 — 기존 "anger_stack 기믹 전용 전투 중 상태"(monster_anger_stacks/
## monster_anger_pending 변수 2개)를 대체한다. 전투당 1회(_ready()) `MonsterSkills.
## on_combat_start()`로 초기화되고, 이 전투가 끝나면(패배/승리) 함께 사라진다(RunState에는
## 저장 안 함 — 몬스터 개별 전투 한정 상태이므로). monster_skill_ids는 지금 몬스터가 가진
## 스킬 id 목록(기존 몬스터는 전부 0개 또는 1개뿐이라 `[gimmick]` 또는 `[]` — G-7/G-8에서
## 정예/보스가 2~3개를 가지면 그대로 늘어날 수 있는 구조).
var monster_skill_ids: Array = []
var monster_skill_state: Dictionary = {}
## skill_id -> 해당 스킬의 파라미터 Dictionary(G-3, `armor(n)`/`counter(n)`의 n 등).
## `_monster_config_for_room()`이 `MonsterCatalog`의 `skills` 배열(각 원소가
## {"id":..., 그 외 파라미터 키...})을 id로 인덱싱해 만든다 — 지금 몬스터 5종은 전부
## 파라미터 없는 스킬이라 각 값이 {"id": <id>}뿐이지만, G-5가 "armor"/"counter"에
## "amount" 키를 채운 몬스터를 추가하면 바로 쓸 수 있는 구조.
var monster_skill_params: Dictionary = {}
const ANGER_STACK_THRESHOLD := 3
const ANGER_DICE_SIDES := 20

## "explosive_stack" 캐릭터 기믹(플레이어블 캐릭터 "폭발병", character_profiles.gd 참고)
## 전용 전투 중 상태 — monster_anger_stacks/monster_anger_pending과 완전히 같은 구조를
## 플레이어 공격턴에 적용한 것. 플레이어 공격 다이스(RunState.player_attack_bag)가 자기
## 최댓값 면을 EXPLOSIVE_STACK_THRESHOLD번 보여주면 다음 공격 한 턴만 1D20으로 굴린다.
var player_dice_gimmick := ""
var player_explosive_stacks := 0
var player_explosive_pending := false
const EXPLOSIVE_STACK_THRESHOLD := 3
const EXPLOSIVE_DICE_SIDES := 20

## "guard_stack" 캐릭터 기믹(플레이어블 캐릭터 "방패병") 전용 전투 중 상태 —
## player_explosive_stacks/player_explosive_pending과 완전히 같은 구조를 플레이어
## 방어턴(몬스터 공격턴)에 적용한 것. 플레이어 방어 다이스(RunState.player_defense_bag)가
## 자기 최댓값 면을 GUARD_STACK_THRESHOLD번 보여주면 다음 방어 한 턴만 1D20으로 굴린다.
var player_guard_stacks := 0
var player_guard_pending := false
const GUARD_STACK_THRESHOLD := 3
const GUARD_DICE_SIDES := 20

## "cannon_volley" 캐릭터 기믹(플레이어블 캐릭터 "해적") 전용 전투 중 상태 — 스택형
## (explosive_stack/guard_stack)과 달리 "몇 번째 공격턴인가"만 센다(최댓값/최솟값과
## 무관). CANNON_VOLLEY_CYCLE(기본 3)번째 공격턴마다 _cannon_volley_damage()가 고정
## 피해를 계산한다. 전투마다(_reset_player_battle_state()) 0으로 초기화.
var player_attack_turn_count := 0
const CANNON_VOLLEY_CYCLE := 3

## "일제 사격"(broadside, 해적 전용 고유 스킬, [대형 기획 9] I-3) / "일제 사격+"
## (broadside_plus) 보유 여부 — frenzy_deepen/chain_explosion 계열과 같은 패턴으로
## _reset_player_battle_state()에서 skill_flags를 읽어 채운다. 둘 다 주기를 2턴으로
## 단축하고(_cannon_volley_cycle() 참고), plus만 고정 피해를 attack_sum 전부로 올린다.
var player_broadside_active := false
var player_broadside_plus_active := false

## 캐릭터 스킬(RunState.skill_flags) 전투 중 상태 — INBOX.md [미니 기획 C]-3/4
## (2026-09-16)가 확정한 공용 스킬 2종 + 광전사 전용 고유 스킬 1종의 실제 효과 배선.
## player_deep_breath_used: "심호흡"이 이번 전투에서 이미 적용됐는지(첫 방어턴 1회
## 한정이라 전투마다, 즉 _ready()마다 초기화).
var player_deep_breath_used := false
## player_vanguard_used/player_bulwark_used: "선제"(광전사 시작 스킬, [대형 기획 5]
## F-2(c))/"대비"(수호자 시작 스킬)가 이번 전투에서 이미 적용됐는지 — 둘 다
## deep_breath_used와 같은 "전투 첫 턴 1회" 패턴(공격/방어로 대칭).
var player_vanguard_used := false
var player_bulwark_used := false
## player_frenzy_active: "광기 심화"(광전사 전용 고유 스킬) 보유 여부. RunState.
## skill_flags는 캐릭터와 무관하게 문자열만 쌓이므로, SkillPool이 캐릭터 필터로
## 이 스킬을 광전사에게만 제시했다는 전제 하에 플래그 존재 여부만 확인한다. true이면
## 아래 _do_exchange()에서 player_dice_gimmick이 "explosive_stack"이 아니어도(광전사
## 본인 기믹은 min_max_only) 폭발 스택 파이프라인을 그대로 열어주고, 보너스 턴은
## 1D20 한 번이 아니라 두 번 굴려 더 높은 값을 채택한다.
var player_frenzy_active := false
## player_frenzy_deepen_plus_active: "광기 심화+"([미니 기획 D]-4, 광전사 전용 강화판)
## 보유 여부. base(frenzy_deepen)의 "1D20 두 번 굴려 최댓값"을 "세 번 굴려 최댓값"으로
## 강화한다 — 파이프라인 자체(임계치, 스택 조건)는 그대로, 보너스 턴 굴림 품질만 올림.
var player_frenzy_deepen_plus_active := false
## player_guard_deepen_active: "수호 심화"(수호자 전용 고유 스킬) 보유 여부.
## frenzy_deepen과 완전히 대칭 구조(공격 스택 대신 방어 스택) — 수호자 본인 기믹은
## fixed_defense_die라 원래 guard_stack 파이프라인이 없지만, 이 스킬을 획득하면
## player_dice_gimmick이 "guard_stack"이 아니어도 방패병과 같은 스택 파이프라인이
## 열리고, 보너스 방어턴은 1D20 한 번이 아니라 두 번 굴려 더 높은 값을 채택한다.
var player_guard_deepen_active := false
## player_guard_deepen_plus_active: "수호 심화+"([미니 기획 D]-4, 수호자 전용 강화판)
## 보유 여부. player_frenzy_deepen_plus_active와 완전히 대칭 — 보너스 방어턴 굴림
## 횟수를 두 번에서 세 번으로 늘린다.
var player_guard_deepen_plus_active := false
## player_chain_explosion_active: "연쇄 폭발"(폭발병 전용 고유 스킬) 보유 여부.
## frenzy_deepen/guard_deepen과 달리 폭발병은 이미 explosive_stack 파이프라인을 갖고
## 있어 "없던 파이프라인을 열어준다" 패턴을 쓸 수 없다 — 대신 스택 임계치 자체를
## 낮춰(_player_explosive_threshold() 참고) 보너스 공격턴을 더 자주 받게 한다.
var player_chain_explosion_active := false
## player_chain_explosion_plus_active: "연쇄 폭발+"([미니 기획 D]-4, 폭발병 전용
## 강화판) 보유 여부. base(chain_explosion)는 임계치만 2로 낮추고 보너스 턴 굴림
## 품질은 그대로였는데, "+"는 임계치는 2로 유지한 채 보너스 공격턴을 1D20 한
## 번에서 두 번 굴려 최댓값 채택으로 강화한다(frenzy_deepen이 쓰는 것과 같은
## _apply_bonus_reroll(), extra_rolls=1) — frenzy_deepen과 달리 광전사가 아닌
## 폭발병 전용이라 별도 플래그로 분리했다.
var player_chain_explosion_plus_active := false
## player_chain_guard_active: "연쇄 방어"(방패병 전용 고유 스킬) 보유 여부.
## chain_explosion과 완전히 대칭 구조(공격 대신 방어) — 방패병은 이미 guard_stack
## 파이프라인을 갖고 있어 스택 임계치 자체를 낮춰(_player_guard_threshold() 참고)
## 보너스 방어턴을 더 자주 받게 한다.
var player_chain_guard_active := false
## player_chain_guard_plus_active: "연쇄 방어+"([미니 기획 D]-4, 방패병 전용
## 강화판) 보유 여부. player_chain_explosion_plus_active와 완전히 대칭 — 보너스
## 방어턴 굴림을 1D20 한 번에서 두 번 굴려 최댓값 채택으로 강화한다.
var player_chain_guard_plus_active := false
## player_versatile_active: "임기응변"(견습 모험가 전용 고유 스킬) 보유 여부.
## frenzy_deepen/guard_deepen과 같은 "없던 파이프라인을 열어준다" 패턴을 공격+방어
## 양쪽에 동시에 적용한다(견습 모험가 본인 기믹은 아예 없음, player_dice_gimmick == "").
## 두 파이프라인 모두 기존 기본 임계치(EXPLOSIVE_STACK_THRESHOLD/GUARD_STACK_THRESHOLD)와
## 기본 보너스(1D20 한 번 굴림)를 그대로 쓴다 — frenzy_deepen/guard_deepen의 "두 번 굴려
## 채택" 강화나 chain_explosion/chain_guard의 "임계치 2로 낮춤" 강화는 넣지 않는다(넓지만
## 얕게가 견습 모험가의 정체성, INBOX.md 2026-09-17 기획자 결정 참고).
var player_versatile_active := false
## player_versatile_plus_active: "임기응변+"([미니 기획 D]-4, 견습 모험가 전용
## 강화판) 보유 여부. 다른 4개 "+"(광기/수호 심화+, 연쇄 폭발/방어+)는 전부 보너스
## 턴 굴림 품질을 올리는데, 임기응변+는 base와 같은 축("발동 빈도")을 마저 강화한다
## — chain_explosion/chain_guard와 같은 방식으로 공격+방어 두 파이프라인의 임계치를
## 동시에 3에서 2로 낮춘다(_player_explosive_threshold()/_player_guard_threshold()
## 참고, INBOX.md 2026-09-17 [미니 기획 D] 원문 설계 그대로).
var player_versatile_plus_active := false

## 전설 스킬([대형 기획 15] Q-8(c) 1/4, 2026-10-19) 보유 여부 — 다른 고유 스킬 플래그와
## 같은 패턴(_reset_player_battle_state()에서 RunState.skill_flags를 읽어 채움). "한 런에
## 전설은 하나만"(SkillPool.has_legendary()) 규칙 덕분에 이 6개 중 최대 1개만 true일 수
## 있지만, 분기 코드 자체는 서로 독립적으로 둬서(한 번에 여러 캐릭터 전설이 추가돼도)
## 서로 간섭하지 않게 한다.
##
## player_legend_novice_harmony_active: "만물의 조화"(견습 모험가 전용) — 매 턴(공격/
## 방어 모두) 그 턴 가장 낮았던 다이스 값을 그 턴 가장 높았던 값으로 맞춘다(상한 없음).
var player_legend_novice_harmony_active := false
## player_legend_novice_rally_active: "결의의 반격"(견습 모험가 전용) — 방어로 피해를
## 완전히 막으면(데미지 0) 그 방어 합계만큼 몬스터에게 방어 무시 반격 피해를 준다.
var player_legend_novice_rally_active := false
## player_legend_berserker_ragenuke_active: "광전 돌격"(광전사 전용) — frenzy_deepen
## 보유 여부와 무관하게 스스로 explosive_stack 파이프라인을 열고(아래 세 게이트에
## player_frenzy_active/player_versatile_active와 나란히 포함, Q-8(d) 수정 — 최초
## 구현은 이 게이트가 없어 frenzy_deepen 없이는 스택이 전혀 안 쌓이던 죽은 전설이었음),
## 보너스 공격턴(1D20)이 확률 없이 항상 최댓값(20)으로 확정된다.
var player_legend_berserker_ragenuke_active := false
## player_legend_berserker_bloodlust_active: "유혈광란"(광전사 전용) — 공격턴마다
## 최댓값을 보인 공격 다이스 1개당 방어 무시 고정 피해 +2를 추가로 준다.
var player_legend_berserker_bloodlust_active := false
## player_legend_berserker_vengeance_active: "불굴의 보복"(광전사 전용) — 방어턴마다
## 최솟값을 보인 방어 다이스 1개당 방어 무시 반격 피해 +2를 몬스터에게 준다.
var player_legend_berserker_vengeance_active := false

## [대형 기획 15] Q-8(c) 2/4(2026-10-19) — 수호자/폭발병 전설 6종. 위 1/4(novice/
## berserker) 6종과 같은 패턴(_reset_player_battle_state()에서 skill_flags를 읽어 채움,
## "한 런에 전설은 하나만" 덕분에 최대 1개만 true일 수 있지만 분기는 독립적).
##
## player_legend_guardian_bulwark_active: "최후의 보루"(수호자 전용) — 플레이어 HP가
## 절반 이하일 때만 그 턴 방어 다이스 전부를 각자의 면 최댓값으로 고정한다.
var player_legend_guardian_bulwark_active := false
## player_legend_guardian_overguard_active: "반격의 벽"(수호자 전용) — 방어 합계가
## 몬스터 공격 합계를 초과하면(완전 방어가 아니어도) 그 초과분만큼 방어 무시 반격
## 피해를 몬스터에게 준다.
var player_legend_guardian_overguard_active := false
## player_legend_guardian_bastion_active: "불굴의 벽"(수호자 전용) — 라운드가 바뀔
## 때마다 고정 방어 다이스 값이 영구히 오른다(실제 증가는 run_state.gd.advance_round()
## 담당, 이 플래그는 combat_test 쪽 상태 요약 줄 등 UI 표시용).
var player_legend_guardian_bastion_active := false
## player_legend_explosive_chainblast_active: "연쇄 폭발의 고리"(폭발병 전용) — 폭발
## 스택 보너스 공격턴을 써도 스택이 0으로 리셋되지 않고 임계치만큼만 줄어, 초과분이
## 쌓여 있으면 보너스 공격턴이 연속으로 발동할 수 있다.
var player_legend_explosive_chainblast_active := false
## player_legend_explosive_absolute_active: "절대 폭발"(폭발병 전용) — 폭발 스택
## 보너스 공격턴의 피해가 몬스터 방어를 완전히 무시한다(막혔던 만큼을 방어 무시
## 피해로 그대로 돌려줌).
var player_legend_explosive_absolute_active := false
## player_legend_explosive_lastblast_active: "최후의 폭발"(폭발병 전용) — 플레이어
## HP가 절반 이하이면 폭발 스택 진행과 무관하게 모든 공격턴이 보너스 공격턴(1D20)이
## 된다.
var player_legend_explosive_lastblast_active := false

## [대형 기획 15] Q-8(c) 3/4(2026-10-20) — 주술사(shieldbearer)/매혹사(enchantress)
## 전설 6종. 1/4·2/4와 같은 패턴(_reset_player_battle_state()에서 skill_flags를
## 읽어 채움, "한 런에 전설은 하나만" 덕분에 최대 1개만 true일 수 있지만 분기는
## 독립적). 주술사 3종은 "저주" 테마로 guard_stack(방어 최댓값 스택 -> 1D20
## 보너스 방어턴) 정체성과 전부 시너지: 흡수(새 메커니즘, 플레이어 체력 회복)/
## 전이(새 메커니즘, 몬스터 공격 합계 영구 약화)/종결(각성 후 모든 방어턴이
## 영구히 보너스 턴). 매혹사 3종은 "균형"(공격/방어 둘 다, 매 턴) 테마로
## charm_flip 정체성과 시너지: 포로(새 메커니즘, 플레이어 스킬이 몬스터 다이스를
## 역으로 깎음)/극치(charm_flip/매혹 심화의 "고정 개수" 상한을 "평균 이하 전부"로
## 확장)/응보(매혹 심화의 count를 재사용해 방어 무시 추가 피해, 공격+방어 양쪽
## 대칭).
##
## player_legend_shieldbearer_lifecurse_active: "저주의 흡수" — 수호 보너스
## 방어턴(1D20)에서 방어가 몬스터 공격을 초과한 만큼을 몬스터 반격 대신 플레이어
## 체력 회복으로 돌린다(새 메커니즘 — 지금까지 전설 12종 중 HP 회복은 없었음).
var player_legend_shieldbearer_lifecurse_active := false
## player_legend_shieldbearer_curseseal_active: "저주의 전이" — 수호 보너스
## 방어턴이 발동할 때마다 저주 각인이 쌓이고, 몬스터의 공격 합계가 각인 수만큼
## 이번 전투 내내 영구히 줄어든다(새 메커니즘 — 몬스터 스탯을 영구히 약화).
var player_legend_shieldbearer_curseseal_active := false
## player_legend_shieldbearer_curseend_active: "저주의 종결" — 수호 보너스
## 방어턴이 이 전투에서 한 번이라도 발동하면(각성) 그 뒤로는 스택 조건과 무관하게
## 모든 방어턴이 보너스 방어턴(1D20)이 된다.
var player_legend_shieldbearer_curseend_active := false
## player_shieldbearer_curse_marks: "저주의 전이" 전용 — 이 전투에서 수호 보너스
## 방어턴이 발동한 횟수(=저주 각인 개수). _reset_player_battle_state()에서 0으로
## 초기화.
var player_shieldbearer_curse_marks := 0
## player_shieldbearer_curse_awakened: "저주의 종결" 전용 — 이 전투에서 수호
## 보너스 방어턴이 한 번이라도 발동했는지(한 번 켜지면 전투 끝까지 유지).
## curseend를 보유하지 않아도 값은 갱신되지만(비용이 거의 없어 조건 분기 없이
## 항상 갱신), _select_exchange_bags()는 curseend_active일 때만 이 값을 읽는다.
var player_shieldbearer_curse_awakened := false
## player_legend_enchantress_captive_active: "매혹의 포로" — 매 턴, 몬스터 공격
## 다이스 중 이번 턴 가장 높았던 값을 그 다이스의 면 최솟값으로 깎는다(charm_flip의
## 완전한 반대 방향 — 자기 다이스가 아니라 몬스터 다이스에 적용하는 새 메커니즘).
## R-4(2026-10-27)로 대상을 "몬스터 공격"만으로 좁혔다(원래는 방어까지 양쪽) —
## 상세는 combat_test.gd의 적용부 주석과 BALANCE_TUNING_LOG.md 참고.
var player_legend_enchantress_captive_active := false
## player_legend_enchantress_ascend_active: "매혹의 극치" — charm_flip/매혹 심화가
## "고정 개수(1~3개)"만 올리던 것을 넘어, 이번 턴 평균보다 낮은 값을 보인 다이스
## 전부(상한 없음)를 각자의 면 최댓값으로 바꾼다. 공격/방어 양쪽 매 턴 적용.
var player_legend_enchantress_ascend_active := false
## player_legend_enchantress_retribution_active: "매혹의 응보" — charm_flip이 그
## 턴 뒤집은 다이스 개수(매혹 심화 보유 시 1->2->3)만큼 방어 무시 고정 피해를
## 추가로 준다(공격턴은 고정 피해, 방어턴은 반격 피해 — 둘 다 같은 공식).
var player_legend_enchantress_retribution_active := false

## [대형 기획 15] Q-8(c) 4/4(2026-10-20) — 곡예사(juggler)/해적(pirate) 전설 6종.
## 1/4~3/4와 같은 패턴(_reset_player_battle_state()에서 skill_flags를 읽어 채움,
## "한 런에 전설은 하나만" 덕분에 최대 1개만 true일 수 있지만 분기는 독립적). 곡예사
## 3종은 "저글링" 테마로 juggle_swap/이벤트 D12 정체성과 시너지: 끝없는 저글링(매 턴
## 공방 다이스 맞교환, round_change 전용이던 swap을 every_turn으로 확장)/완벽한 묘기
## (공격/방어 중 더 센 쪽 합계 채택, 새 메커니즘)/운명의 보정(이벤트 주사위를 전투에도
## 끌어들여 최저값 대체). 해적 3종은 "함포" 테마로 cannon_volley 정체성과 시너지:
## 무한 장전(함포 주기가 발동마다 영구히 짧아짐, 새 메커니즘)/처형자의 포격(몬스터
## HP 절반 이하에서 함포 피해 2배)/전면 포격(함포를 방어턴에도 적용, 새 메커니즘).

## player_legend_juggler_evershuffle_active: "끝없는 저글링" — 매 턴(공격/방어 모두)
## 다이스를 굴리기 전에 공격 다이스 무작위 1개와 방어 다이스 무작위 1개를 통째로
## 맞바꾼다.
var player_legend_juggler_evershuffle_active := false
## player_legend_juggler_balance_active: "완벽한 묘기" — 이번 턴에 쓰는 주머니 합계와
## 반대쪽 주머니 합계 중 더 높은 쪽을 채택한다.
var player_legend_juggler_balance_active := false
## player_legend_juggler_fatecorrect_active: "운명의 보정" — 매 턴(공격/방어 모두)
## 이벤트 주사위를 추가로 굴려 이번 턴 가장 낮은 다이스 값보다 높으면 대체한다.
var player_legend_juggler_fatecorrect_active := false
## player_legend_pirate_overload_active: "무한 장전" — 함포 일제사격이 발동할 때마다
## 다음 주기가 1턴씩 영구히 짧아진다(최소 1턴).
var player_legend_pirate_overload_active := false
## player_pirate_overload_cycle: "무한 장전" 전용 — 다음 함포 발동까지 필요한 가변
## 주기. _reset_player_battle_state()에서 평소 주기(_cannon_volley_cycle()의 비-전설
## 분기와 같은 값)로 초기화되고, 함포가 발동할 때마다 _overload_next_cycle()로 줄어든다.
var player_pirate_overload_cycle := CANNON_VOLLEY_CYCLE
## player_legend_pirate_execute_active: "처형자의 포격" — 몬스터 HP가 절반 이하일 때
## 함포 고정 피해가 두 배로 적용된다.
var player_legend_pirate_execute_active := false
## player_legend_pirate_fullbroadside_active: "전면 포격" — 함포 일제사격과 같은
## 주기로 방어턴에도 방어 합계 기준 고정 피해를 몬스터에게 추가로 준다.
var player_legend_pirate_fullbroadside_active := false
## player_pirate_defense_turn_count: "전면 포격" 전용 — player_attack_turn_count와
## 완전히 대칭인 방어턴 전용 카운터(_reset_player_battle_state()에서 0으로 초기화).
var player_pirate_defense_turn_count := 0

var battle_over := false
var player_won := false
var _room_advanced := false
var _reward_resolved := false
var _log_lines: Array[String] = []
var _reward_ui: Array[Node] = []
var _reward_items: Array[Dictionary] = []

## dungeon_map.gd/shop.gd 등과 같은 패턴(FocusNav, INBOX.md 2026-10-13 [대형 기획 11]
## K-1 — 기존 숫자 단축키를 방향키+스페이스로 대체) — 지금 화면에 보이는 선택지 버튼
## (승리 보상 카드/건너뛰기/커스터마이징 또는 "다음")을 방향키(위/아래) 체인으로 묶는다.
## 전투 중에는 자동 진행이라 누를 버튼이 "덱 보기" 토글뿐이지만, 화면마다 버튼 구성이
## 계속 바뀌므로(대기 중 -> 보상 선택 -> 다음) _rebuild_shortcuts()가 그때그때 호출되어
## 목록을 다시 만든다. 승리 보상 카드의 버튼은 카드 생성 시점에 _reward_action_buttons에
## 함께 담아둔다(카드 자체를 담는 _reward_ui와 별개 — 카드는 PanelContainer라 그 안의
## 실제 클릭 대상은 button_row의 자식 Button들이므로).
var _reward_action_buttons: Array[Button] = []
## 보상 프레임 배경 Panel — _layout_reward_action_row()가 카드 실제 높이에 맞춰 줄인다.
var _reward_frame_bg: Panel = null
var _shortcut_buttons: Array[Button] = []

## 이번 교환에서 어떤 다이스가 어떤 값을 냈는지 보여주는 칩(ShapeDieChip). 매 교환마다
## 지우고 새로 그린다 (INBOX.md 2026-09-03: "전투 시 어떤 주사위에서 어떤 값이
## 나왔는지 이미지로 보이면 좋겠다").
var _exchange_chip_nodes: Array[Node] = []
## INBOX.md 피드백(2026-09-09) "전투의 재미가 없다. 다이스 값이 잘 안보여서 쪼이는 맛이
## 덜하다" — 칩 크기를 34 -> 44로 키워 값이 더 잘 보이게 함(라벨 폰트 크기는
## ShapeDieChip이 size.y 비례로 자동 조정하므로 숫자도 함께 커짐).
## [대형 기획 13] M-3 — 감독 추가 비평(2026-10-14) "3D 다이스 구역이 작고... 결과 칩이
## 가운데/아래에 흩어져 있다 -> 스테이지를 키우고 결과 칩은 한곳(스테이지 아래 한 줄,
## 공격/방어 라벨 포함)으로 모아라"를 반영. 기존엔 공격 칩을 화면 왼쪽에서 오른쪽으로,
## 방어 칩을 화면 오른쪽에서 왼쪽으로 각각 따로 깔아 두 그룹이 양 끝에 흩어져 보였다.
## 지금은 _show_exchange_dice_chips()가 "공격" 라벨+칩들, "방어" 라벨+칩들을 이어 붙인
## 뒤 전체 폭을 계산해 화면 중앙(다이스 뷰포트 중심 x=640)에 한 줄로 정렬한다. 그 공간을
## 확보하려고 다이스 뷰포트(combat_test.tscn)를 184~500에서 184~524로 넓히고(세로
## 24px), 칩 크기는 44->40으로 살짝 줄여 524~566 사이 한 줄에 라벨과 함께 들어가게
## 했다(버튼 행도 526~566로 같이 내려감, LogLabel도 552->572로 20px 밀림).
const EXCHANGE_CHIP_SIZE := 40.0
const EXCHANGE_CHIP_GAP := 7.0
const EXCHANGE_CHIP_Y := 526.0
const EXCHANGE_LABEL_WIDTH := 44.0
const EXCHANGE_GROUP_GAP := 32.0
## 다이스 뷰포트(140~1140)의 가로 중심 — 공격/방어 한 줄을 이 x값 기준으로 가운데
## 정렬한다.
const EXCHANGE_ROW_CENTER_X := 640.0

## 커스터마이징(눈금 교환)은 이제 code/scenes/customize_panel.gd(CustomizePanel)
## 하나로 통합됨 — 승리 보상 화면의 "커스터마이징" 버튼도 이 화면 전용 로직 대신 그
## 공용 오버레이를 그대로 연다 (_open_customize_from_reward 참고). INBOX.md
## 피드백(2026-09-03) "인벤토리 창에 눈금이 쌓이고, 해당 눈금과 주사위 눈금이
## 교환되는 형태"를 반영한 상호작용 모델 변경으로, 기존에 이 파일에 있던 자체
## 다이스/면/값 선택 체인(자유 입력 방식)은 제거함.

## 승리 시 골드 보상. INBOX.md 피드백 "승리하면 골드를 주며, 상점 이벤트에서 사용할 수
## 있다"를 반영. 방이 진행될수록 조금씩 더 주는 잠정값 (밸런스는 사람 피드백 필요).
const GOLD_REWARD_BASE := 8
const GOLD_REWARD_PER_ROOM := 2

## 승리 시 커스터마이징용 "눈금" 보상. 값은 PIP_REWARD_MIN..(PIP_REWARD_MAX_BASE +
## rooms_cleared * PIP_REWARD_MAX_PER_ROOM) 범위에서 무작위 1개 — 방이 진행될수록
## 더 큰 눈금이 나올 여지가 커지는 잠정값(밸런스는 사람 피드백 필요).
const PIP_REWARD_MIN := 1
const PIP_REWARD_MAX_BASE := 4
const PIP_REWARD_MAX_PER_ROOM := 1

## 몬스터별 이름/다이스 색 (시각 구분용, 능력치와는 무관). room_index를 이 배열 길이로
## 나눈 나머지로 순환시키고, 배열을 다 돌면 이름 앞에 "강화"를 붙여 재사용한다
## (DESIGN.md에는 몬스터별 모양/색 자체가 아직 미정이라 잠정 목록).
##
## "dice_gimmick"(선택 필드): INBOX.md(2026-09-09) "몬스터별 다이스 특이 특징" 요청의
## 예시 3개(고정값 다이스 / min·max만 있는 다이스 / 분노 스택 -> D20)를 전부 시범
## 적용함(작고 독립적으로 검증 가능한 조각씩 나눠 진행). "anger_stack"(분노 스택 ->
## D20)은 매 턴 상태 추적이 필요해 monster_anger_stacks/monster_anger_pending으로
## 전투 중에만 유지되는 상태를 추가로 둠(_do_exchange() 참고).
##
## 2026-09-16 [미니 기획 A]-1(INBOX.md 2026-09-15 몬스터 성격 기획)로 fixed_value/
## min_max_only 배정을 성격에 맞게 재배정함(코드 스왑만, 로직 자체는 그대로):
##   - "해골 전사"(감정 없이 명령대로만 움직이는 병사): fixed_value를 "오크"에서 옮겨받음.
##   - "오크"(힘만 믿고 저돌적으로 날뛰는 성격, 전부 아니면 전무): min_max_only를
##     "다크 나이트"에서 옮겨받음.
##   - "슬라임"(무기력하고 단순함)/"고블린"(성급하고 화를 잘 냄)은 기존 그대로 유지.
## [미니 기획 A]-2(2026-09-16, 별도 이터레이션)로 "다크 나이트"(차갑고 노련하며
## 방어에서 흔들리지 않는 기사)에 신규 기믹 `steady_guard`를 배정함 — 방어 다이스
## 굴림 결과가 면 개수 절반(올림)보다 낮으면 절반값으로 끌어올림(DiceBag.
## apply_steady_guard() 참고). fixed_value/min_max_only처럼 _ready()에서 면 값
## 자체를 바꾸는 방식이 아니라, _do_exchange()에서 매 방어턴 굴림 "결과"만 사후
## 보정하는 방식이라 이 dict에는 별도 표시가 필요 없음(문자열 키만 배정).
## [미니 기획 A]-3(2026-09-16): 5종 각각에 "personality" 필드(1줄, INBOX.md
## 2026-09-15가 확정한 성격 요약)를 추가한다. dice_gimmick 배정 근거를 문구로도
## 확인할 수 있게 하려는 목적 — _monster_config_for_room()이 그대로 config에 담아
## 넘기고, _monster_debug_info_text()가 디버그 표시줄에 함께 보여준다.
## [대형 기획 6] G-1(2026-10-07)로 이 5종의 데이터는 `code/systems/monster_catalog.gd`
## (`MonsterCatalog.MONSTERS`)로 옮겨졌다 — "계열"(family)/"등급"(tier)/스킬 목록 등
## 미래 확장 필드가 추가됐을 뿐, 이 함수가 읽는 값(name/color/personality/dice_gimmick)은
## 전과 완전히 동일하다(MonsterCatalog.gimmick_of()가 호환 다리 역할).


## 몬스터 다이스 면 개수(sides) 스케일링. 지금까지 몬스터 주머니는 방과 무관하게 항상
## DiceBag.new(4, ...)(D4 고정)이라 개수만 늘어날 뿐 다이스 "모양"은 절대 안 바뀌는
## 간극이 있었음 (STATUS.md 큐 1 "몬스터별로 의도적으로 다른 다이스 형태를 쓰게 할지는
## 아직 미정"에서 제안된 방향을 그대로 적용). room_index가 늘수록 D4 -> D6 -> D8로
## 커지게 해 "던전이 진행될수록 몬스터가 강해진다"는 체감을 다이스 개수뿐 아니라
## 다이스 모양(과 그에 딸린 재질/색, _material_for_sides() 참고)으로도 드러낸다.
## 값 자체는 감으로 잡은 잠정값 — 이 스케일링이 기존 개수/HP 스케일링과 겹쳐 후반
## 난이도가 과도해지는 건 아닌지 사람 피드백 필요.
## [대형 기획 10] J-2(2026-10-08) 3차 시도 — R1 보스(고블린 왕/점액 군주)가 시도
## 0~2 내내 0.0%로 전혀 안 움직인 원인을 진단한 결과(docs/BALANCE_TUNING_LOG.md
## "J-2 R1 보스 0% 원인 진단" 참고), difficulty>=4 임계가 정확히 R1 보스가 서는 방
## (effective_difficulty=4)과 겹쳐 "몬스터는 이미 D8인데 균형 성장 플레이어는 아직
## D4"(global_index=4 < growth_sides_for의 D6 임계 5)인 2단계 면 격차가 생기는 게
## 진짜 원인이었다 — 공격/방어 다이스 "개수"나 HP 배율(시도 1~2)보다 이 면 개수
## 격차가 기대 공격/방어 합계 차이의 대부분을 설명한다. 임계를 4->5로 한 칸
## 늦춰 R1 보스(difficulty=4)만 D6으로 내리고(R2 보스 difficulty=7, R3 보스
## difficulty=10은 영향 없음 — 그대로 D8), 동시에 difficulty=4인 일반 몬스터
## (R2 방1)도 같은 이유로 덩달아 완화된다(의도된 부수 효과, J-3 "방3 절벽"과는
## 다른 방임에 주의). dice_test.gd의 _check_monster_config_scaling() 기대값도
## 이 변경에 맞춰 같이 갱신했다.
## [대형 기획 10] J-3(2026-10-12) 1차 시도 — "방3 절벽" 원인을 같은 방식(플레이어 vs
## 몬스터 EV 비교)으로 짚어보니, 범인은 room3 자체가 아니라 **라운드2 방2에서 몬스터가
## 먼저 D8로 올라서는 지점**이었다. 몬스터 난이도는 `room+(round-1)*3`라 라운드2
## 방2=difficulty5(이 임계로 D8), 방3=difficulty6(역시 D8)인데, 플레이어 성장(균형
## 정책)의 global_index는 `room+(round-1)*5`라 라운드2 방2=7/방3=8 둘 다 D6 임계(10)
## 미달 — 몬스터가 방2부터 2턴 연속 "한 단계 위 면 개수"로 서 있다가 방3에서 다이스
## 개수까지 1개 더 쌓여 누적 격차가 가장 크게 드러나는 것(라운드1/3은 이 지점에서
## 격차가 생기지 않거나 이미 양쪽이 같은 면이라 R2만 유독 낮은 것과 일치, TUNING_LOG
## "최신 측정" R1 78.0%/R2 48.8%/R3 68.8%). 임계를 2->3(D6), 5->6(D8)로 한 칸씩
## 늦춰 그 격차가 방2가 아니라 방3에서만 한 틈(라운드2 방3=difficulty6>=6)으로
## 나타나게 완만화했다 — 보스가 서는 방(라운드별 difficulty 4/7/10)은 세 값 모두
## 기존 임계에서든 새 임계에서든 결과가 같아(>=2↔>=3, >=5↔>=6 양쪽 다 분기가 안
## 바뀜) J-2가 끝낸 보스 수치에는 영향이 없다. 정예(라운드당 방1~3에 등장, difficulty
## room+(round-1)*3)는 공유 함수라 일부 자리(라운드1/2 방2)가 덩달아 한 단계
## 약해지는 부수 효과가 있다 — 정예는 현재 목표(55~70%) 대비 "너무 강한"(45.2%)
## 상태였으므로 이 부수 효과는 J-3(b) 방향과 같은 쪽(완화)이라 그대로 둔다.
## J-3 2차 시도(2026-10-12, 같은 이터레이션, 되돌림) — 1차 시도(임계 2->3, 5->6)로
## 정예(45.2%->55.7%)는 목표(55~70%) "통과"에 들어왔지만 일반 방3(65.2%->65.8%)은 거의
## 안 움직였다 — 라운드2 방3(difficulty=6)에서 몬스터가 이미 D8인데 플레이어는 아직
## D6(global_index=8 < growth_sides_for의 D8 임계 10)인 격차가 그대로 남아 있었기 때문
## (라운드1 방3=3, 라운드3 방3=9는 애초에 양쪽이 같은 면이라 문제가 없었음). D6/D8 임계
## 둘 다 한 칸씩 더(3->4, 6->7) 늦춰봤더니 일반 방3이 65.8%->87.7%로 "초과"로
## 뒤집혔다(R1 99.9%/R2 93.4%/R3 69.9% — D6 임계를 4로 올린 게 라운드1 방3(difficulty=3도
## 덩달아 D4로 떨어뜨려 R1이 과도하게 쉬워진 것, D8 임계를 7로 올린 게 라운드2 방3을
## 고치는 데 필요한 부분이었음). **3차 시도**로 두 임계를 분리해, D6 임계는 1차 시도
## 값(>=3)으로 되돌리고 D8 임계만 2차 시도 값(>=7)을 유지한다 — 라운드1 방3
## (difficulty=3)은 1차 시도와 동일하게 D6으로 남고(R1 과도 완화 없음), 라운드2 방3
## (difficulty=6)만 D8에서 D6으로 내려가(2차 시도의 핵심 효과), 보스가 서는 방(라운드별
## difficulty 4/7/10)은 여전히 두 임계 모두에서 분기가 그대로다(4>=3=4<7, 7>=3=7>=7,
## 10>=3=10>=7 — J-2가 끝낸 보스 수치에는 영향 없음).
func _monster_dice_sides_for_room(room_index: int) -> int:
	if room_index >= 7:
		return 8
	if room_index >= 3:
		return 6
	return 4


## 잠정 난이도 스케일링 (DESIGN.md 미확정 — 1번째 방만 확정 수치 그대로 유지).
## room_index: 0부터 시작 (RunState.rooms_cleared와 동일한 기준, 즉 몇 번째 몬스터인지).
## room_index=0 -> 공격 2D4 / 방어 1D4 / HP10 (DESIGN.md 확정값과 동일).
##
## "보스"(INBOX.md 2026-09-09 [대형 기획 2] "던전 마지막에 보스급 몬스터"의 가장 작은
## 착수 조각): 라운드/재진입 구조 없이, 지금 런의 마지막 방(room_index ==
## RunState.TOTAL_ROOMS - 1)의 몬스터 스탯만 눈에 띄게 강화한다. 공격 다이스 +2개,
## 방어 다이스 +1개, HP는 그 방 기본값의 2배(감으로 잡은 잠정값 — 실제 체감 난이도는
## 사람 플레이 피드백 필요). TOTAL_ROOMS가 5로 고정돼 있는 한 room_index=4만 해당되고,
## QA에서 GAME_QA_ROOM_OVERRIDE로 더 큰 값(9, 14 등)을 줘도 정확히 일치하지 않는 한
## 보스로 취급하지 않는다(다음 라운드 개념이 아직 없으므로).
##
## G-6(2026-10-07)로 이 함수는 "GAME_QA_ROOM_OVERRIDE/테스트가 직접 room_index를 넘겨
## 호출하는 경로"(기존 5종 순환 + room_index 자체가 난이도) 전용으로 범위가 좁혀졌다 —
## 동작은 전혀 바뀌지 않았다(기존 dice_test.gd 검증이 그대로 PASS해야 함). 실제 던전
## 플레이(정상 진행, QA 환경변수 없음)는 대신 `_monster_config_for_plan()`이
## RunState.monster_plan을 읽어 몬스터를 고르고 라운드까지 반영한 난이도를 쓴다. 둘 다
## 공통 스탯 계산은 `_build_monster_config()`로 모아 중복을 없앴다.
func _monster_config_for_room(room_index: int) -> Dictionary:
	# G-5(2026-10-07) QA 훅: GAME_QA_MONSTER_ID 환경변수가 유효한 카탈로그 id면 room 순환과
	# 무관하게 그 몬스터를 직접 구성한다(스케일링은 그대로 room_index 기준) — 신규 15종이
	# 실제 전투 화면에서 스킬 효과를 내는지 스크린샷으로 확인하기 위한 용도. 비어있거나
	# 못 찾으면 기존 5종 순환으로 폴백(동작 보존).
	var id_override := OS.get_environment("GAME_QA_MONSTER_ID")
	var override_profile: Dictionary = MonsterCatalog.get_by_id(id_override) if id_override != "" else {}
	var profile: Dictionary
	var name_text: String
	if not override_profile.is_empty():
		profile = override_profile
		name_text = profile["name"]
	else:
		profile = MonsterCatalog.legacy_cycle_monster(room_index)
		var cycle := int(room_index / float(MonsterCatalog.LEGACY_ROOM_CYCLE_IDS.size()))
		name_text = profile["name"]
		if cycle > 0:
			name_text = "강화 ".repeat(cycle) + name_text
	var is_boss: bool = room_index == RunState.TOTAL_ROOMS - 1
	return _build_monster_config(profile, name_text, room_index, is_boss)


## G-6(2026-10-07) 신규 — 정상 던전 진행(QA 환경변수 없음)에서 몬스터를 고르는 경로.
## round_index(1부터)/room_index(0부터, RunState.rooms_cleared와 동일 기준)로
## RunState.monster_plan을 조회해 몬스터 id를 얻고, "난이도"는 room_index 하나가 아니라
## INBOX.md G-6 공식 그대로 `room_index + (round_index - 1) * 3`을 쓴다 — 라운드가
## 올라가도 매번 처음부터(공격 2D4/방어 1D4) 시작하진 않지만, room_index만 썼을 때처럼
## 라운드마다 꾸준히 5단계씩 쌓이지도 않게 완화된 곡선(실제로 적당한지는 F-4 시뮬/사람
## 피드백 영역). "보스" 여부는 여전히 room_index(라운드 내 실제 위치)만 본다 — 몇 라운드든
## 그 라운드의 마지막 방(room_index == TOTAL_ROOMS-1)이면 보스.
func _monster_config_for_plan(round_index: int, room_index: int) -> Dictionary:
	var id_override := OS.get_environment("GAME_QA_MONSTER_ID")
	var override_profile: Dictionary = MonsterCatalog.get_by_id(id_override) if id_override != "" else {}
	var profile: Dictionary
	if not override_profile.is_empty():
		profile = override_profile
	else:
		var plan: Array = RunState.monster_plan
		# plan이 비어있는 상태(이론상 reset_run()을 거치지 않은 테스트 전용 인스턴스 등)는
		# 기존 5종 순환으로 안전하게 폴백한다 — 크래시보다 "뭔가는 나온다"가 낫다.
		if plan.is_empty():
			profile = MonsterCatalog.legacy_cycle_monster(room_index)
		else:
			var r: int = clampi(round_index - 1, 0, plan.size() - 1)
			var round_slots: Array = plan[r]
			var rm: int = clampi(room_index, 0, round_slots.size() - 1)
			profile = MonsterCatalog.get_by_id(round_slots[rm])
	var difficulty: int = room_index + (round_index - 1) * 3
	var is_boss: bool = room_index == RunState.TOTAL_ROOMS - 1
	return _build_monster_config(profile, profile["name"], difficulty, is_boss)


## G-7(2026-10-07) 신규 — "정예 전투" 선택지로 들어왔을 때 몬스터를 고르는 경로.
## _monster_config_for_plan()과 같은 "RunState의 미리 뽑힌 계획을 읽기만 한다" 구조를
## RunState.elite_plan에 적용한 버전. 정예는 보스를 겸할 수 없으므로(다른 방 슬롯이라
## 같은 방에서 둘 다 뜰 일이 없음) is_boss는 항상 false로 고정 — "정예[G-7]+보스[G-8
## 몫]" 조합은 G-8이 전용 보스 풀을 만들 때 다시 설계할 영역.
func _monster_config_for_elite(round_index: int, room_index: int) -> Dictionary:
	var id_override := OS.get_environment("GAME_QA_MONSTER_ID")
	var override_profile: Dictionary = MonsterCatalog.get_by_id(id_override) if id_override != "" else {}
	var profile: Dictionary
	if not override_profile.is_empty():
		profile = override_profile
	else:
		var plan: Array = RunState.elite_plan
		var elite_id := ""
		if not plan.is_empty():
			var r: int = clampi(round_index - 1, 0, plan.size() - 1)
			var round_slots: Array = plan[r]
			var rm: int = clampi(room_index, 0, round_slots.size() - 1)
			elite_id = round_slots[rm]
		profile = MonsterCatalog.get_by_id(elite_id)
		if profile.is_empty():
			# elite_plan이 비어있거나(테스트 전용 인스턴스) 그 자리가 ""(room 0/마지막
			# 방처럼 정예 선택지가 없는 자리)였던 예외 상황 — 크래시 대신 정예 풀의
			# 첫 몬스터로 안전하게 폴백한다.
			var fallback_ids := MonsterCatalog.elite_roster_ids()
			profile = MonsterCatalog.get_by_id(fallback_ids[0]) if not fallback_ids.is_empty() else {}
	var difficulty: int = room_index + (round_index - 1) * 3
	return _build_monster_config(profile, profile.get("name", "정예 몬스터"), difficulty, false)


## [대형 기획 8] H-1(2026-10-08) 신규 — "테스트 전투" 모드에서 몬스터를 고르는 경로.
## RunState.monster_plan/elite_plan을 전혀 보지 않고, RunState.test_monster_id로 카탈로그
## 35종 중 아무거나(보스/정예 포함) 직접 지정하고 RunState.test_difficulty를 "난이도"
## 자리에 그대로 넣는다(_build_monster_config()가 기존 _monster_config_for_plan()/
## _monster_config_for_elite()와 공유하는 스탯 계산부를 그대로 재사용 — 테스트 전투도
## "진짜 전투 규칙을 그대로 쓴다"는 H-1 원칙①). is_boss는 room_index 위치가 아니라
## 몬스터 프로필 자체의 tier로 판정해야 한다(테스트 전투에는 "몇 번째 방인지"라는 개념이
## 없음) — tier=="boss"면 2페이즈/왕관/확대 연출이 그대로 나온다. id가 비었거나
## 카탈로그에 없으면 크래시 대신 일반 로스터 첫 몬스터로 폴백한다(테스트 설정 화면
## ([대형 기획 8] H-2)이 아직 없어 유효하지 않은 id가 들어올 수 있는 이 중간 단계에서도
## 안전하게 동작해야 함 — GAME_QA_MONSTER_ID 환경변수는 보지 않는다, 설정 화면이 이미
## 명시적으로 고른 id이므로 다른 경로처럼 환경변수로 덮어쓸 이유가 없음).
func _monster_config_for_test(difficulty: int) -> Dictionary:
	var profile: Dictionary = MonsterCatalog.get_by_id(RunState.test_monster_id)
	if profile.is_empty():
		var fallback_ids := MonsterCatalog.normal_roster_ids()
		profile = MonsterCatalog.get_by_id(fallback_ids[0]) if not fallback_ids.is_empty() else {}
	var is_boss: bool = profile.get("tier", "normal") == "boss"
	return _build_monster_config(profile, profile.get("name", "몬스터"), difficulty, is_boss)


## `_monster_config_for_room()`/`_monster_config_for_plan()`이 공유하는 스탯 계산부 —
## 몬스터 프로필 + 이름 문자열(접두어 처리 전) + "난이도"(스케일링에 쓰는 정수, 둘 다 전과
## 동일하게 "room_index" 자리에 넣던 값) + is_boss만 받으면 나머지(기믹 표시용 접미사,
## 다이스 개수/HP/면 개수, 스킬 파라미터 dict)는 완전히 같은 계산. 이 함수 자체는
## G-6에서 기존 _monster_config_for_room() 본문을 그대로 옮겨온 것뿐이라 동작 변경 없음.
func _build_monster_config(profile: Dictionary, name_text_in: String, difficulty: int, is_boss: bool) -> Dictionary:
	var name_text := name_text_in
	var gimmick: String = MonsterCatalog.gimmick_of(profile)
	var dice_sides := _monster_dice_sides_for_room(difficulty)
	var gimmick_value := 0
	if gimmick == "min_max_only":
		name_text += " [극단]"
	elif gimmick == "fixed_value":
		# 다이스 면 개수(sides)의 평균값 근처로 반올림 — "굴려도 늘 같은 값"이 다른
		# 몬스터의 평균 기댓값과 비슷하게 맞춰지도록 잡은 잠정 공식(밸런스는 사람 피드백
		# 필요). 예: D6 -> ceil(7/2) = 4.
		gimmick_value = int(ceil((dice_sides + 1) / 2.0))
		name_text += " [고정값 %d]" % gimmick_value
	elif gimmick == "anger_stack":
		name_text += " [분노]"
	elif gimmick == "steady_guard":
		# 방어 다이스 결과의 하한선("면 개수 절반, 올림") — DiceBag.apply_steady_guard()와
		# 정확히 같은 공식(ceil(sides/2.0))을 여기서도 계산해 디버그 문구에 노출한다.
		# 예: D4 -> 2, D6 -> 3, D8 -> 4.
		gimmick_value = int(ceil(dice_sides / 2.0))
		name_text += " [철벽]"
	# G-7(2026-10-07) — "정예"(tier=="elite") 전용 이름 태그. 기존 5종(legacy_cycle_monster()
	# 경로)은 전부 tier=="normal"이라 이 분기에 전혀 안 걸려 동작 보존됨 — G-7 신규 8종만
	# tier=="elite"로 추가됐다.
	var is_elite: bool = profile.get("tier", "normal") == "elite"
	if is_elite:
		name_text += " [정예]"
	# G-5(2026-10-07) — 몬스터별 다이스 개수/HP 보정(기존 5종은 전부 atk_dice_delta=0/
	# def_dice_delta=0/hp_mult=1.0이라 아래 세 줄을 추가해도 결과가 완전히 그대로임,
	# 동작 보존). 신규 몬스터 중 "독거미"/"해골 궁수"/"망령 병사"의 "방어 낮음"/"공격
	# 낮음" 같은 잠정 메모가 이 delta로 표현된다(최소 1개는 보장).
	var attack_count: int = max(1, 2 + int(difficulty / 2.0) + int(profile.get("atk_dice_delta", 0)))
	var defense_count: int = max(1, 1 + int(difficulty / 3.0) + int(profile.get("def_dice_delta", 0)))
	var max_hp: int = int(round((10 + difficulty * 3) * profile.get("hp_mult", 1.0)))
	if is_boss:
		# [대형 기획 10] J-2(2026-10-08) 튜닝 1차 시도 — 보스 HP 배율을 x2에서 x1.5로
		# 완화했으나 보스 승률이 1.5%->2.5%로 거의 안 움직였다(평균 턴수 2~5턴 — HP가
		# 아니라 공격 다이스 "개수" 보정(+2)이 공격 합계를 과도하게 키워 플레이어가 HP를
		# 깎을 기회도 없이 죽는 것이 진짜 원인으로 보임). 2차 시도로 공격 다이스 보정을
		# +2에서 +1로 완화(방어 보정은 그대로 둠, INBOX.md 지시: 한 번에 한 손잡이씩).
		# 결과는 docs/BALANCE_TUNING_LOG.md 참고.
		# 4차 시도(2026-10-08) — R1 보스(고블린 왕/점액 군주)가 1~3차 시도(다이스 면
		# 승급 임계 완화 포함) 내내 0.0%로 안 움직여 EV를 계산해봤다(docs/
		# BALANCE_TUNING_LOG.md "J-2 R1 보스 0% 원인 진단" 참고): 균형 성장 플레이어
		# 기대 공격 합계(~10.0, difficulty=4)보다 방어 보정 +1까지 더한 보스 기대
		# 방어 합계(고블린 왕 12.5/점액 군주 10.5)가 더 높아서, 평균적으로 보스에게
		# 피해를 못 주는 게 기본값이었다 — 방어 보정을 +1->0으로 제거해 기대 공격
		# (10.0)이 기대 방어(9.0/7.0)를 웃도는 구간으로 넘긴다. 공격 보정(+1)은 그대로
		# 둔다.
		# 5차 시도(2026-10-08) — 4차 진단에서 "보스 HP가 양수 전환된 마진에 비해
		# 여전히 두꺼움"을 지적했다(고블린 왕 기준 HP 33 / 턴당 마진 +1.0 -> 33턴
		# 필요 vs 보스가 플레이어를 죽이는 덴 ~2.7턴 — 비대칭이 HP 쪽에도 있음).
		# HP 배율을 x1.5->x1.2로 추가 완화(공격 보정/방어 보정은 시도4 그대로).
		# 6차 시도(2026-10-08, 같은 이터레이션)는 고블린 왕 armor/counter를
		# monster_catalog.gd에서 2->1로 완화(공통 보정은 그대로) — 보스 전체평균이
		# 15.5%->17.5%로 더 올랐지만 여전히 목표(35~55%) 미달.
		# 7차 시도(2026-10-08, 같은 이터레이션) — 보스 HP 배율을 x1.2->x1.0(보스
		# 전용 HP 가산 완전 제거)으로 추가 완화. 공격 보정(+1)만 보스 전용 차별화로
		# 남긴다. 결과는 docs/BALANCE_TUNING_LOG.md 참고.
		# 12차 시도(2026-10-08) — 몬스터 개별 보정(해골 장군/점액 군주/타락한
		# 기사단장)을 소폭씩 나눠 적용했는데도 6종 전부 여전히 목표(35~55%) 밑이라,
		# 마지막 남은 보스 공통 차별화인 공격 보정을 +1->+0(완전 제거)으로 낮춘다.
		attack_count += 0
		max_hp = int(round(max_hp * 1.0))
		name_text += " [보스]"
	# G-3(MonsterSkills 파라미터) — skills 배열(각 원소 {"id":..., 파라미터...})을
	# id로 인덱싱한 Dictionary. 기존 5종은 전부 파라미터 없음(skills[i]가 {"id":...}뿐),
	# G-7 정예 8종부터 "amount" 파라미터가 실제로 채워진다.
	var skill_params := {}
	var all_skill_ids: Array = []
	for skill in profile.get("skills", []):
		var skill_id: String = skill.get("id", "")
		if skill_id != "":
			skill_params[skill_id] = skill
			all_skill_ids.append(skill_id)
	return {
		"attack_count": attack_count,
		"defense_count": defense_count,
		"dice_sides": dice_sides,
		"max_hp": max_hp,
		"name": name_text,
		"color": profile["color"],
		"dice_gimmick": gimmick,
		"dice_gimmick_value": gimmick_value,
		# G-2(MonsterSkills) 전용 — MonsterSkills 훅이 받는 "skill_ids: Array" 형태.
		# G-7 전까지는 몬스터가 전부 0개 또는 1개 스킬뿐이라 gimmick(=skills[0].id) 하나를
		# 배열에 담은 것과 결과가 같았지만(동작 보존), G-7 정예 8종은 스킬이 2개씩이라
		# profile["skills"] 전체를 id로 매핑해야 2번째 스킬도 실제로 적용된다 — gimmick
		# 변수 하나만 쓰면 정예의 2번째 스킬이 통째로 무시되는 버그가 생기므로 주의.
		"skill_ids": all_skill_ids,
		"skill_params": skill_params,
		"is_boss": is_boss,
		"is_elite": is_elite,
		"personality": profile.get("personality", ""),
		"family": profile.get("family", ""),
		"id": profile.get("id", ""),
	}


## INBOX.md 피드백(2026-09-14) "전투 시, 몬스터 hp바 하단에 해당 몬스터에 대한
## 스킬/전투 정보를 알려준다. 이는 개발용으로 추후 제거되거나 정보를 간소화시킬 수
## 있다" — 몬스터 이름에 이미 "[분노]"/"[고정값 4]"/"[극단]"/"[보스]" 같은 태그가
## 붙어있긴 하지만, 그 태그가 정확히 어떤 규칙인지(임계치 몇 번, D몇으로 바뀌는지
## 등)는 이름만 봐서는 알 수 없었다. _monster_config_for_room()이 만든 config
## dict만 받는 순수 함수라 인스턴스 상태 없이(다이스를 실제로 굴리지 않고) 바로
## 검증 가능(dice_test.gd 참고). 사람이 "너무 장황하다"고 피드백하면 이 함수만
## 줄이면 되고, 완전히 필요 없다고 하면 _ready()의 호출 한 줄과 이 라벨 노드만
## 지우면 된다.
## [대형 기획 13] M-3 — 감독 추가 비평(2026-10-14): "[QA] 공격 2D4 · 방어 1D4" 디버그
## 줄을 M-2가 OS.is_debug_build()로 가렸는데, 사용자는 에디터/디버그 바이너리로 실행하므로
## is_debug_build()가 늘 true라 일반 플레이에서도 문구가 그대로 보였다(실사용 환경과
## "디버그 빌드 여부"가 무관함). 명시적 QA 플래그(GAME_QA_DEBUG_UI=1)로 바꿔, qa_shot 등
## 의도적으로 켠 경우에만 보이고 평소(에디터 실행 포함)에는 항상 숨도록 한다.
static func _qa_debug_ui_enabled() -> bool:
	return OS.get_environment("GAME_QA_DEBUG_UI") == "1"


func _monster_debug_info_text(config: Dictionary) -> String:
	var sides: int = config["dice_sides"]
	var text := "[QA] 공격 %dD%d · 방어 %dD%d" % [
		config["attack_count"], sides, config["defense_count"], sides
	]
	var personality: String = config.get("personality", "")
	if personality != "":
		text += "\n성격: %s" % personality
	# G-7(2026-10-07): 정예 8종은 스킬이 2개씩이라, 예전처럼 "dice_gimmick"
	# 하나(skills[0]만)만 보던 단일 match 대신 config["skill_ids"] 전체를 돌며 스킬마다
	# 한 줄씩 붙인다. 기존 5종은 전부 skill_ids.size() <= 1이라 결과 문자열이 전과
	# 완전히 동일하다(동작 보존 — dice_test.gd의 .contains() 기반 검증이 그대로 PASS).
	for skill_id in config.get("skill_ids", []):
		text += _skill_debug_line(skill_id, config)
	if config.get("is_elite", false):
		text += "\n[정예] 스킬 2개 + 공격 다이스 +1 + HP x1.5 강화됨"
	if config.get("is_boss", false):
		# [대형 기획 10] J-2 7차 시도(2026-10-08)로 보스 전용 HP 가산을 완전히
		# 제거(x1.0)해 디버그 문구에서도 "HP 배율" 부분을 뺐다 — 방어 보정은
		# 4차 시도로 이미 제거됨, 지금 남은 보스 전용 차별화는 공격+1뿐.
		text += "\n[보스] 공격+1 강화됨"
	if config.get("phase2_active", false):
		text += "\n[2페이즈] 보스가 격노했다! 추가 스킬 발동 중"
	return text


## _monster_debug_info_text()가 skill_ids 배열을 돌며 호출하는 스킬 1개당 문구 —
## 기존에 한 몬스터당 하나뿐이던 match 분기를 그대로 함수로 뺀 것뿐이라 문구 자체는
## 전혀 바뀌지 않았다(G-4가 추가했지만 이 디버그 텍스트에는 아직 안 붙어있던 "revive"만
## 이번에 누락분으로 함께 채움).
func _skill_debug_line(skill_id: String, config: Dictionary) -> String:
	match skill_id:
		"anger_stack":
			return "\n기믹: 분노 스택 (공격 최댓값 %d회 -> 다음 공격 1D%d)" % [
				ANGER_STACK_THRESHOLD, ANGER_DICE_SIDES
			]
		"fixed_value":
			return "\n기믹: 고정값 (항상 %d만 나옴, 안 굴림)" % config["dice_gimmick_value"]
		"min_max_only":
			return "\n기믹: 극단 (최소·최대값만 나옴)"
		"steady_guard":
			return "\n기믹: 철벽 방어 (방어 다이스 결과가 %d 미만이면 %d로 보정)" % [
				config["dice_gimmick_value"], config["dice_gimmick_value"]
			]
		"armor":
			return "\n기믹: 방어구 (방어 합계 +%d)" % config["skill_params"].get("armor", {}).get("amount", 0)
		"guard_up":
			return "\n기믹: 궁지의 방어 (HP 절반 이하면 방어 다이스 결과 +1)"
		"counter":
			return "\n기믹: 반격 (공격이 완전히 막히면 공격자에게 %d 반사)" % config["skill_params"].get("counter", {}).get("amount", 0)
		"sticky":
			return "\n기믹: 끈적임 (플레이어 공격 최댓값 다이스 1개 -1)"
		"seal":
			return "\n기믹: 봉인 (플레이어 공격 최솟값 다이스 1개를 0으로)"
		"dull":
			return "\n기믹: 둔화 (플레이어 다이스 중 최댓값 면이 나온 것은 전부 -1)"
		"numb":
			return "\n기믹: 마비 (플레이어 방어 최댓값 다이스 1개 -1)"
		"pounce":
			return "\n기믹: 기습 (전투 첫 공격 합계 +%d)" % config["skill_params"].get("pounce", {}).get("amount", 0)
		"bloodlust":
			return "\n기믹: 피의 갈망 (HP 절반 이하면 공격 다이스 결과 +1)"
		"drain":
			return "\n기믹: 흡수 (입힌 피해의 절반만큼 HP 회복)"
		"chill":
			return "\n기믹: 한기 (플레이어 공격 최댓값 다이스 1개 -1)"
		"revive":
			return "\n기믹: 불사 (전투당 1회, HP 0이 되면 최대 HP 30%%로 부활)"
		_:
			return ""


## G-8(2026-10-07) — "보스 2페이즈가 활성화돼야 하는지"와 "활성화된다면 skill_ids/
## skill_params가 어떻게 바뀌는지"를 계산하는 순수 함수(F-3 원칙 — _wealth_bonus 등과
## 같은 이유로 UI/물리 없이 dice_test.gd가 직접 검증할 수 있게 분리). "이미 보유한
## 스킬 id면 파라미터만 덮어쓰고(고블린 왕의 armor 2->4처럼 기존 스킬을 강화), 없는
## id면 새 스킬로 추가한다"는 공통 규칙 하나로 6종 전부를 처리한다. min_max_only가
## 새로 포함되면 호출부가 그 즉시 force_min_max_faces()를 적용해야 하므로
## "force_min_max": true를 함께 돌려준다(주머니 자체의 면 값을 영구히 바꾸는 종류라
## modify_monster_roll 훅으로는 표현할 수 없음).
static func _boss_phase2_activation(is_boss: bool, already_active: bool, hp: int, max_hp: int, phase2_skills: Array, skill_ids: Array, skill_params: Dictionary) -> Dictionary:
	if not is_boss or already_active or phase2_skills.is_empty():
		return {"activate": false}
	if hp > max_hp / 2.0:
		return {"activate": false}
	var new_skill_ids: Array = skill_ids.duplicate()
	var new_skill_params: Dictionary = skill_params.duplicate()
	var force_min_max := false
	for skill in phase2_skills:
		var skill_id: String = skill.get("id", "")
		if skill_id == "":
			continue
		if skill_id == "min_max_only":
			force_min_max = true
		if not new_skill_ids.has(skill_id):
			new_skill_ids.append(skill_id)
		new_skill_params[skill_id] = skill
	return {
		"activate": true, "skill_ids": new_skill_ids, "skill_params": new_skill_params,
		"force_min_max": force_min_max,
	}


## _resolve_exchange()가 몬스터 HP를 확정한 뒤(counter/revive/drain 반영 후), 승패 판정 전에
## 호출한다. 계산은 전부 _boss_phase2_activation()이 하고, 이 함수는 그 결과를 실제
## 전투 상태에 적용만 한다. [대형 기획 5] F-4a(2026-10-07) — 포트레이트/디버그 라벨 같은
## UI 호출은 제거하고 "활성화됐는지" bool만 돌려준다(호출부인 _do_exchange()가 그 값을
## 보고 UI를 입힌다). logs는 Array(참조형)라 호출부와 같은 배열을 공유 — 헤드리스 밸런스
## 시뮬(code/qa/balance_sim.gd)도 UI 없이 안전하게 이 함수를 호출할 수 있다.
func _maybe_activate_boss_phase2(logs: Array) -> bool:
	var profile: Dictionary = MonsterCatalog.get_by_id(monster_id)
	var result := _boss_phase2_activation(
		monster_is_boss, monster_boss_phase2_active, monster_hp, monster_max_hp,
		profile.get("phase2_skills", []), monster_skill_ids, monster_skill_params
	)
	if not result.get("activate", false):
		return false
	monster_boss_phase2_active = true
	monster_skill_ids = result["skill_ids"]
	monster_skill_params = result["skill_params"]
	monster_config["skill_ids"] = monster_skill_ids
	monster_config["skill_params"] = monster_skill_params
	monster_config["phase2_active"] = true
	if result.get("force_min_max", false):
		# 전투 중간에 들어오는 min_max_only는 on_combat_start 시점이 아니므로 여기서
		# 즉시 한 번 적용해야 그 순간부터 두 주머니 모두 극단화된다.
		monster_attack_bag.force_min_max_faces()
		monster_defense_bag.force_min_max_faces()
	logs.append("보스가 격노했다! (2페이즈 돌입)")
	return true


## QA 전용 — GAME_QA_ROOM_OVERRIDE 환경변수(정수)가 있으면 RunState.monster_plan을
## 완전히 우회해 "그 난이도 인덱스의 임의 몬스터"(기존 5종 순환, _monster_config_for_room()
## 그대로)를 구성한다. RunState 자체는 건드리지 않아(다른 화면/다음 판에 영향 없음) 순수
## QA 검증용. 방마다 몬스터 다이스 개수/모양(sides)이 실제 "정지 감지가 끝난 뒤"
## 물리적으로 벽(combat_test.tscn Wall*) 안에 잘 들어와 있는지를, freeze로 고정한
## 스냅샷이 아니라 정상 플레이와 동일한 경로(_run_battle() -> _do_exchange() ->
## _wait_for_dice_to_settle())로 검증하기 위함(여러 방을 실제로 깨야만 후반 몬스터
## 다이스를 볼 수 있어 느린 문제를 우회). G-6(2026-10-07) 이전에는 정상 플레이도 이
## 환경변수가 없을 때 같은 "room_index 기준 5종 순환" 경로를 썼지만, 이제는 정상 플레이
## (환경변수 없음)는 `_monster_config_for_plan()`이 RunState.monster_plan을 쓴다 —
## 이 함수는 "환경변수가 있을 때만" 호출되는 QA 전용 경로로 범위가 좁혀졌다.
func _monster_config_for_room_override() -> Dictionary:
	var override_env := OS.get_environment("GAME_QA_ROOM_OVERRIDE")
	return _monster_config_for_room(override_env.to_int())


## [대형 기획 5] F-4b(2026-10-07) 신규 — _ready()의 "몬스터 전투 상태 초기화" 중
## UI 노드(monster_family_icon/monster_portrait/monster_debug_info_label)에 전혀
## 의존하지 않는 부분만 뽑았다. _ready()가 그대로 이어서 UI를 입히고,
## code/qa/balance_sim.gd(헤드리스 밸런스 시뮬)는 combat_test.gd를 .new()만 해서
## (트리에 add_child 안 함 — dice_test.gd가 이미 쓰는 패턴) 이 함수만 호출해 UI 노드를
## 건드리지 않고 몬스터 상태를 구성한다(F-4a가 "전투 해석"에 적용한 원칙을 "전투 시작"
## 시점까지 확장 — 시뮬 전용으로 규칙을 복붙하지 않는다).
func _apply_monster_config(config: Dictionary) -> void:
	var monster_sides: int = config["dice_sides"]
	monster_attack_bag = DiceBag.new(monster_sides, config["attack_count"])
	monster_defense_bag = DiceBag.new(monster_sides, config["defense_count"])
	monster_dice_gimmick = config["dice_gimmick"]
	monster_skill_ids = config["skill_ids"]
	monster_skill_params = config["skill_params"]
	monster_skill_state = {}
	MonsterSkills.on_combat_start(monster_skill_ids, monster_skill_state, monster_attack_bag, monster_defense_bag, config["dice_gimmick_value"])
	monster_max_hp = config["max_hp"]
	monster_hp = monster_max_hp
	monster_name = config["name"]
	monster_color = config["color"]
	monster_is_boss = config["is_boss"]
	monster_is_elite = config.get("is_elite", false)
	monster_id = config.get("id", "")
	monster_config = config
	monster_boss_phase2_active = false


## [대형 기획 5] F-4b 신규 — _ready()의 "플레이어 스킬 플래그 읽기(전투 중 상태 초기화)"
## 부분만 뽑았다. UI 의존이 전혀 없어(RunState/CharacterProfiles만 읽음) _apply_monster_
## config()와 같은 이유로 balance_sim.gd가 그대로 재사용한다.
func _reset_player_battle_state() -> void:
	player_dice_gimmick = CharacterProfiles.get_profile(RunState.character_id).get("gimmick", "")
	player_explosive_stacks = 0
	player_explosive_pending = false
	player_guard_stacks = 0
	player_guard_pending = false
	player_attack_turn_count = 0
	player_deep_breath_used = false
	player_vanguard_used = false
	player_bulwark_used = false
	player_frenzy_active = RunState.skill_flags.has("frenzy_deepen")
	player_frenzy_deepen_plus_active = RunState.skill_flags.has("frenzy_deepen_plus")
	player_guard_deepen_active = RunState.skill_flags.has("guard_deepen")
	player_guard_deepen_plus_active = RunState.skill_flags.has("guard_deepen_plus")
	player_chain_explosion_active = RunState.skill_flags.has("chain_explosion")
	player_chain_explosion_plus_active = RunState.skill_flags.has("chain_explosion_plus")
	player_chain_guard_active = RunState.skill_flags.has("chain_guard")
	player_chain_guard_plus_active = RunState.skill_flags.has("chain_guard_plus")
	player_versatile_active = RunState.skill_flags.has("versatile_surge")
	player_versatile_plus_active = RunState.skill_flags.has("versatile_surge_plus")
	player_broadside_active = RunState.skill_flags.has("broadside")
	player_broadside_plus_active = RunState.skill_flags.has("broadside_plus")
	player_legend_novice_harmony_active = RunState.skill_flags.has("legend_novice_harmony")
	player_legend_novice_rally_active = RunState.skill_flags.has("legend_novice_rally")
	player_legend_berserker_ragenuke_active = RunState.skill_flags.has("legend_berserker_ragenuke")
	player_legend_berserker_bloodlust_active = RunState.skill_flags.has("legend_berserker_bloodlust")
	player_legend_berserker_vengeance_active = RunState.skill_flags.has("legend_berserker_vengeance")
	player_legend_guardian_bulwark_active = RunState.skill_flags.has("legend_guardian_bulwark")
	player_legend_guardian_overguard_active = RunState.skill_flags.has("legend_guardian_overguard")
	player_legend_guardian_bastion_active = RunState.skill_flags.has("legend_guardian_bastion")
	player_legend_explosive_chainblast_active = RunState.skill_flags.has("legend_explosive_chainblast")
	player_legend_explosive_absolute_active = RunState.skill_flags.has("legend_explosive_absolute")
	player_legend_explosive_lastblast_active = RunState.skill_flags.has("legend_explosive_lastblast")
	player_legend_shieldbearer_lifecurse_active = RunState.skill_flags.has("legend_shieldbearer_lifecurse")
	player_legend_shieldbearer_curseseal_active = RunState.skill_flags.has("legend_shieldbearer_curseseal")
	player_legend_shieldbearer_curseend_active = RunState.skill_flags.has("legend_shieldbearer_curseend")
	player_shieldbearer_curse_marks = 0
	player_shieldbearer_curse_awakened = false
	player_legend_enchantress_captive_active = RunState.skill_flags.has("legend_enchantress_captive")
	player_legend_enchantress_ascend_active = RunState.skill_flags.has("legend_enchantress_ascend")
	player_legend_enchantress_retribution_active = RunState.skill_flags.has("legend_enchantress_retribution")
	player_legend_juggler_evershuffle_active = RunState.skill_flags.has("legend_juggler_evershuffle")
	player_legend_juggler_balance_active = RunState.skill_flags.has("legend_juggler_balance")
	player_legend_juggler_fatecorrect_active = RunState.skill_flags.has("legend_juggler_fatecorrect")
	player_legend_pirate_overload_active = RunState.skill_flags.has("legend_pirate_overload")
	player_pirate_overload_cycle = 2 if (player_broadside_active or player_broadside_plus_active) else CANNON_VOLLEY_CYCLE
	player_legend_pirate_execute_active = RunState.skill_flags.has("legend_pirate_execute")
	player_legend_pirate_fullbroadside_active = RunState.skill_flags.has("legend_pirate_fullbroadside")
	player_pirate_defense_turn_count = 0
	player_hp = PLAYER_MAX_HP
	battle_over = false
	player_won = false


## _skill_debug_line()의 짧은 요약판 — "기믹: 반격 (공격이 완전히 막히면...)" 같은 QA용
## 상세 설명 대신 "반격"처럼 패널 칩에 들어갈 짧은 이름만 돌려준다(INBOX M-2 "몬스터
## 성격·기믹 설명은... '특성' 라벨 + 아이콘 칩으로").
const SKILL_TRAIT_LABELS := {
	"anger_stack": "분노 스택", "fixed_value": "고정값", "min_max_only": "극단",
	"steady_guard": "철벽 방어", "armor": "방어구", "guard_up": "궁지의 방어",
	"counter": "반격", "sticky": "끈적임", "seal": "봉인", "dull": "둔화",
	"numb": "마비", "pounce": "기습", "bloodlust": "피의 갈망", "drain": "흡수",
	"chill": "한기", "revive": "불사",
}


func _skill_trait_label(skill_id: String) -> String:
	return SKILL_TRAIT_LABELS.get(skill_id, "")


## 몬스터 "특성" 패널 전용 — _monster_debug_info_text()(QA 디버그 줄, 다이스 개수/면
## 등 수치 포함)와 달리 성격 한 줄 + 보유 스킬의 짧은 이름만 사람이 읽기 좋게 나열한다.
## config만 받는 순수 함수라 dice_test.gd가 인스턴스화 없이 바로 검증할 수 있다.
static func _monster_trait_summary_text(config: Dictionary) -> String:
	var parts: Array[String] = []
	var personality: String = config.get("personality", "")
	if personality != "":
		parts.append(personality)
	var skill_names: Array[String] = []
	for skill_id in config.get("skill_ids", []):
		var label: String = SKILL_TRAIT_LABELS.get(skill_id, "")
		if label != "":
			skill_names.append(label)
	if not skill_names.is_empty():
		parts.append("특성: " + ", ".join(skill_names))
	if parts.is_empty():
		return "특성 없음"
	return "\n".join(parts)


static func _monster_tier_text(is_elite: bool, is_boss: bool) -> String:
	if is_boss:
		return "보스"
	if is_elite:
		return "정예"
	return "일반"


static func _monster_tier_color(is_elite: bool, is_boss: bool) -> Color:
	if is_boss:
		return Color(0.95, 0.8, 0.25)
	if is_elite:
		return Color(0.85, 0.3, 0.3)
	return Color(0.6, 0.6, 0.63)


## [대형 기획 15] Q-1(17, 24) — monster_portrait의 배율/앵커를 티어에 맞게 적용한다.
## 프로덕션 경로(_apply_monster_config 직후)와 QA 디버그 훅 둘 다 같은 로직을 쓰도록
## 분리(중복 방지, 테스트도 이 함수 하나만 호출하면 production과 동일한 결과 재현).
func _apply_monster_portrait_tier(is_elite: bool, is_boss: bool) -> void:
	var tier := "boss" if is_boss else ("elite" if is_elite else "normal")
	var s: float = MONSTER_PORTRAIT_SCALE_BY_TIER.get(tier, 1.0)
	monster_portrait.scale = Vector2(s, s)
	var shift: Vector2 = MONSTER_PORTRAIT_POSITION_SHIFT_BY_TIER.get(tier, Vector2.ZERO)
	monster_portrait.position = MONSTER_PORTRAIT_BASE_POSITION + shift


## [대형 기획 13] M-5(b) — monster_tier_icon/monster_tier_label을 현재 monster_is_elite/
## monster_is_boss에 맞춰 갱신한다. badge/tier_<kind>.png가 있으면 아이콘을 보이고 글자는
## 중립색(배지가 이미 색으로 티어를 전달)으로, 없으면 아이콘을 숨기고 기존 색깔 텍스트만
## (폴백, M-2 당시와 동일 — _monster_tier_color()가 그대로 색을 책임짐). 전투 중 몬스터
## 설정이 바뀌는 세 지점(_setup_combat_hud/_ready/_debug_set_character)이 전부 이 한
## 함수만 호출하면 되도록 묶었다(기존엔 두 줄씩 세 곳에 복붙돼 있었음).
func _apply_monster_tier_badge() -> void:
	var kind := "boss" if monster_is_boss else ("elite" if monster_is_elite else "normal")
	var tex := UIKit.tier_badge_texture(kind)
	if tex != null:
		monster_tier_icon.texture = tex
		monster_tier_icon.visible = true
		monster_tier_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	else:
		monster_tier_icon.visible = false
		monster_tier_label.add_theme_color_override("font_color", _monster_tier_color(monster_is_elite, monster_is_boss))
	monster_tier_label.text = _monster_tier_text(monster_is_elite, monster_is_boss)


## [대형 기획 13] M-2(2026-10-14) — HUD 중앙 배지 위에 보이는 작은 캡션. test_battle이면
## 던전 진행과 무관한 난이도 지표(RunState.test_difficulty)를, 아니면 실제 라운드/방
## 번호를 보여준다. 전투 중 값이 바뀌지 않아(같은 전투 안에서는 방을 이동하지 않음)
## _setup_combat_hud()에서 한 번만 호출하면 된다.
func _round_room_caption() -> String:
	if RunState.test_battle:
		return "테스트 전투 · 난이도 %d" % RunState.test_difficulty
	return "라운드 %d · 방 %d" % [RunState.round_index, RunState.rooms_cleared + 1]


## HP 바 하나를 만들어 parent(세로 VBoxContainer)에 붙인다. [대형 기획 13] M-5a
## (2026-10-15)로 실제 생성은 UIKit.make_hp_bar()로 옮겼다(resources/ui/bar/
## hp_frame_*.png + hp_fill.png가 있으면 이미지 스킨, 없으면 기존 ColorRect 폴백 —
## 둘 다 같은 {"fill", "label", "skinned", "fill_full_width"} 형태로 돌려준다).
## _update_hp_bar()/_update_labels()가 fill.size.x와 label.text만 바꿔 쓴다(INBOX M-2
## "HP 바는... 숫자를 바 위에 겹쳐 표시").
func _build_hp_bar(parent: Node, width: float, character_id: String) -> Dictionary:
	return UIKit.make_hp_bar(parent, width, HP_BAR_HEIGHT, character_id)


## [대형 기획 13] M-2(2026-10-14) — 상단 HUD를 "좌=플레이어 / 중앙=턴·라운드 / 우=몬스터"
## 3구역 패널로 새로 그린다. dungeon_map.gd의 _setup_hud_bar()와 같은 패턴으로
## UIKit(M-1이 만든 공용 헬퍼, INBOX M-4 "새로 복붙하지 말 것")을 재사용해 런타임에
## 만든다 — 캐릭터 퍼스널 컬러 테두리가 패널마다 필요해 tscn 정적 노드로는 표현하기
## 어렵다. _ready() 맨 앞과 QA 캐릭터 전환 훅(_debug_set_character())에서 호출된다.
func _setup_combat_hud() -> void:
	for node in _hud_panels:
		if is_instance_valid(node):
			node.queue_free()
	_hud_panels.clear()

	var cid := RunState.character_id
	var profile := CharacterProfiles.get_profile(cid)

	# --- 좌: 플레이어 ---
	var player_body := UIKit.make_section(self, "", cid, Vector2(20, 56))
	var player_panel: PanelContainer = player_body.get_parent()
	player_panel.custom_minimum_size = Vector2(340, 0)
	_hud_panels.append(player_panel)

	var player_row := HBoxContainer.new()
	player_row.add_theme_constant_override("separation", 8)
	player_body.add_child(player_row)

	var player_face_holder := Control.new()
	player_face_holder.custom_minimum_size = Vector2(32, 32)
	var player_thumb := CharacterArt.load_face_thumb(cid)
	if player_thumb != null:
		var player_thumb_rect := TextureRect.new()
		player_thumb_rect.texture = player_thumb
		player_thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		player_thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		player_thumb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		player_face_holder.add_child(player_thumb_rect)
	player_row.add_child(player_face_holder)

	var player_name_label := Label.new()
	player_name_label.text = profile.get("name", "플레이어")
	player_name_label.add_theme_font_size_override("font_size", 17)
	CharacterTheme.apply_label(player_name_label, cid, false)
	player_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_row.add_child(player_name_label)

	var player_bar := _build_hp_bar(player_body, PLAYER_HP_BAR_WIDTH, cid)
	player_hp_bar_fill = player_bar["fill"]
	player_hp_label = player_bar["label"]
	player_hp_bar_full_width = player_bar["fill_full_width"]

	# --- 중앙: 턴 / 라운드 ---
	var center_body := UIKit.make_section(self, "", cid, Vector2(380, 56))
	var center_panel: PanelContainer = center_body.get_parent()
	center_panel.custom_minimum_size = Vector2(500, 0)
	_hud_panels.append(center_panel)

	# [대형 기획 13] M-5(b) — badge/round_*가 있으면 배지 배경으로, 없으면 기존처럼
	# 배경 없는 캡션 Label 하나(폴백, M-2 당시와 동일).
	var round_badge := UIKit.make_badge(center_body, "round", _round_room_caption(), cid)
	var round_caption: Label = round_badge["label"]
	round_caption.add_theme_font_size_override("font_size", 12)
	round_caption.add_theme_color_override("font_color", Color(0.65, 0.65, 0.68))
	round_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# badge/turn_*가 있으면 배지 배경으로, 없으면 기존처럼 배경 없는 큰 글자(M-2 당시와 동일).
	var turn_badge := UIKit.make_badge(center_body, "turn", "전투 시작", cid)
	turn_label = turn_badge["label"]
	turn_label.add_theme_font_size_override("font_size", 22)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	CharacterTheme.apply_label(turn_label, cid, true)

	# --- 우: 몬스터 ---
	var monster_body := UIKit.make_section(self, "", cid, Vector2(900, 56))
	var monster_panel: PanelContainer = monster_body.get_parent()
	monster_panel.custom_minimum_size = Vector2(360, 0)
	_hud_panels.append(monster_panel)

	var monster_row := HBoxContainer.new()
	monster_row.add_theme_constant_override("separation", 6)
	monster_body.add_child(monster_row)
	monster_family_icon = FamilyIcon.new()
	monster_family_icon.custom_minimum_size = Vector2(26, 26)
	monster_row.add_child(monster_family_icon)
	monster_name_label = Label.new()
	monster_name_label.text = monster_name
	monster_name_label.add_theme_font_size_override("font_size", 17)
	monster_name_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	monster_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	monster_name_label.clip_text = true
	monster_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	monster_row.add_child(monster_name_label)
	monster_tier_icon = TextureRect.new()
	monster_tier_icon.custom_minimum_size = Vector2(20, 20)
	monster_tier_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	monster_tier_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	monster_tier_icon.visible = false
	monster_row.add_child(monster_tier_icon)
	monster_tier_label = Label.new()
	monster_tier_label.add_theme_font_size_override("font_size", 12)
	monster_row.add_child(monster_tier_label)
	_apply_monster_tier_badge()

	var monster_bar := _build_hp_bar(monster_body, MONSTER_HP_BAR_WIDTH, cid)
	monster_hp_bar_fill = monster_bar["fill"]
	monster_hp_label = monster_bar["label"]
	monster_hp_bar_full_width = monster_bar["fill_full_width"]

	monster_trait_label = Label.new()
	monster_trait_label.text = ""
	monster_trait_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	monster_trait_label.add_theme_font_size_override("font_size", 11)
	monster_trait_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	monster_trait_label.custom_minimum_size = Vector2(MONSTER_HP_BAR_WIDTH, 0)
	monster_body.add_child(monster_trait_label)

	player_portrait.scale = Vector2(PORTRAIT_SCALE_NORMAL, PORTRAIT_SCALE_NORMAL)
	player_portrait.set_character(cid) # ART-1b: face_* 5장이 전부 있으면 원화, 아니면 플레이스홀더 유지
	monster_debug_info_label.visible = _qa_debug_ui_enabled()


## [대형 기획 13] M-2 — 기존 평문 LogLabel을 테두리 있는 "전투 기록" 섹션 패널로 감싸고,
## 맨 위에 _update_status_panel()이 채우는 상태 요약 한 줄을 추가한다(INBOX M-2
## "행동 로그/스킬 상태 요약... 구역 패널로"). log_label 자체(텍스트 갱신 로직,
## _append_log())는 그대로 재사용 — 부모만 바뀐다. _hud_panels와 별도로 관리하는 이유는
## log_label을 큐프리하지 않고 다음 패널로 재부모화해야 하기 때문(_setup_combat_hud()가
## 패널을 통째로 지우면 자식인 log_label까지 함께 사라짐).
##
## [대형 기획 17] S-7(b)(2026-10-28, 감독 검수) — 이 패널이 1280x720에서도 하단이 화면
## 밖으로 나갔다. 원인: 다이스 교환 결과 줄이 526~566을 차지해 패널은 572부터 시작할
## 수밖에 없는데(화면 아래 148px만 남음), section 패널 이미지 스킨(resources/ui/panel/
## section_*.png, 24px 여백)의 패딩 + 제목줄 + 구분선 + 상태 줄을 다 더하면 로그 내용이
## 들어갈 자리가 거의 안 남았다. 두 가지로 고친다 — (1) 이 패널만 스킨 없는 플랫 폴백
## (LOG_PANEL_NO_SKIN_DIR, 존재하지 않는 경로라 apply_panel_skin()이 항상 실패 ->
## StyleBoxFlat 폴백, content_margin이 24px가 아니라 8px)으로 여백을 줄이고, 제목을
## make_section()의 title_row+구분선 대신 작은 Label 한 줄로 직접 그려 구분선 높이
## (16px)까지 아낀다. (2) log_label을 고정 높이 _log_clip(Control, clip_contents=true)
## 안에 넣어 패널 전체 높이가 로그 줄 수와 무관하게 항상 고정되게 한다(패널 하단이
## 절대 화면 밖으로 안 나감) — 넘친 내용은 _scroll_log_to_bottom()이 log_label.
## position.y를 음수로 밀어 "항상 최신 줄이 보이는" 수동 스크롤을 흉내낸다. 실제
## ScrollContainer를 안 쓴 이유는 customize_panel.gd 상단 주석 참고(Node2D 루트 씬에서
## Container 기반 스크롤 위치 계산이 신뢰할 수 없었던 전례 — combat_test.tscn도 루트가
## Node2D라 같은 위험군이라 미리 피한다).
const LOG_PANEL_NO_SKIN_DIR := "res://__log_panel_no_skin__/"
const LOG_SCROLL_HEIGHT := 76.0

func _setup_log_panel() -> void:
	var cid := RunState.character_id
	var old_parent := log_label.get_parent()
	if old_parent != null:
		old_parent.remove_child(log_label)
	if _log_panel != null and is_instance_valid(_log_panel):
		_log_panel.queue_free()

	# title=""로 make_section()의 제목줄+구분선을 건너뛰고, 아래에서 더 작은 제목
	# Label 하나로 직접 대체해 세로 공간을 아낀다.
	var body := UIKit.make_section(self, "", cid, Vector2(140, 572), LOG_PANEL_NO_SKIN_DIR)
	_log_panel = body.get_parent()
	_log_panel.custom_minimum_size = Vector2(1000, 0)

	var title_label := Label.new()
	title_label.text = "전투 기록"
	title_label.add_theme_font_size_override("font_size", 13)
	CharacterTheme.apply_label(title_label, cid, true)
	body.add_child(title_label)

	player_status_label = Label.new()
	player_status_label.add_theme_font_size_override("font_size", 12)
	CharacterTheme.apply_label(player_status_label, cid, true)
	body.add_child(player_status_label)

	_log_clip = Control.new()
	_log_clip.custom_minimum_size = Vector2(0, LOG_SCROLL_HEIGHT)
	_log_clip.clip_contents = true
	_log_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_log_clip)

	log_label.custom_minimum_size = Vector2(0, 0)
	log_label.anchor_left = 0.0
	log_label.anchor_right = 1.0
	log_label.anchor_top = 0.0
	log_label.anchor_bottom = 0.0
	log_label.offset_left = 0.0
	log_label.offset_right = 0.0
	log_label.offset_top = 0.0
	_log_clip.add_child(log_label)
	_update_status_panel()
	_scroll_log_to_bottom()


## _append_log()가 새 줄을 추가한 뒤 호출된다 — log_label의 실제 내용 높이
## (get_combined_minimum_size(), autowrap 반영)가 _log_clip의 고정 높이보다 크면
## position.y를 그 차이만큼 음수로 밀어 "가장 최근 줄이 clip 영역 하단에 보이는" 상태로
## 고정한다. 넘치지 않으면 0(맨 위 정렬) 그대로 — 위 _setup_log_panel() 주석의 "수동
## 스크롤" 설명 참고.
func _scroll_log_to_bottom() -> void:
	if _log_clip == null or not is_instance_valid(_log_clip):
		return
	var content_height: float = log_label.get_combined_minimum_size().y
	log_label.size.y = max(content_height, _log_clip.size.y)
	log_label.position.y = min(0.0, _log_clip.size.y - content_height)


## [대형 기획 13] M-2 — "다음"/"다시 하기"/"설정으로 돌아가기"와 상단 토글 3개(스킬
## 도감/커스터마이징/덱 보기)를 dungeon_map.gd의 _style_action_buttons()와 같은
## "주 행동은 꽉 채운 칠, 보조 행동은 테두리만" 위계로 통일한다(INBOX M-2 "버튼 스타일
## 통일성"). 전투 중 자동 진행이라 평소엔 눌릴 버튼이 토글 3개뿐이고, "다음"만 승패
## 판정 후 나타나는 유일한 주 행동이라 primary를 그대로 둔다.
func _style_result_buttons() -> void:
	var cid := RunState.character_id
	UIKit.style_primary_button(next_button, cid)
	UIKit.style_secondary_button(test_retry_button, cid)
	UIKit.style_secondary_button(test_back_button, cid)
	UIKit.style_secondary_button(skill_codex_button, cid)
	UIKit.style_secondary_button(customize_toggle_button, cid)
	UIKit.style_secondary_button(deck_toggle_button, cid)


func _ready() -> void:
	_setup_combat_hud()
	_setup_log_panel()
	_style_result_buttons()
	# L-3(2026-10-14, [대형 기획 12] K-3 후속): 배경/제목을 현재 캐릭터 퍼스널 컬러로.
	# M-5(b): resources/backgrounds/combat.png가 있으면 그 사진을 깐다(없으면 폴백).
	CharacterTheme.apply_background(self, RunState.character_id, false, 0.25, "combat")
	var title := get_node_or_null("Title")
	if title is Label:
		CharacterTheme.apply_label(title, RunState.character_id)
		# [대형 기획 13] M-2: 개발용 "combat_test.tscn — ..." 문구 제거(INBOX M-2 원문).
		# dungeon_map.gd M-1과 같은 패턴 — RunState.test_battle일 때만 맥락을 살려 부기.
		(title as Label).text = "전투 (테스트 전투)" if RunState.test_battle else "전투"
	var room_override := OS.get_environment("GAME_QA_ROOM_OVERRIDE")
	var config: Dictionary
	# [대형 기획 8] H-1(2026-10-08): RunState.test_battle이 가장 먼저 우선한다 — 테스트
	# 전투는 던전 진행(monster_plan)/정예 버튼(pending_elite_fight)/QA 환경변수 전부와
	# 무관하게, 설정 화면이 직접 고른 몬스터/난이도로만 구성돼야 한다.
	if RunState.test_battle:
		config = _monster_config_for_test(RunState.test_difficulty)
	# G-7(2026-10-07): RunState.pending_elite_fight가 세팅돼 있으면(dungeon_map.gd의
	# "정예 전투" 버튼) GAME_QA_ROOM_OVERRIDE보다도 먼저 우선한다 — 둘 다 QA/실제 플레이
	# 각자의 명시적 의도이지만, 실제 플레이에서 정예 버튼을 누른 경우 환경변수가 설정돼
	# 있을 일이 없으므로 우선순위 충돌은 실질적으로 발생하지 않는다. 승패와 무관하게
	# 즉시 소비(false로 되돌림) — 다음 전투 입장은 항상 일반 전투가 기본이어야 한다.
	elif RunState.pending_elite_fight:
		RunState.pending_elite_fight = false
		config = _monster_config_for_elite(RunState.round_index, RunState.rooms_cleared)
	elif room_override.is_valid_int():
		config = _monster_config_for_room_override()
	else:
		config = _monster_config_for_plan(RunState.round_index, RunState.rooms_cleared)
	_apply_monster_config(config)
	monster_family_icon.category = config.get("family", "")
	monster_family_icon.is_boss = monster_is_boss
	monster_family_icon.is_elite = monster_is_elite
	monster_name_label.text = monster_name
	_apply_monster_tier_badge()
	monster_trait_label.text = _monster_trait_summary_text(config)
	monster_portrait.set_body_color(monster_color if monster_color.a > 0 else Color(0.5, 0.5, 0.5))
	monster_portrait.set_family(config.get("family", ""))
	monster_portrait.set_monster(monster_id) # ART-1c: face_* 5장이 전부 있으면 원화, 아니면 플레이스홀더 유지
	# G-8(2026-10-07)/M-2/[대형 기획 15] Q-1(17,24) — 일반/정예/보스 티어별 배율+앵커를
	# 한 곳(_apply_monster_portrait_tier)에서 적용(화면 밖으로 안 잘리게 보스만 앵커도 보정).
	_apply_monster_portrait_tier(monster_is_elite, monster_is_boss)
	monster_debug_info_label.text = _monster_debug_info_text(config)
	# [대형 기획 15] Q-12(a) — 보스전 진입 대사를 전투 기록 로그 맨 위 한 줄로 보여준다.
	# MonsterCatalog.boss_intro_text()가 캐릭터 전용 변형(character_intro) 우선, 없으면
	# 기본 intro로 폴백 — 보스가 아닌 일반/정예 전투는 intro 자체가 없어 아무 줄도 안 뜬다.
	if monster_is_boss:
		var boss_intro_text: String = MonsterCatalog.boss_intro_text(MonsterCatalog.get_by_id(monster_id), RunState.character_id)
		if boss_intro_text != "":
			_append_log(boss_intro_text)

	_reset_player_battle_state()

	next_button.pressed.connect(_on_next_button_pressed)
	deck_toggle_button.pressed.connect(_on_deck_toggle_pressed)
	skill_codex_button.pressed.connect(_on_skill_codex_pressed)
	customize_toggle_button.pressed.connect(_on_customize_toggle_pressed)
	customize_toggle_button.visible = false
	customize_panel.closed.connect(_on_customize_panel_closed)
	test_retry_button.pressed.connect(_on_test_retry_button_pressed)
	test_back_button.pressed.connect(_on_test_back_button_pressed)
	test_retry_button.visible = false
	test_back_button.visible = false
	_update_labels()
	_rebuild_shortcuts()
	_run_battle()


## QA 전용(GAME_QA_CALL) — L-3 배경/패널 퍼스널 컬러를 눈으로 확인하기 위한 0-arity
## 래퍼. 밝은 색(해적)/어두운 색(주술사)을 각각 스크린샷으로 비교할 때 쓴다.
func _debug_qa_character_pirate() -> void:
	_debug_set_character("pirate")


func _debug_qa_character_shieldbearer() -> void:
	_debug_set_character("shieldbearer")


## [대형 기획 15] Q-12(a) QA 전용(GAME_QA_CALL) — 보스전 진입 대사(character_intro)가
## 실제 화면(전투 기록 로그)에서 몬스터 HUD/다이스 스테이지와 안 겹치는지 눈으로
## 확인하기 위한 훅. GAME_QA_ROOM_OVERRIDE=4(보스 방)+GAME_QA_MONSTER_ID로 몬스터는
## 이미 _ready() 시점에 구성돼 있고(그때 character_id는 아직 기본값), 이 훅은
## _debug_set_character()로 캐릭터만 바꾼 뒤 production과 동일한 조회
## (MonsterCatalog.boss_intro_text())로 로그를 다시 채운다 — qa_shot.sh가 캐릭터를
## _ready() 이전에 설정할 방법을 안 줘서 QA_CALL 시점(캡처 직전)에 재현하는 우회.
## 실제 배선 검증 자체는 dice_test.gd의 _check_q12_boss_intro()가 production _ready()
## 경로로 이미 확인했으므로, 이 훅은 "화면에서 안 겹치는지"만 보기 위한 용도.
func _debug_qa_boss_intro(character_id: String) -> void:
	_debug_set_character(character_id)
	_log_lines.clear()
	var intro_text: String = MonsterCatalog.boss_intro_text(MonsterCatalog.get_by_id(monster_id), RunState.character_id)
	if intro_text != "":
		_append_log(intro_text)


func _debug_qa_boss_intro_berserker() -> void:
	_debug_qa_boss_intro("berserker")


func _debug_qa_boss_intro_guardian() -> void:
	_debug_qa_boss_intro("guardian")


## [대형 기획 13] M-2(2026-10-14): 위 두 훅의 공용 구현 — dungeon_map.gd의
## _debug_set_character()와 같은 패턴. HUD가 이제 전부 런타임에 만들어지므로 배경/제목뿐
## 아니라 HUD 패널 3개/로그 패널/버튼 스타일까지 캐릭터가 바뀌면 전부 다시 그려야 한다.
func _debug_set_character(character_id: String) -> void:
	RunState.character_id = character_id
	CharacterTheme.apply_background(self, RunState.character_id, false, 0.25, "combat")
	var title := get_node_or_null("Title")
	if title is Label:
		CharacterTheme.apply_label(title, RunState.character_id)
	_setup_combat_hud()
	_setup_log_panel()
	_style_result_buttons()
	monster_family_icon.category = monster_config.get("family", "")
	monster_family_icon.is_boss = monster_is_boss
	monster_family_icon.is_elite = monster_is_elite
	monster_name_label.text = monster_name
	_apply_monster_tier_badge()
	monster_trait_label.text = _monster_trait_summary_text(monster_config)
	monster_debug_info_label.text = _monster_debug_info_text(monster_config)
	_update_labels()


## ART-1c QA 전용(GAME_QA_CALL) — resources/monsters/에 원화가 아직 입고되지 않아
## (몬스터 쪽 face_* 전무) production 화면만으로는 "원화 모드일 때 실제로 어떻게
## 보이는지" 눈으로 확인할 방법이 없다. user://(resources/ 밖) 임시 디렉터리에
## 가짜 face_*.png 5장을 만들어 MonsterPortrait.art_base_dir에 주입 — resources/는
## 전혀 건드리지 않는다. 일반/보스 배율 둘 다 셀프 피드백 스크린샷으로 비교하기 위해
## 0-arity 래퍼 2개로 나눔.
const DEBUG_FAKE_MONSTER_FACE_DIR := "user://debug_fake_monster_faces/%s/"
const DEBUG_FAKE_MONSTER_ID := "qa_fake_monster"
const DEBUG_FAKE_MONSTER_FACE_COLORS := {
	"neutral": Color(0.55, 0.65, 0.78), "happy": Color(0.55, 0.78, 0.55),
	"hurt": Color(0.8, 0.5, 0.45), "sad": Color(0.55, 0.55, 0.78), "angry": Color(0.8, 0.35, 0.35),
}

func _debug_write_fake_monster_faces() -> void:
	var dir_path := DEBUG_FAKE_MONSTER_FACE_DIR % DEBUG_FAKE_MONSTER_ID
	DirAccess.make_dir_recursive_absolute(dir_path)
	for expression in CharacterArt.FACE_EXPRESSIONS:
		var img := Image.create(240, 240, false, Image.FORMAT_RGBA8)
		img.fill(DEBUG_FAKE_MONSTER_FACE_COLORS.get(expression, Color(0.5, 0.5, 0.5)))
		img.save_png(dir_path + "face_%s.png" % expression)


func _debug_show_monster_face_art(boss: bool) -> void:
	_debug_write_fake_monster_faces()
	monster_portrait.art_base_dir = DEBUG_FAKE_MONSTER_FACE_DIR
	monster_is_boss = boss
	var tier := "boss" if boss else "normal"
	var s: float = MONSTER_PORTRAIT_SCALE_BY_TIER.get(tier, 1.0)
	monster_portrait.scale = Vector2(s, s)
	monster_portrait.set_monster(DEBUG_FAKE_MONSTER_ID)
	monster_portrait.set_expression("happy")
	# QA 전용: 이 환경의 스크린샷 캡처 폭이 이따금 1028px로 잘려(docs/STATUS.md "알려진
	# 이슈") 실제 위치(x=1170, 1280px 화면 거의 끝)의 몬스터 포트레이트가 캡처 밖으로
	# 나가 눈으로 확인할 수 없다. 화면 오른쪽 끝에서 안 잘리는지(실제 배치 좌표 기준)는
	# dice_test.gd의 _check_art1c_monster_face_art()가 수치로 이미 검증하므로, 이
	# 훅에서만 한시적으로 화면 중앙 쪽으로 옮겨 원화 자체(텍스처/표정/하단 페이드)가
	# 제대로 보이는지만 눈으로 확인한다.
	monster_portrait.position = Vector2(500, 300)


func _debug_show_monster_face_art_normal() -> void:
	_debug_show_monster_face_art(false)


func _debug_show_monster_face_art_boss() -> void:
	_debug_show_monster_face_art(true)


## ART-1c-2 QA 전용(GAME_QA_CALL) — 실제 입고된 보스 full.png 크롭 폴백(face_* 없이
## full.png만 있을 때)을 이 환경의 QA 캡처 폭 잘림(1028px, docs/STATUS.md "알려진
## 이슈")에 가리지 않고 눈으로 보기 위한 0-arity 훅. GAME_QA_MONSTER_ID(보스 id)로
## 몬스터 자체는 production _ready() 경로 그대로 구성되게 두고(이 훅은 _ready() 이후
## GAME_QA_CALL로 호출돼 위치만 화면 중앙으로 옮긴다) — ART-1c의
## _debug_show_monster_face_art()와 같은 목적. 실제 배치 좌표(우측 경계) 검증은
## dice_test.gd가 수치로 담당.
func _debug_shift_monster_portrait_center() -> void:
	monster_portrait.position = Vector2(500, 300)


## [미니 기획 ART-1c-5] QA 전용(GAME_QA_CALL) — 보스 포트레이트/몬스터 HUD 패널/전투
## 기록 로그 패널의 실제 global rect를 stdout에 출력한다. BOSS_PORTRAIT_POSITION_SHIFT.y
## 값을 셀프 피드백 중 숫자로 확인하며 조정하기 위해 만든 훅 — dice_test.gd의
## _check_art1c5_boss_crop()가 같은 값을 코드로 검증하므로 평소엔 이 훅을 직접 쓸 일이
## 없지만, 이후 비슷한 포트레이트 겹침 문제가 생기면 재사용 가능해 남겨둔다. [미니 기획
## ART-1c-6](2026-10-21)로 현재 몬스터의 계산된 얼굴 크롭 비율도 함께 출력하도록
## 확장(일반/정예 자동 탐지 결과를 셀프 피드백 중 숫자로 확인하는 데 재사용).
func _debug_print_boss_rects() -> void:
	print("[ART1C5] monster crop ratio: ", CharacterArt.monster_face_crop_ratio(monster_portrait._art_monster_id, monster_portrait._tier, monster_portrait.art_base_dir))
	var fr: TextureRect = monster_portrait._face_rect
	if fr != null:
		print("[ART1C5] face_rect global rect: ", fr.get_global_rect())
	if _hud_panels.size() >= 3:
		print("[ART1C5] monster hud panel global rect: ", _hud_panels[2].get_global_rect())
	print("[ART1C5] monster_portrait position: ", monster_portrait.position, " scale: ", monster_portrait.scale)
	if _log_panel != null:
		print("[ART1C5] log panel global rect: ", _log_panel.get_global_rect())


## dungeon_map.gd/shop.gd 등과 같은 패턴 — 지금 화면에 실제로 눌러야 할 버튼들을
## 화면에 보이는 순서(승리 보상 카드/건너뛰기/커스터마이징 -> "다음" -> 커스터마이징
## 토글 -> 덱 보기 토글)대로 모아 FocusNav.chain_linear()로 방향키 체인을 다시 잇고
## grab_first_focus()로 포커스를 되돌린다. 버튼 구성이 바뀌는 지점(전투 시작/승패 판정
## 직후/보상 선택-건너뛰기/덱 보기 토글)마다 호출해야 한다 — 안 그러면 예전 구성의 체인이
## 남아(이미 지워진 보상 버튼이 배열에 남아 있음) 방향키 이동이 없는 버튼으로 새 버린다.
func _rebuild_shortcuts() -> void:
	var buttons: Array[Button] = []
	buttons.append_array(_reward_action_buttons)
	if next_button.visible:
		buttons.append(next_button)
	if test_retry_button.visible:
		buttons.append(test_retry_button)
	if test_back_button.visible:
		buttons.append(test_back_button)
	if customize_toggle_button.visible:
		buttons.append(customize_toggle_button)
	buttons.append(deck_toggle_button)
	buttons.append(skill_codex_button)
	_shortcut_buttons = buttons
	# K-3: 포커스 강조색도 현재 캐릭터 accent로(K-1의 ACCENT_DEFAULT 대신).
	FocusNav.chain_linear(_shortcut_buttons, false, false, false, CharacterTheme.ui_palette(RunState.character_id)["accent"])
	FocusNav.grab_first_focus(_shortcut_buttons)


## Esc로 지금 열려있는 오버레이(커스터마이징 패널 우선, 아니면 덱 보기 패널)를 닫는다
## (K-1 — 오버레이 패널 공통 규칙). 커스터마이징 패널은 자기 자신의 _unhandled_input()이
## 이미 Esc를 처리하므로(customize_panel.gd 참고) 여기서는 그보다 먼저 가로채지 않도록
## customize_panel.visible일 때는 아무 것도 하지 않고 그대로 패스스루한다 — 덱 보기는
## DeckPanel 자신이 view-only라 Esc 로직이 없으므로 이 화면에서 직접 처리한다.
func _unhandled_input(event: InputEvent) -> void:
	if customize_panel.visible:
		return
	# [대형 기획 12] L-2(c): SkillCodexPanel도 customize_panel과 같은 이유로 자기 자신의
	# _unhandled_input()이 이미 Esc를 처리하므로 여기서 가로채지 않는다.
	if skill_codex_panel.visible:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.keycode != KEY_ESCAPE:
		return
	if not deck_panel.visible:
		return
	var viewport := get_viewport()
	_on_deck_toggle_pressed()
	if viewport != null:
		viewport.set_input_as_handled()


## INBOX.md 피드백(2026-09-03) "내 공격 덱과 방어 덱이 ... 항상 떠있으면 좋겠다
## (전투 중에도)"의 "전투 중에도" 부분. combat_test는 다이스 뷰포트/초상화/로그로
## 화면이 이미 꽉 차 있어 dungeon_map 등처럼 상시 표시 패널을 놓을 자리가 없어서,
## 대신 버튼으로 여닫는 오버레이로 구현한다 (STATUS.md 큐 0번 "접이식/토글 버튼"
## 대안 채택).
func _on_deck_toggle_pressed() -> void:
	deck_panel.visible = not deck_panel.visible
	deck_toggle_button.text = "덱 닫기" if deck_panel.visible else "덱 보기"
	_rebuild_shortcuts()


## [대형 기획 12] L-2(c): 전투 화면도 던전 진행 중이므로 "이번 회차 보유"가 반영된
## RunState.skill_flags를 그대로 넘긴다(dungeon_map.gd의 _on_skill_codex_pressed()와
## 같은 이유). 덱 보기 토글과 달리 _rebuild_shortcuts()는 다시 부르지 않는다 — 버튼
## 구성 자체(보이는 버튼 목록)는 패널을 열고 닫아도 바뀌지 않기 때문.
func _on_skill_codex_pressed() -> void:
	if skill_codex_panel.visible:
		skill_codex_panel.close()
	else:
		skill_codex_panel.open(RunState.character_id, RunState.skill_flags)


## INBOX.md 피드백(2026-09-03) "커스터마이징은 전투 중에는 불가능해야 한다" — 이전
## 이터레이션이 "어디서든 커스터마이징"을 위해 combat_test에도 상시 토글 버튼을
## 붙였던 것을 사용자가 되돌리라고 지시함. 버튼 자체를 battle_over가 될 때까지 숨겨서
## (_ready()/_do_exchange() 참고) 보통은 누를 수조차 없지만, QA의 GAME_QA_CALL처럼
## 시그널을 직접 emit해 visible 체크를 우회하는 경로까지 막기 위해 핸들러에서도
## battle_over를 한 번 더 확인한다.
func _on_customize_toggle_pressed() -> void:
	if not battle_over:
		return
	customize_panel.open()


## "연쇄 폭발"(폭발병 전용 고유 스킬) 또는 "임기응변+"(견습 모험가 전용 강화판) 보유
## 시 폭발 스택 임계치를 3에서 2로 낮춘다. 미보유(또는 광기 심화로 열린 광전사 쪽)는
## 기존 EXPLOSIVE_STACK_THRESHOLD 그대로.
func _player_explosive_threshold() -> int:
	return 2 if (player_chain_explosion_active or player_versatile_plus_active) else EXPLOSIVE_STACK_THRESHOLD


## "연쇄 방어"(방패병 전용 고유 스킬) 또는 "임기응변+"(견습 모험가 전용 강화판) 보유
## 시 수호 스택 임계치를 3에서 2로 낮춘다. _player_explosive_threshold()와 완전히
## 대칭 구조. 미보유(또는 수호 심화로 열린 수호자 쪽)는 기존 GUARD_STACK_THRESHOLD 그대로.
func _player_guard_threshold() -> int:
	return 2 if (player_chain_guard_active or player_versatile_plus_active) else GUARD_STACK_THRESHOLD


## "일제 사격"(broadside) 또는 "일제 사격+"(broadside_plus) 보유 시 함포 일제사격
## 발동 주기를 3턴에서 2턴으로 단축한다. _player_explosive_threshold()/_player_guard_
## threshold()와 같은 패턴(둘 다 보유해도 중복 적용 없이 그냥 2).
##
## "무한 장전"(legend_pirate_overload, [대형 기획 15] Q-8(c) 4/4, 해적 전용 전설)
## 보유 시에는 이 고정값 대신 player_pirate_overload_cycle(발동마다 1씩 줄어드는
## 가변 주기, _overload_next_cycle() 참고)을 쓴다 — broadside/+보다 우선한다.
func _cannon_volley_cycle() -> int:
	if player_legend_pirate_overload_active:
		return player_pirate_overload_cycle
	return 2 if (player_broadside_active or player_broadside_plus_active) else CANNON_VOLLEY_CYCLE


## [대형 기획 15] Q-8(b)(등급별 효과 차등, 2026-10-18): "광기 심화+"/"수호 심화+"가
## 보너스 턴 굴림 횟수를 2번->3번으로 늘리는 숫자를 _apply_bonus_reroll() 호출부
## 인라인 삼항연산자에서 뽑아낸 순수 함수 — _player_explosive_threshold()와 같은 이유
## (물리 없이 "effect 수치"를 dice_test.gd가 직접 호출/비교할 수 있게, 등급별 효과
## 차등 전수 검증 목적). 동작은 바뀌지 않음(기존 삼항연산자와 완전히 동일한 값).
func _frenzy_extra_rolls() -> int:
	return 2 if player_frenzy_deepen_plus_active else 1


## _frenzy_extra_rolls()와 완전히 대칭(공격 대신 방어) — "수호 심화+".
func _guard_extra_rolls() -> int:
	return 2 if player_guard_deepen_plus_active else 1


## [대형 기획 15] Q-8(b): "여분"/"여분+"가 굴리는 여분 다이스 개수(1 vs 2)를
## _apply_spare_die() 호출부의 if/elif 우선순위에서 뽑아낸 순수 함수. "+" > base > 없음
## 우선순위는 그대로 유지(0을 반환하면 호출부가 아예 호출하지 않음 — 미보유 상태 표현).
func _spare_die_count() -> int:
	if RunState.skill_flags.has("spare_die_plus"):
		return 2
	if RunState.skill_flags.has("spare_die"):
		return 1
	return 0


func _run_battle() -> void:
	if _proto_active():
		_proto_autoconfirm_left = int(OS.get_environment("GAME_QA_PROTO_AUTOCONFIRM"))
		_proto_update_intent()
		while not battle_over:
			await _do_exchange_proto(true)
			if battle_over:
				break
			await _do_exchange_proto(false)
		return
	while not battle_over:
		await _do_exchange(true)
		if battle_over:
			break
		await _do_exchange(false)


## is_player_attacking == true  -> 내 공격턴 (플레이어 공격 주머니 vs 몬스터 방어 주머니)
## is_player_attacking == false -> 몬스터 공격턴 (몬스터 공격 주머니 vs 플레이어 방어 주머니)
##
## [대형 기획 5] F-4a(2026-10-07): 다이스 "선택"(어느 주머니를 굴릴지 — 평소 주머니 vs
## 스택 보너스 1D20 임시 주머니)과 "해석"(값 산출 + 기믹/스킬 보정 + 데미지 계산 + HP
## 반영)을 각각 _select_exchange_bags()/_resolve_exchange()로 분리했다. 물리 스폰/정지
## 대기(_clear_dice/_spawn_dice/_wait_for_dice_to_settle)와 화면 갱신(라벨/포트레이트/
## 칩/업적/보상 UI)만 이 함수에 남고, 나머지 계산 전부는 그 두 함수가 담당한다 — 둘 다
## 물리/UI 노드에 전혀 의존하지 않으므로 code/qa/balance_sim.gd(헤드리스 밸런스 시뮬)가
## 물리 스폰 없이 바로 같은 두 함수를 호출해 "게임과 다른 규칙"을 쓰는 사고를 구조적으로
## 막는다(F-3의 순수 함수 분리를 전투 한 턴 전체로 확장한 것).
func _do_exchange(is_player_attacking: bool) -> void:
	var selection := _select_exchange_bags(is_player_attacking)
	var atk_bag: DiceBag = selection["atk_bag"]
	var def_bag: DiceBag = selection["def_bag"]
	var atk_color: Color = selection["atk_color"]
	var def_color: Color = selection["def_color"]

	turn_label.text = "내 공격턴" if is_player_attacking else "몬스터 공격턴 (내 방어턴)"

	_clear_dice()
	_spawn_dice(atk_bag, -1.4, atk_color)
	_spawn_dice(def_bag, 1.4, def_color)

	await _wait_for_dice_to_settle()

	var result := _resolve_exchange(
		is_player_attacking, atk_bag, def_bag,
		selection["used_explosive_dice"], selection["used_guard_dice"], selection["used_anger_dice"]
	)
	await _apply_exchange_result(is_player_attacking, atk_bag, def_bag, atk_color, def_color, result)


## _do_exchange()/_do_exchange_proto() 공용 — _resolve_exchange() 결과를 로그/칩/표정/
## 승패 처리로 화면에 반영한다(기존 _do_exchange() 후반부를 그대로 옮긴 것).
func _apply_exchange_result(is_player_attacking: bool, atk_bag: DiceBag, def_bag: DiceBag, atk_color: Color, def_color: Color, result: Dictionary) -> void:
	for line in result["logs"]:
		_append_log(line)
	var atk_values: Array = result["atk_values"]
	var def_values: Array = result["def_values"]
	var dmg: int = result["dmg"]

	_show_exchange_dice_chips(atk_bag, atk_values, def_bag, def_values, atk_color, def_color)

	if is_player_attacking:
		player_portrait.set_expression("happy")
		monster_portrait.set_expression("hurt" if dmg > 0 else "neutral")
	else:
		monster_portrait.set_expression("happy")
		player_portrait.set_expression("hurt" if dmg > 0 else "neutral")
	if result.get("reflect_damage", 0) > 0:
		player_portrait.set_expression("hurt")
	if result.get("revive_to", 0) > 0:
		monster_portrait.set_expression("angry")
	if result.get("boss_phase2_activated", false):
		monster_portrait.set_expression("angry")
		monster_debug_info_label.text = _monster_debug_info_text(monster_config)
		monster_trait_label.text = _monster_trait_summary_text(monster_config)

	await _maybe_finish_battle(dmg)


## _do_exchange()가 다이스를 "스폰하기 전"에 어느 주머니를 굴릴지(평소 주머니 vs 스택
## 보너스 1D20 임시 주머니) 결정하는 부분만 분리 — 스폰 비주얼에 쓰는 색상까지 포함한다.
## 물리/UI 의존이 전혀 없는 순수 계산이라 헤드리스 밸런스 시뮬도 그대로 재사용한다.
func _select_exchange_bags(is_player_attacking: bool) -> Dictionary:
	# "anger_stack" 기믹이 이전 몬스터 공격턴에 임계치를 채웠으면, 이번 몬스터 공격턴은
	# 평소 monster_attack_bag 대신 1D20 임시 주머니로 굴린다(다음 문단에서 스택 집계 시
	# used_anger_dice로 구분해 이 굴림 자체는 다시 스택을 쌓지 않게 함).
	var used_anger_dice := false
	var used_explosive_dice := false
	var used_guard_dice := false
	var atk_bag: DiceBag
	if is_player_attacking:
		# "최후의 폭발"(legend_explosive_lastblast, [대형 기획 15] Q-8(c) 2/4, 폭발병
		# 전용 전설): HP가 절반 이하면 폭발 스택 진행(player_explosive_pending)과 무관하게
		# 이번 공격턴을 보너스 폭발턴으로 강제한다 — 하이리스크 하이리턴 정체성을 "벼랑
		# 끝"에서 극대화.
		var force_last_blast := player_legend_explosive_lastblast_active and _is_hp_half_or_below(player_hp, PLAYER_MAX_HP)
		if (player_dice_gimmick == "explosive_stack" or player_frenzy_active or player_versatile_active or player_legend_berserker_ragenuke_active) and (player_explosive_pending or force_last_blast):
			atk_bag = DiceBag.new(EXPLOSIVE_DICE_SIDES, 1)
			used_explosive_dice = true
		else:
			atk_bag = RunState.player_attack_bag
	elif MonsterSkills.should_use_bonus_attack_dice(monster_skill_ids, monster_skill_state):
		atk_bag = DiceBag.new(ANGER_DICE_SIDES, 1)
		used_anger_dice = true
	else:
		atk_bag = monster_attack_bag
	# "guard_stack" 기믹이 이전 플레이어 방어턴에 임계치를 채웠으면, 이번 플레이어
	# 방어턴은 평소 RunState.player_defense_bag 대신 1D20 임시 주머니로 굴린다
	# (explosive_stack의 atk_bag 분기와 완전히 대칭 구조).
	var def_bag: DiceBag
	if is_player_attacking:
		def_bag = monster_defense_bag
	# "저주의 종결"(legend_shieldbearer_curseend, 주술사 전용 전설): 수호 보너스
	# 방어턴이 이 전투에서 한 번이라도 발동해 "각성"했으면, 그 뒤로는 player_guard_
	# pending(스택 임계치 도달) 여부와 무관하게 매 방어턴을 보너스 1D20 턴으로
	# 강제한다(최후의 폭발과 같은 "조건 충족 후 영구 강제" 패턴).
	elif (player_dice_gimmick == "guard_stack" or player_guard_deepen_active or player_versatile_active) and (player_guard_pending or (player_legend_shieldbearer_curseend_active and player_shieldbearer_curse_awakened)):
		def_bag = DiceBag.new(GUARD_DICE_SIDES, 1)
		used_guard_dice = true
	else:
		def_bag = RunState.player_defense_bag

	var default_color := Color(1, 1, 1, 0)
	var atk_color := monster_color if not is_player_attacking else default_color
	var def_color := monster_color if is_player_attacking else default_color

	return {
		"atk_bag": atk_bag, "def_bag": def_bag,
		"used_anger_dice": used_anger_dice, "used_explosive_dice": used_explosive_dice, "used_guard_dice": used_guard_dice,
		"atk_color": atk_color, "def_color": def_color,
	}


## [대형 기획 5] F-4a 신규 — 다이스 스폰/정지 대기(물리) "이후"의 해석 전부(기믹/스킬
## 보정/스택 적립/몬스터 기믹/데미지 계산/HP 반영)를 UI(라벨/포트레이트/칩/업적/보상)와
## 분리한 순수 계산 함수. 반환하는 logs(Array[String])를 _do_exchange()가 그대로
## _append_log()에 흘려보내고, 그 위에 UI만 입힌다. self.monster_hp/player_hp/
## monster_skill_ids 등 전투 상태는 기존과 동일하게 이 인스턴스에 직접 반영된다(순수
## 함수는 아니지만 물리/UI 의존이 없어 code/qa/balance_sim.gd가 다이스를 스폰하지 않고도
## 그대로 호출해 전투 한 판을 계산할 수 있다 — "값 뽑기(roll_detailed, 이미 RNG 기반이라
## 물리와 무관)만 쓰고 나머지는 게임과 같은 코드를 재사용"하는 F-4a 원칙).
## [대형 기획 18] 시험판 인자(기본값이면 기존 경로와 완전히 동일): pre_atk_values/
## pre_def_values가 비어 있지 않으면 직접 굴리는 대신 그 값을 "날 굴림 결과"로 쓰고(그
## 뒤 보정 체인은 그대로), skip_evershuffle이면 끝없는 저글링 교환을 건너뛴다(시험판은
## 플레이어 굴림 "전"에 이미 교환해 둠).
func _resolve_exchange(is_player_attacking: bool, atk_bag: DiceBag, def_bag: DiceBag, used_explosive_dice: bool, used_guard_dice: bool, used_anger_dice: bool, pre_atk_values: Array = [], pre_def_values: Array = [], skip_evershuffle := false) -> Dictionary:
	var logs: Array[String] = []
	# "끝없는 저글링"(legend_juggler_evershuffle, [대형 기획 15] Q-8(c) 4/4, 곡예사
	# 전용 전설) — 매 턴(공격/방어 모두) 다이스를 굴리기 "전"에 플레이어의 공격/방어
	# 주머니에서 무작위 다이스 1개씩을 통째로 맞바꾼다(juggle_swap/juggle_encore가
	# "런 시작 1회"/"라운드 전환마다"였던 것을 매 턴으로 확장). 반드시 굴림 "전"에
	# 적용해야 실제로 쓰이는 다이스 구성과 화면 칩(ShapeDieChip, bag.dice[i].size()
	# 기준)이 항상 일치한다(사후 적용 시 "방금 교환된 다이스"가 교환 전 모양으로
	# 그려지는 불일치가 생김). RunState.player_attack_bag/player_defense_bag을 직접
	# 대상으로 삼는다 — atk_bag/def_bag 매개변수가 스택 보너스 1D20 임시 주머니일 수도
	# 있어 그 경우 교환 대상이 아니다(임시 주머니는 이번 턴 끝나면 버려짐).
	if player_legend_juggler_evershuffle_active and not skip_evershuffle:
		DiceBag.swap_random_dice(RunState.player_attack_bag, RunState.player_defense_bag)
	var atk_values: Array = pre_atk_values.duplicate() if not pre_atk_values.is_empty() else atk_bag.roll_detailed()
	var def_values: Array = pre_def_values.duplicate() if not pre_def_values.is_empty() else def_bag.roll_detailed()
	# "steady_guard" 기믹(다크 나이트, [미니 기획 A]-2): 몬스터가 방어턴일 때만(플레이어
	# 공격턴, def_bag == monster_defense_bag) 굴림 결과에 하한선을 적용한다 — 실제 데미지
	# 계산과 화면에 보이는 결과 칩(_show_exchange_dice_chips) 둘 다 보정된 값을 쓴다.
	# G-2(MonsterSkills)로 이 보정은 MonsterSkills.modify_monster_roll()의
	# "몬스터 자신의 굴림 보정" 훅으로 옮겨졌다(skill_ids에 "steady_guard"가 없으면
	# 그대로 입력을 반환하는 no-op). "anger_stack"(고블린)/"pounce(n)"·"bloodlust"
	# (야수형, G-4)은 몬스터 "공격"턴(else)에 같은 자리에서 적용한다 — dmg 계산 "전"에
	# atk_values를 보정해야 pounce/bloodlust의 값 보정이 실제 데미지와 화면 칩에
	# 반영된다(G-4를 추가하기 전까지는 이 자리에 anger_stack 스택 "적립"만 있었고
	# 값 보정이 없어 dmg 계산 이후에 호출해도 결과가 같았지만, pounce/bloodlust는 값을
	# 바꾸므로 반드시 여기(이른 시점)에서 호출해야 한다 — G-7에서 둘을 같은 몬스터가
	# 함께 가질 수 있어 이 함수를 두 번 호출하면 anger_stack이 중복 집계되므로 호출은
	# 이 자리 한 곳뿐이다).
	if is_player_attacking:
		def_values = MonsterSkills.modify_monster_roll(monster_skill_ids, def_values, monster_skill_state, {
			"is_player_attacking": true,
			"bag": def_bag,
			"monster_hp": monster_hp,
			"monster_max_hp": monster_max_hp,
			"armor_amount": monster_skill_params.get("armor", {}).get("amount", 0),
		})
	else:
		atk_values = MonsterSkills.modify_monster_roll(monster_skill_ids, atk_values, monster_skill_state, {
			"is_player_attacking": false,
			"bag": atk_bag,
			"used_bonus_dice": used_anger_dice,
			"anger_threshold": ANGER_STACK_THRESHOLD,
			"monster_hp": monster_hp,
			"monster_max_hp": monster_max_hp,
			"pounce_amount": monster_skill_params.get("pounce", {}).get("amount", 0),
		})
		var anger_event: Dictionary = monster_skill_state.get("last_event", {})
		match anger_event.get("type", ""):
			"anger_reset":
				logs.append("분노가 가라앉았다 (분노 스택 초기화)")
			"anger_gain":
				logs.append("몬스터 분노 스택 +%d (%d/%d)" % [anger_event["amount"], anger_event["stacks"], ANGER_STACK_THRESHOLD])
				if anger_event["activated"]:
					logs.append("몬스터가 분노했다! 다음 공격은 20면체 주사위로 굴린다")
	# G-3(MonsterSkills 부정형 프리미티브: sticky/seal/dull/numb) — 부정형 계열이 플레이어
	# 주사위 결과를 직접 보정하는 첫 자리. steady_guard처럼 롤 직후, 플레이어 자신의 스킬
	# 보정(바로 아래 charm_flip 등)보다 먼저 적용한다. 지금 몬스터 카탈로그(G-5 이전)에는
	# 이 네 스킬을 가진 몬스터가 없어 당장은 no-op — 동작 보존.
	if is_player_attacking:
		atk_values = MonsterSkills.modify_player_roll(monster_skill_ids, atk_values, monster_skill_state, {
			"is_player_attacking": true,
			"bag": atk_bag,
		})
	else:
		def_values = MonsterSkills.modify_player_roll(monster_skill_ids, def_values, monster_skill_state, {
			"is_player_attacking": false,
			"bag": def_bag,
		})
	# "charm_flip" 기믹(매혹사, INBOX.md 2026-09-24 [대형 기획 4]-B): 그 턴에 굴린
	# 자기 다이스들 중 가장 낮은 값을 보인 다이스 1개를 그 다이스의 최댓값으로 바꾼다
	# (공격턴/방어턴 모두 적용, 턴마다 1개만). explosive_stack/guard_stack의 보너스
	# 1D20 턴에는 다이스가 하나뿐이라 이 효과를 얹으면 사실상 "항상 최댓값 확정"이
	# 되어 보너스 턴의 의미가 옅어지므로, steady_guard처럼 사후 보정이되 여기서는
	# 평소 자기 주머니(atk_bag/def_bag이 RunState.player_*_bag일 때)에만 적용한다.
	# "매혹 심화"/"매혹 심화+"(매혹사 전용 고유 스킬, INBOX.md 2026-09-24 [대형 기획
	# 4]-D4): charm_flip이 대상으로 삼는 다이스 개수를 1개->2개->3개로 늘린다("+" >
	# base > 미보유 우선순위, 다른 "+" 스킬들과 같은 패턴 — spare_die_plus 참고).
	if player_dice_gimmick == "charm_flip":
		var charm_flip_count := _charm_amplify_count(RunState.skill_flags)
		if is_player_attacking and atk_bag == RunState.player_attack_bag:
			atk_values = atk_bag.apply_charm_flip(atk_values, charm_flip_count)
		elif not is_player_attacking and def_bag == RunState.player_defense_bag:
			def_values = def_bag.apply_charm_flip(def_values, charm_flip_count)
	# "매혹의 포로"(legend_enchantress_captive, [대형 기획 15] Q-8(c) 3/4, 매혹사
	# 전용 전설) — 자기 다이스를 끌어올리는 charm_flip과 반대로, 몬스터 공격 다이스 중
	# 가장 높았던 값을 그 다이스의 면 최솟값으로 깎는다. 플레이어가 "공격 중"일 때(=
	# 몬스터가 방어 중)는 건드리지 않는다(anger_stack 1D20 임시 주머니도 제외,
	# charm_flip이 RunState.player_*_bag인지 확인하는 것과 같은 관례).
	# R-4(2026-10-27): 원래 공격/방어 양쪽을 동시에 깎아 전설 격리 시뮬에서 델타가
	# 형제 전설(+10.5%p/+13.1%p)보다 뚜렷이 큰 +20.3%p 이상치였다(BALANCE_TUNING_LOG.md
	# "R-4 매혹의 포로 재검토" 참고) — "몬스터 방어도 깎는다" 분기를 제거해 "몬스터
	# 공격만 약화"로 대상 범위를 좁혔다(노브: 대상, 효과 자체/조건/수치는 불변).
	if player_legend_enchantress_captive_active:
		if not is_player_attacking and atk_bag == monster_attack_bag:
			var captive_atk_before := atk_values.duplicate()
			atk_values = atk_bag.apply_charm_debuff(atk_values)
			if atk_values != captive_atk_before:
				logs.append("매혹의 포로: 몬스터 공격 %s -> %s (최고값을 최솟값으로)" % [captive_atk_before, atk_values])
	# "최후의 보루"(legend_guardian_bulwark, [대형 기획 15] Q-8(c) 2/4, 수호자 전용
	# 전설): 플레이어 HP가 절반 이하일 때만 이번 방어 다이스 전부를 각자의 면 최댓값으로
	# 고정한다(평소에는 기믹대로 다이스 1개만 고정) — DiceBag.apply_force_max()가 다이스별
	# 최댓값 계산을 전담, 조건 판정만 여기서.
	if not is_player_attacking and player_legend_guardian_bulwark_active and _is_hp_half_or_below(player_hp, PLAYER_MAX_HP):
		var bulwark_before := def_values.duplicate()
		def_values = def_bag.apply_force_max(def_values)
		if def_values != bulwark_before:
			logs.append("최후의 보루: 방어 다이스 %s -> %s (HP 절반 이하, 전부 최댓값 고정)" % [bulwark_before, def_values])
	# "매혹의 극치"(legend_enchantress_ascend, [대형 기획 15] Q-8(c) 3/4, 매혹사
	# 전용 전설) — charm_flip/매혹 심화의 "고정 개수(1~3개)만" 범위를 넘어, 이번
	# 턴 결과값의 평균보다 낮은 값을 보인 다이스 "전부"를 각자의 면 최댓값으로
	# 바꾼다(상한 없음, 공격/방어 양쪽 매 턴 적용 — 균형형 정체성). DiceBag.
	# apply_charm_ascend() 참고.
	if player_legend_enchantress_ascend_active:
		if is_player_attacking:
			var ascend_atk_before := atk_values.duplicate()
			atk_values = atk_bag.apply_charm_ascend(atk_values)
			if atk_values != ascend_atk_before:
				logs.append("매혹의 극치: 공격 다이스 %s -> %s (평균 이하 전부 최댓값으로)" % [ascend_atk_before, atk_values])
		else:
			var ascend_def_before := def_values.duplicate()
			def_values = def_bag.apply_charm_ascend(def_values)
			if def_values != ascend_def_before:
				logs.append("매혹의 극치: 방어 다이스 %s -> %s (평균 이하 전부 최댓값으로)" % [ascend_def_before, def_values])
	# "광기 심화"(INBOX.md [미니 기획 C]-4): 이번 공격턴이 폭발 스택 보너스 턴(1D20)이고
	# 광기 심화를 보유했다면, 한 번 더 굴려 더 높은 값을 채택한다("두 번 굴려 advantage").
	# "광기 심화+"([미니 기획 D]-4): 추가 리롤을 1번이 아니라 2번 해서 총 굴림 횟수를
	# 2번->3번으로 늘린다(임계치/스택 조건은 그대로, 보너스 턴 굴림 품질만 강화).
	# _apply_bonus_reroll()로 분리해 _apply_spare_die()와 같은 이유(물리 없이 단위
	# 테스트 가능)로 순수 함수화했다.
	if used_explosive_dice and player_frenzy_active:
		var frenzy_extra_rolls := _frenzy_extra_rolls()
		var frenzy_total_rolls := frenzy_extra_rolls + 1
		var frenzy_before: int = atk_values[0]
		atk_values = _apply_bonus_reroll(atk_bag, atk_values, frenzy_extra_rolls)
		if atk_values[0] > frenzy_before:
			logs.append("광기 심화: %d 대신 %d 채택 (1D20 %d번 중 최댓값)" % [frenzy_before, atk_values[0], frenzy_total_rolls])
		else:
			logs.append("광기 심화: %d 유지 (1D20 %d번 중 최댓값)" % [frenzy_before, frenzy_total_rolls])
	# "수호 심화"(수호자 전용 고유 스킬, frenzy_deepen과 완전히 대칭): 이번 방어턴이
	# 수호 스택 보너스 턴(1D20)이고 수호 심화를 보유했다면, 한 번 더 굴려 더 높은 값을
	# 채택한다. "수호 심화+"는 frenzy_deepen_plus와 동일하게 총 굴림 횟수를 3번으로 늘림.
	if used_guard_dice and player_guard_deepen_active:
		var guard_extra_rolls := _guard_extra_rolls()
		var guard_total_rolls := guard_extra_rolls + 1
		var guard_before: int = def_values[0]
		def_values = _apply_bonus_reroll(def_bag, def_values, guard_extra_rolls)
		if def_values[0] > guard_before:
			logs.append("수호 심화: %d 대신 %d 채택 (1D20 %d번 중 최댓값)" % [guard_before, def_values[0], guard_total_rolls])
		else:
			logs.append("수호 심화: %d 유지 (1D20 %d번 중 최댓값)" % [guard_before, guard_total_rolls])
	# "연쇄 폭발+"([미니 기획 D]-4, 폭발병 전용 강화판): base(chain_explosion)는
	# 임계치만 2로 낮췄을 뿐 보너스 턴 굴림 자체는 그대로 1D20 한 번이었는데,
	# "+"는 frenzy_deepen과 같은 방식으로 한 번 더 굴려("advantage") 더 높은 값을
	# 채택한다(_apply_bonus_reroll(), extra_rolls=1, 총 2번 굴림).
	if used_explosive_dice and player_chain_explosion_plus_active:
		var chain_explosion_before: int = atk_values[0]
		atk_values = _apply_bonus_reroll(atk_bag, atk_values, 1)
		if atk_values[0] > chain_explosion_before:
			logs.append("연쇄 폭발+: %d 대신 %d 채택 (1D20 2번 중 최댓값)" % [chain_explosion_before, atk_values[0]])
		else:
			logs.append("연쇄 폭발+: %d 유지 (1D20 2번 중 최댓값)" % chain_explosion_before)
	# "연쇄 방어+"([미니 기획 D]-4, 방패병 전용 강화판): 연쇄 폭발+와 완전히 대칭
	# (공격 대신 방어).
	if used_guard_dice and player_chain_guard_plus_active:
		var chain_guard_before: int = def_values[0]
		def_values = _apply_bonus_reroll(def_bag, def_values, 1)
		if def_values[0] > chain_guard_before:
			logs.append("연쇄 방어+: %d 대신 %d 채택 (1D20 2번 중 최댓값)" % [chain_guard_before, def_values[0]])
		else:
			logs.append("연쇄 방어+: %d 유지 (1D20 2번 중 최댓값)" % chain_guard_before)
	# "광전 돌격"(legend_berserker_ragenuke, [대형 기획 15] Q-8(c) 1/4, 광전사 전용
	# 전설 스킬): 이번 공격턴이 폭발 스택 보너스 턴(1D20)이면, 다른 보너스 턴 강화
	# 스킬(광기 심화/연쇄 폭발+)의 재굴림 결과와 무관하게 결과값을 확정적으로 최댓값
	# (EXPLOSIVE_DICE_SIDES=20)으로 고정한다 — _ragenuke_bonus_value()가 그 어떤 재굴림
	# 결과보다도 크거나 같으므로(20이 1D20의 상한) 위 두 블록 "다음"에 적용해도 항상
	# 최종값을 덮어쓸 수 있다.
	if used_explosive_dice and player_legend_berserker_ragenuke_active:
		var ragenuke_before: int = atk_values[0]
		atk_values[0] = _ragenuke_bonus_value(atk_values[0], EXPLOSIVE_DICE_SIDES, true)
		if atk_values[0] != ragenuke_before:
			logs.append("광전 돌격: %d 대신 %d 확정 (보너스 공격턴 항상 최댓값)" % [ragenuke_before, atk_values[0]])
		else:
			logs.append("광전 돌격: %d 확정 (보너스 공격턴 항상 최댓값)" % atk_values[0])
	# "여분"(INBOX.md [미니 기획 C]-3): 폭발 보너스 턴이 아닌 평소 공격턴마다 여분
	# 다이스를 하나 더 굴려, 이번 공격에서 가장 낮았던 다이스 값보다 높으면 그 자리를
	# 대체한다(advantage를 가장 약한 다이스 한 곳에만 적용) — "이번 런 내내 유지"이므로
	# skill_flags에 남아있는 한 매 공격턴 계속 적용된다.
	# "여분+"([미니 기획 D]-4, 공용 강화): 여분 다이스를 1개가 아니라 2개 굴려 그 중
	# 더 높은 값으로 대체한다. "+" > base > 없음 우선순위 — spare_die_plus가 있으면
	# spare_die 자체는 확인하지 않는다(둘 다 skill_flags에 있어도 상위 효과만 적용).
	if is_player_attacking and not used_explosive_dice:
		var spare_die_count := _spare_die_count()
		if spare_die_count > 0:
			atk_values = _apply_spare_die(atk_bag, atk_values, spare_die_count, logs)
	# "맹공"([미니 기획 E]-4, 시작 스킬): 공격 다이스 개수가 방어 다이스 개수보다 많으면
	# 공격 다이스 결과값 전체 +1. 주머니 구성(개수)만 보는 정적 조건이라 전투 중 바뀌지
	# 않음 — 매 공격턴(폭발 보너스 턴 포함)마다 다시 확인해 적용한다.
	if is_player_attacking and RunState.skill_flags.has("start_aggro"):
		var aggro_bonus := _aggro_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if aggro_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, aggro_bonus)
			logs.append("맹공 효과: 공격 다이스 결과값 +%d (공격 다이스가 더 많음)" % aggro_bonus)
	# "확장"([미니 기획 E]-4, 시작 스킬): 공격+방어 다이스 합계가 8개 이상이면 공격
	# 다이스 결과값 전체 +1(방어턴 쪽은 아래 "철벽" 옆에 대칭으로 적용). 맹공과 달리
	# 개수 "차이"가 아니라 "합계"만 보므로 어느 주머니가 더 큰지는 무관하다.
	if is_player_attacking and RunState.skill_flags.has("start_expand"):
		var expand_bonus := _expand_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if expand_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, expand_bonus)
			logs.append("확장 효과: 공격 다이스 결과값 +%d (공격+방어 합계 8개 이상)" % expand_bonus)
	# "정예"([미니 기획 E]-4, 시작 스킬): 공격+방어 다이스 합계가 7개 이하로 유지되면
	# 공격 다이스 결과값 전체 +1. 확장과 반대 방향 조건(방어턴은 "철벽" 옆에 대칭 적용).
	# 임계값 6->7은 2026-09-29 기획자 결정(주술사 기본 합계 7이 발동 가능하도록 완화).
	if is_player_attacking and RunState.skill_flags.has("start_lean"):
		var lean_bonus := _lean_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if lean_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, lean_bonus)
			logs.append("정예 효과: 공격 다이스 결과값 +%d (공격+방어 합계 7개 이하)" % lean_bonus)
	# "수집가"([미니 기획 E]-4, 시작 스킬): 보유한 눈금 인벤토리가 5개 이상이면
	# 공격 다이스 결과값 전체 +1. 전투 중에는 눈금이 늘지 않으므로(눈금은 이벤트/
	# 상점에서만 증가) 매 공격턴 확인해도 결과는 전투 시작 시점과 동일하지만, 다른
	# 시작 스킬들과 같은 패턴(매 턴 재확인)을 유지해 일관성을 지킨다.
	if is_player_attacking and RunState.skill_flags.has("start_hoard"):
		var hoard_bonus := _hoard_bonus(RunState.pip_inventory.size())
		if hoard_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, hoard_bonus)
			logs.append("수집가 효과: 공격 다이스 결과값 +%d (눈금 인벤토리 5개 이상)" % hoard_bonus)
	# "선제"([대형 기획 5] F-2(c), 광전사 시작 스킬): 이번 전투의 첫 공격턴 한 번만
	# 공격 다이스 결과값 전체 +2 — "심호흡"(방어턴 1회 +1)과 같은 1회성 패턴을
	# 공격턴 쪽에 적용한 것(배율만 +2로 다름, player_vanguard_used로 1회 제한).
	# **독립 조건**(start_hoard 보유 여부와 무관) — 수집가 블록 안에 중첩시켰다가
	# "수집가 없으면 선제도 영원히 발동 안 함" 버그가 될 뻔했던 것을 여기서 바로잡음
	# (2026-09-17 (149) F-1의 동기가 된 "조건문 안에 중첩된 죽은 분기" 버그와 같은
	# 유형 — 반드시 skill_flags.has() 조건마다 톱레벨 if로 분리해야 한다).
	if is_player_attacking and RunState.skill_flags.has("start_vanguard"):
		var vanguard_bonus := _vanguard_bonus(player_vanguard_used)
		if vanguard_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, vanguard_bonus)
			player_vanguard_used = true
			logs.append("선제 효과: 공격 다이스 결과값 +%d (이번 전투 최초 공격 1회)" % vanguard_bonus)
	# "황금손"([대형 기획 5] F-2(c), 견습 모험가 시작 스킬): 보유 골드 30마다 공격
	# 다이스 결과값 +1, 최대 +2(골드 60 이상). 정수 나눗셈으로 "30마다"를 그대로
	# 표현하고 min(2, ...)로 상한을 건다 — 골드가 전투 중에는 바뀌지 않으므로 다른
	# 정적 조건 스킬들과 같은 패턴(매 턴 재확인)을 유지. 보너스 계산을 정적 함수
	# _wealth_bonus()로 분리해 dice_test.gd가 물리 없이 직접 호출해 검증할 수 있게 함.
	if is_player_attacking and RunState.skill_flags.has("start_wealth"):
		var wealth_bonus: int = _wealth_bonus(RunState.gold)
		if wealth_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, wealth_bonus)
			logs.append("황금손 효과: 공격 다이스 결과값 +%d (골드 %d)" % [wealth_bonus, RunState.gold])
	# "과적"([대형 기획 5] F-2(c), 폭발병 시작 스킬): 공격 주머니가 MAX_DICE(6)에
	# 꽉 찬 경우에만 공격 다이스 결과값 전체 +1(방어턴 쪽은 아래 대칭 적용 — 두 쪽
	# 다 꽉 차면 둘 다 적용됨).
	if is_player_attacking and RunState.skill_flags.has("start_overflow"):
		var overflow_bonus := _overflow_bonus(RunState.player_attack_bag.is_full())
		if overflow_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, overflow_bonus)
			logs.append("과적 효과: 공격 다이스 결과값 +%d (공격 주머니가 가득 찼음)" % overflow_bonus)
	# "잡화점"([대형 기획 5] F-2(c), 곡예사 시작 스킬): 공격+방어 다이스를 합쳐
	# 서로 다른 면 개수(D4/D6/D8 등) 종류가 3종 이상이면 공격 다이스 결과값 전체 +1
	# (방어턴 쪽은 아래 대칭 적용). 종류 집계를 정적 함수 _diverse_dice_type_count()로
	# 분리해 dice_test.gd가 직접 검증할 수 있게 함.
	if is_player_attacking and RunState.skill_flags.has("start_diverse"):
		var diverse_count := _diverse_dice_type_count(RunState.player_attack_bag, RunState.player_defense_bag)
		var diverse_bonus := _diverse_bonus(diverse_count)
		if diverse_bonus > 0:
			atk_values = atk_bag.apply_flat_bonus(atk_values, diverse_bonus)
			logs.append("잡화점 효과: 공격 다이스 결과값 +%d (다이스 종류 %d종)" % [diverse_bonus, diverse_count])
	# "심호흡+"([미니 기획 D]-4, 공용 강화): base는 이번 전투 첫 방어턴 한 번만
	# 적용되지만, "+"는 매 방어턴마다 적용된다(상한은 base와 동일하게 다이스별 면
	# 개수). "+" > base 우선순위 — 두 id가 함께 있어도 "+"만 적용하고 player_deep_
	# breath_used는 건드리지 않는다(혹시 나중에 "+"를 잃는 경우를 대비해 base의
	# 1회성 상태를 훼손하지 않음).
	if not is_player_attacking:
		var deep_breath_result := _deep_breath_bonus(RunState.skill_flags, player_deep_breath_used)
		if deep_breath_result["bonus"] > 0:
			def_values = def_bag.apply_flat_bonus(def_values, deep_breath_result["bonus"])
			if deep_breath_result["consume"]:
				player_deep_breath_used = true
				logs.append("심호흡 효과: 방어 다이스 결과값 +%d (이번 전투 최초 1회)" % deep_breath_result["bonus"])
			else:
				logs.append("심호흡+ 효과: 방어 다이스 결과값 +%d (매 방어턴)" % deep_breath_result["bonus"])
	# "철벽"([미니 기획 E]-4, 시작 스킬): 방어 다이스 개수가 공격 다이스 개수보다 많으면
	# 방어 다이스 결과값 전체 +1. 맹공과 완전히 대칭 구조(공격 대신 방어) — 주머니
	# 구성(개수)만 보는 정적 조건이라 매 방어턴(수호 보너스 턴 포함)마다 다시 확인한다.
	if not is_player_attacking and RunState.skill_flags.has("start_wall"):
		var wall_bonus := _wall_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if wall_bonus > 0:
			def_values = def_bag.apply_flat_bonus(def_values, wall_bonus)
			logs.append("철벽 효과: 방어 다이스 결과값 +%d (방어 다이스가 더 많음)" % wall_bonus)
	# "확장"([미니 기획 E]-4, 시작 스킬, 방어턴): 위 공격턴 "확장"과 완전히 대칭 —
	# 공격+방어 다이스 합계가 8개 이상이면 방어 다이스 결과값 전체 +1.
	if not is_player_attacking and RunState.skill_flags.has("start_expand"):
		var expand_bonus_def := _expand_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if expand_bonus_def > 0:
			def_values = def_bag.apply_flat_bonus(def_values, expand_bonus_def)
			logs.append("확장 효과: 방어 다이스 결과값 +%d (공격+방어 합계 8개 이상)" % expand_bonus_def)
	# "정예"([미니 기획 E]-4, 시작 스킬, 방어턴): 위 공격턴 "정예"와 완전히 대칭 —
	# 공격+방어 다이스 합계가 7개 이하로 유지되면 방어 다이스 결과값 전체 +1.
	# 임계값 6->7은 2026-09-29 기획자 결정(주술사 기본 합계 7이 발동 가능하도록 완화).
	if not is_player_attacking and RunState.skill_flags.has("start_lean"):
		var lean_bonus_def := _lean_bonus(RunState.player_attack_bag.dice.size(), RunState.player_defense_bag.dice.size())
		if lean_bonus_def > 0:
			def_values = def_bag.apply_flat_bonus(def_values, lean_bonus_def)
			logs.append("정예 효과: 방어 다이스 결과값 +%d (공격+방어 합계 7개 이하)" % lean_bonus_def)
	# "강철 방비"([미니 기획 E]-4, 시작 스킬): 보유 다이스 중 철제 재질(D12/D20,
	# _material_for_sides() 참고)이 1개 이상이면 방어 다이스 결과값 전체 +1.
	# "보유"는 공격/방어 두 주머니를 모두 확인(어느 쪽에 있든 인정 — 지시문이 "보유
	# 다이스 중"이라고만 했지 주머니를 한정하지 않았음).
	if not is_player_attacking and RunState.skill_flags.has("start_ironclad"):
		var ironclad_bonus := _ironclad_bonus(_has_metal_die(RunState.player_attack_bag, RunState.player_defense_bag))
		if ironclad_bonus > 0:
			def_values = def_bag.apply_flat_bonus(def_values, ironclad_bonus)
			logs.append("강철 방비 효과: 방어 다이스 결과값 +%d (철제 재질 다이스 보유)" % ironclad_bonus)
	# "대비"([대형 기획 5] F-2(c), 수호자 시작 스킬): 이번 전투의 첫 방어턴 한 번만
	# 방어 다이스 결과값 전체 +2 — "선제"와 완전히 대칭(공격 대신 방어). **독립
	# 조건**(start_ironclad 보유 여부와 무관) — 위 "선제"와 같은 이유로 강철 방비
	# 블록 밖 톱레벨로 둔다.
	if not is_player_attacking and RunState.skill_flags.has("start_bulwark"):
		var bulwark_bonus := _bulwark_bonus(player_bulwark_used)
		if bulwark_bonus > 0:
			def_values = def_bag.apply_flat_bonus(def_values, bulwark_bonus)
			player_bulwark_used = true
			logs.append("대비 효과: 방어 다이스 결과값 +%d (이번 전투 최초 방어 1회)" % bulwark_bonus)
	# "오뚝이"([대형 기획 5] F-2(c), 주술사 시작 스킬): 플레이어 HP가 최대 HP의
	# 절반 이하이면 방어 다이스 결과값 전체 +1. player_hp는 이 교환의 데미지 적용
	# 전 값(공격턴에서 몬스터가 때리기 전 HP)이므로 "버틸수록 발동" 조건이 정확히
	# 반영된다.
	if not is_player_attacking and RunState.skill_flags.has("start_second_wind"):
		var second_wind_bonus := _second_wind_bonus(player_hp, PLAYER_MAX_HP)
		if second_wind_bonus > 0:
			def_values = def_bag.apply_flat_bonus(def_values, second_wind_bonus)
			logs.append("오뚝이 효과: 방어 다이스 결과값 +%d (HP 절반 이하)" % second_wind_bonus)
	# "과적"(방어턴, 공격턴 쪽과 대칭): 방어 주머니가 MAX_DICE(6)에 꽉 찬 경우에만
	# 방어 다이스 결과값 전체 +1.
	if not is_player_attacking and RunState.skill_flags.has("start_overflow"):
		var overflow_bonus_def := _overflow_bonus(RunState.player_defense_bag.is_full())
		if overflow_bonus_def > 0:
			def_values = def_bag.apply_flat_bonus(def_values, overflow_bonus_def)
			logs.append("과적 효과: 방어 다이스 결과값 +%d (방어 주머니가 가득 찼음)" % overflow_bonus_def)
	# "잡화점"(방어턴, 공격턴 쪽과 대칭): 공격+방어 다이스를 합쳐 서로 다른 면
	# 개수 종류가 3종 이상이면 방어 다이스 결과값 전체 +1.
	if not is_player_attacking and RunState.skill_flags.has("start_diverse"):
		var diverse_count_def := _diverse_dice_type_count(RunState.player_attack_bag, RunState.player_defense_bag)
		var diverse_bonus_def := _diverse_bonus(diverse_count_def)
		if diverse_bonus_def > 0:
			def_values = def_bag.apply_flat_bonus(def_values, diverse_bonus_def)
			logs.append("잡화점 효과: 방어 다이스 결과값 +%d (다이스 종류 %d종)" % [diverse_bonus_def, diverse_count_def])
	# "만물의 조화"(legend_novice_harmony, [대형 기획 15] Q-8(c) 1/4, 견습 모험가 전용
	# 전설 스킬): 공격/방어 양쪽 모두 매 턴 적용 — 위의 다른 모든 보정이 끝난 "이번
	# 턴 최종 결과값" 중 가장 낮은 값을 가장 높은 값으로 맞춘다(그 다이스 자신의 면
	# 상한 없음). 합계 계산 바로 전에 적용해야 다른 스킬 보정까지 반영된 값을 기준으로
	# "이번 턴 최고값"이 결정된다.
	if player_legend_novice_harmony_active:
		if is_player_attacking:
			var harmony_atk_before := atk_values.duplicate()
			atk_values = _apply_harmonize_lowest(atk_values)
			if atk_values != harmony_atk_before:
				logs.append("만물의 조화: 공격 다이스 %s -> %s (최저값을 최고값으로)" % [harmony_atk_before, atk_values])
		else:
			var harmony_def_before := def_values.duplicate()
			def_values = _apply_harmonize_lowest(def_values)
			if def_values != harmony_def_before:
				logs.append("만물의 조화: 방어 다이스 %s -> %s (최저값을 최고값으로)" % [harmony_def_before, def_values])
	# "운명의 보정"(legend_juggler_fatecorrect, [대형 기획 15] Q-8(c) 4/4, 곡예사 전용
	# 전설): 만물의 조화와 같은 "매 턴(공격/방어 모두) 최종 결과값을 건드리는" 자리에
	# 둔다 — 캐릭터의 이벤트 주사위(RunState.event_die_sides, 곡예사는 1D12)를 전투에도
	# 굴려 이번 턴 가장 낮은 값보다 높으면 대체한다(_apply_fate_die() 참고).
	if player_legend_juggler_fatecorrect_active:
		if is_player_attacking:
			atk_values = _apply_fate_die(atk_bag, atk_values, RunState.event_die_sides, logs)
		else:
			def_values = _apply_fate_die(def_bag, def_values, RunState.event_die_sides, logs)
	var atk_total := 0
	for v in atk_values:
		atk_total += v
	var def_total := 0
	for v in def_values:
		def_total += v
	# "저주의 전이"(legend_shieldbearer_curseseal, [대형 기획 15] Q-8(c) 3/4, 주술사
	# 전용 전설) — 몬스터의 공격 합계를 그 전까지 쌓인 저주 각인 수만큼 영구히
	# 깎는다(이 전투에서 수호 보너스 방어턴이 트리거될 때마다 +1각인, player_
	# shieldbearer_curse_marks 참고). 이번 턴 적립될 각인은 아래 수호 스택 블록에서
	# "이후"에 계산되므로, 여기서는 "이전까지" 쌓인 각인만 반영돼 순서가 자연스럽다.
	if not is_player_attacking and player_legend_shieldbearer_curseseal_active:
		var curseseal_before := atk_total
		atk_total = max(0, atk_total - _curse_seal_reduction(player_shieldbearer_curse_marks))
		if atk_total != curseseal_before:
			logs.append("저주의 전이: 몬스터 공격 합계 %d -> %d (저주 각인 %d개)" % [curseseal_before, atk_total, player_shieldbearer_curse_marks])
	# "완벽한 묘기"(legend_juggler_balance, [대형 기획 15] Q-8(c) 4/4, 곡예사 전용
	# 전설) — 이번 턴에 "쓰는" 주머니(자기 공격 또는 자기 방어)의 합계와 "쓰지 않는
	# 손"(반대 주머니)의 합계를 둘 다 구해, 더 높은 쪽을 이번 턴 실제 합계로 채택한다
	# ("둘 중 더 센 손을 쓴다" — DESIGN.md "굴림 결과 합산 방식 변경" 예시). 반대
	# 주머니를 추가로 굴려야 하므로, 평소 자기 주머니를 쓰는 턴에만 적용한다(스택
	# 보너스 1D20 임시 주머니 제외 — charm_flip/captive가 이미 쓰는 "atk_bag ==
	# RunState.player_attack_bag" 관례와 동일).
	if player_legend_juggler_balance_active:
		if is_player_attacking and atk_bag == RunState.player_attack_bag:
			var balance_alt_values := RunState.player_defense_bag.roll_detailed()
			var balance_alt_total := 0
			for v in balance_alt_values:
				balance_alt_total += v
			var balance_before := atk_total
			atk_total = _juggle_balance_total(atk_total, balance_alt_total)
			if atk_total != balance_before:
				logs.append("완벽한 묘기: 공격 합계 %d 대신 %d 채택 (방어 주머니가 더 셈)" % [balance_before, atk_total])
		elif not is_player_attacking and def_bag == RunState.player_defense_bag:
			var balance_alt_values2 := RunState.player_attack_bag.roll_detailed()
			var balance_alt_total2 := 0
			for v in balance_alt_values2:
				balance_alt_total2 += v
			var balance_before2 := def_total
			def_total = _juggle_balance_total(def_total, balance_alt_total2)
			if def_total != balance_before2:
				logs.append("완벽한 묘기: 방어 합계 %d 대신 %d 채택 (공격 주머니가 더 셈)" % [balance_before2, def_total])
	var dmg := CombatMath.calculate_damage(atk_total, def_total)

	if is_player_attacking:
		monster_hp = max(0, monster_hp - dmg)
		logs.append("플레이어 공격 %d vs 몬스터 방어 %d -> 데미지 %d (몬스터 HP %d)" % [atk_total, def_total, dmg, monster_hp])
		# "함포 일제사격"(cannon_volley, 해적 전용 기믹): 평소 데미지와 별도로 방어 무시
		# 고정 피해를 추가한다. 몬스터 HP 0 이하가 될 수도 있으므로, 이후 counter/revive
		# 판정(및 그 아래 "monster_hp <= 0" 승패 판정)이 이 피해까지 포함된 monster_hp를
		# 보도록 여기(= 승패 판정 "전")에서 적용한다.
		if player_dice_gimmick == "cannon_volley":
			player_attack_turn_count += 1
			var cannon_cycle := _cannon_volley_cycle()
			var cannon_dmg := _cannon_volley_damage(atk_total, player_attack_turn_count, cannon_cycle, player_broadside_plus_active)
			if cannon_dmg > 0:
				# "처형자의 포격"(legend_pirate_execute, [대형 기획 15] Q-8(c) 4/4, 해적
				# 전용 전설) — 몬스터 HP가 절반 이하일 때(이 함포가 적용되기 "전" 기준)
				# 함포 고정 피해를 두 배로 만든다. _execute_cannon_bonus()가 돌려주는
				# 추가분을 cannon_dmg에 더해 한 번에 반영한다.
				var execute_bonus := (
					_execute_cannon_bonus(cannon_dmg, monster_hp, monster_max_hp)
					if player_legend_pirate_execute_active
					else 0
				)
				var total_cannon_dmg := cannon_dmg + execute_bonus
				monster_hp = max(0, monster_hp - total_cannon_dmg)
				if execute_bonus > 0:
					logs.append("처형자의 포격! 함포 일제사격 %d -> %d (몬스터 HP 절반 이하, 몬스터 HP %d)" % [cannon_dmg, total_cannon_dmg, monster_hp])
				else:
					logs.append("함포 일제사격! (고정 %d 피해, 몬스터 HP %d)" % [cannon_dmg, monster_hp])
				# "무한 장전"(legend_pirate_overload, [대형 기획 15] Q-8(c) 4/4, 해적
				# 전용 전설) — 함포가 발동할 때마다 다음 주기를 1턴씩 영구히 줄인다
				# (최소 1턴). _cannon_volley_cycle()이 이 값을 읽으므로, 다음 턴부터
				# 바로 반영된다.
				if player_legend_pirate_overload_active:
					player_pirate_overload_cycle = _overload_next_cycle(player_pirate_overload_cycle)
					logs.append("무한 장전: 다음 함포 주기 %d턴으로 단축" % player_pirate_overload_cycle)
			else:
				var cannon_remaining := cannon_cycle - (player_attack_turn_count % cannon_cycle)
				logs.append("함포 장전 (남은 %d턴)" % cannon_remaining)
		# "유혈광란"(legend_berserker_bloodlust, [대형 기획 15] Q-8(c) 1/4, 광전사 전용
		# 전설 스킬): cannon_volley와 무관하게(캐릭터 기믹이 아니라 스킬 플래그) 공격턴
		# 마다 최댓값을 보인 공격 다이스 1개당 방어 무시 고정 피해를 추가로 준다 —
		# used_explosive_dice(보너스 턴, 다이스가 1개뿐)에도 적용되어 "광전 돌격"으로
		# 항상 최댓값(20)이 된 그 1개 다이스가 여기서도 적중으로 집계된다.
		if player_legend_berserker_bloodlust_active:
			var bloodlust_hits := atk_bag.count_max_rolls(atk_values)
			var bloodlust_dmg := _legend_hits_bonus_damage(bloodlust_hits)
			if bloodlust_dmg > 0:
				monster_hp = max(0, monster_hp - bloodlust_dmg)
				logs.append("유혈광란! (최댓값 %d개 x 고정 %d 피해, 몬스터 HP %d)" % [bloodlust_hits, bloodlust_dmg, monster_hp])
		# "절대 폭발"(legend_explosive_absolute, [대형 기획 15] Q-8(c) 2/4, 폭발병 전용
		# 전설): 폭발 스택 보너스 공격턴(1D20)에서 방어에 막혀 줄어든 피해량을 방어 무시
		# 고정 피해로 그대로 돌려줘, 보너스 턴 피해가 사실상 방어를 완전히 무시하게 만든다.
		if player_legend_explosive_absolute_active:
			var absolute_dmg := _absolute_detonation_bonus_damage(atk_total, dmg, used_explosive_dice)
			if absolute_dmg > 0:
				monster_hp = max(0, monster_hp - absolute_dmg)
				logs.append("절대 폭발! (방어 무시 추가 %d 피해, 몬스터 HP %d)" % [absolute_dmg, monster_hp])
		# "매혹의 응보"(legend_enchantress_retribution, [대형 기획 15] Q-8(c) 3/4,
		# 매혹사 전용 전설) — charm_flip이 그 턴 뒤집은 다이스 개수(매혹 심화 보유
		# 시 1->2->3, _charm_amplify_count() 재사용)만큼 방어 무시 고정 피해를
		# 추가로 준다. _legend_hits_bonus_damage()(유혈광란/불굴의 보복과 같은
		# 공식)를 "뒤집은 개수"에 재사용 — 공격/방어 양쪽 모두 적용되는 균형형
		# 정체성이라 방어턴 쪽은 아래 반격 블록에 대칭으로 둔다.
		if player_legend_enchantress_retribution_active:
			var retribution_hits := _charm_amplify_count(RunState.skill_flags)
			var retribution_dmg := _legend_hits_bonus_damage(retribution_hits)
			if retribution_dmg > 0:
				monster_hp = max(0, monster_hp - retribution_dmg)
				logs.append("매혹의 응보! (매혹 %d개 x 고정 %d 피해, 몬스터 HP %d)" % [retribution_hits, retribution_dmg, monster_hp])
	else:
		player_hp = max(0, player_hp - dmg)
		logs.append("몬스터 공격 %d vs 플레이어 방어 %d -> 데미지 %d (플레이어 HP %d)" % [atk_total, def_total, dmg, player_hp])
		# "결의의 반격"(legend_novice_rally, 견습 모험가 전용 전설)/"불굴의 보복"
		# (legend_berserker_vengeance, 광전사 전용 전설) — 둘 다 "플레이어 방어턴"에서
		# 반격 피해를 몬스터에게 주는 새 메커니즘이라 나란히 둔다. 결의의 반격은 완전
		# 방어(dmg==0)에서 방어 합계 전부를, 불굴의 보복은 매 방어턴 최솟값을 보인
		# 다이스 개수에 비례해 고정 피해를 준다 — 둘 다 전설이라 같은 런에 동시에
		# 보유할 수 없지만(SkillPool.has_legendary()), 분기는 서로 독립적으로 둔다.
		if player_legend_novice_rally_active:
			var rally_dmg := _perfect_block_counter_damage(dmg, def_total)
			if rally_dmg > 0:
				monster_hp = max(0, monster_hp - rally_dmg)
				logs.append("결의의 반격! (완전 방어, 고정 %d 피해, 몬스터 HP %d)" % [rally_dmg, monster_hp])
		if player_legend_berserker_vengeance_active:
			var vengeance_hits := def_bag.count_min_rolls(def_values)
			var vengeance_dmg := _legend_hits_bonus_damage(vengeance_hits)
			if vengeance_dmg > 0:
				monster_hp = max(0, monster_hp - vengeance_dmg)
				logs.append("불굴의 보복! (최솟값 %d개 x 고정 %d 피해, 몬스터 HP %d)" % [vengeance_hits, vengeance_dmg, monster_hp])
		# "반격의 벽"(legend_guardian_overguard, [대형 기획 15] Q-8(c) 2/4, 수호자 전용
		# 전설): 완전 방어(dmg==0)를 요구하지 않는다 — 방어 합계가 몬스터 공격 합계를
		# 초과한 만큼(과잉 방어분)을 그대로 방어 무시 반격 피해로 돌려준다.
		if player_legend_guardian_overguard_active:
			var overguard_dmg := _overguard_counter_damage(atk_total, def_total)
			if overguard_dmg > 0:
				monster_hp = max(0, monster_hp - overguard_dmg)
				logs.append("반격의 벽! (과잉 방어 %d, 몬스터 HP %d)" % [overguard_dmg, monster_hp])
		# "매혹의 응보"(방어턴 대칭) — 공격턴과 같은 공식, 반격 피해로. **독립 조건**
		# (overguard_active와 무관) — 원래 이 블록이 위 overguard if 안에 중첩돼 있어
		# "반격의 벽을 보유하지 않으면 매혹의 응보/저주의 흡수도 영원히 발동 안 함"
		# 버그였다([대형 기획 15] Q-8(c) 4/4에서 발견·수정 — 전설은 한 런에 하나만
		# 보유 가능해 overguard_active와 retribution_active/lifecurse_active가 동시에
		# true일 수 없으므로, 중첩된 채로는 두 블록이 실전에서 전혀 실행되지 않았다.
		# 2026-09-17 (149) F-1의 "조건문 안에 중첩된 죽은 분기" 교훈과 같은 유형).
		if player_legend_enchantress_retribution_active:
			var retribution_def_hits := _charm_amplify_count(RunState.skill_flags)
			var retribution_def_dmg := _legend_hits_bonus_damage(retribution_def_hits)
			if retribution_def_dmg > 0:
				monster_hp = max(0, monster_hp - retribution_def_dmg)
				logs.append("매혹의 응보! (매혹 %d개 x 고정 %d 반격 피해, 몬스터 HP %d)" % [retribution_def_hits, retribution_def_dmg, monster_hp])
		# "저주의 흡수"(legend_shieldbearer_lifecurse, [대형 기획 15] Q-8(c)
		# 3/4, 주술사 전용 전설) — 수호 보너스 방어턴(1D20)에서 방어 합계가
		# 몬스터 공격 합계를 초과한 만큼을 몬스터에게 돌려주는 대신 플레이어
		# 체력으로 흡수한다(최대 HP 상한). **독립 조건**(위와 같은 이유로 overguard
		# if 밖으로 분리).
		if player_legend_shieldbearer_lifecurse_active:
			var lifecurse_heal := _curse_absorb_heal(atk_total, def_total, used_guard_dice)
			if lifecurse_heal > 0:
				var lifecurse_before_hp := player_hp
				player_hp = min(PLAYER_MAX_HP, player_hp + lifecurse_heal)
				logs.append("저주의 흡수! (수호 보너스 방어턴, 체력 +%d, 플레이어 HP %d)" % [player_hp - lifecurse_before_hp, player_hp])
		# "전면 포격"(legend_pirate_fullbroadside, [대형 기획 15] Q-8(c) 4/4, 해적 전용
		# 전설) — cannon_volley(함포 일제사격)는 평소 공격턴에만 발동하는데, 이 전설은
		# 같은 주기를 방어턴에도 적용해 방어 합계 기준 고정 피해를 추가로 준다("주기형
		# 쿨타임 특화"를 턴 종류 전체로 확장). player_pirate_defense_turn_count는
		# player_attack_turn_count와 완전히 대칭인 전용 카운터(_reset_player_battle_
		# state()에서 0으로 초기화) — 공격턴 카운터를 그대로 쓰면 두 카운터가 뒤섞여
		# 주기가 틀어진다.
		if player_legend_pirate_fullbroadside_active:
			player_pirate_defense_turn_count += 1
			var fullbroadside_cycle := _cannon_volley_cycle()
			var fullbroadside_dmg := _cannon_volley_damage(def_total, player_pirate_defense_turn_count, fullbroadside_cycle, player_broadside_plus_active)
			if fullbroadside_dmg > 0:
				monster_hp = max(0, monster_hp - fullbroadside_dmg)
				logs.append("전면 포격! (방어 함포, 고정 %d 피해, 몬스터 HP %d)" % [fullbroadside_dmg, monster_hp])

	# "counter(n)" 기믹(인간형, G-3): 플레이어 공격이 몬스터 방어에 완전히 막혀(dmg==0)
	# 데미지가 0이면 플레이어가 n 반사 피해를 입는다. "revive" 기믹(언데드형, G-4):
	# 이 교환으로 몬스터 HP가 0 이하가 됐으면 전투당 1회 최대 HP의 일부로 부활한다 —
	# 반드시 아래 "if monster_hp <= 0:" 승패 판정 "전"에 적용해야 실제로 부활이 된다.
	# 지금 몬스터 카탈로그(G-5 이전)에는 "counter"/"revive"를 쓰는 몬스터가 없어 둘 다
	# 항상 no-op — 동작 보존.
	var reflect_damage := 0
	var revive_to := 0
	if is_player_attacking:
		var counter_result: Dictionary = MonsterSkills.on_damage(monster_skill_ids, monster_skill_state, {
			"is_player_attacking": true,
			"dmg": dmg,
			"counter_amount": monster_skill_params.get("counter", {}).get("amount", 0),
			"monster_hp": monster_hp,
			"monster_max_hp": monster_max_hp,
			"revive_percent": monster_skill_params.get("revive", {}).get("percent", 0.3),
		})
		reflect_damage = counter_result.get("reflect_damage", 0)
		if reflect_damage > 0:
			player_hp = max(0, player_hp - reflect_damage)
			logs.append("반격! 공격이 완전히 막혀 플레이어가 %d의 피해를 입었다 (플레이어 HP %d)" % [reflect_damage, player_hp])
		revive_to = counter_result.get("revive_to", 0)
		if revive_to > 0:
			monster_hp = revive_to
			logs.append("몬스터가 부활했다! (몬스터 HP %d)" % monster_hp)
	else:
		# "drain" 기믹(언데드형, G-4): 몬스터가 이번 공격으로 플레이어에게 입힌 피해의
		# 절반(내림)만큼 몬스터가 HP를 회복한다(최대 HP 초과 불가). 지금 몬스터
		# 카탈로그(G-5 이전)에는 "drain"을 쓰는 몬스터가 없어 heal_amount는 항상 0.
		var drain_result: Dictionary = MonsterSkills.on_damage(monster_skill_ids, monster_skill_state, {
			"is_player_attacking": false,
			"dmg": dmg,
		})
		var heal_amount: int = drain_result.get("heal_amount", 0)
		if heal_amount > 0:
			monster_hp = min(monster_max_hp, monster_hp + heal_amount)
			logs.append("흡수! 몬스터가 %d만큼 체력을 회복했다 (몬스터 HP %d)" % [heal_amount, monster_hp])

	if is_player_attacking and (player_dice_gimmick == "explosive_stack" or player_frenzy_active or player_versatile_active or player_legend_berserker_ragenuke_active):
		var explosive_threshold := _player_explosive_threshold()
		var explosive_max_hits: int = 0 if used_explosive_dice else RunState.player_attack_bag.count_max_rolls(atk_values)
		# "연쇄 폭발의 고리"(legend_explosive_chainblast, [대형 기획 15] Q-8(c) 2/4, 폭발병
		# 전용 전설): 보너스 공격턴을 소모해도 스택을 0으로 리셋하지 않고 임계치만큼만
		# 차감하는 _update_explosive_chain_progress()를 대신 쓴다.
		var explosive_result: Dictionary = (
			_update_explosive_chain_progress(player_explosive_stacks, used_explosive_dice, explosive_max_hits, explosive_threshold)
			if player_legend_explosive_chainblast_active
			else _update_stack_progress(player_explosive_stacks, used_explosive_dice, explosive_max_hits, explosive_threshold)
		)
		player_explosive_stacks = explosive_result["stacks"]
		player_explosive_pending = explosive_result["pending"]
		if explosive_result.get("carried", 0) > 0:
			logs.append("연쇄 폭발의 고리: 폭발 후 %d스택 유지 (%d/%d)" % [explosive_result["carried"], player_explosive_stacks, explosive_threshold])
		elif explosive_result["reset"]:
			logs.append("광기가 가라앉았다 (스택 초기화)" if player_frenzy_active else "폭발이 진정됐다 (폭발 스택 초기화)")
		elif explosive_result["gained"] > 0:
			var stack_label := "광기" if player_frenzy_active else "폭발"
			logs.append("%s 스택 +%d (%d/%d)" % [stack_label, explosive_result["gained"], player_explosive_stacks, explosive_threshold])
			if explosive_result["activated"]:
				logs.append("광기가 정점에 달했다! 다음 공격은 1D20을 두 번 굴려 더 높은 값을 채택한다" if player_frenzy_active else "폭발 직전! 다음 공격은 20면체 주사위로 터진다")

	if not is_player_attacking and (player_dice_gimmick == "guard_stack" or player_guard_deepen_active or player_versatile_active):
		var guard_threshold := _player_guard_threshold()
		var guard_max_hits: int = 0 if used_guard_dice else RunState.player_defense_bag.count_max_rolls(def_values)
		var guard_result := _update_stack_progress(player_guard_stacks, used_guard_dice, guard_max_hits, guard_threshold)
		player_guard_stacks = guard_result["stacks"]
		player_guard_pending = guard_result["pending"]
		if guard_result["reset"]:
			logs.append("수호가 가라앉았다 (수호 스택 초기화)" if player_guard_deepen_active else "수호 태세가 풀렸다 (수호 스택 초기화)")
		elif guard_result["gained"] > 0:
			var guard_stack_label := "수호 심화" if player_guard_deepen_active else "수호"
			logs.append("%s 스택 +%d (%d/%d)" % [guard_stack_label, guard_result["gained"], player_guard_stacks, guard_threshold])
			if guard_result["activated"]:
				logs.append("수호 심화가 정점에 달했다! 다음 방어는 1D20을 두 번 굴려 더 높은 값을 채택한다" if player_guard_deepen_active else "수호 태세 완성! 다음 방어는 20면체 주사위로 굳건해진다")

	# "저주의 전이"/"저주의 종결"(주술사 전용 전설 2종) 공용 적립 — 수호 보너스
	# 방어턴(1D20)이 실제로 발동한 턴에 저주 각인을 1개 쌓고(전이), "각성" 플래그를
	# 켠다(종결, 켜진 뒤로는 _select_exchange_bags()가 항상 보너스 방어턴을 강제).
	# guard_stack 기믹 여부와 무관한 **독립 조건**(used_guard_dice만 확인)으로
	# 둔다 — 위 guard_stack 적립 블록 안에 중첩시키면 "기믹이 꺼지면 전설도 죽는"
	# 버그가 될 수 있다는 기존 교훈(2026-09-17 (149) 참고)을 그대로 따른 것.
	if not is_player_attacking and used_guard_dice:
		if player_legend_shieldbearer_curseseal_active:
			player_shieldbearer_curse_marks += 1
			logs.append("저주의 전이: 저주 각인 +1 (%d개, 몬스터 공격 -%d 영구)" % [player_shieldbearer_curse_marks, _curse_seal_reduction(player_shieldbearer_curse_marks)])
		if player_legend_shieldbearer_curseend_active and not player_shieldbearer_curse_awakened:
			player_shieldbearer_curse_awakened = true
			logs.append("저주의 종결: 저주가 완성됐다! 이제 모든 방어가 저주받은 주사위(1D20)로 화답한다")

	var boss_phase2_activated := _maybe_activate_boss_phase2(logs)

	if monster_hp <= 0:
		battle_over = true
		player_won = true
		# [대형 기획 8] H-1(2026-10-08) 원칙②: 테스트 전투는 진행도(업적/골드/눈금)를
		# 절대 건드리지 않는다 — 승패 판정(battle_over/player_won)과 로그 문구만 그대로
		# 두고, 그 아래 전부(업적 unlock + 골드/눈금 보상)를 스킵한다.
		if RunState.test_battle:
			logs.append("[테스트 전투] 업적/골드/눈금 보상 없음 (진행도 불변)")
		else:
			# INBOX.md [대형 기획 3] 업적 #6 "D20 다이스를 보유한 채로 전투 승리". D20
			# 다이스는 faces 배열 크기가 20인 다이스로 판별한다(표준 다이스는
			# add_die(sides)로 만들어져 faces.size() == sides가 항상 성립 —
			# force_fixed_value() 등으로 면 값이 바뀌어도 면 "개수" 자체는 그대로임).
			if _bag_has_d20(RunState.player_attack_bag) or _bag_has_d20(RunState.player_defense_bag):
				AchievementManager.unlock("win_with_d20")
			if _is_flawless_win(player_hp):
				AchievementManager.unlock("flawless_win")
			if _is_comeback_win(player_hp):
				AchievementManager.unlock("comeback_win")
			if _is_overkill_win(dmg, monster_max_hp):
				AchievementManager.unlock("overkill_win")
			var gold_gain := GOLD_REWARD_BASE + RunState.rooms_cleared * GOLD_REWARD_PER_ROOM
			# G-7(2026-10-07, INBOX.md [대형 기획 6]): "정예"는 "보상이 일반 전투보다 커야
			# 함: ... + 골드 x2" — 다른 보상 수치(PIP_REWARD 등)는 원문이 언급하지 않아
			# 그대로 두고 골드만 배로 준다.
			if monster_is_elite:
				gold_gain *= 2
			RunState.gold += gold_gain
			logs.append("골드 획득: +%d (보유 %d)" % [gold_gain, RunState.gold])
			if RunState.gold >= 100:
				AchievementManager.unlock("gold_100")
			var pip_max := PIP_REWARD_MAX_BASE + RunState.rooms_cleared * PIP_REWARD_MAX_PER_ROOM
			var pip_gain := randi_range(PIP_REWARD_MIN, pip_max)
			RunState.pip_inventory.append(pip_gain)
			logs.append("눈금 획득: [%d] (커스터마이징에서 다이스 면과 교환 가능)" % pip_gain)
	elif player_hp <= 0:
		battle_over = true
		player_won = false
		if RunState.test_battle:
			logs.append("[테스트 전투] 패배 — 업적 없음 (진행도 불변)")
		else:
			_unlock_defeat_achievement()

	return {
		"logs": logs,
		"atk_values": atk_values,
		"def_values": def_values,
		"dmg": dmg,
		"reflect_damage": reflect_damage,
		"revive_to": revive_to,
		"boss_phase2_activated": boss_phase2_activated,
	}


## _do_exchange()가 _resolve_exchange()로 데미지/상태를 전부 확정한 뒤 호출 — 이번
## 교환으로 전투가 끝났는지에 따른 화면 전환(라벨 갱신, 승리/패배 문구·포트레이트,
## 커스터마이징 토글 노출, 다음 교환까지의 pause, 덱 패널 닫기, 다음 버튼/보상 UI)만
## 담당한다. battle_over/player_won은 _resolve_exchange()가 이미 결정해 인스턴스
## 상태에 반영해둔 값을 그대로 읽는다 — 여기서는 UI만 입힌다.
func _maybe_finish_battle(_dmg: int) -> void:
	_update_labels()

	if battle_over:
		if player_won:
			turn_label.text = "승리! (몬스터 처치)"
			player_portrait.set_expression("happy")
			monster_portrait.set_expression("sad")
		else:
			turn_label.text = "패배... (플레이어 사망)"
			player_portrait.set_expression("angry" if randi() % 2 == 0 else "sad")
			monster_portrait.set_expression("happy")
		# [대형 기획 15] Q-1(18) — "전투 후 보상 선택을 하고 나면 주사위 값(결과 칩 줄)이
		# 버튼과 겹친다": 마지막 교환의 결과 칩 줄(EXCHANGE_CHIP_Y=526)이 보상 프레임
		# (REWARD_FRAME_TOP~BOTTOM=184~560)/패배 화면 버튼과 같은 y대에 있는데, 전투가
		# 끝나면 더 이상 새 교환이 없어 그 칩들이 화면에 그대로 남아 있었다 — 승패/
		# 테스트 전투 전부 공통으로 battle_over가 true가 되는 이 시점에 지운다.
		_clear_exchange_dice_chips()

	# INBOX.md 피드백(2026-09-03) "커스터마이징은 전투 중에는 불가능해야 한다" — 전투가
	# 끝난 뒤에만 상단 토글 버튼을 보여준다 (battle_over가 막 true가 된 시점에 맞춰 동기화).
	customize_toggle_button.visible = battle_over

	await get_tree().create_timer(_exchange_pause_time()).timeout

	if battle_over:
		# INBOX.md 피드백(2026-09-09) "결과 화면이 나왔을 때, 덱 보기 토글이 열려있다면
		# 닫힌다" — 결과 화면(보상/패배)이 덱 패널과 겹쳐 보이지 않도록 강제로 닫는다.
		if deck_panel.visible:
			deck_panel.visible = false
			deck_toggle_button.text = "덱 보기"
		if RunState.test_battle:
			# [대형 기획 8] H-1(2026-10-08): 보상 카드/"다음"/"처음부터 다시" 대신
			# "다시 하기"(같은 설정 재전투)/"설정으로 돌아가기" 두 버튼만 제공 — 승패
			# 문구는 위에서 이미 입혔으므로 그대로 두고 던전 맵으로는 가지 않는다.
			test_retry_button.show()
			test_back_button.show()
			_rebuild_shortcuts()
		elif player_won:
			next_button.text = "다음"
			_show_reward_ui()
		else:
			next_button.text = "처음부터 다시"
			next_button.show()
			_rebuild_shortcuts()


## 씬에 있는 모든 다이스가 정지했다고 판단될 때까지 기다린다.
## 다이스마다 독립적인 "연속 정지 프레임" 카운터를 두고, 한 번 SETTLE_MIN_FRAMES에
## 도달한 다이스는 이후 다시 검사하지 않는다 (위 클래스 주석 참고).
func _wait_for_dice_to_settle(max_wait: float = SETTLE_MAX_WAIT) -> void:
	var quiet_frames: Dictionary = {}
	for child in dice_root.get_children():
		if child is RigidBody3D:
			quiet_frames[child] = 0

	var elapsed := 0.0
	while true:
		await get_tree().physics_frame
		# QA 하네스가 캡처 직후 get_tree().quit()을 호출하면 이 await가 재개되는
		# 시점에는 이미 dice_root와 그 자식들이 해제된 상태일 수 있다 (셧다운 중
		# 프리즈된 인스턴스를 타입 있는 for 루프 변수에 대입하면
		# "Trying to assign invalid previously freed instance" 에러가 남).
		if not is_instance_valid(dice_root):
			return
		elapsed += get_physics_process_delta_time()

		var all_settled := true
		for die in quiet_frames.keys():
			if not is_instance_valid(die):
				continue
			if quiet_frames[die] >= SETTLE_MIN_FRAMES:
				continue
			var is_quiet: bool = die.linear_velocity.length() <= SETTLE_LIN_THRESHOLD \
				and die.angular_velocity.length() <= SETTLE_ANG_THRESHOLD
			quiet_frames[die] = quiet_frames[die] + 1 if is_quiet else 0
			if quiet_frames[die] < SETTLE_MIN_FRAMES:
				all_settled = false

		if all_settled:
			return
		if elapsed >= max_wait:
			return


## visual_qa.gd(GAME_QA_SETTLE=1)가 스크린샷을 찍기 전에 폴링하는 훅 (DESIGN.md
## "다이스 정지 감지 후 스크린샷을 찍는 정확한 타이밍/방식" 항목 반영). 위
## `_wait_for_dice_to_settle()`과 같은 임계값을 재사용해, "지금 이 순간 다이스가
## 눈에 띄게 구르고 있는가"만 독립적으로 판단한다 (게임 로직의 정지 대기 상태와는
## 무관 — dice_root가 비어 있으면(스폰 전/후) 트리비얼하게 정지로 간주).
func _qa_is_settled() -> bool:
	if not is_instance_valid(dice_root):
		return true
	for child in dice_root.get_children():
		if child is RigidBody3D:
			if child.linear_velocity.length() > SETTLE_LIN_THRESHOLD \
				or child.angular_velocity.length() > SETTLE_ANG_THRESHOLD:
				return false
	return true


## bag의 다이스별 실제 면 개수(faces.size())에 맞춰 다이스 모양(D4/D6/D8/...)을
## 스폰한다 (Die.sides는 add_child()로 트리에 들어가 _ready()가 도는 시점에 이미
## 메시를 만드므로, 반드시 add_child() 이전에 설정해야 함).
func _spawn_dice(bag: DiceBag, base_x: float, color: Color = Color(1, 1, 1, 0)) -> void:
	var count := bag.count
	var total_rows := int(ceil(float(count) / DICE_SPAWN_PER_ROW))
	for i in count:
		var die := DieScene.instantiate()
		die.sides = bag.dice[i].size()
		die.color_override = color
		var material := _material_for_sides(die.sides)
		if material != null:
			die.material = material
		dice_root.add_child(die)
		var row := i / DICE_SPAWN_PER_ROW
		var row_start := row * DICE_SPAWN_PER_ROW
		var cols_in_row: int = min(DICE_SPAWN_PER_ROW, count - row_start)
		var col := i - row_start
		var x: float = base_x + (col - (cols_in_row - 1) / 2.0) * DICE_SPAWN_COL_SPACING
		var z := (row - (total_rows - 1) / 2.0) * DICE_SPAWN_ROW_SPACING + randf_range(-0.15, 0.15)
		var y := 1.4 + i * 0.35
		die.transform = Transform3D(Basis(), Vector3(x, y, z))
		die.linear_velocity = Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		die.angular_velocity = Vector3(randf_range(2.0, 5.0), randf_range(2.0, 5.0), randf_range(2.0, 5.0))


func _clear_dice() -> void:
	for child in dice_root.get_children():
		child.queue_free()


## 이번 교환의 공격/방어 다이스 결과를 "공격"/"방어" 라벨 + 칩을 이어 붙인 한 줄로
## 화면 중앙(EXCHANGE_ROW_CENTER_X)에 정렬해 보여준다(M-3, 위 EXCHANGE_* 상수 주석
## 참고 — 예전엔 두 그룹이 화면 양 끝에 따로 떨어져 있었다).
func _show_exchange_dice_chips(atk_bag: DiceBag, atk_values: Array, def_bag: DiceBag, def_values: Array, atk_tint: Color, def_tint: Color) -> void:
	_clear_exchange_dice_chips()
	var atk_width := _dice_row_width(atk_bag.dice.size())
	var def_width := _dice_row_width(def_bag.dice.size())
	var total_width := EXCHANGE_LABEL_WIDTH + atk_width + EXCHANGE_GROUP_GAP + EXCHANGE_LABEL_WIDTH + def_width
	var x := EXCHANGE_ROW_CENTER_X - total_width / 2.0
	x = _add_exchange_group_label("공격", x, ATTACK_LABEL_COLOR)
	x = _layout_dice_chip_row(atk_bag, atk_values, x, atk_tint)
	x += EXCHANGE_GROUP_GAP
	x = _add_exchange_group_label("방어", x, DEFENSE_LABEL_COLOR)
	_layout_dice_chip_row(def_bag, def_values, x, def_tint)


func _dice_row_width(count: int) -> float:
	if count <= 0:
		return 0.0
	return count * (EXCHANGE_CHIP_SIZE + EXCHANGE_CHIP_GAP) - EXCHANGE_CHIP_GAP


## "공격"/"방어" 라벨을 x 위치에 그리고, 다음 칩이 시작할 x(라벨 폭만큼 이동한 값)를
## 돌려준다. label_color는 ATTACK_LABEL_COLOR/DEFENSE_LABEL_COLOR 중 하나(몬스터 색과
## 무관한 고정값 — 위 상수 주석 참고).
func _add_exchange_group_label(text: String, x: float, label_color: Color) -> float:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", label_color)
	label.custom_minimum_size = Vector2(EXCHANGE_LABEL_WIDTH - 6.0, EXCHANGE_CHIP_SIZE)
	label.size = Vector2(EXCHANGE_LABEL_WIDTH - 6.0, EXCHANGE_CHIP_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(x, EXCHANGE_CHIP_Y)
	add_child(label)
	_exchange_chip_nodes.append(label)
	return x + EXCHANGE_LABEL_WIDTH


## x_start부터 칩을 왼쪽에서 오른쪽으로 나열하고, 마지막 칩의 오른쪽 끝(다음 그룹이
## 이어붙일 x) — _dice_row_width()가 "칩 사이 간격만 포함하고 꼬리 간격은 없는" bbox로
## 계산하므로, 돌려주는 값도 마지막 칩 뒤에 남는 EXCHANGE_CHIP_GAP을 빼서 맞춘다(안
## 그러면 중앙 정렬 계산이 그룹마다 간격 하나씩 밀림).
func _layout_dice_chip_row(bag: DiceBag, values: Array, x_start: float, tint: Color) -> float:
	var border := tint if tint.a > 0 else Color(0.15, 0.12, 0.08)
	var x := x_start
	for i in bag.dice.size():
		var sides: int = bag.dice[i].size()
		var chip := ShapeDieChip.new()
		chip.custom_minimum_size = Vector2(EXCHANGE_CHIP_SIZE, EXCHANGE_CHIP_SIZE)
		chip.size = Vector2(EXCHANGE_CHIP_SIZE, EXCHANGE_CHIP_SIZE)
		chip.shape_sides = ShapeDieChip.shape_sides_for_dice_sides(sides)
		chip.border_color = border
		chip.value = values[i]
		chip.position = Vector2(x, EXCHANGE_CHIP_Y)
		add_child(chip)
		_exchange_chip_nodes.append(chip)
		x += EXCHANGE_CHIP_SIZE + EXCHANGE_CHIP_GAP
	return x - EXCHANGE_CHIP_GAP if bag.dice.size() > 0 else x_start


func _clear_exchange_dice_chips() -> void:
	for node in _exchange_chip_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_exchange_chip_nodes.clear()


func _update_labels() -> void:
	# [대형 기획 13] M-2: 이름/몬스터 이름은 이제 HUD 패널의 별도 라벨(monster_name_label)이
	# 보여주므로, 이 라벨은 HP 바 위에 겹쳐지는 숫자 전용("20 / 20")으로 짧아졌다.
	player_hp_label.text = "%d / %d" % [player_hp, PLAYER_MAX_HP]
	monster_hp_label.text = "%d / %d" % [monster_hp, monster_max_hp]
	_update_hp_bar(player_hp_bar_fill, player_hp_bar_full_width, player_hp, PLAYER_MAX_HP)
	_update_hp_bar(monster_hp_bar_fill, monster_hp_bar_full_width, monster_hp, monster_max_hp)
	_update_status_panel()


## fill(스킨이 있으면 NinePatchRect, 없으면 ColorRect — UIKit.make_hp_bar() 참고)의
## 너비를 hp/max_hp 비율만큼 줄이고(왼쪽 기준 고정, 오른쪽부터 닳는 형태), 남은
## 비율에 따라 초록->주황->빨강으로 색을 바꾼다. [대형 기획 13] M-5a(2026-10-15):
## ColorRect는 .color, NinePatchRect(이미지 스킨의 흰~회색 그라데이션 채움)는
## .modulate로 칠해야 해서 타입으로 분기한다.
func _update_hp_bar(fill: Control, full_width: float, hp: int, max_hp: int) -> void:
	var ratio: float = clamp(float(hp) / max_hp, 0.0, 1.0) if max_hp > 0 else 0.0
	fill.size.x = full_width * ratio
	var color: Color
	if ratio > 0.5:
		color = HP_BAR_COLOR_HIGH
	elif ratio > 0.25:
		color = HP_BAR_COLOR_MID
	else:
		color = HP_BAR_COLOR_LOW
	if fill is ColorRect:
		(fill as ColorRect).color = color
	else:
		fill.modulate = color


## [대형 기획 13] M-2(2026-10-14) — INBOX M-2 "아래쪽 절반의 빈 공간... 스킬 상태 요약을
## 구역 패널로" 반영. "전투 기록" 패널(_setup_log_panel()) 맨 위 한 줄에 지금 활성화된
## 스택/주기 상태를 요약한다. 플레이어 기믹/스킬별로 관련 있는 항목만 보여주고(캐릭터
## 하나가 여러 파이프라인을 동시에 갖는 일은 없음 — frenzy_deepen/guard_deepen/
## chain_explosion/chain_guard/versatile_surge 전부 explosive_stack 또는 guard_stack
## 파이프라인 "중 하나"를 여는 스킬일 뿐 둘 다 동시에 열지 않음), 해당 없으면 "활성
## 효과 없음"으로 명시해 빈 줄처럼 보이지 않게 한다. _update_labels()가 매 교환 후
## 호출하므로 턴마다 자동 갱신된다.
func _update_status_panel() -> void:
	if player_status_label == null:
		return
	var parts: Array[String] = []
	if player_dice_gimmick == "explosive_stack" or player_frenzy_active or player_versatile_active or player_legend_berserker_ragenuke_active:
		parts.append("공격 스택 %d/%d" % [player_explosive_stacks, _player_explosive_threshold()])
	if player_dice_gimmick == "guard_stack" or player_guard_deepen_active or player_versatile_active:
		parts.append("방어 스택 %d/%d" % [player_guard_stacks, _player_guard_threshold()])
	if player_dice_gimmick == "cannon_volley":
		var cycle := _cannon_volley_cycle()
		var into_cycle: int = player_attack_turn_count % cycle
		parts.append("함포 %d/%d턴" % [into_cycle, cycle])
	if player_deep_breath_used:
		parts.append("심호흡 사용됨")
	if player_vanguard_used:
		parts.append("선제 사용됨")
	if player_bulwark_used:
		parts.append("대비 사용됨")
	player_status_label.text = "상태: " + (" · ".join(parts) if not parts.is_empty() else "활성 효과 없음")


## "여분"/"여분+" 스킬(INBOX.md [미니 기획 C]-3, [미니 기획 D]-4) 전용 헬퍼 — bag의
## 첫 번째 다이스와 같은 면 개수의 여분 다이스를 count개 굴려 그 중 최댓값을 구하고,
## values 중 가장 낮은 값보다 높으면 그 자리를 대체한 새 배열을 반환한다(원본 배열은
## 건드리지 않음, DiceBag.apply_steady_guard()와 같은 "새 배열 반환" 관례). base
## "여분"은 count=1(굴림 1회, advantage 없음), "여분+"는 count=2(두 번 굴려 최댓값
## 채택)로 호출한다 — 굴리는 다이스 개수만 다르고 나머지 로직은 완전히 공유. bag이
## 비어있으면(이론상 발생하지 않지만 방어적으로) D4를 기본값으로 쓴다.
## logs: 전달되면(옵션) 대체가 실제로 일어났을 때 그 배열에 로그 한 줄을 적재한다 —
## 예전에는 이 함수가 _append_log()를 직접 호출해 log_label(UI 노드)을 건드렸는데,
## _apply_bonus_reroll()과 달리 "로그 출력은 호출부 책임"이라는 공용 관례를 안 지켜
## code/qa/balance_sim.gd처럼 인스턴스를 .new()만 해서(트리에 안 넣어 log_label이
## null인 상태로) 호출하면 크래시하는 숨은 결함이었다([대형 기획 5] F-4b가 발견).
func _apply_spare_die(bag: DiceBag, values: Array, count: int = 1, logs: Array = []) -> Array:
	if values.is_empty():
		return values
	var spare_sides := 4
	if bag.dice.size() > 0:
		spare_sides = bag.dice[0].size()
	var spare_bag := DiceBag.new(spare_sides, 1)
	var spare_value: int = spare_bag.roll_detailed()[0]
	for i in count - 1:
		var reroll: int = spare_bag.roll_detailed()[0]
		if reroll > spare_value:
			spare_value = reroll
	var adjusted: Array = values.duplicate()
	var min_index := 0
	for i in adjusted.size():
		if adjusted[i] < adjusted[min_index]:
			min_index = i
	if spare_value > adjusted[min_index]:
		logs.append("여분 다이스 결과 %d로 최저 공격 다이스 값 %d 대체" % [spare_value, adjusted[min_index]])
		adjusted[min_index] = spare_value
	return adjusted


## "광기 심화"/"수호 심화"(및 각각의 "+" 강화판) 공용 헬퍼: bag에서 extra_rolls번
## 추가로 굴려, values[0]과 그 중 최댓값을 비교해 더 높으면 그 자리를 대체한다("두
## 번(또는 세 번) 굴려 advantage"). _apply_spare_die()와 같은 이유로 순수 함수로
## 분리해 물리 시뮬레이션 없이 단위 테스트가 가능하게 한다. 로그 출력은 호출부
## (_do_exchange) 책임 — 이 함수는 값만 계산한다.
func _apply_bonus_reroll(bag: DiceBag, values: Array, extra_rolls: int) -> Array:
	var result: Array = values.duplicate()
	var best: int = result[0]
	for _i in range(extra_rolls):
		var reroll: Array = bag.roll_detailed()
		if reroll[0] > best:
			best = reroll[0]
	result[0] = best
	return result


## 재굴림형 스택 기믹(광기/수호 심화, 연쇄 폭발/방어) 공용 적립 로직 — "이번 턴에
## 보너스 다이스(1D20 등)를 소모했으면 스택 리셋, 아니면 max_hits만큼 쌓고 임계치에
## 도달하면 pending을 켠다"를 순수 함수로 뽑아냈다(F-3 3번째 조각 — 전에는 이 로직이
## _do_exchange() 안에 인라인돼 있어 "스택 적립→보너스 턴 전환" 자체는 _player_
## explosive_threshold() 같은 임계치 값만 검증 가능했고, 실제 적립/리셋 전환은 물리
## 시뮬레이션 없이 단위 테스트할 수 없었다). 반환 Dictionary의 "gained"는 이번 턴에
## 실제로 쌓인 스택 수(로그 문구 분기용), "activated"는 이번 턴에 "새로" 임계치를
## 넘어 pending이 켜졌는지를 구분한다. 로그 출력은 호출부(_do_exchange) 책임.
func _update_stack_progress(current_stacks: int, used_bonus_dice: bool, max_hits: int, threshold: int) -> Dictionary:
	if used_bonus_dice:
		return {"stacks": 0, "pending": false, "reset": true, "gained": 0, "activated": false}
	if max_hits <= 0:
		return {"stacks": current_stacks, "pending": false, "reset": false, "gained": 0, "activated": false}
	var new_stacks: int = current_stacks + max_hits
	var activated: bool = new_stacks >= threshold
	return {"stacks": new_stacks, "pending": activated, "reset": false, "gained": max_hits, "activated": activated}


## "연쇄 폭발의 고리"(legend_explosive_chainblast, [대형 기획 15] Q-8(c) 2/4, 폭발병 전용
## 전설) 전용 — _update_stack_progress()와 같은 입출력 형태(Dictionary 키 동일 + "carried"
## 추가)지만, 보너스 공격턴을 소모해도 스택을 0으로 리셋하지 않고 임계치만큼만 차감해
## 초과분을 이어간다("폭발이 폭발을 부른다" — 짧은 간격으로 보너스 턴이 연속 발동할 수
## 있음). "carried"에 이어진 스택 수를 담아 호출부가 전용 로그를 찍게 한다(0이면 일반
## 적립/정지 분기와 동일하게 처리).
func _update_explosive_chain_progress(current_stacks: int, used_bonus_dice: bool, max_hits: int, threshold: int) -> Dictionary:
	if used_bonus_dice:
		var carried: int = max(0, current_stacks - threshold)
		return {"stacks": carried, "pending": carried >= threshold, "reset": false, "gained": 0, "activated": carried >= threshold, "carried": carried}
	if max_hits <= 0:
		return {"stacks": current_stacks, "pending": false, "reset": false, "gained": 0, "activated": false, "carried": 0}
	var new_stacks: int = current_stacks + max_hits
	var activated: bool = new_stacks >= threshold
	return {"stacks": new_stacks, "pending": activated, "reset": false, "gained": max_hits, "activated": activated, "carried": 0}


func _append_log(line: String) -> void:
	_log_lines.append(line)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.pop_front()
	log_label.text = "\n".join(_log_lines)
	_scroll_log_to_bottom()


## AchievementManager 업적 "win_with_d20" 판정용. bag 안에 면 20개짜리 다이스가
## 하나라도 있으면 true.
func _bag_has_d20(bag: DiceBag) -> bool:
	for faces in bag.dice:
		if faces.size() == 20:
			return true
	return false


## AchievementManager 업적 3종(무결점 승리/기사회생/오버킬) 판정용 순수 함수 —
## _bag_has_d20과 같은 패턴으로 _do_exchange()의 승리 분기에서 호출한다.
## 체력이 이 값 이하로 떨어진 채로 이긴 경우 "기사회생"으로 친다 (PLAYER_MAX_HP=20의 10%).
const COMEBACK_HP_THRESHOLD := 2


## 승리 시점의 플레이어 HP가 최대 HP 그대로면(이번 전투에서 한 번도 안 맞았으면) true.
func _is_flawless_win(hp_at_win: int) -> bool:
	return hp_at_win >= PLAYER_MAX_HP


## 승리 시점의 플레이어 HP가 COMEBACK_HP_THRESHOLD 이하로 떨어져 있었으면 true.
func _is_comeback_win(hp_at_win: int) -> bool:
	return hp_at_win <= COMEBACK_HP_THRESHOLD


## 몬스터를 처치한 한 방의 데미지가 몬스터 최대 체력 이상이면(풀피 상태였어도 한 방에
## 죽였을 만큼 큰 데미지) true.
func _is_overkill_win(final_hit_dmg: int, target_max_hp: int) -> bool:
	return final_hit_dmg >= target_max_hp


## event.gd의 _on_pick_pressed/_apply_pick(이터레이션 46)와 같은 이유로 이중 실행
## 가드가 필요하다: change_scene_to_file()은 그 프레임 안에서 즉시 씬을 바꾸지 않으므로,
## NextButton을 더블클릭하면 같은 프레임에 이 핸들러가 두 번 불려 rooms_cleared가 2
## 증가(방 스킵)하거나 reset_run()이 중복 호출될 수 있었다. 상태 변경(_apply_room_advance)과
## 씬 전환(_on_next_button_pressed)을 분리한 이유도 동일 — 회귀 테스트가 change_scene_to_file
## 없이 가드만 검증할 수 있게 하기 위함.
func _on_next_button_pressed() -> void:
	if not _apply_room_advance():
		return
	get_tree().change_scene_to_file("res://code/scenes/dungeon_map.tscn")


## 반환값 = 이번 호출이 실제로 적용됐는지 (이미 적용됐으면 false, 아무 것도 안 함).
## [대형 기획 2] 조각 (b): 이번에 이긴 방이 보스 방(monster_is_boss)이었고 아직 마지막
## 라운드가 아니면(RunState.is_last_round()) RunState.advance_round()를 불러 라운드를
## 넘긴다 — advance_round()가 rooms_cleared를 0으로 되돌려주므로, 뒤이어
## dungeon_map.tscn으로 전환되는 순간 곧바로 "새 라운드의 1번째 방"으로 보인다(별도의
## "다음 라운드로" 확인 화면 없이 승리 -> 재진입이 한 번에 이어짐). 마지막 라운드의
## 보스를 잡았을 때는 advance_round()가 스스로 아무 일도 안 하므로(가드) rooms_cleared가
## TOTAL_ROOMS에 그대로 남아 dungeon_map의 기존 "던전 클리어!"(최종 클리어) 분기로 이어짐.
func _apply_room_advance() -> bool:
	if _room_advanced:
		return false
	_room_advanced = true
	# [대형 기획 8] H-1(2026-10-08) 원칙②: 테스트 전투는 rooms_cleared/round_index
	# 진행도, 라운드 클리어 업적, reset_run()(패배 시 런 초기화) 전부를 건드리지 않는다
	# — 가드는 그대로 소비하되(이중 실행 방지는 테스트 전투에도 똑같이 필요) 그 아래
	# 상태 변경은 스킵한다.
	if RunState.test_battle:
		return true
	if player_won:
		RunState.rooms_cleared += 1
		if monster_is_boss:
			# advance_round()가 round_index를 바꾸기 전에, "방금 어느 라운드를 끝냈는지"를
			# 정확히 알 수 있는 유일한 시점 — dungeon_map.gd에서 RunState.is_run_complete()
			# 기준으로 판정하면 advance_round()가 매 라운드 즉시 rooms_cleared를 0으로
			# 되돌려버려 "최종 라운드까지 전부 클리어"할 때만 참이 되므로 여기서 처리한다.
			_unlock_round_clear_achievements(RunState.round_index)
			if not RunState.is_last_round():
				RunState.advance_round()
	else:
		RunState.reset_run()
	return true


## [대형 기획 8] H-1(2026-10-08) — "다시 하기"(같은 설정으로 재전투). RunState.test_*
## 필드를 전혀 건드리지 않고 씬만 다시 로드한다 — _ready()가 다시 돌면서 같은
## test_monster_id/test_difficulty로 몬스터를 새로 구성하고, player_hp/monster_hp도
## _reset_player_battle_state()/_apply_monster_config()로 매번 새로 초기화된다(플레이어
## 다이스 주머니 자체는 커스터마이징 등으로 바뀌었다면 그대로 유지됨 — "같은 설정"의
## 의미는 "주머니 구성"이 아니라 "test_monster_id/test_difficulty"임).
func _on_test_retry_button_pressed() -> void:
	if _room_advanced:
		return
	_room_advanced = true
	get_tree().reload_current_scene()


## [대형 기획 8] H-1(2026-10-08) — "설정으로 돌아가기". test_battle_setup.tscn은
## [대형 기획 8] H-2가 만들 예정이라 이 이터레이션에는 아직 없다 — 존재하면 그곳으로,
## 없으면(이번 이터레이션처럼 중간 단계) character_select.tscn으로 안전하게 폴백해
## 깨진 경로로 크래시하지 않게 한다.
func _on_test_back_button_pressed() -> void:
	if _room_advanced:
		return
	_room_advanced = true
	var target := "res://code/scenes/test_battle_setup.tscn"
	if not ResourceLoader.exists(target):
		target = "res://code/scenes/character_select.tscn"
	get_tree().change_scene_to_file(target)


## 보스를 잡아 cleared_round(라운드 번호)를 막 끝낸 순간 불린다. 큐 13("[대형 기획 1]
## 5종 캐릭터 + [대형 기획 2] 라운드/보스 구조가 둘 다 갖춰져 트리거 지점이 생겼다")를
## 반영 — 라운드 1/2 클리어와, 마지막 라운드(TOTAL_ROUNDS) 클리어 시 "최종 승리" +
## 지금 플레이 중인 캐릭터 전용 "~로 첫 클리어" 업적을 함께 해금한다.
func _unlock_round_clear_achievements(cleared_round: int) -> void:
	if cleared_round == 1:
		AchievementManager.unlock("round1_clear")
		# [대형 기획 5] F-2(a), INBOX.md 2026-10-06: 시작 스킬 슬롯 1의 해금 조건이
		# "최종 클리어"에서 "해당 캐릭터로 라운드 1 클리어"로 앞당겨져 같은 시점에 함께 연다.
		AchievementManager.unlock(_character_round1_achievement_id(RunState.character_id))
	elif cleared_round == 2:
		AchievementManager.unlock("round2_clear")
	elif cleared_round == RunState.TOTAL_ROUNDS:
		AchievementManager.unlock("game_clear")
		AchievementManager.unlock(_character_clear_achievement_id(RunState.character_id))


## 패배(HP 0) 시점에 "패배도 경험이다" 업적을 해금한다. _unlock_round_clear_achievements()와
## 같은 이유로 별도 함수로 분리 — 물리 다이스 정지 대기가 포함된 코루틴 안에서 직접
## 호출되는 unlock()은 dice_test.gd가 코루틴 없이 곧바로 호출해 검증할 수 없으므로,
## 조건 판단이 끝난 직후의 부수효과만 함수로 떼어내 테스트 가능하게 만든다.
func _unlock_defeat_achievement() -> void:
	AchievementManager.unlock("first_defeat")


## character_id(예: "berserker") -> achievement_manager.gd DEFINITIONS의 "clear_<id>" 키.
## 새 캐릭터를 추가할 때 이 함수는 그대로 두고 DEFINITIONS에 "clear_<새id>" 항목만
## 추가하면 된다(character_profiles.gd의 id 값과 이름이 그대로 맞아떨어지는 구조).
func _character_clear_achievement_id(char_id: String) -> String:
	return "clear_%s" % char_id


## character_id -> achievement_manager.gd DEFINITIONS의 "r1_<id>" 키([대형 기획 5] F-2(a)
## 신설, _character_clear_achievement_id()와 같은 패턴). 새 캐릭터를 추가할 때 이 함수는
## 그대로 두고 DEFINITIONS에 "r1_<새id>" 항목만 추가하면 된다.
func _character_round1_achievement_id(char_id: String) -> String:
	return "r1_%s" % char_id


## 승리 시 다이스 개조 아이템 2개를 제시하고, 어느 주머니(공격/방어)에 적용할지
## 고르게 한다. 다이스 뷰포트가 차지하던 영역(140,REWARD_FRAME_TOP)-(1140,
## REWARD_FRAME_BOTTOM) 위에 반투명 배경과 함께 그려서 전투가 끝난 뒤 화면을
## 재활용한다. NextButton은 아이템을 고르거나 건너뛰기 전까지는 숨겨서 보상을 먼저
## 보게 한다. 버튼은 [대형 기획 13] M-3로 UIKit.style_secondary_button을 써서 다른
## 화면과 같은 보조 행동 스타일(테두리+퍼스널 컬러)을 입는다(기존엔 민짜 기본 Button).
func _show_reward_ui() -> void:
	if _reward_items.is_empty():
		# G-7(2026-10-07): "정예" 승리는 EliteRewardPool(A급 이상 중심 가중치)에서 뽑는다 —
		# 일반 전투는 기존 DiceItemPool.random_choices()(C/B급 위주) 그대로 동작 보존.
		if monster_is_elite:
			_reward_items = EliteRewardPool.random_choices(2)
		else:
			_reward_items = DiceItemPool.random_choices(2, RunState.player_attack_bag, RunState.player_defense_bag)

	var cid := RunState.character_id
	_clear_reward_ui()
	next_button.hide()
	_add_reward_frame("승리 보상 — 다이스 아이템을 고르고 적용할 주머니를 선택하세요")

	# INBOX.md 피드백(2026-09-09) "덱보기 토글 또는 결과 선택지의 위치를 조정해서 ...
	# 겹치지 않도록 한다" — 덱 패널(DeckPanel, x=980~1240)이 결과 화면 도중 다시
	# 열리더라도 겹치지 않도록, 보상 카드 영역을 x=980 앞(140~960)에서 끝나게 좁힌다.
	var card_width := _reward_card_width()
	var card_height := REWARD_CARD_HEIGHT
	var card_y := REWARD_FRAME_TOP + REWARD_CARD_TOP_OFFSET
	var card_x := _reward_card_xs()
	# [대형 기획 17] 감독 검수 ①(2026-10-28) — 정예 보상 카드처럼 내용(SkillDiagram/
	# 레어리티 배지 등)이 붙어 nominal REWARD_CARD_HEIGHT보다 실제로 더 길어지면, 카드
	# 배경 크기는 고정인데 내용만 넘쳐 아래 "건너뛰기"/"커스터마이징" 버튼과 겹쳐 보이는
	# 회귀가 있었다(qa_out/s_check_combat_test.png). 버튼 행은 일단 nominal 높이 아래에
	# 두고, 카드 실제 높이가 확정되는 다음 프레임에 _layout_reward_action_row()가 옮긴다.
	var action_row_y := card_y + card_height
	for i in _reward_items.size():
		var item: Dictionary = _reward_items[i]
		var built := ItemCardStyle.build_card(item)
		var card: PanelContainer = built["card"]
		card.position = Vector2(card_x[i], card_y)
		card.size = Vector2(card_width, card_height)
		# [대형 기획 17] ④ — 내용이 짧은 카드("다이스 승급" 등)는 카드 고정 높이 안에서
		# 빈 칸 늘리개(spacer)가 설명과 버튼 사이를 크게 벌렸다. 보상 카드에서는 늘리개를
		# 꺼 버튼을 내용 바로 아래에 붙이고, 카드 높이는 _layout_reward_action_row()가
		# 두 카드 중 긴 내용에 맞춘다(테두리 끝선은 두 카드가 같게).
		_compact_reward_card(built["vbox"])
		add_child(card)
		_reward_ui.append(card)

		var button_row: VBoxContainer = built["button_row"]

		if item.get("kind", "") == "upgrade_die":
			var upgrade_btn := Button.new()
			upgrade_btn.text = "다이스 획득 (인벤토리)"
			upgrade_btn.custom_minimum_size = Vector2(0, 32)
			upgrade_btn.pressed.connect(_on_reward_upgrade_chosen.bind(item))
			UIKit.style_secondary_button(upgrade_btn, cid)
			button_row.add_child(upgrade_btn)
			_reward_action_buttons.append(upgrade_btn)
			continue

		var atk_preview := ItemCardStyle.build_effect_preview(item, RunState.player_attack_bag)
		if atk_preview:
			button_row.add_child(atk_preview)
		var atk_applicable := DiceItemPool.is_applicable(item, RunState.player_attack_bag)
		var atk_btn := Button.new()
		atk_btn.text = "공격 주머니에 적용" if atk_applicable else DiceItemPool.unavailable_reason(item)
		atk_btn.disabled = not atk_applicable
		atk_btn.custom_minimum_size = Vector2(0, 32)
		atk_btn.pressed.connect(_on_reward_chosen.bind(item, "attack"))
		UIKit.style_secondary_button(atk_btn, cid)
		button_row.add_child(atk_btn)
		_reward_action_buttons.append(atk_btn)

		var def_preview := ItemCardStyle.build_effect_preview(item, RunState.player_defense_bag)
		if def_preview:
			button_row.add_child(def_preview)
		var def_applicable := DiceItemPool.is_applicable(item, RunState.player_defense_bag)
		var def_btn := Button.new()
		def_btn.text = "방어 주머니에 적용" if def_applicable else DiceItemPool.unavailable_reason(item)
		def_btn.disabled = not def_applicable
		def_btn.custom_minimum_size = Vector2(0, 32)
		def_btn.pressed.connect(_on_reward_chosen.bind(item, "defense"))
		UIKit.style_secondary_button(def_btn, cid)
		button_row.add_child(def_btn)
		_reward_action_buttons.append(def_btn)

	var custom_btn := Button.new()
	custom_btn.text = "커스터마이징: 눈금 교환"
	custom_btn.position = Vector2(card_x[0], action_row_y + 10)
	custom_btn.size = Vector2(card_width, REWARD_ACTION_HEIGHT)
	custom_btn.pressed.connect(_open_customize_from_reward)
	UIKit.style_secondary_button(custom_btn, cid)
	add_child(custom_btn)
	_reward_ui.append(custom_btn)
	_reward_action_buttons.append(custom_btn)

	var skip_btn := Button.new()
	skip_btn.text = "건너뛰기"
	skip_btn.position = Vector2(card_x[1], action_row_y + 10)
	skip_btn.size = Vector2(card_width, REWARD_ACTION_HEIGHT)
	skip_btn.pressed.connect(_on_reward_skipped)
	UIKit.style_secondary_button(skip_btn, cid)
	add_child(skip_btn)
	_reward_ui.append(skip_btn)
	_reward_action_buttons.append(skip_btn)

	# [대형 기획 17] ⑥ — "커스터마이징"이 상단 토글과 보상 창 아래 두 곳에 중복으로
	# 보였다. 보상 창이 떠 있는 동안은 창 안의 버튼 하나만 두고 상단 토글을 숨긴다
	# (_clear_reward_ui()가 보상 창을 닫을 때 다시 battle_over 기준으로 되돌린다).
	customize_toggle_button.visible = false
	_layout_reward_action_row(custom_btn, skip_btn)
	_rebuild_shortcuts()


func _reward_card_width() -> float:
	var inner := REWARD_FRAME_RIGHT - REWARD_FRAME_LEFT - REWARD_INNER_PAD * 2.0
	return (inner - REWARD_CARD_GAP) / 2.0


func _reward_card_xs() -> Array:
	var left := REWARD_FRAME_LEFT + REWARD_INNER_PAD
	return [left, left + _reward_card_width() + REWARD_CARD_GAP]


## 보상 카드 vbox 안의 세로 늘리개(ItemCardStyle.build_card()의 spacer)를 꺼서 버튼 줄이
## 내용 바로 아래에 붙게 한다. 상점·이벤트 카드는 그대로(이 함수는 보상 화면 전용).
func _compact_reward_card(vbox: VBoxContainer) -> void:
	for child in vbox.get_children():
		if child.get_class() == "Control" and (child as Control).size_flags_vertical == Control.SIZE_EXPAND_FILL:
			(child as Control).size_flags_vertical = Control.SIZE_FILL


## [대형 기획 17] 감독 검수 ①(2026-10-28) — 보상 카드(PanelContainer)는 내용(효과
## 미리보기·적용 버튼)이 붙으면 nominal REWARD_CARD_HEIGHT보다 길어지는데, 그 실제
## 높이는 컨테이너가 다음 프레임에 정렬해야 확정된다(autowrap 글자는 폭이 잡히기 전엔
## 최소 높이를 크게 보고해, 빌드 직후에 재면 버튼이 화면 밖으로 밀려났다). 한 프레임
## 기다린 뒤 실제 카드 바닥 아래 10px에 "커스터마이징"/"건너뛰기" 줄을 두되, 보상
## 프레임 안쪽(REWARD_FRAME_BOTTOM - 버튼 높이 - 4px)을 넘지 않게 막는다.
func _layout_reward_action_row(custom_btn: Button, skip_btn: Button) -> void:
	await get_tree().process_frame
	if not is_instance_valid(custom_btn) or not is_instance_valid(skip_btn):
		return
	_apply_reward_action_layout(custom_btn, skip_btn)


## _layout_reward_action_row()의 동기 본체 — dice_test가 프레임 대기 없이 직접 부른다.
func _apply_reward_action_layout(custom_btn: Button, skip_btn: Button) -> void:
	var card_y := REWARD_FRAME_TOP + REWARD_CARD_TOP_OFFSET
	# 버튼 줄과 아래 여백까지 프레임(REWARD_FRAME_BOTTOM) 안에 들어가는 카드 최대 높이.
	var max_h := REWARD_FRAME_BOTTOM - REWARD_ACTION_BOTTOM_PAD - REWARD_ACTION_HEIGHT - 10.0 - card_y
	var cards: Array[PanelContainer] = []
	var content_h := 0.0
	for node in _reward_ui:
		if node is PanelContainer and is_instance_valid(node):
			var card := node as PanelContainer
			cards.append(card)
			content_h = max(content_h, card.get_combined_minimum_size().y)
	var card_h: float = min(max(content_h, 120.0), max_h)
	var bottom := card_y + card_h
	for card in cards:
		card.size = Vector2(card.size.x, card_h)
		bottom = max(bottom, card.position.y + card.size.y)
	var row_y: float = bottom + 10.0
	custom_btn.position.y = row_y
	skip_btn.position.y = row_y
	# 프레임 배경을 버튼 줄 아래 여백까지로 줄여 빈 띠가 남지 않게 한다.
	if is_instance_valid(_reward_frame_bg):
		_reward_frame_bg.size.y = row_y + REWARD_ACTION_HEIGHT + REWARD_ACTION_BOTTOM_PAD - REWARD_FRAME_TOP


## 공통 배경+제목 프레임을 그린다 (보상 화면의 3단계 — 아이템 선택 / 다이스 선택 /
## 면 선택 — 모두 이 위에 그려서 화면을 재활용한다). D8~D12처럼 면이 많은 다이스는
## 얼굴 그리드가 두 줄이 될 수 있어 height를 늘려 부를 수 있게 함(기본
## REWARD_FRAME_BOTTOM - REWARD_FRAME_TOP). [대형 기획 13] M-3로 민짜 검정
## ColorRect 대신 캐릭터 테두리+그림자가 있는 Panel로 바꿔 다른 구역 패널들과 통일하고,
## 제목 아래 얇은 구분선을 둬 "제목/본문"을 시각적으로 나눈다(INBOX M-3 감독 추가 비평
## "패널이 전부 얇은 테두리 사각형 + 어두운 단색이라 질감이 없다" 반영 — 본격적인
## 질감/장식은 M-5 아트 스킨으로 미루고, 코드로 가능한 그림자/구분선만 먼저 적용).
func _add_reward_frame(title_text: String, height: float = REWARD_FRAME_BOTTOM - REWARD_FRAME_TOP) -> void:
	# INBOX.md 피드백(2026-09-09) — 폭을 980(DeckPanel 왼쪽 끝)보다 좁게 잡아 덱 패널이
	# 결과 화면 중에 다시 열려도 겹치지 않게 한다 (위 card_x 주석 참고).
	var cid := RunState.character_id
	var palette := CharacterTheme.ui_palette(cid)
	var bg := Panel.new()
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.05, 0.05, 0.07, 0.93)
	bg_style.border_color = palette["primary"]
	bg_style.set_border_width_all(2)
	bg_style.set_corner_radius_all(UIKit.SECTION_CORNER)
	bg_style.shadow_size = 8
	bg_style.shadow_color = Color(0, 0, 0, 0.4)
	bg.add_theme_stylebox_override("panel", bg_style)
	bg.position = Vector2(REWARD_FRAME_LEFT, REWARD_FRAME_TOP)
	bg.size = Vector2(REWARD_FRAME_RIGHT - REWARD_FRAME_LEFT, height)
	add_child(bg)
	_reward_ui.append(bg)
	_reward_frame_bg = bg

	var title := Label.new()
	title.text = title_text
	title.position = Vector2(REWARD_FRAME_LEFT + 30.0, REWARD_FRAME_TOP + 20.0)
	title.size = Vector2(REWARD_FRAME_RIGHT - REWARD_FRAME_LEFT - 60.0, 30)
	CharacterTheme.apply_label(title, cid, true)
	add_child(title)
	_reward_ui.append(title)

	var divider := ColorRect.new()
	divider.color = Color(palette["primary"].r, palette["primary"].g, palette["primary"].b, 0.35)
	divider.position = Vector2(REWARD_FRAME_LEFT + 30.0, REWARD_FRAME_TOP + 50.0)
	divider.size = Vector2(REWARD_FRAME_RIGHT - REWARD_FRAME_LEFT - 60.0, 1)
	add_child(divider)
	_reward_ui.append(divider)


func _clear_reward_ui() -> void:
	var had_reward_ui := not _reward_ui.is_empty()
	for node in _reward_ui:
		node.queue_free()
	_reward_ui.clear()
	_reward_action_buttons.clear()
	_reward_frame_bg = null
	# ⑥ — 보상 창이 닫히면 상단 커스터마이징 토글을 다시 전투 종료 기준으로 되돌린다.
	if had_reward_ui and is_instance_valid(customize_toggle_button):
		customize_toggle_button.visible = battle_over and player_won


## shop.gd/event.gd(이터레이션 45)와 같은 이유의 이중 실행 가드. _clear_reward_ui()가
## queue_free()로 카드/버튼을 지우는데 이는 그 프레임 끝까지 실제로는 트리에 남아있어
## 클릭 가능한 상태다 — 가드 없이는 버튼을 빠르게 두 번 누르면(더블클릭 등) 같은
## 아이템이 두 번 적용되거나(dict가 bind()로 같은 item/target을 물고 있음) 골드/눈금
## 보상과 달리 재검증 수단(예: shop의 "골드 부족")이 없어 조용히 중복 적용될 수 있었다.
## _apply_room_advance()/_apply_pick()과 같은 패턴으로 상태 변경(_apply_reward_choice)과
## UI 갱신(_on_reward_chosen)을 분리해, @onready 노드 없이도(script.new()) 가드만
## 회귀 테스트로 검증할 수 있게 한다. "선택"과 "건너뛰기"는 이 보상 단계의 한 번뿐인
## 결정을 같은 플래그로 공유한다.
func _apply_reward_choice(item: Dictionary, target: String) -> bool:
	if _reward_resolved:
		return false
	_reward_resolved = true
	var bag: DiceBag = RunState.player_attack_bag if target == "attack" else RunState.player_defense_bag
	DiceItemPool.apply(item, bag)
	return true


func _apply_reward_skip() -> bool:
	if _reward_resolved:
		return false
	_reward_resolved = true
	return true


## upgrade_die 아이템(공격/방어 어느 주머니에도 즉시 속하지 않고 RunState.die_inventory에
## 바로 쌓임) 전용 — _apply_reward_choice와 같은 이중 실행 가드(_reward_resolved)를 공유한다.
func _apply_reward_upgrade(item: Dictionary) -> bool:
	if _reward_resolved:
		return false
	_reward_resolved = true
	DiceItemPool.apply_upgrade_gain(item)
	return true


func _on_reward_chosen(item: Dictionary, target: String) -> void:
	if not _apply_reward_choice(item, target):
		return
	_append_log("아이템 획득: %s (%s 주머니)" % [item["name"], "공격" if target == "attack" else "방어"])
	_clear_reward_ui()
	next_button.show()
	_rebuild_shortcuts()


func _on_reward_upgrade_chosen(item: Dictionary) -> void:
	if not _apply_reward_upgrade(item):
		return
	_append_log("아이템 획득: %s (인벤토리)" % item["name"])
	_clear_reward_ui()
	next_button.show()
	_rebuild_shortcuts()


func _on_reward_skipped() -> void:
	if not _apply_reward_skip():
		return
	_clear_reward_ui()
	next_button.show()
	_rebuild_shortcuts()


## 승리 보상 화면에서 "커스터마이징" 버튼을 누르면 다른 화면들과 동일한 공용
## CustomizePanel 오버레이를 그대로 연다 (더 이상 이 화면만의 별도 다이스/면/값 선택
## 체인을 두지 않음). 보상 아이템 버튼들은 미리 치워두고, 패널이 닫히면(closed 시그널)
## _on_customize_panel_closed()가 next_button을 다시 보여줘 보상 흐름을 마무리한다.
func _open_customize_from_reward() -> void:
	_clear_reward_ui()
	_rebuild_shortcuts()
	customize_panel.open()


## customize_panel.closed 시그널 핸들러. 전투 중(승패 전) 상단 토글 버튼으로 열고
## 닫을 때도 이 시그널이 발생하지만, 그때는 battle_over가 false이므로 아무 일도
## 일어나지 않는다 — 승리 보상 화면에서 연 경우에만 next_button을 다시 보여준다.
func _on_customize_panel_closed() -> void:
	if battle_over and player_won:
		next_button.show()
		_rebuild_shortcuts()


## QA 전용 — grab_focus() + pressed emit으로 "방향키 이동 후 스페이스 확정"(K-1)을
## 흉내내, shop.gd/dungeon_map.gd 등에서 쓴 것과 같은 검증(포커스+확정 -> 버튼 클릭과
## 동일한 결과)을 combat_test에도 적용한다. "다음" 버튼은 눌리면 change_scene_to_file()로
## dungeon_map 씬으로 전환하는 버튼이라(2026-09-15 (105)에서 발견한 크래시 패턴과 동일
## 계열), 패배 상태를 강제로 만들어 이 버튼이 크래시 없이 실제 씬 전환까지 이어지는지
## 확인하는 용도.
func _debug_press_shortcut_next() -> void:
	battle_over = true
	player_won = false
	next_button.text = "처음부터 다시"
	next_button.show()
	_rebuild_shortcuts()
	next_button.grab_focus()
	next_button.pressed.emit()


## QA 전용 — 승리 보상 화면(카드 버튼들)에서 포커스+확정으로 "건너뛰기" 버튼을 실제로
## 누르면 카드가 정리되고 next_button이 다시 나타나는지 확인한다.
func _debug_press_shortcut_skip() -> void:
	battle_over = true
	player_won = true
	_show_reward_ui()
	# "건너뛰기" 버튼은 항상 _reward_action_buttons의 마지막 자리(카드 버튼들 ->
	# 커스터마이징 -> 건너뛰기 순).
	var skip_button: Button = _reward_action_buttons[_reward_action_buttons.size() - 1]
	skip_button.grab_focus()
	skip_button.pressed.emit()


## qa/visual_qa.gd의 GAME_QA_CALL로 호출하기 위한 QA 전용 훅 (dungeon_map.gd의
## _debug_open_customize와 같은 목적 — 전투 중 언제든 열 수 있는 CustomizePanel
## 오버레이가 실제로 열리는지 확인).
func _debug_open_customize() -> void:
	customize_panel.open()


## QA 전용 — INBOX.md 피드백(2026-09-03) "커스터마이징은 전투 중에는 불가능해야 한다"
## 검증용. 이전(2026-09-03 (10)) 조사 당시에는 이 훅이 "버튼이 실수로 안 열리는 게
## 아닌지" 확인하는 용도였지만, 이번에 사용자가 요구사항을 뒤집어 이제는 반대로
## "battle_over=false일 때 정말로 안 열리는지"를 확인하는 용도로 쓴다. GAME_QA_CALL은
## 메서드를 직접 호출할 뿐 실제 마우스 클릭을 흉내내지 않으므로, visible만으로는
## "숨겨서 못 누르게 함"과 "핸들러 자체가 막음"을 구별 못 한다 — 그래서 emit_signal로
## pressed를 강제로 발생시켜서, 핸들러의 battle_over 체크가 실제로 막는지까지 확인한다.
func _debug_verify_customize_button_during_battle() -> void:
	print("[customize_btn_check] visible=%s disabled=%s mouse_filter=%s battle_over=%s" % [
		customize_toggle_button.visible, customize_toggle_button.disabled,
		customize_toggle_button.mouse_filter, battle_over,
	])
	customize_toggle_button.emit_signal("pressed")
	print("[customize_btn_check] panel_visible_after_press=%s" % customize_panel.visible)


## QA 전용 — 실제 플레이로 승리해 얻은 진짜 눈금 보상으로 커스터마이징 화면을 열어
## 보이는지 확인하기 위함 (frame을 충분히 늦게 잡아 승리 보상 화면이 이미 떠 있는
## 상태에서 호출됨을 전제로 함).
func _debug_open_reward_customize() -> void:
	_open_customize_from_reward()


## QA 전용 — 승리 보상 화면에서 커스터마이징을 열고 닫았을 때 next_button이 다시
## 나타나는지(보상 흐름 복귀)는 스크린샷 한 장으로 보이지 않는 시점 차이라 콘솔로 검증.
func _debug_verify_reward_customize_flow() -> void:
	battle_over = true
	player_won = true
	next_button.hide()
	_open_customize_from_reward()
	var hidden_while_open := not next_button.visible
	customize_panel.close()
	print("[reward_customize_check] hidden_while_open=%s visible_after_close=%s (기대: true, true)" % [hidden_while_open, next_button.visible])


## QA 전용 — INBOX.md 피드백(2026-09-09) "덱보기 토글 또는 결과 선택지의 위치를
## 조정해서 ... 겹치지 않도록 한다" 검증용. 정상 플레이로 승리 보상 화면까지 도달한
## 뒤 덱 패널을 다시 여는 것은 물리 정지 대기 때문에 느리므로, 보상 화면을 강제로
## 띄우고 덱 패널을 곧바로 연 상태로 스크린샷 한 장에서 겹침 여부를 확인한다.
func _debug_show_reward_with_deck_open() -> void:
	battle_over = true
	player_won = true
	_show_reward_ui()
	deck_panel.visible = true
	deck_toggle_button.text = "덱 닫기"
	_rebuild_shortcuts()


## QA 전용 — [대형 기획 15] Q-1(18) 시각 확인. _check_q1_reward_chip_overlap()
## (dice_test.gd)이 쓰는 것과 같은 "마지막 교환의 결과 칩 줄을 띄운 뒤 battle_over
## 처리"를 거쳐, 수정 전이었다면 겹쳐 보였을 보상 UI를 스크린샷 한 장으로 확인한다.
## _maybe_finish_battle() 자체를 호출하지 않는 이유: 그 함수는 EXCHANGE_PAUSE_TIME(0.8초)
## 타이머를 await하고 나서야 보상 UI를 띄우는데, GAME_QA_CALL은 `scene.call()`로 코루틴을
## 그냥 시작만 시킬 뿐 끝까지 기다리지 않아(visual_qa.gd) 캡처 시점에 보상 UI가 아직
## 안 뜬 상태가 찍힌다 — 같은 처리(칩 정리 + 보상 UI 표시)를 타이머 없이 직접 재현.
func _debug_show_reward_after_last_exchange() -> void:
	var atk_bag := DiceBag.new(4, 3)
	var def_bag := DiceBag.new(4, 2)
	_show_exchange_dice_chips(atk_bag, [4, 4, 3], def_bag, [2, 1], Color(0.9, 0.3, 0.3, 1), Color(0.3, 0.5, 0.9, 1))
	battle_over = true
	player_won = true
	_clear_exchange_dice_chips()
	next_button.text = "다음"
	_show_reward_ui()


## QA 전용 — 이 세션 환경에서 스크린샷 캡처 폭이 1280px 대신 1028px로 잘리는 현상
## 때문에 화면 오른쪽 끝(x>=980)의 DeckPanel(캐릭터 정보 섹션 포함, 2026-09-15 신규)이
## 매번 잘려서 안 보임 — 확인용으로 패널을 화면 왼쪽으로 옮기고 열어서 캡처한다
## (게임 로직에는 영향 없음, dungeon_map.gd의 _debug_move_deck_panel_left와 같은 이유).
## 2026-09-28: "보유 스킬" 섹션(deck_panel.gd 신규)이 이 화면(다이스 뷰포트/초상화/로그로
## 이미 화면이 꽉 찬, 유일하게 DeckPanel이 상시 표시가 아니라 토글인 씬)에서도 다른
## 섹션과 안 겹치는지 함께 확인하기 위해 skill_flags를 채운다.
func _debug_move_deck_panel_left() -> void:
	RunState.skill_flags = ["deep_breath", "spare_die_plus", "frenzy_deepen_plus", "start_expand"]
	deck_panel.offset_left = 20.0
	deck_panel.offset_right = 280.0
	deck_panel.visible = true
	deck_toggle_button.text = "덱 닫기"


## QA 전용 — [대형 기획 12] L-2(c). 포커스+확정 경로로 "스킬 도감" 버튼까지 이어지고,
## 전투 중 보유 스킬(skill_flags)이 실제로 "보유" 상태로 반영돼 열리는지 확인한다
## (character_select.gd의 _debug_press_shortcut_skill_codex()와 같은 패턴).
func _debug_press_shortcut_skill_codex() -> void:
	RunState.skill_flags = ["deep_breath"]
	skill_codex_button.grab_focus()
	skill_codex_button.pressed.emit()


## qa/visual_qa.gd의 GAME_QA_CALL로 호출하기 위한 인자 없는 래퍼 (QA 전용). 정상
## 플레이로는 다이스가 D6/D8/D10으로 섞이려면 승리 보상을 여러 번 받아야 해서 확인이
## 느리므로, 공격 주머니 다이스 3개를 강제로 D6/D8/D10으로 바꾸고 즉시 다시 스폰해
## 물리 다이스 모양이 실제 면 개수를 따라가는지(Die.sides 배선) 스크린샷 한 장으로
## 바로 확인하기 위함.
func _debug_show_mixed_dice_shapes() -> void:
	RunState.player_attack_bag.replace_die(0, 6)
	RunState.player_attack_bag.replace_die(1, 8)
	RunState.player_attack_bag.replace_die(2, 10)
	_clear_dice()
	_spawn_dice(RunState.player_attack_bag, -1.4)
	_spawn_dice(RunState.player_defense_bag, 1.4)
	# QA 캡처는 스폰 직후 1프레임만 지나 찍히므로(물리가 정지할 시간이 없음), 다이스가
	# 낙하/회전 중인 흐릿한 모습 대신 모양을 또렷이 보이도록 그 자리에서 얼린다.
	var i := 0
	for child in dice_root.get_children():
		if child is RigidBody3D:
			child.freeze = true
			child.rotation = Vector3(0.4, i * 0.6, 0.3)
			i += 1


## qa/visual_qa.gd의 GAME_QA_CALL로 호출하기 위한 인자 없는 래퍼 (QA 전용). 다이스가
## 여럿 뒤섞인 `_debug_show_mixed_dice_shapes()`는 다이스끼리 겹쳐 보여서 개별 모양
## (특히 새로 추가한 D10)이 뚜렷이 구별되는지 확인하기 어려우므로, D10 하나만 화면
## 중앙에 크게 띄워 지오메트리(면 개수/구멍 유무)를 또렷이 확인하기 위함.
func _debug_show_single_d10() -> void:
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = 10
	die.die_size = 0.6
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(0, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)


## QA 디버그 전용 — `_debug_show_single_d10()`과 같은 패턴으로 D12(정십이면체) 하나를
## 화면 중앙에 크게 띄워 위상 오류(구멍, 뒤집힌 면) 없이 렌더링되는지 육안 확인한다.
func _debug_show_single_d12() -> void:
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = 12
	die.die_size = 0.6
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(0, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)


## QA 디버그 전용 — `_debug_show_single_d10()`/`_debug_show_single_d12()`와 같은
## 패턴으로 D20(정이십면체) 하나를 화면 중앙에 크게 띄워 위상 오류(구멍, 뒤집힌 면)
## 없이 렌더링되는지 육안 확인한다.
func _debug_show_single_d20() -> void:
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = 20
	die.die_size = 0.6
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(0, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)


## QA 디버그 전용 — 재질별 시각 색(visual_color) 추가 검증용. D4(플라스틱)/D8(나무)/
## D10(유리)/D12(철제) 하나씩을 나란히 띄우고 `_material_for_sides()`로 실제 게임과
## 동일하게 재질을 배정해, 네 재질이 눈으로 뚜렷이 구별되는지 한 장으로 확인한다.
func _debug_show_material_swatch() -> void:
	_clear_dice()
	var sides_list := [4, 8, 10, 12]
	for i in sides_list.size():
		var die := DieScene.instantiate()
		die.sides = sides_list[i]
		die.die_size = 0.5
		var material := _material_for_sides(die.sides)
		if material != null:
			die.material = material
		dice_root.add_child(die)
		die.transform = Transform3D(Basis(), Vector3(-1.8 + i * 1.2, 1.0, 0))
		die.freeze = true
		die.rotation = Vector3(0.5, 0.6, 0.0)


## QA 디버그 전용 — 몬스터 다이스 면 개수(sides) 스케일링(_monster_dice_sides_for_room())
## 검증용. GAME_QA_CALL은 _ready() 이후(즉 몬스터 주머니가 이미 room 0 기준으로
## 만들어진 뒤)에, 그리고 settle 대기보다 나중에 실행되므로, 새로 스폰한 다이스는
## 떨어지는 도중일 수 있다 — _debug_show_material_swatch()와 같은 패턴으로 freeze=true를
## 줘서 낙하 중간 프레임이 찍히지 않고 항상 같은 자세로 보이게 한다.
func _debug_show_monster_dice_for_room(room_index: int) -> void:
	var config := _monster_config_for_room(room_index)
	var sides: int = config["dice_sides"]
	monster_attack_bag = DiceBag.new(sides, config["attack_count"])
	_clear_dice()
	var count: int = config["attack_count"]
	for i in count:
		var die := DieScene.instantiate()
		die.sides = sides
		die.color_override = config["color"]
		var material := _material_for_sides(sides)
		if material != null:
			die.material = material
		dice_root.add_child(die)
		die.transform = Transform3D(Basis(), Vector3(-1.0 + i * 1.0, 1.0, 0))
		die.freeze = true
		die.rotation = Vector3(0.5, 0.6, 0.0)


## GAME_QA_CALL은 인자 없는 메서드만 호출할 수 있어 각 room_index별로 래퍼를 둔다.
func _debug_show_monster_dice_room4() -> void:
	_debug_show_monster_dice_for_room(4)


## GAME_QA_CALL 전용 — "anger_stack" 기믹이 임계치(ANGER_STACK_THRESHOLD)에 도달해
## 다음 몬스터 공격이 1D20으로 바뀌는 상태를 보여준다. 실제 트리거는 몬스터 공격 다이스가
## 우연히 최댓값 면을 여러 번 보여줘야 하는 확률적 사건이라 한 프레임짜리 QA 캡처로는
## 재현을 기다릴 수 없고, GAME_QA_CALL은 _do_exchange()의 await 체인이 끝나기 전에
## 스크린샷을 찍어버리므로(한 프레임만 대기) 다른 _debug_show_* 훅들과 같은 패턴으로
## D20 다이스를 직접 얼려서 스폰해 모양/재질/문구만 확인한다.
func _debug_show_anger_dice() -> void:
	monster_dice_gimmick = "anger_stack"
	monster_skill_ids = ["anger_stack"]
	monster_skill_state = {"anger_stacks": ANGER_STACK_THRESHOLD, "anger_pending": true}
	monster_name = "고블린 [분노]"
	monster_family_icon.category = "humanoid"
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = ANGER_DICE_SIDES
	die.color_override = monster_color
	var material := _material_for_sides(ANGER_DICE_SIDES)
	if material != null:
		die.material = material
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(-1.0, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)
	# 실제 _do_exchange()와 동일하게 turn_label이 아니라 로그(_append_log)로 알린다 —
	# turn_label은 짧은 "누구 턴인지"만 담당하는 자리(폭 400px, 중앙 정렬)라 이 문구처럼
	# 긴 텍스트를 넣으면 옆의 MonsterHPLabel과 시각적으로 붐빌 수 있음.
	_append_log("몬스터가 분노했다! 다음 공격은 20면체 주사위로 굴린다")
	_update_labels()


## GAME_QA_CALL 전용 — 플레이어 캐릭터 "폭발병"의 explosive_stack 기믹이 임계치에
## 도달해 다음 플레이어 공격이 1D20으로 바뀌는 상태를 보여준다(_debug_show_anger_dice()와
## 완전히 같은 이유/패턴 — 우연히 최댓값이 여러 번 나와야 하는 확률적 사건이라 한
## 프레임짜리 QA 캡처로는 자연 발생을 기다릴 수 없어 상태를 직접 만들고 D20을 얼려서
## 스폰한다).
func _debug_show_explosive_dice() -> void:
	player_dice_gimmick = "explosive_stack"
	player_explosive_stacks = EXPLOSIVE_STACK_THRESHOLD
	player_explosive_pending = true
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = EXPLOSIVE_DICE_SIDES
	var material := _material_for_sides(EXPLOSIVE_DICE_SIDES)
	if material != null:
		die.material = material
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(-1.4, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)
	_append_log("폭발 직전! 다음 공격은 20면체 주사위로 터진다")
	_update_labels()


## GAME_QA_CALL 전용 — 플레이어 캐릭터 "방패병"의 guard_stack 기믹이 임계치에 도달해
## 다음 플레이어 방어가 1D20으로 바뀌는 상태를 보여준다(_debug_show_explosive_dice()와
## 완전히 같은 이유/패턴).
func _debug_show_guard_dice() -> void:
	player_dice_gimmick = "guard_stack"
	player_guard_stacks = GUARD_STACK_THRESHOLD
	player_guard_pending = true
	_clear_dice()
	var die := DieScene.instantiate()
	die.sides = GUARD_DICE_SIDES
	var material := _material_for_sides(GUARD_DICE_SIDES)
	if material != null:
		die.material = material
	dice_root.add_child(die)
	die.transform = Transform3D(Basis(), Vector3(1.4, 1.0, 0))
	die.freeze = true
	die.rotation = Vector3(0.5, 0.6, 0.0)
	_append_log("수호 태세 완성! 다음 방어는 20면체 주사위로 굳건해진다")
	_update_labels()


## QA 전용 래퍼 — 패배 시 표정(플레이어 분노, 몬스터 기쁨)을 스크린샷으로 확인하기
## 위함. randi() 기반 분노/슬픔 분기 중 "분노" 쪽을 강제로 보여준다.
func _debug_show_defeat_expressions() -> void:
	player_portrait.set_expression("angry")
	monster_portrait.set_expression("happy")


## QA 전용 래퍼 — [대형 기획 8] H-1(2026-10-08) 테스트 전투 결과 화면("다시 하기"/
## "설정으로 돌아가기" 버튼)을 실제 전투를 끝까지 치르지 않고 스크린샷으로 확인하기
## 위함. _maybe_finish_battle()의 test_battle 분기가 입히는 UI 상태를 await 없이
## 그대로 재현한다(GAME_QA_CALL은 인자 없는 동기 함수만 부를 수 있어 승리/패배를
## 각각 별도 0-arity 래퍼로 나눔).
func _debug_show_test_battle_result(won: bool) -> void:
	RunState.test_battle = true
	battle_over = true
	player_won = won
	if won:
		turn_label.text = "승리! (몬스터 처치)"
		player_portrait.set_expression("happy")
		monster_portrait.set_expression("sad")
	else:
		turn_label.text = "패배... (플레이어 사망)"
		player_portrait.set_expression("angry")
		monster_portrait.set_expression("happy")
	customize_toggle_button.visible = false
	test_retry_button.show()
	test_back_button.show()
	_rebuild_shortcuts()


func _debug_show_test_battle_win() -> void:
	_debug_show_test_battle_result(true)


func _debug_show_test_battle_lose() -> void:
	_debug_show_test_battle_result(false)




# ---------------------------------------------------------------------------
# [대형 기획 18] 코어 플레이 시험판 — 테스트 전투 + RunState.proto_rules일 때만.
# 몬스터 쪽을 먼저 굴려 "넘을 숫자"를 보여주고, 플레이어가 굴린 뒤 칩을 눌러 고정하고
# 나머지를 최대 ProtoRules.REROLLS_PER_ROLL번 다시 굴린 다음 "확정"하면 기존 보정
# 체인(_resolve_exchange의 pre_*_values 경로)으로 결과를 낸다. 본편/토글 OFF는
# _run_battle()이 기존 _do_exchange()만 타므로 동작이 그대로다.
# ---------------------------------------------------------------------------

signal _proto_action(kind: String)

## 시험판 몬스터/플레이어 굴림 정지 대기 상한(기존 SETTLE_MAX_WAIT 4.0보다 짧게).
const PROTO_SETTLE_MAX_WAIT := 2.0
const PROTO_BUTTON_HEIGHT := 40.0
const PROTO_TOTAL_LABEL_Y := 492.0

var _proto_is_attacking := true
var _proto_used_anger := false
var _proto_player_bag: DiceBag = null
var _proto_monster_bag: DiceBag = null
var _proto_player_color := Color(1, 1, 1, 0)
var _proto_monster_color := Color(1, 1, 1, 0)
var _proto_monster_raw: Array = []
var _proto_player_values: Array = []
var _proto_held: Array = []
var _proto_rerolls_left := 0
var _proto_waiting := false
var _proto_player_die_nodes: Array = []
var _proto_player_chips: Array = []
var _proto_reroll_button: Button = null
var _proto_confirm_button: Button = null
var _proto_total_label: Label = null
## QA 전용(GAME_QA_PROTO_AUTOCONFIRM=N): 처음 N번의 입력 대기를 자동 확정한다.
var _proto_autoconfirm_left := 0


## 시험판 흐름을 쓸지 — 테스트 전투에서 "시험판 규칙"을 켰을 때만. QA 캡처는
## GAME_QA_PROTO=1로 강제할 수 있다(테스트 전투 설정 화면을 거치지 않고 찍기 위해).
func _proto_active() -> bool:
	if OS.get_environment("GAME_QA_PROTO") == "1":
		return true
	return RunState.test_battle and RunState.proto_rules


func _do_exchange_proto(is_player_attacking: bool) -> void:
	var selection := _select_exchange_bags(is_player_attacking)
	var atk_bag: DiceBag = selection["atk_bag"]
	var def_bag: DiceBag = selection["def_bag"]
	var atk_color: Color = selection["atk_color"]
	var def_color: Color = selection["def_color"]

	turn_label.text = "내 공격턴" if is_player_attacking else "몬스터 공격턴 (내 방어턴)"

	# "끝없는 저글링"은 플레이어가 굴리기 "전"에 교환한다(굴린 뒤 교환하면 고정한 칩과
	# 실제 다이스 구성이 어긋남) — resolve에는 skip_evershuffle=true로 넘긴다.
	if player_legend_juggler_evershuffle_active:
		DiceBag.swap_random_dice(RunState.player_attack_bag, RunState.player_defense_bag)

	_proto_is_attacking = is_player_attacking
	_proto_used_anger = selection["used_anger_dice"]
	_proto_player_bag = atk_bag if is_player_attacking else def_bag
	_proto_monster_bag = def_bag if is_player_attacking else atk_bag
	_proto_player_color = atk_color if is_player_attacking else def_color
	_proto_monster_color = def_color if is_player_attacking else atk_color
	var player_x := -1.4 if is_player_attacking else 1.4
	var monster_x := -player_x

	_clear_dice()
	_clear_exchange_dice_chips()
	_proto_player_values = []
	_proto_held = []
	_proto_player_die_nodes = []
	_proto_waiting = false

	# ① 몬스터 먼저 — 값을 확정해 "넘을 숫자"로 보여준다(몬스터는 다시 굴리지 않음).
	_proto_monster_raw = _proto_monster_bag.roll_detailed()
	_spawn_dice(_proto_monster_bag, monster_x, _proto_monster_color)
	await _wait_for_dice_to_settle(PROTO_SETTLE_MAX_WAIT)
	if not is_inside_tree():
		return
	_proto_render()

	# ② 플레이어 굴림 → 고정/다시 굴리기 → 확정.
	_proto_player_values = _proto_player_bag.roll_detailed()
	_proto_held = []
	for i in _proto_player_values.size():
		_proto_held.append(false)
	_proto_rerolls_left = ProtoRules.REROLLS_PER_ROLL
	_proto_player_die_nodes = _spawn_dice_indices(_proto_player_bag, player_x, _proto_player_color, range(_proto_player_values.size()))
	await _wait_for_dice_to_settle(PROTO_SETTLE_MAX_WAIT)
	if not is_inside_tree():
		return

	while true:
		_proto_waiting = true
		_proto_render()
		if _proto_autoconfirm_left > 0:
			_proto_autoconfirm_left -= 1
			break
		var action: String = await _proto_action
		if not is_inside_tree():
			return
		if action == "confirm":
			break
		if action == "reroll" and _proto_can_reroll():
			_proto_waiting = false
			_proto_rerolls_left -= 1
			_proto_player_values = ProtoRules.reroll_unheld(_proto_player_bag, _proto_player_values, _proto_held)
			var rethrow: Array = []
			for i in _proto_held.size():
				if not _proto_held[i]:
					rethrow.append(i)
					if i < _proto_player_die_nodes.size() and is_instance_valid(_proto_player_die_nodes[i]):
						_proto_player_die_nodes[i].queue_free()
			var new_nodes := _spawn_dice_indices(_proto_player_bag, player_x, _proto_player_color, rethrow)
			for k in rethrow.size():
				_proto_player_die_nodes[rethrow[k]] = new_nodes[k]
			_proto_render()
			await _wait_for_dice_to_settle(PROTO_SETTLE_MAX_WAIT)
			if not is_inside_tree():
				return

	_proto_waiting = false
	_proto_set_controls_visible(false)
	var pre_atk: Array = _proto_player_values if is_player_attacking else _proto_monster_raw
	var pre_def: Array = _proto_monster_raw if is_player_attacking else _proto_player_values
	var result := _resolve_exchange(
		is_player_attacking, atk_bag, def_bag,
		selection["used_explosive_dice"], selection["used_guard_dice"], selection["used_anger_dice"],
		pre_atk, pre_def, true
	)
	await _apply_exchange_result(is_player_attacking, atk_bag, def_bag, atk_color, def_color, result)


func _proto_can_reroll() -> bool:
	return _proto_rerolls_left > 0 and _proto_held.has(false)


## _spawn_dice()와 같은 배치 규칙으로 지정한 칸(indices)의 다이스만 스폰하고, 만든
## 노드를 indices 순서대로 돌려준다(다시 굴리기에서 고정 안 한 다이스만 다시 던질 때).
func _spawn_dice_indices(bag: DiceBag, base_x: float, color: Color, indices: Array) -> Array:
	var nodes: Array = []
	var count := bag.count
	var total_rows := int(ceil(float(count) / DICE_SPAWN_PER_ROW))
	for i in indices:
		var die := DieScene.instantiate()
		die.sides = bag.dice[i].size()
		die.color_override = color
		var material := _material_for_sides(die.sides)
		if material != null:
			die.material = material
		dice_root.add_child(die)
		var row: int = i / DICE_SPAWN_PER_ROW
		var row_start: int = row * DICE_SPAWN_PER_ROW
		var cols_in_row: int = min(DICE_SPAWN_PER_ROW, count - row_start)
		var col: int = i - row_start
		var x: float = base_x + (col - (cols_in_row - 1) / 2.0) * DICE_SPAWN_COL_SPACING
		var z := (row - (total_rows - 1) / 2.0) * DICE_SPAWN_ROW_SPACING + randf_range(-0.15, 0.15)
		var y := 1.4 + nodes.size() * 0.35
		die.transform = Transform3D(Basis(), Vector3(x, y, z))
		die.linear_velocity = Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		die.angular_velocity = Vector3(randf_range(2.0, 5.0), randf_range(2.0, 5.0), randf_range(2.0, 5.0))
		nodes.append(die)
	return nodes


## 몬스터 자기 굴림 보정 미리보기에 넘길 ctx — _resolve_exchange()가 같은 자리에서
## 넘기는 것과 같은 키.
func _proto_monster_ctx() -> Dictionary:
	if _proto_is_attacking:
		return {
			"is_player_attacking": true,
			"bag": _proto_monster_bag,
			"monster_hp": monster_hp,
			"monster_max_hp": monster_max_hp,
			"armor_amount": monster_skill_params.get("armor", {}).get("amount", 0),
		}
	return {
		"is_player_attacking": false,
		"bag": _proto_monster_bag,
		"used_bonus_dice": _proto_used_anger,
		"anger_threshold": ANGER_STACK_THRESHOLD,
		"monster_hp": monster_hp,
		"monster_max_hp": monster_max_hp,
		"pounce_amount": monster_skill_params.get("pounce", {}).get("amount", 0),
	}


func _proto_player_ctx() -> Dictionary:
	return {"is_player_attacking": _proto_is_attacking, "bag": _proto_player_bag}


## 칩 줄(공격/방어 그룹) + 합계 줄 + 버튼을 현재 상태로 다시 그린다. 미리보기는
## 사본 상태로만 계산한다(ProtoRules) — monster_skill_state는 확정 시 한 번만 바뀐다.
func _proto_render() -> void:
	_clear_exchange_dice_chips()
	_proto_update_intent()
	_proto_player_chips = []
	var monster_values := ProtoRules.preview_monster_values(monster_skill_ids, _proto_monster_raw, monster_skill_state, _proto_monster_ctx())
	var monster_total := ProtoRules.sum_values(monster_values)
	var has_player := not _proto_player_values.is_empty()
	var player_preview: Array = []
	if has_player:
		player_preview = ProtoRules.preview_player_values(monster_skill_ids, _proto_player_values, monster_skill_state, _proto_player_ctx())

	var atk_bag: DiceBag = _proto_player_bag if _proto_is_attacking else _proto_monster_bag
	var def_bag: DiceBag = _proto_monster_bag if _proto_is_attacking else _proto_player_bag
	var atk_shown: bool = has_player or not _proto_is_attacking
	var def_shown: bool = has_player or _proto_is_attacking
	var atk_width := _dice_row_width(atk_bag.dice.size()) if atk_shown else 0.0
	var def_width := _dice_row_width(def_bag.dice.size()) if def_shown else 0.0
	var total_width := 0.0
	if atk_shown:
		total_width += EXCHANGE_LABEL_WIDTH + atk_width
	if def_shown:
		total_width += EXCHANGE_LABEL_WIDTH + def_width
	if atk_shown and def_shown:
		total_width += EXCHANGE_GROUP_GAP
	var x := EXCHANGE_ROW_CENTER_X - total_width / 2.0
	for side in ["atk", "def"]:
		var is_atk: bool = side == "atk"
		if (is_atk and not atk_shown) or (not is_atk and not def_shown):
			continue
		if not is_atk and atk_shown:
			x += EXCHANGE_GROUP_GAP
		x = _add_exchange_group_label("공격" if is_atk else "방어", x, ATTACK_LABEL_COLOR if is_atk else DEFENSE_LABEL_COLOR)
		var is_player_side: bool = is_atk == _proto_is_attacking
		var bag: DiceBag = atk_bag if is_atk else def_bag
		var values: Array = _proto_player_values if is_player_side else monster_values
		var tint: Color = _proto_player_color if is_player_side else _proto_monster_color
		var first_chip := _exchange_chip_nodes.size()
		x = _layout_dice_chip_row(bag, values, x, tint)
		if is_player_side:
			for i in range(first_chip, _exchange_chip_nodes.size()):
				var chip: ShapeDieChip = _exchange_chip_nodes[i]
				var die_index := i - first_chip
				chip.held = _proto_held[die_index]
				chip.selectable = _proto_waiting
				if int(player_preview[die_index]) != int(_proto_player_values[die_index]):
					chip.note_text = str(player_preview[die_index])
				chip.hold_toggled.connect(_on_proto_chip_hold_toggled.bind(die_index))
				_proto_player_chips.append(chip)

	_ensure_proto_controls()
	var monster_word := "몬스터 방어" if _proto_is_attacking else "몬스터 공격"
	var text := "%s %d" % [monster_word, monster_total]
	if has_player:
		text += "   ·   내 %s %d" % ["공격" if _proto_is_attacking else "방어", ProtoRules.sum_values(player_preview)]
	_proto_total_label.text = text
	_proto_total_label.visible = true
	_proto_reroll_button.text = "다시 굴리기 (%d)" % _proto_rerolls_left
	_proto_reroll_button.visible = has_player
	_proto_confirm_button.visible = has_player
	_proto_reroll_button.disabled = not (_proto_waiting and _proto_can_reroll())
	_proto_confirm_button.disabled = not _proto_waiting
	var bx := x + 24.0
	_proto_reroll_button.position = Vector2(bx, EXCHANGE_CHIP_Y)
	_proto_confirm_button.position = Vector2(bx + _proto_reroll_button.size.x + 8.0, EXCHANGE_CHIP_Y)


func _ensure_proto_controls() -> void:
	if _proto_total_label != null:
		return
	_proto_total_label = Label.new()
	_proto_total_label.add_theme_font_size_override("font_size", 17)
	_proto_total_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_proto_total_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	_proto_total_label.add_theme_constant_override("outline_size", 4)
	_proto_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_proto_total_label.size = Vector2(520, 26)
	_proto_total_label.position = Vector2(EXCHANGE_ROW_CENTER_X - 260.0, PROTO_TOTAL_LABEL_Y)
	_proto_total_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_proto_total_label)

	_proto_reroll_button = Button.new()
	_proto_reroll_button.custom_minimum_size = Vector2(132, PROTO_BUTTON_HEIGHT)
	_proto_reroll_button.size = Vector2(132, PROTO_BUTTON_HEIGHT)
	UIKit.style_secondary_button(_proto_reroll_button, RunState.character_id)
	_proto_reroll_button.pressed.connect(func() -> void: _proto_action.emit("reroll"))
	add_child(_proto_reroll_button)

	_proto_confirm_button = Button.new()
	_proto_confirm_button.text = "확정"
	_proto_confirm_button.custom_minimum_size = Vector2(76, PROTO_BUTTON_HEIGHT)
	_proto_confirm_button.size = Vector2(76, PROTO_BUTTON_HEIGHT)
	UIKit.style_primary_button(_proto_confirm_button, RunState.character_id)
	_proto_confirm_button.pressed.connect(func() -> void: _proto_action.emit("confirm"))
	add_child(_proto_confirm_button)


func _proto_set_controls_visible(on: bool) -> void:
	if _proto_total_label == null:
		return
	_proto_total_label.visible = on
	_proto_reroll_button.visible = on
	_proto_confirm_button.visible = on


func _on_proto_chip_hold_toggled(_chip: ShapeDieChip, die_index: int) -> void:
	if not _proto_waiting or die_index >= _proto_held.size():
		return
	_proto_held[die_index] = not _proto_held[die_index]
	_proto_render()
	if die_index < _proto_player_chips.size():
		(_proto_player_chips[die_index] as Control).grab_focus()


## QA 전용(GAME_QA_CALL) — 시험판 입력 대기 화면에서 앞 2개를 고정한 상태를 찍는다.
func _debug_proto_hold_two() -> void:
	for i in min(2, _proto_held.size()):
		_proto_held[i] = true
	_proto_render()


## QA 전용(GAME_QA_CALL) — 다시 굴리기를 다 쓴 상태(버튼 비활성)를 찍는다.
func _debug_proto_exhaust_rerolls() -> void:
	_proto_rerolls_left = 0
	_proto_render()


## [대형 기획 18] 2단계 — 시험판에서는 몬스터 패널의 "특성: 이름들" 줄 대신 지금 실제로
## 영향을 주는 예고(ProtoRules.monster_intent_lines)를 보여준다(이름만 나열하던 줄과
## 중복이라 대체). 매 렌더마다 갱신 — 분노 스택/기습 사용/HP 절반 등 상태가 반영된다.
func _proto_update_intent() -> void:
	if monster_trait_label == null:
		return
	var params: Dictionary = monster_skill_params.duplicate()
	params["anger_threshold"] = ANGER_STACK_THRESHOLD
	params["anger_dice_sides"] = ANGER_DICE_SIDES
	if monster_config.has("dice_gimmick_value") and monster_skill_ids.has("fixed_value"):
		params["fixed_value"] = monster_config["dice_gimmick_value"]
	var lines := ProtoRules.monster_intent_lines(monster_skill_ids, monster_skill_state, params, monster_hp, monster_max_hp)
	var parts: Array[String] = []
	var personality: String = monster_config.get("personality", "")
	if personality != "":
		parts.append(personality)
	for line in lines:
		parts.append("· " + line)
	monster_trait_label.text = "\n".join(parts) if not parts.is_empty() else "특성 없음"


## [대형 기획 18] 3단계 — 시험판에서는 교환 사이 대기를 줄인다(구경 시간 단축). 본편/
## 토글 OFF는 기존 EXCHANGE_PAUSE_TIME(0.8초) 그대로.
const PROTO_EXCHANGE_PAUSE_TIME := 0.35


func _exchange_pause_time() -> float:
	return PROTO_EXCHANGE_PAUSE_TIME if _proto_active() else EXCHANGE_PAUSE_TIME
