class_name TownJobs
extends VBoxContainer
## 마을 왼쪽 위: 며칠째인지와 지금 하고 있는 일. 맨 위를 누르면 접히고 펴진다. 규칙은 docs/town-ui.md 5번

signal job_pressed(job: DayJob)
signal training_pressed

const LOOKS: Dictionary[DayJob.Kind, TownIcon.Look] = {
	DayJob.Kind.BUILD: TownIcon.Look.BUILDER, DayJob.Kind.REPAIR: TownIcon.Look.REPAIR, DayJob.Kind.MAKE: TownIcon.Look.FORGE,
	DayJob.Kind.SCOUT: TownIcon.Look.SCOUT, DayJob.Kind.RESEARCH: TownIcon.Look.RESEARCH, DayJob.Kind.STRANGER: TownIcon.Look.STRANGER,
}

@export var fold_button: Button
@export var rows_box: Container

var _title: String = ""


func _ready() -> void:
	fold_button.pressed.connect(_fold)


func show_jobs(state: RunState) -> void:
	_title = "%d일째 (웨이브까지 %d일)" % [state.day, state.days_left()]
	for old: Node in rows_box.get_children():
		rows_box.remove_child(old)
		old.queue_free()
	for job: DayJob in state.jobs:
		var row: TownJobRow = TownJobRow.of_job(job, LOOKS[job.kind])
		row.pressed.connect(job_pressed.emit.bind(job))
		rows_box.add_child(row)
	if state.training.places_left() < state.training.rules.daily_limit:
		var row: TownJobRow = TownJobRow.of_training(state.training)
		row.pressed.connect(training_pressed.emit)
		rows_box.add_child(row)
	_refresh()


func _fold() -> void:
	rows_box.visible = not rows_box.visible
	_refresh()


## 접었을 때는 몇 가지 일을 하고 있는지도 적는다. 하는 일이 없으면 접을 것도 없다.
func _refresh() -> void:
	var count: int = rows_box.get_child_count()
	fold_button.disabled = count == 0
	fold_button.text = _title
	if count > 0:
		fold_button.text += "  접기" if rows_box.visible else "  펴기 (%d)" % count
