class_name RosterBook
extends PanelContainer
## 병력 명부 창: 살아 있는 모든 정예와 병사가 왼쪽에 아래로 쭉 서 있다. 누르면 오른쪽에 그 유닛의 능력치, 기술, 장비가 한눈에 나온다.

## 장비가 바뀌었다
signal changed
signal glossary_asked
signal closed

const FONT_SIZE: int = 32
## 능력치 표에 넣을 항목. 레벨과 체력은 위에 막대로 따로 보인다
const STATS: Array[UnitInfo.Item] = [UnitInfo.Item.MANA, UnitInfo.Item.ATTACK, UnitInfo.Item.DEFENSE, UnitInfo.Item.PENETRATION, UnitInfo.Item.SPEED, UnitInfo.Item.BLOCK]
const SKILLS: Array[UnitInfo.Item] = [UnitInfo.Item.SKILLS, UnitInfo.Item.AURA, UnitInfo.Item.BODY]

@export var count_label: Label
@export var rows: Container
@export var glossary_button: Button
@export var close_button: Button

@export_group("고른 유닛")
## 병력이 하나도 없으면 숨는다
@export var detail: Control
@export var picture: Control
@export var name_label: Label
@export var job_label: Label
@export var level_label: Label
@export var exp_bar: ProgressBar
@export var exp_label: Label
@export var hp_bar: ProgressBar
@export var hp_label: Label
@export var stat_grid: GridContainer
@export var place_label: RichTextLabel
@export var skill_label: RichTextLabel
## 정예를 골랐을 때만 보인다
@export var gear_box: Control
@export var worn_box: Container
@export var stock_label: Label
@export var stock_box: Container

var _state: RunState
var _picked: Soldier


func _ready() -> void:
	glossary_button.pressed.connect(glossary_asked.emit)
	close_button.pressed.connect(closed.emit)
	picture.draw.connect(func() -> void:
		if _picked != null:
			RosterRow.draw_picture(picture, _picked.unit, Rect2(Vector2.ZERO, picture.size)))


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
	for box: Container in [rows, stat_grid, worn_box, stock_box]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var all: Array[Soldier] = _sorted()
	var elites: int = all.filter(func(soldier: Soldier) -> bool: return soldier.unit.is_elite).size()
	var village: Village = _state.village
	count_label.text = "정예 %d   병사 %d   인구 %d   기술자 %d" % [elites, all.size() - elites, village.people, _state.builders.crew.eaters()]
	count_label.tooltip_text = "농사 %d, 건물 %d" % [village.farmers(), village.workers]
	for soldier: Soldier in all:
		var row: RosterRow = RosterRow.new(soldier, _doing(soldier.unit))
		row.is_picked = soldier == _picked
		row.pressed.connect(_pick.bind(soldier), CONNECT_DEFERRED)
		rows.add_child(row)
	detail.visible = _picked != null
	if _picked != null:
		_fill_detail()


## 지금 하는 일. 쉬는 정예는 직업을 적어서 목수나 마법사를 알아보게 한다
func _doing(unit: UnitData) -> String:
	var job: String = _state.where_is(unit)
	if job.is_empty():
		return unit.job if unit.is_elite else "쉬는 중"
	return job


func _pick(soldier: Soldier) -> void:
	_picked = soldier
	_refresh()


func _fill_detail() -> void:
	var unit: UnitData = _picked.unit
	picture.queue_redraw()
	name_label.text = unit.display_name
	name_label.add_theme_color_override(&"font_color", TrainingCard.GRADE_COLORS[unit.grade] if unit.is_elite else UnitInfo.TITLE_COLOR)
	var job: String = _state.where_is(unit)
	var about: PackedStringArray = ["%s %s" % [GuestCard.GRADE_NAMES.get(unit.grade, ""), unit.job] if unit.is_elite else "일반 병사"]
	if not job.is_empty():
		about.append(job)
	job_label.text = ", ".join(about)
	level_label.text = "레벨 %d   잠재력 %d" % [_picked.level, _picked.potential]
	exp_bar.max_value = ceilf(_picked.rules.exp_for(_picked.level))
	exp_bar.value = _picked.experience
	exp_label.text = "경험치 %d / %d" % [floori(_picked.experience), ceili(exp_bar.max_value)]
	hp_bar.max_value = unit.stats.max_hp
	hp_bar.value = _picked.hp
	hp_label.text = "체력 %d / %d" % [ceili(_picked.hp), ceili(unit.stats.max_hp)]
	_fill_stats()
	place_label.text = UnitInfo.part([UnitInfo.Item.PLACE], unit)
	skill_label.text = _with_big_names(UnitInfo.part(SKILLS, unit))
	gear_box.visible = unit.is_elite
	if gear_box.visible:
		_fill_gear()


## UnitInfo의 "이름 값   이름 값" 줄을 이름과 값의 표로 바꾼다. 가리기로 한 항목은 여기서도 빠진다.
func _fill_stats() -> void:
	for line: String in UnitInfo.plain_part(STATS, _picked.unit, _picked):
		for pair: String in line.split("   "):
			var parts: PackedStringArray = pair.rsplit(" ", true, 1)
			_add_cell(parts[0], UnitInfo.WORD_COLOR)
			var value: Label = _add_cell(parts[1], UnitInfo.NUMBER_COLORS.get(parts[0], Color.WHITE))
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _add_cell(text: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	label.add_theme_color_override(&"font_color", color)
	stat_grid.add_child(label)
	return label


## 기술의 이름이 있는 줄만 크게 적는다
static func _with_big_names(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		if "[lb]" in lines[i]:
			lines[i] = "[font_size=%d]%s[/font_size]" % [FONT_SIZE, lines[i]]
	return "\n".join(lines)


func _fill_gear() -> void:
	var unit: UnitData = _picked.unit
	# 정찰을 나간 정예에게는 줄 수 없다
	var is_away: bool = _state.scouting.any(func(mission: ScoutMission) -> bool: return unit in mission.squad)
	for i: int in UnitData.MAX_ITEMS:
		var item: ItemData = unit.items[i] if i < unit.items.size() else null
		if item == null:
			worn_box.add_child(_button("빈 자리", true, Callable()))
		else:
			worn_box.add_child(_button("%s  빼기" % item.display_name, is_away, _state.forge.take_back.bind(item, _picked)))
	var counts: Dictionary[ItemData, int] = {}
	for item: ItemData in _state.items:
		counts[item] = counts.get(item, 0) + 1
	stock_label.text = "정찰을 나가 있어 바꿀 수 없습니다" if is_away else ("남은 장비가 없습니다" if counts.is_empty() else "누르면 낍니다")
	for item: ItemData in counts:
		stock_box.add_child(_button("%s %d" % [item.display_name, counts[item]], is_away or not unit.can_equip(), _state.forge.give.bind(item, _picked)))


func _button(text: String, is_off: bool, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.disabled = is_off
	button.custom_minimum_size = Vector2(190.0, 48.0)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	if not is_off:
		# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		button.pressed.connect(func() -> void:
			action.call()
			_refresh()
			changed.emit(), CONNECT_DEFERRED)
	return button
