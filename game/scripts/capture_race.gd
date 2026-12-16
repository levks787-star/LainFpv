extends Node

func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(16)
	var race := get_tree().get_first_node_in_group("race")
	if race == null or not race.has_method("preview"):
		print("RACE SHOT FAIL race")
		get_tree().quit(1)
		return
	race.call("preview")
	await _frames(10)
	DirAccess.make_dir_recursive_absolute("/tmp/lainfpv-race")
	if not await _save("/tmp/lainfpv-race/fpv.png"):
		return
	if race.has_method("show_sample_results"):
		race.call("show_sample_results")
	await _frames(8)
	if not await _save("/tmp/lainfpv-race/results.png"):
		return
	print("RACE SHOTS DONE")
	get_tree().quit(0)

func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame

func _save(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_width() < 16:
		print("SHOT FAIL ", path)
		get_tree().quit(1)
		return false
	var err := image.save_png(path)
	if err != OK:
		print("SHOT FAIL ", path, " ", err)
		get_tree().quit(1)
		return false
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
	return true
