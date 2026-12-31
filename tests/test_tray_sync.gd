extends SceneTree

## Headless verification test for Phase 2: 3D Dice CSPRNG face alignment & DiceTray integration.

var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	print("=== DiceLock Phase 2 3D Sync Test Suite ===")
	_test_canonical_face_orientations()
	_test_animated_roll_settles_exact_face()
	_test_tray_instant_and_animated_sync()
	_test_main_scene_loads()

	print("")
	if _failures == 0:
		print("PASS: All %d Phase 2 assertions succeeded." % _checks)
		quit(0)
	else:
		printerr("FAIL: %d of %d assertions failed." % [_failures, _checks])
		quit(1)


func _assert(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _test_canonical_face_orientations() -> void:
	print("-> Testing canonical face orientations (faces 1..6 across yaws)...")
	var die := Dice3D.new()
	for face in range(1, 7):
		for yaw in [0.0, 0.45, -1.2, 2.75]:
			die.basis = Dice3D.get_basis_for_face(face, yaw)
			var detected := die.get_top_face()
			_assert(detected == face, "Face %d at yaw %.2f detected as %d" % [face, yaw, detected])
	die.free()


func _test_animated_roll_settles_exact_face() -> void:
	print("-> Testing animated 3D bounce/tumble settle accuracy for all 6 faces...")
	var vrng := RandomNumberGenerator.new()
	vrng.seed = 4242

	for face in range(1, 7):
		var die := Dice3D.new()
		var bounces := [0]
		die.bounce_impact.connect(func(_s: float, _surf: String) -> void: bounces[0] += 1)

		die.start_roll(face, Vector3(-2.0, 2.5, 2.0), Vector3(0.0, 0.0, 0.0), 0.25, 0.8, vrng)
		_assert(die.is_rolling, "Die should be rolling immediately after start_roll")

		# Step simulation at 60 FPS for 1.0 second
		for step in range(60):
			die._process(1.0 / 60.0)

		_assert(not die.is_rolling, "Die should finish rolling within duration for face %d" % face)
		_assert(bounces[0] == 3, "Die should emit 3 bounce impacts (got %d)" % bounces[0])
		_assert(die.get_top_face() == face, "Animated roll for face %d settled on %d" % [face, die.get_top_face()])
		die.free()


func _test_tray_instant_and_animated_sync() -> void:
	print("-> Testing DiceTray CSPRNG array sync (5 dice)...")
	var tray := DiceTray.new()
	root.add_child(tray)

	var rng := CSPRNG.new()
	var target := rng.roll_dice(5)

	# Instant mode check
	tray.roll_to_values(target, true)
	var actual := tray.get_current_top_faces()
	_assert(actual == target, "Instant tray faces %s != target %s" % [str(actual), str(target)])

	# Theme & skin switching smoke check
	tray.apply_theme(TrayThemeLibrary.TrayTheme.MIDNIGHT_SLATE)
	tray.apply_dice_skin(TrayThemeLibrary.DiceSkin.OBSIDIAN_GOLD)
	_assert(tray.current_theme == TrayThemeLibrary.TrayTheme.MIDNIGHT_SLATE, "Tray theme should update")
	_assert(tray.current_skin == TrayThemeLibrary.DiceSkin.OBSIDIAN_GOLD, "Dice skin should update")

	tray.queue_free()


func _test_main_scene_loads() -> void:
	print("-> Testing Main scene resource loads cleanly...")
	var packed: PackedScene = load("res://scenes/main.tscn")
	_assert(packed != null, "res://scenes/main.tscn must load as PackedScene")
	if packed != null:
		var inst := packed.instantiate()
		_assert(inst != null, "Main scene must instantiate cleanly")
		inst.free()
