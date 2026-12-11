extends SceneTree
## [대형 기획 17] 감독 캡처 검수 ①(+S-4) — 카탈로그 몬스터 전수의 전투 초상/도감 크롭을
## 한 장에 모아 "얼굴이 들어오는지" 눈으로 확인하는 도구. 실제 화면과 같은 함수
## (CharacterArt.monster_face_crop_ratio())로 비율을 구해 full.png를 잘라 칸마다 붙이고,
## 칸 순서(번호 -> id, 크롭 비율, 출처)를 stdout에 출력한다.
##
## 사용법:
##   godot4 --headless --path . --script code/qa/face_crop_sheet.gd -- qa_out/face_crop_sheet.png [칸크기] [id1,id2,...]
## 출처 표시: catalog = face_crop 지정값, boss = 보스 고정 크롭, auto = 자동 감지.

var TILE := 160
const COLS := 8
const MONSTER_DIR := "res://resources/monsters/%s/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := "qa_out/face_crop_sheet.png" if args.is_empty() else args[0]
	# 선택: 두 번째 인자 = 칸 크기, 세 번째 인자 = 쉼표로 구분한 id 목록(크게 다시 볼 때).
	if args.size() >= 2:
		TILE = int(args[1])
	var only: Array = [] if args.size() < 3 else Array(args[2].split(","))
	var entries: Array = []
	var seen := {}
	for pair in [["normal", MonsterCatalog.normal_roster_ids()], ["elite", MonsterCatalog.elite_roster_ids()], ["boss", MonsterCatalog.boss_roster_ids()]]:
		for id in pair[1]:
			if seen.has(id) or (not only.is_empty() and not only.has(id)):
				continue
			seen[id] = true
			entries.append([id, pair[0]])
	var tiles: Array = []
	for e in entries:
		var id: String = e[0]
		var tier: String = e[1]
		var art_id := MonsterCatalog.art_resource_id(id)
		var full := CharacterArt.load_full(art_id, MONSTER_DIR)
		if full == null:
			print("[skip] %s (art %s): full.png 없음" % [id, art_id])
			continue
		var ratio: Rect2 = CharacterArt.monster_face_crop_ratio(art_id, tier, MONSTER_DIR)
		var src := "auto"
		if MonsterCatalog.get_by_id(art_id).has("face_crop"):
			src = "catalog"
		elif tier == "boss":
			src = "boss"
		var img := full.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var sz := Vector2(img.get_size())
		var r := Rect2i(Vector2i(ratio.position * sz), Vector2i(ratio.size * sz))
		r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(r)
		var side: int = max(crop.get_width(), crop.get_height())
		var square := Image.create(side, side, false, Image.FORMAT_RGBA8)
		square.fill(Color(0.18, 0.18, 0.22, 1))
		square.blend_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i((side - crop.get_width()) / 2, (side - crop.get_height()) / 2))
		square.resize(TILE - 4, TILE - 4, Image.INTERPOLATE_BILINEAR)
		tiles.append(square)
		print("[%02d] %s (%s, art=%s) ratio=%s src=%s" % [tiles.size(), id, tier, art_id, ratio, src])
	var rows := int(ceil(tiles.size() / float(COLS)))
	var sheet := Image.create(COLS * TILE, max(1, rows) * TILE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.06, 1))
	for i in tiles.size():
		var t: Image = tiles[i]
		sheet.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i((i % COLS) * TILE + 2, (i / COLS) * TILE + 2))
	sheet.save_png(out_path)
	print("saved ", out_path, " tiles=", tiles.size())
	quit()
