shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// Contorno del luchador (casco invertido, va en next_pass de luchador_toon). Cada vértice se empuja
// a lo largo de su normal una distancia medida en píxeles de pantalla, así el trazo tiene el mismo
// grosor con la cámara en perspectiva del menú y con la ortográfica del ring.
// El casco también se aleja un poco de la cámara: sin eso, la cara interior de la ropa (la del
// Solidify) asoma como manchas oscuras en las superficies oblicuas, porque al moverse en pantalla
// cambia su profundidad.

uniform vec3 color : source_color = vec3(0.07, 0.05, 0.09);
// Grosor en píxeles cuando la pantalla mide `altura_referencia` de alto.
uniform float grosor_px : hint_range(0.0, 12.0) = 2.0;
// El grosor escala con el alto de la pantalla respecto a este valor (0 = siempre grosor_px).
uniform float altura_referencia = 1280.0;
// Cuánto se aleja el casco de la cámara, en múltiplos del grosor.
uniform float retroceso : hint_range(0.0, 10.0) = 3.0;

void vertex() {
	vec4 vista = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float px = grosor_px * (altura_referencia > 0.0 ? VIEWPORT_SIZE.y / altura_referencia : 1.0);
	bool orto = PROJECTION_MATRIX[3][3] > 0.5;
	// Tamaño de un píxel en el mundo a esta profundidad.
	float px_mundo = 2.0 * (orto ? 1.0 : -vista.z) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 lejos = orto ? vec3(0.0, 0.0, -1.0) : normalize(vista.xyz);
	vista.xyz += lejos * px * px_mundo * retroceso;

	vec4 clip = PROJECTION_MATRIX * vista;
	vec3 normal_vista = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 dir = (PROJECTION_MATRIX * vec4(normal_vista, 0.0)).xy;
	float largo = length(dir);
	if (largo > 1e-5) {
		clip.xy += dir / largo * px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color;
}
