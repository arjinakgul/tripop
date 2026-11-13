extends Node
## Headless test runner:
##     godot --headless --path godot res://tests/tests.tscn
##
## Runs as a real scene rather than via --script so that autoloads are live and
## the tests exercise the same environment the game boots into. Exits non-zero
## if anything fails, so CI can gate on it.

const SUITES := [
	"res://tests/test_board_basics.gd",
	"res://tests/test_matching.gd",
	"res://tests/test_scoring.gd",
	"res://tests/test_specials.gd",
	"res://tests/test_flow.gd",
	"res://tests/test_theme.gd",
	"res://tests/test_continue.gd",
]

func _ready() -> void:
	var total_assertions := 0
	var all_failures: Array[String] = []
	var suite_count := 0
	var test_count := 0

	print("")
	print("Tripop — board logic suite (Godot %s)" % Engine.get_version_info()["string"])
	print("=".repeat(60))

	for path in SUITES:
		var script: GDScript = load(path)
		if script == null:
			all_failures.append("could not load suite %s" % path)
			continue
		suite_count += 1
		var suite: TestCase = script.new()
		var suite_name: String = path.get_file().get_basename()
		var suite_failures := 0
		var suite_tests := 0

		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			suite_tests += 1
			test_count += 1
			var failures_before := suite.failures.size()
			var assertions_before := suite.assertions
			suite.set_current("%s.%s" % [suite_name, name])
			suite.call(name)
			# A test that made no assertions almost certainly died part-way
			# through on a runtime error, which GDScript cannot raise to us.
			if suite.assertions == assertions_before:
				suite.failures.append("%s.%s: made no assertions (did it error out?)"
					% [suite_name, name])
			if suite.failures.size() > failures_before:
				suite_failures += suite.failures.size() - failures_before

		total_assertions += suite.assertions
		all_failures.append_array(suite.failures)
		var mark := "FAIL" if suite_failures > 0 else "ok  "
		print("  %s %-24s %2d tests, %3d assertions" % [mark, suite_name, suite_tests, suite.assertions])

	print("=".repeat(60))
	if all_failures.is_empty():
		print("PASSED — %d suites, %d tests, %d assertions" % [suite_count, test_count, total_assertions])
		print("")
		get_tree().quit(0)
	else:
		print("FAILED — %d failure(s) of %d assertions" % [all_failures.size(), total_assertions])
		print("")
		for f in all_failures:
			print("  * " + f)
		print("")
		get_tree().quit(1)
