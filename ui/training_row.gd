class_name TrainingRow
extends HBoxContainer
## 훈련소 명단의 한 줄: 병사 한 명의 레벨, 체력, 잠재력과 훈련, 교관, 즐겨찾기 버튼.

signal favorite_pressed
signal train_pressed
signal teach_pressed

const FONT_SIZE: int = 22
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)
const HURT_COLOR: Color = Color(1.0, 0.55, 0.45)

var unit: UnitData
var star: Button
var train: Button
var teach: Button
var _soldier: Soldier


func _init(new_unit: UnitData, soldier: Soldier) -> void:
	unit = new_unit
	_soldier = soldier
	add_theme_constant_override(&"separation", 8)
	star = _button(44.0, favorite_pressed)
	_label(unit.display_name, 100.0)
	_label("Lv %d" % soldier.level, 66.0)
	var hp: Label = _label("%d/%d" % [ceili(soldier.hp), ceili(unit.stats.max_hp)], 104.0)
	hp.modulate = HURT_COLOR if soldier.health() < 100 else Color.WHITE
	_label("잠재력 %d" % soldier.potential, 112.0)
	train = _button(190.0, train_pressed)
	teach = _button(140.0, teach_pressed)
	tooltip_text = UnitInfo.text_of(unit, null, null, soldier)
	mouse_filter = Control.MOUSE_FILTER_PASS


## 누른 뒤에 버튼만 고친다. 줄을 새로 만들지 않아서 보던 자리가 그대로다.
func refresh(ground: TrainingGround, is_favorite: bool) -> void:
	var is_training: bool = unit in ground.trainees
	var is_teaching: bool = unit in ground.teachers
	star.text = "★" if is_favorite else "☆"
	star.set_pressed_no_signal(is_favorite)
	var cost: String = ", %d자리" % unit.slot_cost if unit.slot_cost > 1 else ""
	train.text = "훈련 중" if is_training else "훈련 (+%d%s)" % [roundi(ground.exp_of(unit)), cost]
	train.set_pressed_no_signal(is_training)
	train.disabled = not is_training and not ground.can_train(unit)
	teach.text = "교관" if is_teaching else "교관 (+%d%%)" % roundi(ground.rules.bonus_of(_soldier) * 100.0)
	teach.set_pressed_no_signal(is_teaching)
	teach.disabled = not is_teaching and not ground.can_teach(unit)


func _button(width: float, sends: Signal) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(width, 40.0)
	button.toggle_mode = true
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	button.add_theme_color_override(&"font_pressed_color", PICKED_COLOR)
	button.add_theme_color_override(&"font_hover_pressed_color", PICKED_COLOR)
	button.pressed.connect(func() -> void: sends.emit())
	add_child(button)
	return button


func _label(text: String, width: float) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	add_child(label)
	return label
