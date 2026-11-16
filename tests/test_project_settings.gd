extends GutTest
## Guards project settings fixed by ADRs 0001 and 0004, so they cannot drift
## through an accidental change in the editor.

const ORIENTATION_SENSOR_LANDSCAPE: int = 4
const REQUIRED_ACTIONS: Array[StringName] = [
	&"select",
	&"command_move",
	&"camera_pan",
	&"camera_zoom_in",
	&"camera_zoom_out",
	&"pause",
	&"toggle_debug_overlay",
]


func test_renderer_is_mobile() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile")


func test_etc2_astc_import_enabled_for_android() -> void:
	assert_true(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc"))


func test_orientation_is_sensor_landscape() -> void:
	assert_eq(
		ProjectSettings.get_setting("display/window/handheld/orientation"),
		ORIENTATION_SENSOR_LANDSCAPE
	)


func test_untyped_declarations_are_errors() -> void:
	assert_eq(ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration"), 2)


func test_main_scene_exists() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_true(ResourceLoader.exists(main_scene), "main scene missing: %s" % main_scene)


func test_abstract_input_actions_exist() -> void:
	for action: StringName in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "missing input action: %s" % action)
