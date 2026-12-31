class_name TrayThemeLibrary
extends RefCounted

## Provides studio-grade PBR & procedural shader materials for DiceLock's
## 3D dice skins and cozy wooden/felt tabletop trays (zero external texture bloat).

enum DiceSkin {
	IVORY,
	BRUSHED_BRASS,
	OBSIDIAN_GOLD,
	CRIMSON_ENAMEL,
}

enum TrayTheme {
	WALNUT_FELT,
	MIDNIGHT_SLATE,
	COZY_OAK,
	OBSIDIAN_GOLD,
}

const _WOOD_SHADER_CODE := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 color_light : source_color = vec3(0.32, 0.20, 0.12);
uniform vec3 color_dark : source_color = vec3(0.18, 0.10, 0.06);
uniform float roughness_base : hint_range(0.1, 1.0) = 0.44;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.02;
uniform float grain_scale = 5.5;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_wood = vec2(world_pos.x * 0.45 + world_pos.z * 0.22, world_pos.z * 1.9 + world_pos.y * 1.4);
	float n = noise(uv_wood * 2.2) * 0.65 + noise(uv_wood * 6.5) * 0.35;
	float rings = sin((uv_wood.y * grain_scale) + n * 4.2) * 0.5 + 0.5;
	float fibers = noise(vec2(uv_wood.x * 28.0, uv_wood.y * 3.0));
	float grain = clamp(mix(rings, fibers, 0.25), 0.0, 1.0);

	ALBEDO = mix(color_dark, color_light, grain);
	ROUGHNESS = clamp(roughness_base + (1.0 - grain) * 0.14, 0.15, 0.92);
	METALLIC = metallic_base;
}
"""

const _FELT_SHADER_CODE := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 felt_color : source_color = vec3(0.11, 0.28, 0.20);
uniform vec3 sheen_color : source_color = vec3(0.20, 0.44, 0.33);
uniform vec3 border_color : source_color = vec3(0.76, 0.60, 0.30);
uniform vec2 tray_half_size = vec2(3.6, 2.0);

varying vec3 local_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.1, 289.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Fine textile weave micro-grain
	float weave = noise(local_pos.xz * 42.0) * 0.6 + noise(local_pos.xz * 110.0) * 0.4;
	// Subtle Fresnel velvet sheen at grazing view angles
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	// Soft vignette toward tray rails
	vec2 norm_p = abs(local_pos.xz) / tray_half_size;
	float edge_dist = max(norm_p.x, norm_p.y);
	float rail_ao = smoothstep(0.78, 1.0, edge_dist) * 0.28;

	// Subtle inlaid gold/accent double-border line inset from the rails
	float border_x = abs(abs(local_pos.x) - (tray_half_size.x - 0.22));
	float border_z = abs(abs(local_pos.z) - (tray_half_size.y - 0.22));
	float on_border = 0.0;
	if (abs(local_pos.x) <= tray_half_size.x - 0.20 && abs(local_pos.z) <= tray_half_size.y - 0.20) {
		float line_d = min(border_x, border_z);
		on_border = 1.0 - smoothstep(0.010, 0.022, line_d);
	}

	// Embossed vintage padlock crest positioned at bottom-center of the felt (always visible below the dice)
	vec2 crest_center = vec2(0.0, 1.24);
	vec2 ep = local_pos.xz - vec2(0.0, 1.12);
	// Sleek horizontal oval crest ring framing padlock + "R.I.P. 123456"
	vec2 oval_p = (local_pos.xz - crest_center) / vec2(1.02, 0.44);
	float oval_d = abs(length(oval_p) - 1.0);
	float crest_ring = 1.0 - smoothstep(0.014, 0.032, oval_d);

	// Compact vintage padlock body
	vec2 body_p = abs(ep - vec2(0.0, 0.06)) - vec2(0.16, 0.12);
	float body_sdf = length(max(body_p, 0.0)) + min(max(body_p.x, body_p.y), 0.0) - 0.03;
	float body_outline = 1.0 - smoothstep(0.005, 0.016, abs(body_sdf));
	float body_fill = (1.0 - smoothstep(-0.006, 0.006, body_sdf)) * 0.24;

	// Padlock keyhole cutout inside body
	float kh_circle = length(ep - vec2(0.0, 0.04)) - 0.028;
	vec2 kh_slot_p = abs(ep - vec2(0.0, 0.09)) - vec2(0.012, 0.036);
	float kh_slot = length(max(kh_slot_p, 0.0)) + min(max(kh_slot_p.x, kh_slot_p.y), 0.0);
	float keyhole = 1.0 - smoothstep(-0.005, 0.007, min(kh_circle, kh_slot));

	// Padlock arched shackle above body
	vec2 sh_p = ep - vec2(0.0, -0.075);
	float sh_arc = abs(length(sh_p) - 0.098);
	float shackle = 0.0;
	if (sh_p.y <= 0.015) {
		shackle = 1.0 - smoothstep(0.008, 0.020, sh_arc);
	} else if (sh_p.y <= 0.055) {
		float leg_d = abs(abs(sh_p.x) - 0.098);
		shackle = 1.0 - smoothstep(0.008, 0.020, leg_d);
	}

	float padlock = max(max(body_outline, shackle), body_fill) * (1.0 - keyhole * 0.85);
	float emblem = max(crest_ring * 0.55, padlock * 0.88) * 0.48;

	vec3 base = mix(felt_color * 0.88, felt_color * 1.10, weave);
	base = mix(base, sheen_color, fresnel * 0.34);
	base *= (1.0 - rail_ao);
	base = mix(base, border_color, clamp(on_border * 0.62 + emblem * 0.85, 0.0, 0.85));

	ALBEDO = base;
	ROUGHNESS = mix(0.94, 0.32, clamp(on_border * 0.7 + emblem * 0.65, 0.0, 0.85));
	METALLIC = clamp(on_border * 0.65 + emblem * 0.60, 0.0, 0.80);
}
"""

static var _wood_shader: Shader
static var _felt_shader: Shader


static func get_dice_skin_name(skin: DiceSkin) -> String:
	match skin:
		DiceSkin.IVORY:
			return "Classic Ivory"
		DiceSkin.BRUSHED_BRASS:
			return "Brushed Brass"
		DiceSkin.OBSIDIAN_GOLD:
			return "Obsidian & Gold"
		DiceSkin.CRIMSON_ENAMEL:
			return "Crimson Enamel"
		_:
			return "Classic Ivory"


static func get_tray_theme_name(theme: TrayTheme) -> String:
	match theme:
		TrayTheme.WALNUT_FELT:
			return "Walnut & Felt"
		TrayTheme.MIDNIGHT_SLATE:
			return "Midnight Slate"
		TrayTheme.COZY_OAK:
			return "Cozy Oak"
		TrayTheme.OBSIDIAN_GOLD:
			return "Obsidian & Gold"
		_:
			return "Walnut & Felt"


static func create_dice_materials(skin: DiceSkin) -> Dictionary:
	var body := StandardMaterial3D.new()
	var pip := StandardMaterial3D.new()
	var rim := StandardMaterial3D.new()

	match skin:
		DiceSkin.IVORY:
			body.albedo_color = Color(0.95, 0.92, 0.85, 1.0)
			body.roughness = 0.24
			body.metallic = 0.0
			body.clearcoat_enabled = true
			body.clearcoat = 0.45
			body.clearcoat_roughness = 0.16
			pip.albedo_color = Color(0.12, 0.10, 0.09, 1.0)
			pip.roughness = 0.42
			pip.metallic = 0.08
			rim.albedo_color = Color(0.78, 0.74, 0.66, 1.0)
			rim.roughness = 0.45
		DiceSkin.BRUSHED_BRASS:
			body.albedo_color = Color(0.84, 0.68, 0.34, 1.0)
			body.roughness = 0.28
			body.metallic = 0.90
			pip.albedo_color = Color(0.10, 0.08, 0.06, 1.0)
			pip.roughness = 0.50
			pip.metallic = 0.25
			rim.albedo_color = Color(0.62, 0.48, 0.20, 1.0)
			rim.roughness = 0.35
			rim.metallic = 0.85
		DiceSkin.OBSIDIAN_GOLD:
			body.albedo_color = Color(0.075, 0.075, 0.095, 1.0)
			body.roughness = 0.14
			body.metallic = 0.16
			body.clearcoat_enabled = true
			body.clearcoat = 0.78
			body.clearcoat_roughness = 0.10
			pip.albedo_color = Color(0.96, 0.78, 0.32, 1.0)
			pip.roughness = 0.22
			pip.metallic = 0.94
			rim.albedo_color = Color(0.55, 0.44, 0.18, 1.0)
			rim.roughness = 0.30
			rim.metallic = 0.80
		DiceSkin.CRIMSON_ENAMEL:
			body.albedo_color = Color(0.48, 0.07, 0.09, 1.0)
			body.roughness = 0.18
			body.metallic = 0.04
			body.clearcoat_enabled = true
			body.clearcoat = 0.76
			body.clearcoat_roughness = 0.12
			pip.albedo_color = Color(0.97, 0.94, 0.87, 1.0)
			pip.roughness = 0.28
			pip.metallic = 0.05
			rim.albedo_color = Color(0.32, 0.04, 0.05, 1.0)
			rim.roughness = 0.35

	return {
		"body": body,
		"pip": pip,
		"rim": rim,
	}


static func create_tray_materials(theme: TrayTheme) -> Dictionary:
	if _wood_shader == null:
		_wood_shader = Shader.new()
		_wood_shader.code = _WOOD_SHADER_CODE
	if _felt_shader == null:
		_felt_shader = Shader.new()
		_felt_shader.code = _FELT_SHADER_CODE

	var wood := ShaderMaterial.new()
	wood.shader = _wood_shader
	var felt := ShaderMaterial.new()
	felt.shader = _felt_shader
	var accent := StandardMaterial3D.new()

	var bg_color := Color(0.08, 0.07, 0.06, 1.0)
	var light_color := Color(1.0, 0.95, 0.87, 1.0)

	match theme:
		TrayTheme.WALNUT_FELT:
			wood.set_shader_parameter("color_light", Color(0.34, 0.21, 0.12))
			wood.set_shader_parameter("color_dark", Color(0.17, 0.095, 0.055))
			wood.set_shader_parameter("roughness_base", 0.42)
			wood.set_shader_parameter("metallic_base", 0.02)
			felt.set_shader_parameter("felt_color", Color(0.10, 0.28, 0.20))
			felt.set_shader_parameter("sheen_color", Color(0.18, 0.45, 0.33))
			felt.set_shader_parameter("border_color", Color(0.80, 0.64, 0.32))
			accent.albedo_color = Color(0.78, 0.62, 0.31, 1.0)
			accent.roughness = 0.28
			accent.metallic = 0.88
			bg_color = Color(0.07, 0.06, 0.055, 1.0)
			light_color = Color(1.0, 0.94, 0.85, 1.0)
		TrayTheme.MIDNIGHT_SLATE:
			wood.set_shader_parameter("color_light", Color(0.18, 0.21, 0.27))
			wood.set_shader_parameter("color_dark", Color(0.09, 0.11, 0.15))
			wood.set_shader_parameter("roughness_base", 0.38)
			wood.set_shader_parameter("metallic_base", 0.22)
			felt.set_shader_parameter("felt_color", Color(0.09, 0.13, 0.21))
			felt.set_shader_parameter("sheen_color", Color(0.19, 0.28, 0.44))
			felt.set_shader_parameter("border_color", Color(0.58, 0.72, 0.90))
			accent.albedo_color = Color(0.58, 0.70, 0.88, 1.0)
			accent.roughness = 0.26
			accent.metallic = 0.82
			bg_color = Color(0.045, 0.055, 0.085, 1.0)
			light_color = Color(0.90, 0.94, 1.0, 1.0)
		TrayTheme.COZY_OAK:
			wood.set_shader_parameter("color_light", Color(0.62, 0.44, 0.26))
			wood.set_shader_parameter("color_dark", Color(0.39, 0.26, 0.14))
			wood.set_shader_parameter("roughness_base", 0.46)
			wood.set_shader_parameter("metallic_base", 0.0)
			felt.set_shader_parameter("felt_color", Color(0.44, 0.18, 0.16))
			felt.set_shader_parameter("sheen_color", Color(0.64, 0.30, 0.26))
			felt.set_shader_parameter("border_color", Color(0.86, 0.72, 0.42))
			accent.albedo_color = Color(0.84, 0.70, 0.42, 1.0)
			accent.roughness = 0.32
			accent.metallic = 0.78
			bg_color = Color(0.10, 0.085, 0.075, 1.0)
			light_color = Color(1.0, 0.93, 0.82, 1.0)
		TrayTheme.OBSIDIAN_GOLD:
			wood.set_shader_parameter("color_light", Color(0.12, 0.115, 0.12))
			wood.set_shader_parameter("color_dark", Color(0.045, 0.045, 0.05))
			wood.set_shader_parameter("roughness_base", 0.34)
			wood.set_shader_parameter("metallic_base", 0.14)
			felt.set_shader_parameter("felt_color", Color(0.06, 0.06, 0.07))
			felt.set_shader_parameter("sheen_color", Color(0.16, 0.14, 0.11))
			felt.set_shader_parameter("border_color", Color(0.92, 0.74, 0.32))
			accent.albedo_color = Color(0.92, 0.74, 0.30, 1.0)
			accent.roughness = 0.22
			accent.metallic = 0.94
			bg_color = Color(0.035, 0.035, 0.04, 1.0)
			light_color = Color(1.0, 0.95, 0.86, 1.0)

	return {
		"wood": wood,
		"felt": felt,
		"accent": accent,
		"bg_color": bg_color,
		"light_color": light_color,
	}
