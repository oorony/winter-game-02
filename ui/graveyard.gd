class_name Graveyard
extends PanelContainer
## 묘지 창: 이번 판에 죽은 유닛의 비석을 모두 보여준다. 나중에 죽은 유닛이 앞에 온다.

signal closed

@export var count_label: Label
@export var stones: Container
@export var close_button: Button


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(graves: Array[Grave]) -> void:
	for child: Node in stones.get_children():
		stones.remove_child(child)
		child.queue_free()
	for i: int in range(graves.size() - 1, -1, -1):
		stones.add_child(GraveStone.new(graves[i]))
	count_label.text = "%d명" % graves.size() if not graves.is_empty() else "아직 죽은 유닛이 없습니다"
	show()
