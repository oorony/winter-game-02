class_name RosterBook
extends Control
## 병력 명부 창: 살아 있는 모든 정예와 병사가 왼쪽에 아래로 쭉 서 있다. 누르면 오른쪽에 그 유닛의 능력치, 기술, 장비가 한눈에 나온다.
## 그리는 규칙은 BookArt에 있다. 장비를 끼고 빼도 칸의 자리와 크기가 바뀌지 않게 한다.

## 장비가 바뀌었다
signal changed
signal glossary_asked
signal closed

## 능력치 칸. 왼쪽 묶음과 오른쪽 묶음이고, 두 칸이 한 줄이다
const ATTACK_STATS: Dictionary[String, Texture2D] = {
	"AD": preload("res://assets/art/ui/stat_ad.png"), "방어관통력": preload("res://assets/art/ui/stat_armor_pen.png"),
	"AP": preload("res://assets/art/ui/stat_ap.png"), "마법관통력": preload("res://assets/art/ui/stat_magic_pen.png"),
	"이동 속도": preload("res://assets/art/ui/stat_speed.png"), "막을 수 있는 수": preload("res://assets/art/ui/stat_block.png"),
}
const DEFENSE_STATS: Dictionary[String, Texture2D] = {
	"방어력": preload("res://assets/art/ui/stat_armor.png"), "참격 방어": preload("res://assets/art/ui/stat_slash_guard.png"),
	"마법저항력": preload("res://assets/art/ui/stat_magic_resist.png"), "관통 방어": preload("res://assets/art/ui/stat_pierce_guard.png"),
	"받는 피해": preload("res://assets/art/ui/stat_toughness.png"), "타격 방어": preload("res://assets/art/ui/stat_blunt_guard.png"),
}
## 맨 위에 적는 수
const COUNT_ICONS: Dictionary[String, Texture2D] = {
	"정예": preload("res://assets/art/ui/icon_elite.png"), "병사": preload("res://assets/art/ui/icon_soldier.png"),
	"인구": preload("res://assets/art/ui/icon_people.png"), "기술자": preload("res://assets/art/ui/icon_crafter.png"),
}
const PLACES: Dictionary[Combat.Place, String] = {Combat.Place.GROUND: "지상", Combat.Place.WALL: "성벽", Combat.Place.AIR: "공중"}
const PLACE_ICONS: Dictionary[Combat.Place, Texture2D] = {
	Combat.Place.GROUND: preload("res://assets/art/ui/icon_ground.png"), Combat.Place.WALL: preload("res://assets/art/ui/icon_wall.png"), Combat.Place.AIR: preload("res://assets/art/ui/icon_air.png"),
}
## 초상화의 배경. 마을 땅 그림에서 성문 앞을 잘라 조금 어둡게 쓴다 (도트)
const GATE: Rect2 = Rect2(626.0, 536.0, 108.0, 70.0)
const GATE_SHADE: Color = Color(0.8, 0.78, 0.82)
## 초상화에서 발을 딛는 곳
const FEET: Vector2 = Vector2(112.0, 128.0)
## 그림이 없는 정예의 별을 그리는 칸
const STAR_BOX: Rect2 = Rect2(64.0, 26.0, 96.0, 96.0)
## 기술 칸의 폭. 장비가 없는 병사는 끝까지 쓴다
const SKILL_WIDTH: float = 408.0
const FULL_WIDTH: float = 828.0
## 남은 장비가 한 줄에 들어가는 수
const STOCK_COLUMNS: int = 6

@export var counts: Control
@export var list: ScrollContainer
@export var rows: Container
@export var glossary_button: BaseButton
@export var close_button: BaseButton

@export_group("고른 유닛")
## 병력이 하나도 없으면 숨는다
@export var detail: ScrollContainer
## detail 안의 종이. 높이를 내용에 맞춘다
@export var page: Control
@export var picture: Control
@export var name_label: Label
@export var grade_badge: Control
@export var job_label: Label
@export var level_label: Label
@export var potential_label: Label
@export var mana_box: Control
@export var mana_label: Label
@export var hp_bar: Control
@export var hp_label: Label
@export var exp_bar: Control
@export var exp_label: Label
@export var places: Control
@export var attack_grid: Container
@export var defense_grid: Container
@export var skill_heading: BookHeading
@export var skill_box: Container
## 정예를 골랐을 때만 보인다
@export var gear_box: Control
@export var gear_heading: BookHeading
@export var worn_box: Container
@export var stock_label: Label
@export var stock_box: Container

## 맨 위에 적은 수. 이름은 COUNT_ICONS와 같다
var numbers: Dictionary[String, int] = {}
var _state: RunState
var _picked: Soldier


func _ready() -> void:
	glossary_button.pressed.connect(glossary_asked.emit)
	close_button.pressed.connect(closed.emit)
	counts.draw.connect(_draw_counts)
	for scroll: ScrollContainer in [list, detail]:
		scroll.get_v_scroll_bar().draw.connect(_draw_scroll_bar.bind(scroll.get_v_scroll_bar()))
	var parts: Dictionary[Control, Callable] = {picture: _draw_picture, grade_badge: _draw_grade, hp_bar: _draw_hp, exp_bar: _draw_exp, places: _draw_places}
	for part: Control in parts:
		part.draw.connect(func() -> void:
			if _picked != null:
				parts[part].call())


## 정찰을 나간 유닛까지 명단(Roster)에 있는 모두를 보여준다.
func open(state: RunState) -> void:
	_state = state
	var all: Array[Soldier] = _sorted()
	_picked = all[0] if not all.is_empty() else null
	_refresh()
	show()


## 정예, 레벨이 높은 순서, 병종 순서
func _sorted() -> Array[Soldier]:
	var all: Array[Soldier] = _state.roster.all()
	all.sort_custom(func(a: Soldier, b: Soldier) -> bool: return _order(a) < _order(b))
	return all


func _order(soldier: Soldier) -> Array:
	return [int(not soldier.unit.is_elite), -soldier.level, String(soldier.unit.id), soldier.unit.get_instance_id()]


func _refresh() -> void:
	for box: Container in [rows, attack_grid, defense_grid, skill_box, worn_box, stock_box]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var all: Array[Soldier] = _sorted()
	var elites: int = all.filter(func(soldier: Soldier) -> bool: return soldier.unit.is_elite).size()
	var village: Village = _state.village
	numbers = {"정예": elites, "병사": all.size() - elites, "인구": village.people, "기술자": _state.builders.crew.eaters()}
	counts.tooltip_text = "농사 %d, 건물 %d" % [village.farmers(), village.workers]
	counts.queue_redraw()
	for i: int in all.size():
		if i == 0 or i == elites:
			_add_group("정예" if all[i].unit.is_elite else "일반 병사")
		var row: RosterRow = RosterRow.new(all[i], _state.where_is(all[i].unit))
		row.is_picked = all[i] == _picked
		row.pressed.connect(_pick.bind(all[i]), CONNECT_DEFERRED)
		rows.add_child(row)
	detail.visible = _picked != null
	if _picked != null:
		_fill_detail()


func _add_group(title: String) -> void:
	var heading: BookHeading = BookHeading.new()
	heading.text = title
	heading.is_small = true
	heading.custom_minimum_size = Vector2(0.0, 18.0)
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_child(heading)


func _pick(soldier: Soldier) -> void:
	_picked = soldier
	_refresh()


func _fill_detail() -> void:
	var unit: UnitData = _picked.unit
	for part: Control in [picture, grade_badge, hp_bar, exp_bar, places]:
		part.queue_redraw()
	name_label.text = unit.display_name
	name_label.add_theme_color_override(&"font_color", TrainingCard.GRADE_COLORS[unit.grade] if unit.is_elite else BookArt.PAPER)
	grade_badge.visible = unit.is_elite and unit.grade != Combat.Grade.NONE
	grade_badge.position.x = name_label.position.x + snappedf(BookArt.width_of(self, unit.display_name), Town.DOT) + 12.0
	var job: String = _state.where_is(unit)
	job_label.text = (unit.job if unit.is_elite else "일반 병사") + ("" if job.is_empty() else ", " + job)
	level_label.text = str(_picked.level)
	potential_label.text = str(_picked.potential)
	mana_box.visible = unit.mana_skill != null and UnitInfo.Item.MANA not in UnitInfo.HIDDEN
	mana_label.text = str(ceili(unit.mana_max))
	hp_label.text = "%d / %d" % [ceili(_picked.hp), ceili(unit.stats.max_hp)]
	exp_label.text = "%d / %d" % [floori(_picked.experience), ceili(_picked.rules.exp_for(_picked.level))]
	var values: Dictionary[String, String] = UnitInfo.stat_values(unit)
	_fill_stats(attack_grid, ATTACK_STATS, values)
	_fill_stats(defense_grid, DEFENSE_STATS, values)
	places.visible = UnitInfo.Item.PLACE not in UnitInfo.HIDDEN
	_fill_skills()
	gear_box.visible = unit.is_elite
	if gear_box.visible:
		_fill_gear()
	page.custom_minimum_size.y = maxf(skill_box.position.y + skill_box.get_combined_minimum_size().y, _gear_bottom() if gear_box.visible else 0.0)


func _fill_stats(grid: Container, icons: Dictionary[String, Texture2D], values: Dictionary[String, String]) -> void:
	for stat: String in icons:
		if stat in values:
			grid.add_child(StatCell.new(stat, values[stat], icons[stat]))


func _fill_skills() -> void:
	var unit: UnitData = _picked.unit
	var width: float = SKILL_WIDTH if unit.is_elite else FULL_WIDTH
	skill_heading.size.x = width
	skill_heading.queue_redraw()
	var is_shown: bool = UnitInfo.Item.SKILLS not in UnitInfo.HIDDEN
	for skill: SkillData in unit.skills if is_shown else []:
		skill_box.add_child(SkillCard.new(skill, 0, width))
	if unit.mana_skill != null and is_shown:
		skill_box.add_child(SkillCard.new(unit.mana_skill, ceili(unit.mana_max), width))
	for line: String in UnitInfo.plain_part([UnitInfo.Item.AURA, UnitInfo.Item.BODY], unit):
		var note: Label = Label.new()
		note.text = "\n".join(BookArt.wrap(self, line, width))
		note.add_theme_font_size_override(&"font_size", BookArt.SMALL)
		note.add_theme_color_override(&"font_color", BookArt.WORD)
		skill_box.add_child(note)


func _fill_gear() -> void:
	var unit: UnitData = _picked.unit
	# 정찰을 나간 정예에게는 줄 수 없다
	var is_away: bool = _state.scouting.any(func(mission: ScoutMission) -> bool: return unit in mission.squad)
	gear_heading.note = "%d / %d칸" % [unit.items.size(), UnitData.MAX_ITEMS]
	for i: int in UnitData.MAX_ITEMS:
		var item: ItemData = unit.items[i] if i < unit.items.size() else null
		_add_gear(worn_box, GearButton.new(item, is_away), _state.forge.take_back)
	var stock: Dictionary[ItemData, int] = {}
	for item: ItemData in _state.items:
		stock[item] = stock.get(item, 0) + 1
	stock_label.text = "정찰을 나가 있어 바꿀 수 없습니다" if is_away else ("남은 장비가 없습니다" if stock.is_empty() else "누르면 낍니다")
	stock_label.add_theme_color_override(&"font_color", BookArt.RED if is_away else BookArt.DIM)
	for item: ItemData in stock:
		_add_gear(stock_box, GearButton.new(item, is_away or not unit.can_equip(), stock[item]), _state.forge.give)


func _add_gear(box: Container, button: GearButton, action: Callable) -> void:
	box.add_child(button)
	# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	button.pressed.connect(func() -> void:
		action.call(button.item, _picked)
		_refresh()
		changed.emit(), CONNECT_DEFERRED)


func _gear_bottom() -> float:
	var lines: int = ceili(float(stock_box.get_child_count()) / STOCK_COLUMNS)
	return gear_box.position.y + stock_box.position.y + lines * (GearButton.STOCK_SIZE.y + stock_box.get_theme_constant(&"v_separation"))


func _draw() -> void:
	BookArt.frame(self, size)
	# 명단 쪽은 조금 더 어둡다
	BookArt.rect(self, 12.0, 68.0, 362.0, size.y - 80.0, BookArt.WOOD_DEEP)
	BookArt.rect(self, 374.0, 68.0, 2.0, size.y - 80.0, BookArt.INK)
	BookArt.text(self, "병력 명부", Vector2(42.0, 22.0), BookArt.SHINE)


func _draw_counts() -> void:
	var x: float = 0.0
	for title: String in numbers:
		BookArt.picture(counts, COUNT_ICONS[title], Vector2(x, 6.0))
		x += 36.0
		BookArt.text(counts, title, Vector2(x, 4.0), BookArt.WORD)
		x += BookArt.width_of(counts, title) + 10.0
		BookArt.text(counts, str(numbers[title]), Vector2(x, 4.0), BookArt.PAPER)
		x += BookArt.width_of(counts, str(numbers[title])) + 28.0


## 스크롤 막대의 자리와 끌기는 Godot이 하고, 모습만 도트에 맞춰 그린다
func _draw_scroll_bar(bar: VScrollBar) -> void:
	var inset: float = bar.get_theme_stylebox(&"scroll").content_margin_top
	var room: float = bar.size.y - inset * 2.0
	BookArt.rect(bar, 0.0, inset, bar.size.x, room, BookArt.INK)
	if bar.max_value > bar.page:
		var start: float = snappedf(room * bar.value / bar.max_value, Town.DOT)
		BookArt.plate(bar, Rect2(0.0, inset + start, bar.size.x, snappedf(room * bar.page / bar.max_value, Town.DOT)), BookArt.GOLD_DARK, BookArt.GOLD, BookArt.GOLD_LIGHT)


## 성문 앞에 선 모습. 정예는 등급 색, 병사는 금색 테두리를 두른다
func _draw_picture() -> void:
	var unit: UnitData = _picked.unit
	var box: Rect2 = Rect2(Vector2.ZERO, picture.size)
	BookArt.well(picture, box)
	picture.draw_texture_rect_region(TownGround.PICTURE, box.grow(-4.0), GATE, GATE_SHADE)
	if EliteArt.has(unit) or SoldierArt.has(unit):
		SoldierArt.draw_shadow(picture, FEET)
		if unit.is_elite:
			EliteArt.draw(picture, unit.id, FEET, SoldierArt.Way.S, SoldierArt.STAND)
		else:
			SoldierArt.draw(picture, unit.id, FEET, SoldierArt.Way.S, SoldierArt.STAND)
	else:
		picture.draw_rect(STAR_BOX.grow(2.0), BookArt.INK)
		picture.draw_rect(STAR_BOX, unit.color)
		TrainingCard.draw_unit(picture, unit, STAR_BOX)
	BookArt.ring(picture, box, TrainingCard.GRADE_COLORS[unit.grade] if unit.is_elite else BookArt.GOLD_DARK)


func _draw_grade() -> void:
	var color: Color = TrainingCard.GRADE_COLORS[_picked.unit.grade]
	var box: Rect2 = Rect2(Vector2.ZERO, grade_badge.size)
	grade_badge.draw_rect(box, BookArt.INK)
	grade_badge.draw_rect(box.grow(-2.0), color.darkened(0.62))
	BookArt.text(grade_badge, GuestCard.GRADE_NAMES[_picked.unit.grade], Vector2(0.0, 3.0), color, BookArt.SMALL, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


func _draw_hp() -> void:
	BookArt.bar(hp_bar, Rect2(Vector2.ZERO, hp_bar.size), _picked.hp / _picked.unit.stats.max_hp, BookArt.health_color(_picked))


func _draw_exp() -> void:
	BookArt.bar(exp_bar, Rect2(Vector2.ZERO, exp_bar.size), _picked.experience / ceilf(_picked.rules.exp_for(_picked.level)), BookArt.GOLD)


## 때리는 곳의 표. 줄은 땅에 섰을 때와 성벽 위에 섰을 때다
func _draw_places() -> void:
	var unit: UnitData = _picked.unit
	var hits: Dictionary[String, int] = {"땅에서": unit.hits, "성벽에서": unit.hits_from_wall if unit.hits_from_wall != 0 else unit.hits}
	var x: float = 78.0
	for place: Combat.Place in PLACES:
		BookArt.text(places, PLACES[place], Vector2(x - 8.0, 0.0), BookArt.DIM, BookArt.SMALL, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
		var y: float = 20.0
		for from: String in hits:
			var can_hit: bool = hits[from] & place != 0
			BookArt.well(places, Rect2(x, y, 44.0, 40.0), BookArt.SLOT if can_hit else BookArt.DEEP)
			if can_hit:
				BookArt.picture(places, PLACE_ICONS[place], Vector2(x + 8.0, y + 6.0))
			else:
				BookArt.rect(places, x + 16.0, y + 18.0, 12.0, 4.0, BookArt.DEEP_EDGE)
			y += 44.0
		x += 60.0
	BookArt.text(places, "땅에서", Vector2(2.0, 32.0), BookArt.WORD, BookArt.SMALL)
	BookArt.text(places, "성벽에서", Vector2(2.0, 76.0), BookArt.WORD, BookArt.SMALL)
