@tool
extends RefCounted
## Catálogo del luchador modular (modelos3d/luchador/luchador_modular.blend, que Godot importa
## directo de Blender): piezas por ranura con su nombre visible, el objeto de Blender que muestran y
## lo que tapan, más las
## complexiones, estaturas y paletas de color. El orden de cada lista es el de los índices que
## guarda FichaPersonaje (y el de sus @export_enum).

const ESCENA := preload("res://modelos3d/luchador/luchador_modular.blend")

## Partes del cuerpo: el objeto `Cuerpo` tiene un material por región y cada una es una superficie
## de su malla. Cuerpo_Superior (tronco, brazos y cabeza) siempre se ve; las demás se ocultan cuando
## una pieza las tapa por completo. Parte -> material de Blender.
const CUERPO := {
	"Cuerpo_Superior": "M_Piel",
	"Cuerpo_Cadera": "M_Piel_Cadera",
	"Cuerpo_Piernas": "M_Piel_Piernas",
	"Cuerpo_Pies": "M_Piel_Pies",
}
## Shape keys de complexión y estatura (las mismas en todas las mallas).
const CLAVES: Array[String] = ["Flaco", "Musculoso", "Gordo", "Alto", "Chaparro"]
## Malla auxiliar con un triángulo por hueso: con sus shape keys marca dónde queda cada articulación.
const MALLA_ARTICULACIONES := "Articulaciones"

## Ranuras en el orden del menú: [propiedad de la ficha, título]. Cabeza: cabello y máscara;
## torso: ropa y capa; piernas: pantalón y botas.
const RANURAS := [
	["cabello", "Cabello"], ["mascara", "Máscara"],
	["ropa_superior", "Ropa"], ["capa", "Capa"],
	["pantalon", "Pantalón"], ["botas", "Botas"],
]

## Piezas de cada ranura: nombre visible, objeto de Blender ("" = ninguna) y `oculta`: mallas del
## cuerpo o ranuras (p. ej. "cabello") que la pieza tapa.
const PIEZAS := {
	"cabello": [
		{"nombre": "Calvo", "malla": ""},
		{"nombre": "Rapado", "malla": "Cabello_Rapado"},
		{"nombre": "Cresta", "malla": "Cabello_Cresta"},
		{"nombre": "Melena", "malla": "Cabello_Melena"},
	],
	"mascara": [
		{"nombre": "Sin máscara", "malla": ""},
		{"nombre": "Luchador", "malla": "Mascara_Luchador", "oculta": ["cabello"]},
		{"nombre": "Búho", "malla": "Mascara_Buho", "oculta": ["cabello"]},
		{"nombre": "Antifaz", "malla": "Mascara_Antifaz"},
	],
	"ropa_superior": [
		{"nombre": "Sin camiseta", "malla": ""},
		{"nombre": "Camiseta", "malla": "Torso_Camiseta"},
		{"nombre": "Playera", "malla": "Torso_Playera"},
		{"nombre": "Chaleco", "malla": "Torso_Chaleco"},
	],
	"capa": [
		{"nombre": "Sin capa", "malla": ""},
		{"nombre": "Capa corta", "malla": "Capa_Corta"},
		{"nombre": "Capa larga", "malla": "Capa_Larga"},
	],
	"pantalon": [
		{"nombre": "Mallas", "malla": "Pantalon_Mallas", "oculta": ["Cuerpo_Cadera", "Cuerpo_Piernas"]},
		{"nombre": "Holgado", "malla": "Pantalon_Holgado", "oculta": ["Cuerpo_Cadera", "Cuerpo_Piernas"]},
		{"nombre": "Calzón", "malla": "Pantalon_Calzon", "oculta": ["Cuerpo_Cadera"]},
	],
	"botas": [
		{"nombre": "De luchador", "malla": "Botas_Luchador", "oculta": ["Cuerpo_Pies"]},
		{"nombre": "Botín", "malla": "Botas_Botin", "oculta": ["Cuerpo_Pies"]},
		{"nombre": "Tenis", "malla": "Botas_Tenis", "oculta": ["Cuerpo_Pies"]},
		{"nombre": "Descalzo", "malla": ""},
	],
}

const COMPLEXIONES := ["Flaco", "Normal", "Musculoso", "Gordo"]
const ESTATURAS := ["Chaparro", "Mediano", "Alto"]
## Blend shape de cada complexión y estatura ("" = la base del modelo: Normal y Mediano).
const SHAPE_COMPLEXION := ["Flaco", "", "Musculoso", "Gordo"]
const SHAPE_ESTATURA := ["Chaparro", "", "Alto"]

## Colores del traje (principal y secundario).
const PALETA_TRAJE := [
	Color(0.80, 0.10, 0.10), Color(0.45, 0.06, 0.12), Color(0.95, 0.48, 0.10), Color(0.95, 0.72, 0.12),
	Color(0.18, 0.62, 0.22), Color(0.10, 0.58, 0.58), Color(0.12, 0.30, 0.80), Color(0.35, 0.72, 0.95),
	Color(0.50, 0.25, 0.85), Color(0.95, 0.42, 0.68), Color(0.42, 0.27, 0.13), Color(0.65, 0.67, 0.72),
	Color(0.94, 0.93, 0.90), Color(0.07, 0.07, 0.09),
]
const PALETA_PIEL := [
	Color(0.96, 0.80, 0.68), Color(0.92, 0.70, 0.55), Color(0.80, 0.56, 0.40), Color(0.70, 0.47, 0.32),
	Color(0.55, 0.35, 0.22), Color(0.40, 0.25, 0.16), Color(0.28, 0.18, 0.12),
]
const PALETA_CABELLO := [
	Color(0.06, 0.05, 0.05), Color(0.20, 0.12, 0.07), Color(0.42, 0.25, 0.12), Color(0.85, 0.68, 0.35),
	Color(0.70, 0.25, 0.08), Color(0.75, 0.75, 0.75), Color(0.50, 0.20, 0.75),
]

## Nombres para los rivales al azar.
const NOMBRES_AZAR := [
	"El Misterioso", "Huracán", "Cometa", "El Coyote", "Tormenta", "Jaguar",
	"El Rayo", "Titán", "Fantasma", "Pantera", "El Halcón", "Volcán",
]


## Título de una ranura para el menú.
static func titulo(ranura: String) -> String:
	for r in RANURAS:
		if r[0] == ranura:
			return r[1]
	return ranura
