class_name BuilderDesk
extends PanelContainer
## 건설소 창: 배정한 사람 네 칸만 보여준다. 빈 칸을 누르면 한 명이 오고, 쉬는 사람을 누르면 돌아간다.
## 수리는 마을의 성벽을, 건설은 빈터를 눌러서 한다 (WorkNote).

signal closed

@export var slots: Container
@export var hint_label: Label
@export var close_button: Button

var _builders: Builders


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(builders: Builders) -> void:
	_builders = builders
	show()
	_refresh()


func _refresh() -> void:
	for child: Node in slots.get_children():
		slots.remove_child(child)
		child.queue_free()
	var buildings: Buildings = _builders.buildings
	var total: int = _builders.total()
	var busy: int = total - maxi(_builders.idle(), 0)
	for i: int in buildings.village.rules.workers_per_building:
		var slot: WorkerSlot = WorkerSlot.new(i < total, i < busy)
		slot.disabled = i < busy or (i >= total and not buildings.can_add(Buildings.Kind.BUILDER))
		var action: Callable = buildings.remove if i < total else buildings.add
		# 누른 칸은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		slot.pressed.connect(func() -> void:
			action.call(Buildings.Kind.BUILDER)
			_refresh(), CONNECT_DEFERRED)
		slots.add_child(slot)
	hint_label.text = "빈 자리를 누르면 농사짓던 사람이 옵니다" if buildings.can_add(Buildings.Kind.BUILDER) or total > 0 else "농사짓는 사람이 없습니다"
