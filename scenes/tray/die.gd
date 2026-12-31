class_name Dice3D
extends Node3D

## A tactile 3D 6-sided die with physical bounce/tumble animation that ALWAYS settles
## onto the exact CSPRNG-chosen target face (1..6) with zero visual pop.
##
## Standard Western die layout (opposite faces sum to 7):
##   +Y = 1,  -Y = 6
##   +Z = 2,  -Z = 5
##   +X = 3,  -X = 4

signal bounce_impact(strength: float, surface: String)
signal settled(face_value: int)

const DIE_SIZE := 0.82
const HALF_SIZE := DIE_SIZE * 0.5
const PIP_RADIUS := 0.072
const PIP_OFFSET := 0.21

var target_face: int = 1
var is_rolling: bool = false

var _visual_root: Node3D
var _body_meshes: Array[MeshInstance3D] = []
var _pip_meshes: Array[MeshInstance3D] = []
var _rim_meshes: Array[MeshInstance3D] = []

# Roll trajectory state (visual-only physics kinematics synced to CSPRNG face)
var _elapsed: float = 0.0
var _duration: float = 0.95
var _start_pos: Vector3 = Vector3.ZERO
var _end_pos: Vector3 = Vector3.ZERO
var _arc_height: float = 1.6
var _bounce_height_1: float = 0.42
var _bounce_height_2: float = 0.14
var _start_quat: Quaternion = Quaternion.IDENTITY
var _end_quat: Quaternion = Quaternion.IDENTITY
var _spin_axis: Vector3 = Vector3.RIGHT
var _spin_turns: float = 2.0
var _bounced_1: bool = false
var _bounced_2: bool = false
var _bounced_3: bool = false


func _ready() -> void:
	_build_geometry()
	apply_skin(TrayThemeLibrary.DiceSkin.IVORY)


func _build_geometry() -> void:
	if _visual_root != null:
		return

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Beveled die body constructed from 3 overlapping rounded boxes + corner spheres
	# for soft, light-catching chamfered edges without needing an external .glb yet.
	var bevel := 0.075
	var inner := DIE_SIZE - bevel * 2.0

	var slabs := [
		Vector3(DIE_SIZE, inner, inner),
		Vector3(inner, DIE_SIZE, inner),
		Vector3(inner, inner, DIE_SIZE),
	]
	for sz in slabs:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = sz
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_visual_root.add_child(mi)
		_body_meshes.append(mi)

	# 12 beveled edges (cylinders) + 8 rounded corners (spheres)
	var edge_cyl_x := CylinderMesh.new()
	edge_cyl_x.top_radius = bevel
	edge_cyl_x.bottom_radius = bevel
	edge_cyl_x.height = inner
	edge_cyl_x.radial_segments = 12

	var corner_sphere := SphereMesh.new()
	corner_sphere.radius = bevel
	corner_sphere.height = bevel * 2.0
	corner_sphere.radial_segments = 12
	corner_sphere.rings = 6

	var edge_offset := HALF_SIZE - bevel
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			# Z-aligned edges
			var ez := MeshInstance3D.new()
			ez.mesh = edge_cyl_x
			ez.rotation_degrees = Vector3(90, 0, 0)
			ez.position = Vector3(sx * edge_offset, sy * edge_offset, 0.0)
			_visual_root.add_child(ez)
			_body_meshes.append(ez)

			# Y-aligned edges
			var ey := MeshInstance3D.new()
			ey.mesh = edge_cyl_x
			ey.position = Vector3(sx * edge_offset, 0.0, sy * edge_offset)
			_visual_root.add_child(ey)
			_body_meshes.append(ey)

			# X-aligned edges
			var ex := MeshInstance3D.new()
			ex.mesh = edge_cyl_x
			ex.rotation_degrees = Vector3(0, 0, 90)
			ex.position = Vector3(0.0, sx * edge_offset, sy * edge_offset)
			_visual_root.add_child(ex)
			_body_meshes.append(ex)

			for sz_sign in [-1.0, 1.0]:
				var cs := MeshInstance3D.new()
				cs.mesh = corner_sphere
				cs.position = Vector3(sx * edge_offset, sy * edge_offset, sz_sign * edge_offset)
				_visual_root.add_child(cs)
				_body_meshes.append(cs)

	# Build recessed-look 3D pips (subtle beveled collar + inset glossy pip) on all 6 faces
	var pip_mesh := SphereMesh.new()
	pip_mesh.radius = PIP_RADIUS * 0.92
	pip_mesh.height = PIP_RADIUS * 0.55
	pip_mesh.radial_segments = 16
	pip_mesh.rings = 8

	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = PIP_RADIUS * 1.14
	rim_mesh.bottom_radius = PIP_RADIUS * 1.14
	rim_mesh.height = 0.014
	rim_mesh.radial_segments = 16

	_add_face_pips(pip_mesh, rim_mesh, 1, Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)
	_add_face_pips(pip_mesh, rim_mesh, 6, Vector3.DOWN, Vector3.RIGHT, Vector3.BACK)
	_add_face_pips(pip_mesh, rim_mesh, 2, Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	_add_face_pips(pip_mesh, rim_mesh, 5, Vector3.FORWARD, Vector3.LEFT, Vector3.UP)
	_add_face_pips(pip_mesh, rim_mesh, 3, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_add_face_pips(pip_mesh, rim_mesh, 4, Vector3.LEFT, Vector3.BACK, Vector3.UP)


func _add_face_pips(pip_mesh: Mesh, rim_mesh: Mesh, value: int, normal: Vector3, u_axis: Vector3, v_axis: Vector3) -> void:
	var coords := _get_pip_coords(value)
	var face_basis := Basis(u_axis, normal, v_axis).orthonormalized()

	for c in coords:
		var rim := MeshInstance3D.new()
		rim.mesh = rim_mesh
		rim.position = normal * (HALF_SIZE - 0.004) + u_axis * (c.x * PIP_OFFSET) + v_axis * (c.y * PIP_OFFSET)
		rim.basis = face_basis
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(rim)
		_rim_meshes.append(rim)

		var pip := MeshInstance3D.new()
		pip.mesh = pip_mesh
		pip.position = normal * (HALF_SIZE + 0.002) + u_axis * (c.x * PIP_OFFSET) + v_axis * (c.y * PIP_OFFSET)
		pip.basis = face_basis
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(pip)
		_pip_meshes.append(pip)


static func _get_pip_coords(value: int) -> Array[Vector2]:
	match value:
		1:
			return [Vector2(0, 0)]
		2:
			return [Vector2(-1, -1), Vector2(1, 1)]
		3:
			return [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)]
		4:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)]
		6:
			return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
		_:
			return [Vector2(0, 0)]


func apply_skin(skin: TrayThemeLibrary.DiceSkin) -> void:
	var mats := TrayThemeLibrary.create_dice_materials(skin)
	var body_mat: StandardMaterial3D = mats["body"]
	var pip_mat: StandardMaterial3D = mats["pip"]
	var rim_mat: StandardMaterial3D = mats["rim"]
	for mi in _body_meshes:
		mi.material_override = body_mat
	for mi in _pip_meshes:
		mi.material_override = pip_mat
	for mi in _rim_meshes:
		mi.material_override = rim_mat


## Returns the exact canonical Basis that places `face` (1..6) facing straight up (+Y).
static func get_basis_for_face(face: int, yaw_radians: float = 0.0) -> Basis:
	var face_basis := Basis.IDENTITY
	match face:
		1: # +Y is already up
			face_basis = Basis.IDENTITY
		6: # -Y -> +Y
			face_basis = Basis(Vector3.RIGHT, PI)
		2: # +Z -> +Y
			face_basis = Basis(Vector3.RIGHT, -PI * 0.5)
		5: # -Z -> +Y
			face_basis = Basis(Vector3.RIGHT, PI * 0.5)
		3: # +X -> +Y
			face_basis = Basis(Vector3.BACK, PI * 0.5)
		4: # -X -> +Y
			face_basis = Basis(Vector3.BACK, -PI * 0.5)
		_:
			face_basis = Basis.IDENTITY

	return (Basis(Vector3.UP, yaw_radians) * face_basis).orthonormalized()


## Returns which face (1..6) is currently pointing closest to world +Y.
func get_top_face() -> int:
	var b := global_transform.basis if is_inside_tree() else transform.basis
	var local_up := b.inverse() * Vector3.UP
	var axes := {
		1: Vector3.UP,
		6: Vector3.DOWN,
		2: Vector3.BACK,
		5: Vector3.FORWARD,
		3: Vector3.RIGHT,
		4: Vector3.LEFT,
	}
	var best_face := 1
	var best_dot := -2.0
	for face in axes.keys():
		var d: float = local_up.dot(axes[face])
		if d > best_dot:
			best_dot = d
			best_face = face
	return best_face


## Immediately snaps the die to its settled resting position & CSPRNG face (Turbo/Instant mode).
func set_settled_instant(face: int, rest_pos: Vector3, yaw_radians: float = 0.0) -> void:
	target_face = clampi(face, 1, 6)
	is_rolling = false
	position = Vector3(rest_pos.x, HALF_SIZE, rest_pos.z)
	basis = get_basis_for_face(target_face, yaw_radians)
	settled.emit(target_face)


## Starts a smooth, physically grounded 3-bounce throw that lands cleanly on `face`.
func start_roll(
	face: int,
	from_pos: Vector3,
	to_pos: Vector3,
	yaw_radians: float,
	roll_duration: float,
	visual_rng: RandomNumberGenerator
) -> void:
	target_face = clampi(face, 1, 6)
	is_rolling = true
	_elapsed = 0.0
	_duration = maxf(0.35, roll_duration)

	_start_pos = from_pos
	_end_pos = Vector3(to_pos.x, HALF_SIZE, to_pos.z)
	_arc_height = visual_rng.randf_range(1.45, 2.05)
	_bounce_height_1 = visual_rng.randf_range(0.34, 0.52)
	_bounce_height_2 = visual_rng.randf_range(0.10, 0.18)

	_end_quat = get_basis_for_face(target_face, yaw_radians).get_rotation_quaternion()
	var rand_axis := Vector3(
		visual_rng.randf_range(-1.0, 1.0),
		visual_rng.randf_range(-0.4, 0.4),
		visual_rng.randf_range(-1.0, 1.0)
	).normalized()
	if rand_axis.length_squared() < 0.01:
		rand_axis = Vector3.RIGHT
	_spin_axis = rand_axis
	_spin_turns = float(visual_rng.randi_range(2, 3))
	_start_quat = Quaternion(_spin_axis, visual_rng.randf_range(0.0, TAU)) * _end_quat

	_bounced_1 = false
	_bounced_2 = false
	_bounced_3 = false

	position = _start_pos
	basis = Basis(_start_quat)


func _process(delta: float) -> void:
	if not is_rolling:
		return

	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)

	# Horizontal travel eases out smoothly (friction on felt)
	var horiz_t := 1.0 - pow(1.0 - t, 2.4)
	var x := lerpf(_start_pos.x, _end_pos.x, horiz_t)
	var z := lerpf(_start_pos.z, _end_pos.z, horiz_t)

	# Vertical 3-phase parabolic bounce curve:
	# [0.00..0.52] initial throw -> first impact
	# [0.52..0.78] bounce 1 -> second impact
	# [0.78..0.94] bounce 2 -> third settle impact
	# [0.94..1.00] micro-settle onto felt
	var y := HALF_SIZE
	if t < 0.52:
		var u := t / 0.52
		y = lerpf(_start_pos.y, HALF_SIZE, u * u) + sin(u * PI) * _arc_height
	elif t < 0.78:
		if not _bounced_1:
			_bounced_1 = true
			bounce_impact.emit(1.0, "felt")
		var u := (t - 0.52) / 0.26
		y = HALF_SIZE + sin(u * PI) * _bounce_height_1
	elif t < 0.94:
		if not _bounced_2:
			_bounced_2 = true
			bounce_impact.emit(0.55, "felt")
		var u := (t - 0.78) / 0.16
		y = HALF_SIZE + sin(u * PI) * _bounce_height_2
	else:
		if not _bounced_3:
			_bounced_3 = true
			bounce_impact.emit(0.25, "felt")
		y = HALF_SIZE

	position = Vector3(x, y, z)

	# Rotation: rapid 3D tumble that decays smoothly into exact CSPRNG _end_quat
	var spin_decay := pow(1.0 - t, 2.2)
	var extra_angle := spin_decay * _spin_turns * TAU
	var spin_q := Quaternion(_spin_axis, extra_angle)
	var current_q := (spin_q * _end_quat).normalized()
	basis = Basis(current_q)

	if t >= 1.0:
		is_rolling = false
		position = _end_pos
		basis = Basis(_end_quat)
		settled.emit(target_face)
