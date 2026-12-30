class_name ForgeDesk
extends BuilderDesk
## 대장간 창: 한 명을 앉히고, 장비를 눌러 만들고, 남은 장비를 고른 뒤 정예를 눌러 끼운다. 낀 장비를 누르면 빠진다.
## 사람을 앉히는 칸은 건설소와 같다. 규칙은 docs/smithy.md

## 방어시설 갈래의 이름. 나머지 갈래는 재료의 이름이다
const DEFENSE: String = "방어시설"
## 아직 못 만드는 방어시설에 적는, 열리는 조건
const LOCKED: Dictionary[DefenseData.Opening, String] = {
	DefenseData.Opening.FORGE: "내일 열림", DefenseData.Opening.BUILDER: "목수나 석공 필요",
	DefenseData.Opening.SLIME: "점액 필요", DefenseData.Opening.IRON: "철 연구 필요",
}
const ELITE_SIZE: Vector2 = Vector2(150.0, 120.0)

@export var material_label: Label
@export var item_cards: Container
## 재료마다 장비를 나눠 본다. 얻은 적이 없는 재료는 숨긴다
@export var wood_tab: Button
@export var bone_tab: Button
@export var iron_tab: Button
@export var defense_tab: Button
@export var stock_box: Container
@export var elite_cards: Container

var _state: RunState
var _wearers: Array[UnitData] = []
## 끼우려고 고른 남은 장비. 없으면 null
var _picked: ItemData
## 보고 있는 장비의 재료
var _material: String = "나무"


func _ready() -> void:
	super()
	wood_tab.pressed.connect(_show_goods.bind("나무"))
	bone_tab.pressed.connect(_show_goods.bind("뼈"))
	iron_tab.pressed.connect(_show_goods.bind("철"))
	defense_tab.pressed.connect(_show_goods.bind(DEFENSE))


## workers: 모든 정예. wearers: 마을에 있는 모든 정예
func open_forge(state: RunState, workers: Array[UnitData], wearers: Array[UnitData]) -> void:
	skill = Crafter.Skill.SMITH
	_state = state
	_wearers = wearers
	_picked = null
	open(state.builders, workers, state.where_is)


func _refresh() -> void:
	super()
	for box: Container in [item_cards, stock_box, elite_cards]:
		_clear(box)
	var forge: Forge = _state.forge
	if _picked not in forge.stock:
		_picked = null
	material_label.text = "금화 %d   나무 %d   돌 %d   뼈 %d   철 %d   점액 %d" % [forge.village.gold, forge.village.wood, forge.village.stone, forge.village.bone, forge.village.iron, forge.village.slime]
	var idle: int = _state.builders.crew.idle_at(skill).size()
	var knows_bone: bool = forge.village.bone > 0 or forge.opened.any(func(item: ItemData) -> bool: return item.bone > 0)
	var knows_iron: bool = forge.village.iron > 0 or forge.opened.any(func(item: ItemData) -> bool: return item.iron > 0)
	bone_tab.visible = knows_bone
	iron_tab.visible = knows_iron
	defense_tab.visible = not forge.rules.defenses.is_empty()
	wood_tab.visible = knows_bone or knows_iron or defense_tab.visible
	if (_material == "뼈" and not knows_bone) or (_material == "철" and not knows_iron):
		_material = "나무"
	wood_tab.button_pressed = _material == "나무"
	bone_tab.button_pressed = _material == "뼈"
	iron_tab.button_pressed = _material == "철"
	defense_tab.button_pressed = _material == DEFENSE
	if _material == DEFENSE:
		_show_defenses(idle)
	for item: ItemData in forge.rules.items:
		if _material == DEFENSE or _material_of(item) != _material:
			continue
		var card: TradeCard = TradeCard.new(TradeCard.Picture.ITEM, item.display_name, _note_of(item), forge.can_make(item, idle), item.id)
		card.pressed.connect(_change.bind(_state.make_item.bind(item)), CONNECT_DEFERRED)
		item_cards.add_child(card)
	_fill_stock()
	for unit: UnitData in _wearers:
		elite_cards.add_child(_elite_box(unit))
	if idle == 0 and not forge.is_busy():
		hint_label.text = "대장간에 한 명을 앉혀야 만들 수 있습니다"
	elif _picked != null:
		hint_label.text = "%s: 낄 정예를 누르세요. 두 개까지 낍니다" % _picked.display_name
	else:
		hint_label.text = "남은 장비를 고르고 정예를 누르면 낍니다. 낀 장비를 누르면 빠집니다"


func _show_defenses(idle: int) -> void:
	for data: DefenseData in _state.forge.rules.defenses:
		var card: TradeCard = TradeCard.new(TradeCard.Picture.DEFENSE, data.display_name, _defense_note(data), _state.forge.can_make_defense(data, idle), data.id)
		card.pressed.connect(_change.bind(_state.make_defense.bind(data)), CONNECT_DEFERRED)
		item_cards.add_child(card)


## 가진 수와, 드는 것이나 못 만드는 까닭
func _defense_note(data: DefenseData) -> String:
	var forge: Forge = _state.forge
	var owned: int = forge.defenses.filter(func(one: Defense) -> bool: return one.data == data).size()
	var lines: PackedStringArray = ["가진 것 %d" % owned]
	if data.is_single_use:
		lines.append("1회용, %d개씩 만듦" % data.made_count)
	if forge.making_defense == data:
		lines.append("%d일 남음" % _state.forge_days_left())
	elif data not in forge.opened_defenses:
		lines.append(LOCKED[data.opens_with])
	else:
		var costs: PackedStringArray = []
		var needs: Dictionary[String, int] = {"금화": data.gold, "나무": data.wood, "돌": data.stone, "철": data.iron, "점액": data.slime}
		for need: String in needs:
			if needs[need] > 0:
				costs.append("%s %d" % [need, needs[need]])
		lines.append(" ".join(costs))
	return "\n".join(lines)


func _note_of(item: ItemData) -> String:
	var forge: Forge = _state.forge
	var last: String = "나무 %d 돌 %d" % [item.wood, item.stone]
	if item.bone > 0:
		last = "뼈 %d" % item.bone
	elif item.iron > 0:
		last = "철 %d" % item.iron
	if forge.making == item:
		last = "%d일 남음" % _state.forge_days_left()
	elif forge.is_locked(item):
		last = "마법사 필요" if item.opens_with_mage else "연구 필요"
	return "%s\n%s" % [effects_of(item), last]


## 끼우면 오르는 것. 하나에 한 줄씩
static func effects_of(item: ItemData) -> String:
	var effects: PackedStringArray = []
	for stat: StringName in item.bonus:
		effects.append("%s +%s" % [DayPaper.STAT_NAMES.get(stat, stat), UnitInfo._number(item.bonus[stat])])
	if item.bleed > 0.0:
		effects.append("출혈 확률 +%s%%" % UnitInfo._number(item.bleed))
	if item.weight > 0:
		effects.append("무게 +%d" % item.weight)
	return "\n".join(effects)


func _fill_stock() -> void:
	var counts: Dictionary[ItemData, int] = {}
	for item: ItemData in _state.forge.stock:
		counts[item] = counts.get(item, 0) + 1
	if counts.is_empty():
		var empty: Label = Label.new()
		empty.text = "남은 장비 없음"
		empty.add_theme_font_size_override(&"font_size", FONT_SIZE)
		stock_box.add_child(empty)
	for item: ItemData in counts:
		var button: Button = _button("%s %d" % [item.display_name, counts[item]])
		button.toggle_mode = true
		button.button_pressed = item == _picked
		button.add_theme_color_override(&"font_pressed_color", TradeCard.HOVER_COLOR)
		button.add_theme_color_override(&"font_hover_pressed_color", TradeCard.HOVER_COLOR)
		button.pressed.connect(_pick.bind(item), CONNECT_DEFERRED)
		stock_box.add_child(button)


static func _material_of(item: ItemData) -> String:
	if item.iron > 0:
		return "철"
	return "뼈" if item.bone > 0 else "나무"


func _show_goods(material: String) -> void:
	_material = material
	_refresh()


func _pick(item: ItemData) -> void:
	_picked = null if _picked == item else item
	_refresh()


## 정예의 그림과 장비 두 칸
func _elite_box(unit: UnitData) -> VBoxContainer:
	var soldier: Soldier = _state.roster.soldier_of(unit)
	var box: VBoxContainer = VBoxContainer.new()
	var card: TrainingCard = TrainingCard.new(unit, ELITE_SIZE, "", soldier)
	card.disabled = _picked != null and not unit.can_equip()
	card.pressed.connect(_equip.bind(soldier), CONNECT_DEFERRED)
	box.add_child(card)
	for i: int in UnitData.MAX_ITEMS:
		var item: ItemData = unit.items[i] if i < unit.items.size() else null
		var button: Button = _button(item.display_name if item != null else "-")
		button.disabled = item == null
		if item != null:
			button.pressed.connect(_change.bind(_state.forge.take_back.bind(item, soldier)), CONNECT_DEFERRED)
		box.add_child(button)
	return box


func _equip(soldier: Soldier) -> void:
	if _picked != null:
		_change(_state.forge.give.bind(_picked, soldier))


func _button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(ELITE_SIZE.x, 44.0)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	return button
