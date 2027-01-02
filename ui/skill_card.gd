class_name SkillCard
extends Control
## 병력 명부의 기술 하나: 이름, 위력, 언제 쓰는지, 사거리, 설명. 높이는 글의 길이에 맞춘다.

const MANA_COLOR: Color = Color("5c9ed6")
const LEFT: float = 14.0
const RIGHT_GAP: float = 10.0
## 이름과 사거리 줄까지의 높이
const HEAD: float = 62.0

var skill: SkillData
## 마나로 쓰는 스킬이면 필요한 마나. 평타는 0
var mana: int
var _lines: PackedStringArray = []


func _init(new_skill: SkillData, new_mana: int, width: float) -> void:
	skill = new_skill
	mana = new_mana
	custom_minimum_size.x = width
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	if not skill.description.is_empty():
		_lines = BookArt.wrap(self, skill.description, custom_minimum_size.x - LEFT * 2.0)
	var has_own_line: bool = not effects().is_empty() and not _fits_beside()
	custom_minimum_size.y = HEAD + (_lines.size() + int(has_own_line)) * BookArt.LINE + 4.0


## 예: "1.2초마다   사거리 25"
func when() -> String:
	return "%s   사거리 %s" % ["스킬: 마나 %d이 차면" % mana if mana > 0 else "%s초마다" % UnitInfo._number(skill.cooldown), UnitInfo._number(skill.attack_range)]


## 피해를 주지 않는 스킬은 위력과 유형을 적지 않는다
func power() -> String:
	return "x%s" % UnitInfo._number(skill.coefficient) if skill.deals_damage() else ""


func kind() -> String:
	if not skill.deals_damage():
		return ""
	return UnitInfo.kind_of(skill) + (" %d번" % skill.shots if skill.shots > 1 else "")


func effects() -> String:
	return "  ".join(UnitInfo.effects_of(skill))


## 상태를 사거리 옆에 이어 적을 자리가 있는지. 장비로 출혈이 생겨도 칸이 커지지 않게 한다
func _fits_beside() -> bool:
	return _effects_left() + BookArt.width_of(self, effects(), BookArt.SMALL) + 16.0 + BookArt.width_of(self, kind(), BookArt.SMALL) <= custom_minimum_size.x - RIGHT_GAP


func _effects_left() -> float:
	return LEFT + BookArt.width_of(self, when(), BookArt.SMALL) + 24.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BookArt.PAGE_LIGHT)
	BookArt.rect(self, 0.0, 0.0, 4.0, size.y, MANA_COLOR if mana > 0 else BookArt.GOLD)
	var right: float = size.x - RIGHT_GAP
	BookArt.text(self, skill.display_name, Vector2(LEFT, 2.0), BookArt.PAPER)
	BookArt.text(self, power(), Vector2(0.0, 2.0), UnitInfo.NUMBER_COLORS["AD"], BookArt.BIG, HORIZONTAL_ALIGNMENT_RIGHT, right)
	BookArt.text(self, when(), Vector2(LEFT, 42.0), BookArt.WORD, BookArt.SMALL)
	BookArt.text(self, kind(), Vector2(0.0, 42.0), UnitInfo.NUMBER_COLORS["AD"], BookArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, right)
	var y: float = HEAD
	for line: String in _lines:
		BookArt.text(self, line, Vector2(LEFT, y), BookArt.PAPER, BookArt.SMALL)
		y += BookArt.LINE
	BookArt.text(self, effects(), Vector2(_effects_left(), 42.0) if _fits_beside() else Vector2(LEFT, y), BookArt.SHINE, BookArt.SMALL)
