class_name RosterBook
extends PanelContainer
## 병력 명부 창: 살아 있는 모든 정예와 병사를 카드로 보여준다. 카드를 누르면 오른쪽에 능력치가 나오고, 정예는 장비를 끼고 뺀다.

## 장비가 바뀌었다
signal changed
signal closed

const FONT_SIZE: int = 22
const CARD_SIZE: Vector2 = Vector2(140.0, 156.0)

@export var count_label: Label
@export var cards: Container
@export var info_label: RichTextLabel
## 정예를 골랐을 때만 보인다
@export var gear_box: Control
@export var worn_box: Container
@export var stock_label: Label
@export var stock_box: Container
@export var close_button: Button

var _state: RunState
var _picked: Soldier


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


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
	for box: Container in [cards, worn_box, stock_box]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var all: Array[Soldier] = _sorted()
	var elites: int = all.filter(func(soldier: Soldier) -> bool: return soldier.unit.is_elite).size()
	var village: Village = _state.village
	count_label.text = "정예 %d   병사 %d   인구 %d (농사 %d, 건물 %d)   기술자 %d" % [elites, all.size() - elites, village.people, village.farmers(), village.workers, _state.builders.crew.eaters()]
	for soldier: Soldier in all:
		var card: TrainingCard = TrainingCard.new(soldier.unit, CARD_SIZE, "Lv %d\n%s" % [soldier.level, _doing(soldier.unit)], soldier)
		card.is_picked = soldier == _picked
		card.pressed.connect(_pick.bind(soldier), CONNECT_DEFERRED)
		cards.add_child(card)
	info_label.text = "병력이 없습니다" if _picked == null else UnitInfo.styled(UnitInfo.text_of(_picked.unit, null, null, _picked))
	gear_box.visible = _picked != null and _picked.unit.is_elite
	if gear_box.visible:
		_fill_gear()


## 지금 하는 일. 쉬는 정예는 직업을 적어서 목수나 마법사를 알아보게 한다
func _doing(unit: UnitData) -> String:
	var job: String = _state.where_is(unit)
	if job.is_empty():
		return unit.job if unit.is_elite else "쉬는 중"
	return job


func _pick(soldier: Soldier) -> void:
	_picked = soldier
	_refresh()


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
	button.custom_minimum_size = Vector2(180.0, 48.0)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	if not is_off:
		# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		button.pressed.connect(func() -> void:
			action.call()
			_refresh()
			changed.emit(), CONNECT_DEFERRED)
	return button
