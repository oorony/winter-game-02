extends TestCase
## 설오와 까치의 그림이 표(magpie_woman.json)와 맞는지. 아직 게임에 나오지 않아서 파일만 본다

const FOLDER: String = "res://assets/art/units/"
const TABLE: JSON = preload("res://assets/art/units/magpie_woman.json")
const WAYS: int = 8


func _size_of(file: String) -> Vector2:
	return (load(FOLDER + file + ".png") as Texture2D).get_size()


func test_pictures_match_the_table() -> void:
	var facts: Dictionary = TABLE.data
	var cell: float = facts["cell"]
	var blows: int = facts["swings"].reduce(func(sum: int, swing: Dictionary) -> int: return sum + swing["times"].size(), 0)
	check(facts["ways"] == Array(SoldierArt.Way.keys()) and cell == EliteArt.SHEET.data["cell"] and facts["foot"] == EliteArt.SHEET.data["foot"], "칸, 발, 줄의 순서가 다른 정예와 같음")
	for version: String in ["", "_no_bird", "_glow"]:
		var file: String = facts["picture"] + version
		check(_size_of(file + "_stand") == Vector2(1, WAYS) * cell and _size_of(file + "_walk") == Vector2(facts["walk"], WAYS) * cell, "%s: 서기와 걷기" % file)
		check(_size_of(file + "_hurt") == Vector2(facts["hurt"]["times"].size(), facts["hurt"]["sides"].size() * WAYS) * cell, "%s: 여덟 쪽에서 맞기" % file)
		if version != "_glow":
			check(_size_of(file + "_attack") == Vector2(blows, WAYS) * cell, "%s: 평타" % file)
	check(_size_of("magpie_woman_death") == Vector2(facts["death"]["times"].size(), facts["death"]["sides"].size() * WAYS) * cell, "네 쪽으로 쓰러지기")
	check(_size_of("magpie_woman_recv") == Vector2(facts["recv"]["times"].size(), WAYS) * cell and _size_of("magpie_woman_link") == Vector2(facts["link"]["times"].size(), WAYS) * cell, "힘을 받기와 이어 쓰기")
	check(_size_of("hits/magpie_woman_hit") == Vector2(HitArt.SHEET.data["frames"], facts["hits"]["stop"].size() * WAYS) * HitArt.SHEET.data["cell"] and facts["hits"]["stop"].size() == facts["swings"].size(), "맞은 자리도 평타마다 있음")


func test_strong_swing_matches_the_table() -> void:
	var spin: Dictionary = TABLE.data["spin"]
	var frames: int = spin["times"].size()
	var ring: Dictionary = spin["ring"]
	check(_size_of("magpie_woman_spin") == Vector2(frames + frames - spin["rest"]["from"], WAYS) * TABLE.data["cell"] and spin["rest"]["first"] == frames, "물들지 않은 칼로 끝나는 장이 뒤에 더 있음")
	check(spin["move"].size() == frames and spin["move"][-1] == [spin["target"] + spin["beside"][1], spin["beside"][0]], "적의 오른쪽 뒤에서 멈춤")
	check(_size_of("magpie_woman_ring") == Vector2(ring["count"] * ring["cell"][0], WAYS * 2 * ring["cell"][1]), "검기는 몸 뒤와 몸 앞으로 나뉘어 있음")
	var before: float = spin["times"].slice(0, int(spin["swing"]["first"])).reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0)
	check(before == ring["start"], "칼을 휘두르는 장부터 검기가 나옴")


func test_magpie_matches_the_table() -> void:
	var bird: Dictionary = TABLE.data["bird"]
	for file: String in ["dive", "fly"]:
		check(_size_of("magpie_" + file) == Vector2(bird[file]["ways"], bird[file]["rows"].size() * 2) * bird["cell"] and bird[file]["lit"] == bird[file]["rows"].size(), "%s: 나는 쪽마다 있고, 빛나는 것이 뒤에 있음" % file)
	check(_size_of("magpie_perch") == Vector2(bird["perch"]["columns"].size(), bird["perch"]["ways"].size()) * bird["cell"], "앉은 까치")
	check(_size_of("magpie_feather") == Vector2(bird["feather"]["columns"].size(), 2) * bird["feather"]["cell"], "깃털")
