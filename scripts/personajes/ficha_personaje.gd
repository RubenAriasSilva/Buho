@tool
extends Resource
## Ficha de un luchador: nombre, complexión, estatura, piezas del atuendo y colores.
## ModeloPersonaje la convierte en el modelo 3D (con su esqueleto proporcional) y Personaje la usa
## en el combate. Los índices de las piezas siguen las listas de CatalogoPiezas.PIEZAS.

const Catalogo = preload("res://scripts/personajes/catalogo_piezas.gd")

enum Complexion { FLACO, NORMAL, MUSCULOSO, GORDO }
enum Estatura { CHAPARRO, MEDIANO, ALTO }

## Propiedades que se guardan y comparan (a_dict / desde_dict).
const CAMPOS := [
	"nombre", "complexion", "estatura",
	"cabello", "mascara", "ropa_superior", "capa", "pantalon", "botas",
	"color_principal", "color_secundario", "color_claro", "color_detalle", "color_piel", "color_cabello",
]

@export var nombre := "Luchador"
@export_enum("Flaco", "Normal", "Musculoso", "Gordo") var complexion: int = Complexion.NORMAL
@export_enum("Chaparro", "Mediano", "Alto") var estatura: int = Estatura.MEDIANO

@export_group("Atuendo")
@export_enum("Calvo", "Rapado", "Cresta", "Melena") var cabello := 1
@export_enum("Sin máscara", "Luchador", "Búho", "Antifaz") var mascara := 0
@export_enum("Sin camiseta", "Camiseta", "Playera", "Chaleco") var ropa_superior := 0
@export_enum("Sin capa", "Capa corta", "Capa larga") var capa := 0
@export_enum("Mallas", "Holgado", "Calzón") var pantalon := 0
@export_enum("De luchador", "Botín", "Tenis", "Descalzo") var botas := 0

@export_group("Colores")
## Color base del traje (máscara, ropa, capa, pantalón y botas).
@export var color_principal := Color(0.80, 0.10, 0.10)
## Ribetes, franjas y adornos (canal R de mascara_color).
@export var color_secundario := Color(0.95, 0.72, 0.12)
## Zonas claras, p. ej. el contorno de los ojos de la máscara (canal G).
@export var color_claro := Color(0.94, 0.93, 0.90)
## Detalles oscuros, p. ej. suelas o cinturón (canal B).
@export var color_detalle := Color(0.07, 0.07, 0.09)
@export var color_piel := Color(0.80, 0.56, 0.40)
@export var color_cabello := Color(0.06, 0.05, 0.05)


## La pieza elegida en una ranura ({nombre, malla, oculta}).
func pieza(ranura: String) -> Dictionary:
	var lista: Array = Catalogo.PIEZAS[ranura]
	return lista[clampi(get(ranura), 0, lista.size() - 1)]


## "Normal · Mediano".
func descripcion() -> String:
	return "%s · %s" % [Catalogo.COMPLEXIONES[complexion], Catalogo.ESTATURAS[estatura]]


## Color que identifica al luchador en el HUD: el principal, salvo que sea muy apagado
## (negro, gris o blanco) y el secundario resalte más.
func color_distintivo() -> Color:
	var viveza := func(c: Color) -> float: return c.s * c.v
	if viveza.call(color_principal) < 0.25 and viveza.call(color_secundario) > viveza.call(color_principal):
		return color_secundario
	return color_principal


## true si el traje se confunde con el de `otra` (principal y secundario casi iguales).
func se_parece_a(otra: Resource) -> bool:
	var mismo_principal := _distancia(color_principal, otra.color_principal) < 0.25
	return mismo_principal and _distancia(color_secundario, otra.color_secundario) < 0.25


## Copia con un traje de colores alternos, los de la paleta más distintos a los de `otra`:
## así un mismo luchador puede pelear contra sí mismo y se distinguen en el ring.
func con_colores_alternos(otra: Resource) -> Resource:
	var copia := duplicate()
	var usados: Array[Color] = [otra.color_principal, otra.color_secundario, otra.color_piel]
	copia.color_principal = _mas_distinto(usados)
	usados.append(copia.color_principal)
	copia.color_secundario = _mas_distinto(usados)
	return copia


static func _distancia(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## El color de la paleta del traje más alejado de todos los `usados`.
static func _mas_distinto(usados: Array[Color]) -> Color:
	var mejor: Color = Catalogo.PALETA_TRAJE[0]
	var mejor_distancia := -1.0
	for c: Color in Catalogo.PALETA_TRAJE:
		var cercania := INF
		for u in usados:
			cercania = minf(cercania, _distancia(c, u))
		if cercania > mejor_distancia:
			mejor = c
			mejor_distancia = cercania
	return mejor


func a_dict() -> Dictionary:
	var d := {}
	for campo in CAMPOS:
		d[campo] = get(campo)
	return d


## Toma los valores de un diccionario (p. ej. leído de un archivo), ignorando los que no tengan el
## tipo correcto y ajustando los índices fuera de rango.
func desde_dict(d: Dictionary) -> void:
	for campo in CAMPOS:
		if d.has(campo) and typeof(d[campo]) == typeof(get(campo)):
			set(campo, d[campo])
	complexion = clampi(complexion, 0, Catalogo.COMPLEXIONES.size() - 1)
	estatura = clampi(estatura, 0, Catalogo.ESTATURAS.size() - 1)
	for ranura in Catalogo.PIEZAS:
		set(ranura, clampi(get(ranura), 0, Catalogo.PIEZAS[ranura].size() - 1))


## Complexión, estatura, piezas, colores y nombre al azar.
func aleatorizar() -> void:
	nombre = Catalogo.NOMBRES_AZAR.pick_random()
	complexion = randi() % Catalogo.COMPLEXIONES.size()
	estatura = randi() % Catalogo.ESTATURAS.size()
	for ranura in Catalogo.PIEZAS:
		set(ranura, randi() % Catalogo.PIEZAS[ranura].size())
	color_principal = Catalogo.PALETA_TRAJE.pick_random()
	color_secundario = color_principal
	while color_secundario == color_principal:
		color_secundario = Catalogo.PALETA_TRAJE.pick_random()
	color_piel = Catalogo.PALETA_PIEL.pick_random()
	color_cabello = Catalogo.PALETA_CABELLO.pick_random()
