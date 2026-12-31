extends SceneTree

## Headless verification test for Phase 4: Procedural TrayAudio synthesis, mute control,
## and DiceTray procedural wood/felt normal maps + camera settle polish.

var _failures: int = 0
var _checks: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	print("=== DiceLock Phase 4 Audio & Polish Test Suite ===")
	_test_tray_audio_synthesis()
	_test_tray_procedural_textures()

	print("")
	if _failures == 0:
		print("PASS: All %d Phase 4 assertions succeeded." % _checks)
		quit(0)
	else:
		printerr("FAIL: %d of %d assertions failed." % [_failures, _checks])
		quit(1)
	return true


func _assert(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("  [FAIL] %s" % message)


func _test_tray_audio_synthesis() -> void:
	print("-> Testing TrayAudio procedural WAV synthesis for all 4 dice skins...")
	var audio := TrayAudio.new()
	root.add_child(audio)

	for skin_id in range(4):
		var skin := skin_id as TrayThemeLibrary.DiceSkin
		_assert(audio._bounce_streams.has(skin), "TrayAudio should synthesize bounce for skin %d" % skin_id)
		var variants: Array = audio._bounce_streams[skin]
		_assert(variants.size() == 3, "Bounce for skin %d should have 3 distinct variations" % skin_id)
		var wav: AudioStreamWAV = variants[0]
		_assert(wav != null and wav.data.size() > 1000, "Bounce WAV for skin %d must contain PCM data" % skin_id)

	_assert(audio._wood_knock_stream != null and audio._wood_knock_stream.data.size() > 1000, "Wood knock WAV must be synthesized")
	_assert(audio._chime_stream != null and audio._chime_stream.data.size() > 1000, "Copy chime WAV must be synthesized")
	_assert(audio._tick_stream != null and audio._tick_stream.data.size() > 500, "UI tick WAV must be synthesized")

	audio.set_muted(false)
	audio.play_bounce(0.8, TrayThemeLibrary.DiceSkin.BRUSHED_BRASS)
	audio.play_copy_chime()
	audio.play_ui_tick()
	audio.set_muted(true)
	_assert(audio.muted == true, "TrayAudio mute state should persist")
	audio.queue_free()


func _test_tray_procedural_textures() -> void:
	print("-> Testing DiceTray procedural wood/felt normal maps & desk surface...")
	var tray := DiceTray.new()
	root.add_child(tray)
	_assert(tray._felt_noise_tex != null, "Felt procedural NoiseTexture2D should exist")
	_assert(tray._wood_noise_tex != null, "Wood procedural NoiseTexture2D should exist")
	_assert(tray._desk_mesh != null, "Cozy desk surface mesh should exist")
	_assert(tray._desk_lamp != null, "DeskLamp SpotLight3D should exist")
	_assert(tray._accent_meshes.size() == 8, "Tray should have 4 corner inlays + 4 inner metallic trim bars")
	_assert(tray._felt_mesh.material_override is ShaderMaterial, "Felt should use procedural ShaderMaterial")
	_assert(tray._wood_meshes[0].material_override is ShaderMaterial, "Wood rails should use procedural ShaderMaterial")

	var ui_theme := DiceLockTheme.build_theme()
	_assert(ui_theme != null and ui_theme.default_font != null, "DiceLockTheme should build custom Theme cleanly")
	tray.queue_free()
