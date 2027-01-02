class_name RosterRow
extends BookButton
## 병력 명부의 왼쪽에 한 줄로 서는 유닛: 그림, 이름, 레벨, 직업, 하는 일, 체력. 누르면 pressed가 나온다.

const SIZE: Vector2 = Vector2(330.0, 68.0)
const LEFT: float = 72.0
const RIGHT: float = 320.0
const IDLE: String = "쉬는 중"

var soldier: Soldier
## 지금 하는 일. 예: "정찰 중". 쉬고 있으면 비어 있다
var doing: String
var is_picked: bool = false


func _init(new_soldier: Soldier, new_doing: String) -> void:
	soldier = new_soldier
	doing = new_doing
	custom_minimum_size = SIZE


func _draw_face() -> void:
	var unit: UnitData = soldier.unit
	var box: Rect2 = Rect2(Vector2.ZERO, SIZE)
	if is_picked:
		BookArt.plate(self, box, Color("54362e"), Color("704a38"), BookArt.GOLD_LIGHT)
		BookArt.rect(self, 2.0, SIZE.y - 2.0, SIZE.x - 4.0, 2.0, BookArt.GOLD_LIGHT)
		BookArt.rect(self, SIZE.x - 2.0, 2.0, 2.0, SIZE.y - 4.0, BookArt.GOLD_LIGHT)
		BookArt.rect(self, 2.0, 0.0, SIZE.x - 4.0, 2.0, BookArt.SHINE)
		BookArt.rect(self, 0.0, 2.0, 2.0, SIZE.y - 4.0, BookArt.SHINE)
	else:
		draw_rect(box, BookArt.INK)
		draw_rect(box.grow(-2.0), BookArt.PAGE)
		BookArt.rect(self, 2.0, 2.0, SIZE.x - 4.0, 2.0, BookArt.PAGE_EDGE)
	_draw_portrait(unit, Rect2(6.0, 6.0, 56.0, 56.0))
	var quiet: Color = BookArt.WORD if is_picked else BookArt.DIM
	var level: String = str(soldier.level)
	BookArt.text(self, unit.display_name, Vector2(LEFT, 2.0), TrainingCard.GRADE_COLORS[unit.grade] if unit.is_elite else BookArt.PAPER)
	BookArt.text(self, level, Vector2(LEFT, 2.0), BookArt.PAPER, BookArt.BIG, HORIZONTAL_ALIGNMENT_RIGHT, RIGHT - LEFT)
	BookArt.text(self, "Lv", Vector2(LEFT, 10.0), quiet, BookArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, RIGHT - LEFT - 6.0 - BookArt.width_of(self, level))
	# 일반 병사는 이름이 곧 병종이라 직업을 따로 적지 않는다
	if unit.is_elite:
		BookArt.text(self, unit.job, Vector2(LEFT, 36.0), BookArt.WORD, BookArt.SMALL)
	BookArt.text(self, IDLE if doing.is_empty() else doing, Vector2(LEFT, 36.0), quiet if doing.is_empty() else BookArt.SHINE, BookArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, RIGHT - LEFT)
	BookArt.bar(self, Rect2(LEFT, 54.0, RIGHT - LEFT, 8.0), soldier.hp / unit.stats.max_hp, BookArt.health_color(soldier))


## 정예만 등급 색의 테두리를 두른다
func _draw_portrait(unit: UnitData, box: Rect2) -> void:
	BookArt.well(self, box, Color("463a3c"))
	BookArt.rect(self, box.position.x + 2.0, box.position.y + 38.0, box.size.x - 4.0, 14.0, Color("3a2e30"))
	var inside: Rect2 = box.grow(-4.0)
	# 아직 그림이 없는 정예는 별이 보이게 바탕을 칠한다
	if unit.is_elite and not EliteArt.has(unit):
		draw_rect(inside, unit.color)
	TrainingCard.draw_unit(self, unit, inside)
	if unit.is_elite:
		BookArt.ring(self, box, TrainingCard.GRADE_COLORS[unit.grade])
