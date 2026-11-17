extends GutTest
## Enforces CLAUDE.md rules 1 and 4 mechanically: code under src/sim/ must not touch the
## scene tree, input, engine time or any randomness other than GameRng.

const SIM_ROOT: String = "res://src/sim"
const FORBIDDEN: Dictionary[String, String] = {
	"\\b(randi|randf|randi_range|randf_range|randfn|randomize|seed)\\s*\\(": "global random function",
	"\\bRandomNumberGenerator\\b": "engine RNG (use GameRng)",
	"\\b(Time|OS|Engine|Input|DisplayServer)\\s*\\.": "engine singleton",
	"\\bextends\\s+(Node|Node2D|Node3D|Control|CanvasItem)\\b": "Node subclass",
	"\\bget_tree\\s*\\(": "scene tree access",
}


func _collect_scripts(dir_path: String, into: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	assert_not_null(dir, "cannot open %s" % dir_path)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			into.append(dir_path.path_join(file))
	for sub: String in dir.get_directories():
		_collect_scripts(dir_path.path_join(sub), into)


func _strip_comment(line: String) -> String:
	var hash_index: int = line.find("#")
	return line if hash_index < 0 else line.substr(0, hash_index)


func test_sim_code_has_no_forbidden_dependencies() -> void:
	var scripts: Array[String] = []
	_collect_scripts(SIM_ROOT, scripts)
	assert_gt(scripts.size(), 0, "no scripts found under %s" % SIM_ROOT)

	var patterns: Dictionary[RegEx, String] = {}
	for pattern: String in FORBIDDEN:
		patterns[RegEx.create_from_string(pattern)] = FORBIDDEN[pattern]

	for path: String in scripts:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var code: String = _strip_comment(lines[i])
			for regex: RegEx in patterns:
				if regex.search(code) != null:
					fail_test("%s:%d uses %s: %s" % [path, i + 1, patterns[regex], lines[i].strip_edges()])


## Rule data comes from the match (state.rules), loaded once. A catalog fetched with
## load_default() in the middle of the rules is read from disk again on every call, because
## nothing else holds it. Only GameRules itself may load the files.
func test_sim_code_takes_rule_data_from_the_match() -> void:
	var scripts: Array[String] = []
	_collect_scripts(SIM_ROOT, scripts)
	var direct_load: RegEx = RegEx.create_from_string("\\b(?!GameRules\\b)\\w+\\.load_default\\s*\\(")
	for path: String in scripts:
		if path.get_file() == "game_rules.gd":
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			if direct_load.search(_strip_comment(lines[i])) != null:
				fail_test("%s:%d loads rule data itself: %s" % [path, i + 1, lines[i].strip_edges()])
	pass_test("no direct loads")
