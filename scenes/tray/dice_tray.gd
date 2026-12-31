class_name DiceTray
extends Node3D

## Cozy 3D wooden & felt tabletop dice tray that renders and rolls CSPRNG-synced dice.
## Standard PRNG is used ONLY for visual scatter/yaw/bounce variation — never for face values.

signal roll_started(target_values: PackedInt32Array)
signal roll_finished(settled_values: PackedInt32Array)
signal die_bounced(strength: float, surface: String)

const TRAY_INNER_W := 7.2
const TRAY_INNER_D := 4.0
const RAIL_THICKNESS := 0.42
const RAIL_HEIGHT := 0.62

var current_skin: TrayThemeLibrary.DiceSkin = TrayThemeLibrary.DiceSkin.IVORY
var current_theme: TrayThemeLibrary.TrayTheme = TrayThemeLibrary.TrayTheme.WALNUT_FELT

var _visual_rng := RandomNumberGenerator.new()
var _dice: Array[Dice3D] = []
var _settled_count: int = 0
var _expected_count: int = 0

var _wood_meshes: Array[MeshInstance3D] = []
var _felt_mesh: MeshInstance3D
var _desk_mesh: MeshInstance3D
var _emblem_label: Label3D
var _accent_meshes: Array[MeshInstance3D] = []
var _key_light: DirectionalLight3D
var _desk_lamp: SpotLight3D
var _world_env: WorldEnvironment
var _camera: Camera3D
var _camera_base_pos: Vector3 = Vector3(0.0, 11.1, 5.45)
var _felt_noise_tex: NoiseTexture2D
var _wood_noise_tex: NoiseTexture2D


func _ready() -> void:
	_visual_rng.randomize()
	_build_procedural_textures()
	_build_environment()
	_build_tray_geometry()
	_build_camera()
	apply_theme(current_theme)


func _build_procedural_textures() -> void:
	# Fine felt grain texture for subtle cozy textile roughness/bump
	var felt_noise := FastNoiseLite.new()
	felt_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	felt_noise.frequency = 0.14
	felt_noise.fractal_octaves = 3
	_felt_noise_tex = NoiseTexture2D.new()
	_felt_noise_tex.width = 256
	_felt_noise_tex.height = 256
	_felt_noise_tex.seamless = true
	_felt_noise_tex.as_normal_map = true
	_felt_noise_tex.bump_strength = 2.4
	_felt_noise_tex.noise = felt_noise

	# Subtle elongated wood grain texture for rails & desk surface
	var wood_noise := FastNoiseLite.new()
	wood_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	wood_noise.frequency = 0.035
	wood_noise.fractal_octaves = 4
	_wood_noise_tex = NoiseTexture2D.new()
	_wood_noise_tex.width = 256
	_wood_noise_tex.height = 256
	_wood_noise_tex.seamless = true
	_wood_noise_tex.as_normal_map = true
	_wood_noise_tex.bump_strength = 1.6
	_wood_noise_tex.noise = wood_noise


func _build_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.07, 0.06, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.90, 0.84, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_bloom = 0.10
	_world_env.environment = env
	add_child(_world_env)

	# Warm overhead key light casting soft shadows onto felt
	_key_light = DirectionalLight3D.new()
	_key_light.name = "KeyLight"
	_key_light.light_energy = 1.10
	_key_light.shadow_enabled = true
	_key_light.shadow_blur = 2.4
	_key_light.rotation_degrees = Vector3(-58.0, 28.0, 0.0)
	add_child(_key_light)

	# Cozy study desk-lamp spotlight creating warm center focus + natural outer falloff
	_desk_lamp = SpotLight3D.new()
	_desk_lamp.name = "DeskLamp"
	_desk_lamp.position = Vector3(-1.4, 7.6, 1.8)
	_desk_lamp.light_energy = 6.5
	_desk_lamp.spot_range = 20.0
	_desk_lamp.spot_angle = 44.0
	_desk_lamp.spot_attenuation = 1.35
	_desk_lamp.shadow_enabled = false
	add_child(_desk_lamp)
	_desk_lamp.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)

	# Subtle warm rim light for crisp specular glints on Obsidian & Brass dice
	var warm_rim := DirectionalLight3D.new()
	warm_rim.name = "WarmRimLight"
	warm_rim.light_color = Color(1.0, 0.88, 0.68, 1.0)
	warm_rim.light_energy = 0.42
	warm_rim.shadow_enabled = false
	warm_rim.rotation_degrees = Vector3(-28.0, 155.0, 0.0)
	add_child(warm_rim)

	# Subtle cool rim/fill light so dark dice skins still catch crisp edge highlights
	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.light_color = Color(0.78, 0.86, 1.0, 1.0)
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-35.0, -145.0, 0.0)
	add_child(fill)


func _build_tray_geometry() -> void:
	var tray_root := Node3D.new()
	tray_root.name = "TrayGeometry"
	add_child(tray_root)

	# Cozy surrounding desk surface so the tray rests naturally on a table
	_desk_mesh = MeshInstance3D.new()
	var desk_plane := PlaneMesh.new()
	desk_plane.size = Vector2(28.0, 20.0)
	_desk_mesh.mesh = desk_plane
	_desk_mesh.position = Vector3(0.0, -0.38, 0.0)
	_desk_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tray_root.add_child(_desk_mesh)

	# Felt bed (top surface sits cleanly at y = 0.0)
	_felt_mesh = MeshInstance3D.new()
	var felt_box := BoxMesh.new()
	felt_box.size = Vector3(TRAY_INNER_W, 0.16, TRAY_INNER_D)
	_felt_mesh.mesh = felt_box
	_felt_mesh.position = Vector3(0.0, -0.08, 0.0)
	_felt_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tray_root.add_child(_felt_mesh)

	# Embossed gold-foil "R.I.P. 123456" inscription at bottom-center beneath the padlock crest
	_emblem_label = Label3D.new()
	_emblem_label.name = "EmblemInscription"
	_emblem_label.text = "R.I.P. 123456"
	_emblem_label.font = DiceLockTheme.create_passphrase_font()
	_emblem_label.font_size = 44
	_emblem_label.outline_size = 0
	_emblem_label.pixel_size = 0.0036
	_emblem_label.shaded = true
	_emblem_label.position = Vector3(0.0, 0.003, 1.44)
	_emblem_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tray_root.add_child(_emblem_label)

	# Wooden base slab underneath the felt
	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(TRAY_INNER_W + RAIL_THICKNESS * 2.0, 0.24, TRAY_INNER_D + RAIL_THICKNESS * 2.0)
	base.mesh = base_box
	base.position = Vector3(0.0, -0.26, 0.0)
	tray_root.add_child(base)
	_wood_meshes.append(base)

	# 4 Wooden Perimeter Rails
	var rail_y := RAIL_HEIGHT * 0.5 - 0.14
	var long_rail := BoxMesh.new()
	long_rail.size = Vector3(TRAY_INNER_W + RAIL_THICKNESS * 2.0, RAIL_HEIGHT, RAIL_THICKNESS)

	var short_rail := BoxMesh.new()
	short_rail.size = Vector3(RAIL_THICKNESS, RAIL_HEIGHT, TRAY_INNER_D)

	var north := MeshInstance3D.new()
	north.mesh = long_rail
	north.position = Vector3(0.0, rail_y, -(TRAY_INNER_D * 0.5 + RAIL_THICKNESS * 0.5))
	tray_root.add_child(north)
	_wood_meshes.append(north)

	var south := MeshInstance3D.new()
	south.mesh = long_rail
	south.position = Vector3(0.0, rail_y, (TRAY_INNER_D * 0.5 + RAIL_THICKNESS * 0.5))
	tray_root.add_child(south)
	_wood_meshes.append(south)

	var west := MeshInstance3D.new()
	west.mesh = short_rail
	west.position = Vector3(-(TRAY_INNER_W * 0.5 + RAIL_THICKNESS * 0.5), rail_y, 0.0)
	tray_root.add_child(west)
	_wood_meshes.append(west)

	var east := MeshInstance3D.new()
	east.mesh = short_rail
	east.position = Vector3((TRAY_INNER_W * 0.5 + RAIL_THICKNESS * 0.5), rail_y, 0.0)
	tray_root.add_child(east)
	_wood_meshes.append(east)

	# 4 Metallic corner inlays + inner recessed gold trim frame around the felt well
	var corner_mesh := BoxMesh.new()
	corner_mesh.size = Vector3(RAIL_THICKNESS + 0.05, 0.05, RAIL_THICKNESS + 0.05)
	var cx := TRAY_INNER_W * 0.5 + RAIL_THICKNESS * 0.5
	var cz := TRAY_INNER_D * 0.5 + RAIL_THICKNESS * 0.5
	var cy := RAIL_HEIGHT - 0.125
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cap := MeshInstance3D.new()
			cap.mesh = corner_mesh
			cap.position = Vector3(sx * cx, cy, sz * cz)
			tray_root.add_child(cap)
			_accent_meshes.append(cap)

	# Sleek metallic inner lip lining the felt perimeter
	var trim_h := 0.035
	var trim_w := 0.045
	var trim_y := 0.016
	var long_trim := BoxMesh.new()
	long_trim.size = Vector3(TRAY_INNER_W + trim_w * 2.0, trim_h, trim_w)
	var short_trim := BoxMesh.new()
	short_trim.size = Vector3(trim_w, trim_h, TRAY_INNER_D)

	for sz_sign in [-1.0, 1.0]:
		var lt := MeshInstance3D.new()
		lt.mesh = long_trim
		lt.position = Vector3(0.0, trim_y, sz_sign * (TRAY_INNER_D * 0.5 + trim_w * 0.5))
		tray_root.add_child(lt)
		_accent_meshes.append(lt)

	for sx_sign in [-1.0, 1.0]:
		var st := MeshInstance3D.new()
		st.mesh = short_trim
		st.position = Vector3(sx_sign * (TRAY_INNER_W * 0.5 + trim_w * 0.5), trim_y, 0.0)
		tray_root.add_child(st)
		_accent_meshes.append(st)

	# Chamfered top rail bevel strips for handcrafted depth
	var bevel_long := BoxMesh.new()
	bevel_long.size = Vector3(TRAY_INNER_W + RAIL_THICKNESS * 1.65, 0.06, RAIL_THICKNESS * 0.68)
	var bevel_short := BoxMesh.new()
	bevel_short.size = Vector3(RAIL_THICKNESS * 0.68, 0.06, TRAY_INNER_D + RAIL_THICKNESS * 0.25)
	var bevel_y := RAIL_HEIGHT - 0.11

	for sz_sign in [-1.0, 1.0]:
		var bl := MeshInstance3D.new()
		bl.mesh = bevel_long
		bl.position = Vector3(0.0, bevel_y, sz_sign * (TRAY_INNER_D * 0.5 + RAIL_THICKNESS * 0.5))
		tray_root.add_child(bl)
		_wood_meshes.append(bl)

	for sx_sign in [-1.0, 1.0]:
		var bs := MeshInstance3D.new()
		bs.mesh = bevel_short
		bs.position = Vector3(sx_sign * (TRAY_INNER_W * 0.5 + RAIL_THICKNESS * 0.5), bevel_y, 0.0)
		tray_root.add_child(bs)
		_wood_meshes.append(bs)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "TrayCamera"
	_camera.fov = 40.0
	_camera.position = _camera_base_pos
	add_child(_camera)
	# Aim slightly toward -Z so the entire wooden tray sits cleanly centered
	# in the open space between the top passphrase card and the bottom action bar.
	_camera.look_at(Vector3(0.0, -0.1, -0.95), Vector3.UP)


func apply_theme(theme: TrayThemeLibrary.TrayTheme) -> void:
	current_theme = theme
	var mats := TrayThemeLibrary.create_tray_materials(theme)
	var wood_mat: Material = mats["wood"]
	var felt_mat: Material = mats["felt"]

	for m in _wood_meshes:
		m.material_override = wood_mat
	if _felt_mesh != null:
		_felt_mesh.material_override = felt_mat
	if _desk_mesh != null:
		var desk_mat := StandardMaterial3D.new()
		var bg: Color = mats["bg_color"]
		desk_mat.albedo_color = Color(bg.r * 1.45, bg.g * 1.45, bg.b * 1.45, 1.0)
		desk_mat.roughness = 0.85
		if _wood_noise_tex != null:
			desk_mat.normal_enabled = true
			desk_mat.normal_texture = _wood_noise_tex
			desk_mat.normal_scale = 0.2
			desk_mat.uv1_scale = Vector3(6.0, 2.0, 6.0)
		_desk_mesh.material_override = desk_mat
	for a in _accent_meshes:
		a.material_override = mats["accent"]
	if _emblem_label != null:
		var acc_mat: StandardMaterial3D = mats["accent"]
		var c := acc_mat.albedo_color
		_emblem_label.modulate = Color(c.r, c.g, c.b, 0.42)
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.background_color = mats["bg_color"]
	if _key_light != null:
		_key_light.light_color = mats["light_color"]
	if _desk_lamp != null:
		_desk_lamp.light_color = mats["light_color"]


func apply_dice_skin(skin: TrayThemeLibrary.DiceSkin) -> void:
	current_skin = skin
	for d in _dice:
		d.apply_skin(skin)


func _ensure_dice_count(count: int) -> void:
	while _dice.size() < count:
		var die := Dice3D.new()
		die.name = "Die_%d" % _dice.size()
		add_child(die)
		die.apply_skin(current_skin)
		die.bounce_impact.connect(_on_die_bounced)
		die.settled.connect(_on_die_settled)
		_dice.append(die)

	while _dice.size() > count:
		var extra: Dice3D = _dice.pop_back()
		extra.queue_free()


## Rolls the tray's 3D dice so they land on the exact CSPRNG `target_values` (1..6).
func roll_to_values(target_values: PackedInt32Array, instant: bool = false) -> void:
	if target_values.is_empty():
		return

	_ensure_dice_count(target_values.size())
	_settled_count = 0
	_expected_count = target_values.size()
	roll_started.emit(target_values)

	# Compute clean, readable, non-overlapping resting slots across the tray (1 row for <=5, 2 rows for 6..10)
	var count := target_values.size()
	var spacing := 1.24 if count <= 5 else 1.18
	var top_row_count := count if count <= 5 else int(ceil(float(count) * 0.5))
	var bottom_row_count := count - top_row_count

	for i in range(count):
		var face := clampi(target_values[i], 1, 6)
		var row_idx := 0 if i < top_row_count else 1
		var col_idx := i if row_idx == 0 else (i - top_row_count)
		var row_len := top_row_count if row_idx == 0 else bottom_row_count
		var start_x := -0.5 * float(row_len - 1) * spacing
		var base_z := 0.0 if bottom_row_count == 0 else (-0.84 if row_idx == 0 else 0.84)

		var jitter_x := _visual_rng.randf_range(-0.08, 0.08)
		var jitter_z := _visual_rng.randf_range(-0.22, 0.22) if bottom_row_count == 0 else _visual_rng.randf_range(-0.10, 0.10)
		var rest_pos := Vector3(start_x + float(col_idx) * spacing + jitter_x, 0.0, base_z + jitter_z)
		var rest_yaw := _visual_rng.randf_range(-0.28, 0.28) # Slight natural angle, still easy to read

		if instant:
			_dice[i].set_settled_instant(face, rest_pos, rest_yaw)
		else:
			var from_pos := Vector3(
				rest_pos.x - _visual_rng.randf_range(1.4, 2.2),
				_visual_rng.randf_range(2.2, 3.0),
				rest_pos.z + _visual_rng.randf_range(1.6, 2.4)
			)
			var duration := _visual_rng.randf_range(0.78, 1.04) + float(i) * 0.04
			_dice[i].start_roll(face, from_pos, rest_pos, rest_yaw, duration, _visual_rng)


## Returns the currently visible top faces of all dice in the tray.
func get_current_top_faces() -> PackedInt32Array:
	var out := PackedInt32Array()
	for d in _dice:
		out.append(d.get_top_face())
	return out


func is_any_rolling() -> bool:
	for d in _dice:
		if d.is_rolling:
			return true
	return false


func _on_die_bounced(strength: float, surface: String) -> void:
	die_bounced.emit(strength, surface)


func _on_die_settled(_face_value: int) -> void:
	_settled_count += 1
	if _settled_count >= _expected_count:
		roll_finished.emit(get_current_top_faces())
