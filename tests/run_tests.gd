extends Node
## tests/test_*.gd를 모두 찾아 실행하고, 하나라도 실패하면 종료 코드 1로 끝낸다.
## 실행: godot_console --headless --path . res://tests/run_tests.tscn


func _ready() -> void:
	var failed: int = 0
	var total: int = 0
	for file: String in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		var case: TestCase = null
		if script != null and script.can_instantiate():
			case = script.new() as TestCase
		if case == null:
			failed += 1
			print("FAIL ", file, ": TestCase를 상속하지 않았거나 불러올 수 없음")
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if method_name.begins_with("test_"):
				await case.call(method_name)
		total += case.checks
		if case.checks == 0:
			case.failures.append("검사가 하나도 실행되지 않음")
		failed += case.failures.size()
		print("PASS " if case.failures.is_empty() else "FAIL ", file, " (검사 ", case.checks, "개)")
		for failure: String in case.failures:
			print("    - ", failure)
	print("검사 ", total, "개, 실패 ", failed, "개")
	get_tree().quit(1 if failed > 0 or total == 0 else 0)
