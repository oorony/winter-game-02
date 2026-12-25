class_name TestCase
extends RefCounted
## 테스트의 부모. tests/test_*.gd가 상속하고, test_로 시작하는 함수를 만들면 자동으로 실행된다.

var failures: Array[String] = []
var checks: int = 0


func check(passed: bool, description: String) -> void:
	checks += 1
	if not passed:
		failures.append(description)


func check_near(actual: float, expected: float, tolerance: float, description: String) -> void:
	check(absf(actual - expected) <= tolerance, "%s (기대 %.2f, 실제 %.2f)" % [description, expected, actual])
