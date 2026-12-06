shader_type canvas_item;
render_mode unshaded;

uniform vec2 arena_size;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 center = arena_size * 0.5;
	vec2 rel = ground - center;
	float dist_c = length(rel);
	vec2 margins = min(ground, arena_size - ground);
	float edge = min(margins.x, margins.y);

	// 1. 暖阳斜向基础光影（左上受光，右下渐沉）
	float light = clamp(dot(ground / arena_size, vec2(-0.30, -0.38)) + 0.93, 0.0, 1.0);
	vec3 clay = mix(vec3(0.76, 0.47, 0.34), vec3(0.95, 0.77, 0.58), light);

	// 2. 宏大交错砂岩长条地砖铺装（64x42 宽幅庭院石板，柔和接缝 + 风化微肌理）
	vec2 tile_sz = edge >= 0.0 ? vec2(64.0, 42.0) : vec2(72.0, 48.0);
	vec2 t_uv = ground / tile_sz;
	float row_id = floor(t_uv.y);
	t_uv.x += mod(row_id, 2.0) * 0.5;
	vec2 tile_id = floor(t_uv);
	vec2 tile_f = fract(t_uv);
	float tile_var = (grain(tile_id + vec2(13.7, 29.1)) - 0.5) * 0.068;
	float seam_x = min(tile_f.x, 1.0 - tile_f.x) * tile_sz.x;
	float seam_y = min(tile_f.y, 1.0 - tile_f.y) * tile_sz.y;
	float mortar = 1.0 - smoothstep(0.3, 1.25, min(seam_x, seam_y));
	// 风沙微微掩盖部分砖缝，避免过于工整像墙砖
	float sand_drift = smoothstep(0.42, 0.78, mottling(ground * 0.018 + vec2(4.2, 9.1)));
	mortar *= (1.0 - sand_drift * 0.55);
	float bevel_hi = (1.0 - smoothstep(0.8, 2.4, min(tile_f.x * tile_sz.x, tile_f.y * tile_sz.y))) * (1.0 - mortar);
	float bevel_lo = (1.0 - smoothstep(0.8, 2.2, min((1.0 - tile_f.x) * tile_sz.x, (1.0 - tile_f.y) * tile_sz.y))) * (1.0 - mortar);

	clay += vec3(tile_var, tile_var * 0.86, tile_var * 0.64);
	clay = mix(clay, clay + vec3(0.055, 0.044, 0.028), sand_drift * 0.35);
	clay += bevel_hi * vec3(0.026, 0.020, 0.012);
	clay -= bevel_lo * vec3(0.020, 0.014, 0.012);
	clay = mix(clay, clay * vec3(0.84, 0.76, 0.72), mortar * 0.36);

	// 3. 四向轴线主干道镶边（指向东南西北四个入场口）
	float axis_h = abs(rel.y);
	float axis_v = abs(rel.x);
	float road_mask = max(
		(1.0 - smoothstep(14.0, 15.5, axis_h)) * smoothstep(52.0, 62.0, abs(rel.x)),
		(1.0 - smoothstep(14.0, 15.5, axis_v)) * smoothstep(52.0, 62.0, abs(rel.y))
	) * smoothstep(2.0, 6.0, edge);
	float road_trim = max(
		(1.0 - smoothstep(0.3, 1.1, abs(axis_h - 14.5))) * smoothstep(54.0, 62.0, abs(rel.x)),
		(1.0 - smoothstep(0.3, 1.1, abs(axis_v - 14.5))) * smoothstep(54.0, 62.0, abs(rel.y))
	) * smoothstep(2.0, 6.0, edge);
	clay = mix(clay, clay + vec3(0.045, 0.032, 0.018), road_mask * 0.55);
	clay = mix(clay, vec3(0.76, 0.51, 0.31), road_trim * 0.55);

	// 4. 中央赤陶铸庭古铜青锈徽记地砖（呼应概念图核心铜环元素）
	float med_disc = 1.0 - smoothstep(57.5, 59.5, dist_c);
	float med_outer_rim = 1.0 - smoothstep(0.6, 1.8, abs(dist_c - 58.0));
	float med_bronze_ring = 1.0 - smoothstep(3.2, 4.6, abs(dist_c - 44.0));
	float med_inner_rim = 1.0 - smoothstep(0.6, 1.6, abs(dist_c - 22.0));
	float angle = atan(rel.y, rel.x);
	// 铜环上点缀一段青绿氧化铜锈段（概念图标志视觉！）
	float patina_arc = smoothstep(0.35, 0.55, sin(angle - 0.85)) * smoothstep(0.0, 0.3, cos(angle - 1.35));
	vec3 bronze_col = mix(vec3(0.73, 0.45, 0.25), vec3(0.35, 0.62, 0.60), patina_arc * 0.85);
	// 铜环 8 等分刻槽
	float ring_notches = 1.0 - smoothstep(0.04, 0.11, abs(sin(angle * 4.0)));
	bronze_col *= (1.0 - ring_notches * 0.28);

	clay = mix(clay, clay * 0.94 + vec3(0.04, 0.025, 0.01), med_disc * 0.65);
	clay = mix(clay, bronze_col, med_bronze_ring * 0.68);
	clay = mix(clay, vec3(0.95, 0.78, 0.52), (med_outer_rim + med_inner_rim) * 0.45);

	// 5. 场地四边台沿、古铜镶槽与左上斜向城墙投影
	float curb_in = 1.0 - smoothstep(0.0, 1.0, abs(edge - 8.0));
	float bronze_channel = 1.0 - smoothstep(0.4, 1.3, abs(edge - 4.0));
	clay = mix(clay, vec3(0.64, 0.39, 0.27), curb_in * 0.5);
	clay = mix(clay, vec3(0.84, 0.58, 0.35), bronze_channel * 0.62);

	// 上边与左边高墙斜投暖紫影（避开四边入口通道）
	float top_gate = 1.0 - smoothstep(38.0, 50.0, abs(rel.x));
	float left_gate = 1.0 - smoothstep(34.0, 46.0, abs(rel.y));
	float wall_sh_top = (1.0 - smoothstep(6.0, 26.0, ground.y)) * (1.0 - top_gate * 0.85);
	float wall_sh_left = (1.0 - smoothstep(8.0, 30.0, ground.x)) * (1.0 - left_gate * 0.85);
	float wall_shadow = clamp(max(wall_sh_top, wall_sh_left), 0.0, 1.0) * smoothstep(-0.5, 1.5, edge);
	// 柔和斜向建筑光带
	float diag_band = smoothstep(0.45, 0.85, sin((ground.x * 0.0085 + ground.y * 0.0115) * 1.4));
	clay += diag_band * vec3(0.028, 0.020, 0.012);
	clay = mix(clay, clay * vec3(0.76, 0.62, 0.64), wall_shadow * 0.52);

	// 6. 外围深赤陶阶台与砂岩肌理
	float paper = (mottling(ground * 0.055) - 0.5) * 0.028 + (grain(floor(ground * 1.6)) - 0.5) * 0.015;
	vec3 outside = vec3(0.54, 0.31, 0.26) + vec3(tile_var * 0.9, tile_var * 0.6, tile_var * 0.5);
	outside += 0.05 * smoothstep(-14.0, -1.0, edge);
	outside = mix(outside, outside * 0.78, mortar * 0.55);

	vec3 base = mix(outside, clay, smoothstep(-0.4, 0.5, edge));
	float seam = 1.0 - smoothstep(0.2, 0.9, abs(edge - 1.2));
	COLOR = vec4(base + paper + seam * vec3(0.09, 0.065, 0.04), 1.0);
}
