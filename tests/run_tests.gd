extends SceneTree
## Minimal headless test runner (no add-ons).
## Run from the project folder:   godot --headless -s tests/run_tests.gd
## Only some files:                godot --headless -s tests/run_tests.gd -- room1   (file name contains "room1")
## Exit code 0 = all passed, 1 = at least one failure.
##
## Every file tests/test_*.gd must extend TestCase; every method whose name starts with
## "test_" is run on a fresh instance.

const TESTS_DIR := "res://tests"


func _initialize() -> void:
	# Autoloads are added to the tree on the first frame, so wait for it before running tests.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var passed := 0
	var failed := 0
	for file_name in _test_files():
		var script: GDScript = load(TESTS_DIR.path_join(file_name))
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test_case: TestCase = script.new()
			test_case.call(method_name)
			if test_case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL  %s :: %s" % [file_name, method_name])
				for failure in test_case.failures:
					print("      " + failure)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_files() -> PackedStringArray:
	var files := PackedStringArray()
	var only := OS.get_cmdline_user_args()
	for file_name in DirAccess.get_files_at(TESTS_DIR):
		if not only.is_empty() and not Array(only).any(func(s: String) -> bool: return file_name.contains(s)):
			continue
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			files.append(file_name)
	files.sort()
	return files
