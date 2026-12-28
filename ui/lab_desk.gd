class_name LabDesk
extends PanelContainer
## 연구소 창: 마법사가 알아서 연구하므로 누가 얼마나 자라는지 보기만 한다. 다른 일을 하는 마법사는 어둡게 보인다.

signal closed

const CARD_SIZE: Vector2 = Vector2(168.0, 190.0)

@export var cards: Container
## 마법사가 없을 때만 보인다
@export var empty_label: Label
@export var close_button: Button


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(state: RunState) -> void:
	for child: Node in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	var mages: Array[Soldier] = state.lab.mages()
	for mage: Soldier in mages:
		var job: String = state.where_is(mage.unit)
		var today: String = "오늘 +%d" % roundi(state.lab.exp_of(mage)) if job.is_empty() else job
		var card: TrainingCard = TrainingCard.new(mage.unit, CARD_SIZE, "Lv %d\n경험치 %d/%d\n%s" % [mage.level, floori(mage.experience), ceili(mage.rules.exp_for(mage.level)), today], mage)
		card.disabled = not job.is_empty()
		card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		cards.add_child(card)
	empty_label.visible = mages.is_empty()
	show()
