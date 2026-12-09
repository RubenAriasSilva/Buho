shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Toon del luchador modular (lo asigna scripts/personajes/modelo_personaje.gd).
// La luz es fija en el mundo (dos bandas y un brillo de borde), así el luchador se ve igual en el
// menú y en el ring sin depender de las luces de la escena (el ring también es unshaded).
// En las piezas de traje, el color de vértice `mascara_color` del GLB elige el color de cada zona
// con umbral 0.5: B → detalle, G → claro, R → secundario y el resto → principal.

uniform vec3 color_principal : source_color = vec3(0.55, 0.06, 0.06);
uniform vec3 color_secundario : source_color = vec3(0.95, 0.72, 0.12);
uniform vec3 color_claro : source_color = vec3(0.92, 0.9, 0.85);
uniform vec3 color_detalle : source_color = vec3(0.04, 0.04, 0.05);
uniform bool usar_mascara = false;

group_uniforms luz;
// Hacia dónde está la luz (espacio del mundo).
uniform vec3 direccion_luz = vec3(-0.45, 0.8, 0.55);
// Multiplica el color en la banda de sombra.
uniform vec3 tinte_sombra : source_color = vec3(0.62, 0.58, 0.7);
uniform float suavidad : hint_range(0.0, 0.3) = 0.03;
uniform float brillo_borde : hint_range(0.0, 1.0) = 0.22;
group_uniforms;

group_uniforms efectos;
// Mezcla con blanco (destello al recibir un golpe).
uniform float destello : hint_range(0.0, 1.0) = 0.0;
// Aclara los colores (mientras se cubre).
uniform float aclarado : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

varying vec3 mascara;
varying vec3 normal_mundo;

void vertex() {
	mascara = COLOR.rgb;
	normal_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 base = color_principal;
	if (usar_mascara) {
		if (mascara.b > 0.5) {
			base = color_detalle;
		} else if (mascara.g > 0.5) {
			base = color_claro;
		} else if (mascara.r > 0.5) {
			base = color_secundario;
		}
	}
	float ndl = dot(normalize(normal_mundo), normalize(direccion_luz));
	float luz = smoothstep(-suavidad, suavidad, ndl);
	vec3 col = mix(base * tinte_sombra, base, luz);
	float borde = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	col += base * brillo_borde * smoothstep(0.55, 0.75, borde) * luz;
	col = mix(col, mix(col, vec3(1.0), 0.4), aclarado);
	ALBEDO = mix(col, vec3(1.0), destello);
}
