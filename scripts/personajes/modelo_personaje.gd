@tool
extends Node3D
## Luchador modular en 3D a partir de una FichaPersonaje. Instancia el luchador (el .blend que Godot
## importa directo de Blender), muestra las piezas elegidas (y oculta las partes del cuerpo o el
## cabello que tapan), fija las blend shapes de complexión y estatura, ajusta el esqueleto a esas
## proporciones y pinta todo con el shader toon y su contorno. Con @tool también se previsualiza en
## el editor.
##
## Esqueleto proporcional: la malla auxiliar `Articulaciones` del .blend tiene un triángulo por hueso
## y sus shape keys marcan cuánto se mueve cada articulación con cada blend shape. El reposo de cada
## hueso queda en `reposo_base + Σ peso·delta` y los bind poses del Skin (uno propio por luchador) se
## recalculan para que, en reposo, la malla ya deformada por las blend shapes no se mueva. Así las
## animaciones giran sobre las articulaciones correctas.

const FichaPersonaje = preload("res://scripts/personajes/ficha_personaje.gd")
const Catalogo = preload("res://scripts/personajes/catalogo_piezas.gd")
const SHADER_TOON = preload("res://shaders/luchador_toon.gdshader")
const SHADER_CONTORNO = preload("res://shaders/luchador_contorno.gdshader")

const COLOR_OJOS := Color(0.95, 0.94, 0.9)
const COLOR_PUPILA := Color(0.05, 0.04, 0.04)
## Material de las superficies ocultas del cuerpo: manda los vértices fuera de la vista.
const CODIGO_OCULTO := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void vertex() { POSITION = vec4(0.0, 0.0, 2.0, 1.0); }
void fragment() { ALBEDO = vec3(0.0); }
"""

## Proporciones leídas del modelo (iguales para todos los luchadores; se calculan una vez).
## Clave -> {hueso: desplazamiento de su cabeza en el espacio del esqueleto}.
static var _deltas := {}
## Altura del cuerpo base y cuánto cambia con cada clave (m).
static var _altura_base := 0.0
static var _delta_altura := {}
static var _oculto: ShaderMaterial

## Qué luchador mostrar (sin ficha se ve uno por defecto). Si modificas la ficha por código,
## vuelve a asignarla o llama a `actualizar()`.
@export var ficha: FichaPersonaje:
	set(valor):
		ficha = valor
		if is_inside_tree():
			actualizar()

@export_group("Contorno")
## Grosor del contorno en píxeles para una pantalla de 1280 px de alto (escala con la resolución;
## 0 lo quita).
@export_range(0.0, 12.0, 0.1) var grosor_contorno := 2.0:
	set(valor):
		grosor_contorno = valor
		if _contorno:
			_contorno.set_shader_parameter("grosor_px", valor)
@export var color_contorno := Color(0.07, 0.05, 0.09):
	set(valor):
		color_contorno = valor
		if _contorno:
			_contorno.set_shader_parameter("color", valor)

## 0..1: mezcla el luchador con blanco (destello al recibir un golpe).
var destello := 0.0:
	set(valor):
		destello = valor
		_parametro("destello", valor)
## 0..1: aclara sus colores (mientras se cubre).
var aclarado := 0.0:
	set(valor):
		aclarado = valor
		_parametro("aclarado", valor)

var _raiz: Node3D
var _esqueleto: Skeleton3D
## Nombre del objeto de Blender -> MeshInstance3D (cuerpo, ojos y piezas).
var _mallas := {}
## Parte del cuerpo (Catalogo.CUERPO) -> índice de su superficie en `Cuerpo`.
var _superficies := {}
## Material de Blender ("M_Piel", "M_Traje"...) -> ShaderMaterial de este luchador.
var _materiales := {}
var _contorno: ShaderMaterial
## Reposo global de cada hueso tal como viene del .blend (Normal, Mediano).
var _global_base: Array[Transform3D] = []
var _skin_base: Skin
var _skin: Skin
## Peso de cada blend shape (Catalogo.CLAVES).
var _pesos := {}
var _firma := 0


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	actualizar()


func _process(_delta: float) -> void:
	# Solo en el editor: refleja al momento los cambios hechos a la ficha en el inspector.
	if ficha and ficha.a_dict().hash() != _firma:
		actualizar()


## Vuelve a armar el luchador con la ficha actual.
func actualizar() -> void:
	if not is_inside_tree():
		return
	_preparar()
	var f: FichaPersonaje = ficha if ficha else FichaPersonaje.new()
	_firma = f.a_dict().hash()
	_mostrar_piezas(f)
	_pesos = _pesos_de(f)
	for mi: MeshInstance3D in _mallas.values():
		for clave in Catalogo.CLAVES:
			var i := mi.find_blend_shape_by_name(clave)
			if i >= 0:
				mi.set_blend_shape_value(i, _pesos[clave])
	_ajustar_esqueleto()
	_pintar(f)


## Estatura aproximada del cuerpo (m, sin cabello) con la complexión y estatura actuales.
func altura() -> float:
	var h := _altura_base
	for clave in _pesos:
		h += float(_delta_altura.get(clave, 0.0)) * float(_pesos[clave])
	return h


## El esqueleto del luchador, ya con sus proporciones (para posarlo o animarlo).
func esqueleto() -> Skeleton3D:
	return _esqueleto


func _preparar() -> void:
	if _raiz:
		return
	_raiz = Catalogo.ESCENA.instantiate()
	add_child(_raiz, false, Node.INTERNAL_MODE_FRONT)
	_esqueleto = _raiz.find_children("*", "Skeleton3D", true, false)[0]
	for i in _esqueleto.get_bone_count():
		_global_base.append(_esqueleto.get_bone_global_rest(i))
	_contorno = ShaderMaterial.new()
	_contorno.shader = SHADER_CONTORNO
	_contorno.set_shader_parameter("grosor_px", grosor_contorno)
	_contorno.set_shader_parameter("color", color_contorno)
	var conocidas := {"Cuerpo": true, "Ojos": true}
	for ranura in Catalogo.PIEZAS:
		for pieza in Catalogo.PIEZAS[ranura]:
			conocidas[pieza["malla"]] = true
	var articulaciones: MeshInstance3D
	for mi: MeshInstance3D in _raiz.find_children("*", "MeshInstance3D", true, false):
		if mi.skin and not _skin_base:
			_skin_base = mi.skin
		if String(mi.name) == Catalogo.MALLA_ARTICULACIONES:
			articulaciones = mi
		if not conocidas.has(String(mi.name)):
			mi.visible = false  # datos auxiliares u objetos de trabajo del .blend
			continue
		_mallas[String(mi.name)] = mi
		for s in mi.mesh.get_surface_count():
			var original := mi.mesh.surface_get_material(s)
			var nombre := original.resource_name if original else "M_Piel"
			if nombre.begins_with("M_Piel"):
				_superficies[Catalogo.CUERPO.find_key(nombre)] = s
				nombre = "M_Piel"
			mi.set_surface_override_material(s, _material(nombre))
	if _deltas.is_empty():
		_leer_proporciones(articulaciones, _mallas["Cuerpo"])
	# Un Skin propio: sus bind poses dependen de las proporciones de este luchador.
	_skin = Skin.new()
	for j in _skin_base.get_bind_count():
		var hueso := _skin_base.get_bind_bone(j)
		if hueso >= 0:
			_skin.add_bind(hueso, _skin_base.get_bind_pose(j))
		else:
			_skin.add_named_bind(_skin_base.get_bind_name(j), _skin_base.get_bind_pose(j))
	for mi: MeshInstance3D in _mallas.values():
		mi.skin = _skin


func _material(nombre: String) -> ShaderMaterial:
	if not _materiales.has(nombre):
		var m := ShaderMaterial.new()
		m.shader = SHADER_TOON
		m.set_shader_parameter("usar_mascara", nombre == "M_Traje")
		if nombre == "M_Ojos" or nombre == "M_Pupila":
			m.set_shader_parameter("color_principal", COLOR_OJOS if nombre == "M_Ojos" else COLOR_PUPILA)
			m.set_shader_parameter("brillo_borde", 0.0)
		else:
			m.next_pass = _contorno
		_materiales[nombre] = m
	return _materiales[nombre]


func _mostrar_piezas(f: FichaPersonaje) -> void:
	var elegidas := {}
	var ocultas := {}
	for ranura in Catalogo.PIEZAS:
		var pieza := f.pieza(ranura)
		elegidas[pieza["malla"]] = true
		for algo in pieza.get("oculta", []):
			ocultas[algo] = true
	for ranura in Catalogo.PIEZAS:
		for pieza in Catalogo.PIEZAS[ranura]:
			var mi: MeshInstance3D = _mallas.get(pieza["malla"])
			if mi:
				mi.visible = elegidas.has(pieza["malla"]) and not ocultas.has(ranura)
	var cuerpo: MeshInstance3D = _mallas["Cuerpo"]
	for parte in Catalogo.CUERPO:
		if _superficies.has(parte):
			var s: int = _superficies[parte]
			cuerpo.set_surface_override_material(s, _material_oculto() if ocultas.has(parte) else _material("M_Piel"))


func _pesos_de(f: FichaPersonaje) -> Dictionary:
	var pesos := {}
	for clave in Catalogo.CLAVES:
		pesos[clave] = 0.0
	for clave in [Catalogo.SHAPE_COMPLEXION[f.complexion], Catalogo.SHAPE_ESTATURA[f.estatura]]:
		if clave != "":
			pesos[clave] = 1.0
	return pesos


func _ajustar_esqueleto() -> void:
	var globales: Array[Transform3D] = []
	for i in _esqueleto.get_bone_count():
		var t := _global_base[i]
		var hueso := _esqueleto.get_bone_name(i)
		for clave in _pesos:
			var w: float = _pesos[clave]
			if w != 0.0:
				t.origin += _deltas.get(clave, {}).get(hueso, Vector3.ZERO) * w
		globales.append(t)
	for i in globales.size():
		var padre := _esqueleto.get_bone_parent(i)
		_esqueleto.set_bone_rest(i, globales[i] if padre < 0 else globales[padre].affine_inverse() * globales[i])
	_esqueleto.reset_bone_poses()
	# En reposo, hueso_global · bind debe seguir llevando la malla a donde estaba.
	for j in _skin_base.get_bind_count():
		var hueso := _skin_base.get_bind_bone(j)
		if hueso < 0:
			hueso = _esqueleto.find_bone(_skin_base.get_bind_name(j))
		if hueso >= 0:
			_skin.set_bind_pose(j, globales[hueso].affine_inverse() * _global_base[hueso] * _skin_base.get_bind_pose(j))


static func _material_oculto() -> ShaderMaterial:
	if not _oculto:
		var shader := Shader.new()
		shader.code = CODIGO_OCULTO
		_oculto = ShaderMaterial.new()
		_oculto.shader = shader
	return _oculto


## Lee del modelo importado las proporciones del esqueleto y la altura de cada blend shape.
func _leer_proporciones(articulaciones: MeshInstance3D, cuerpo: MeshInstance3D) -> void:
	if not articulaciones:
		push_error("Falta la malla '%s' en el .blend del luchador: sin ella no hay esqueleto proporcional."
				% Catalogo.MALLA_ARTICULACIONES)
		return
	var malla := articulaciones.mesh
	var skin := articulaciones.skin
	var arrays := malla.surface_get_arrays(0)
	var formas := malla.surface_get_blend_shape_arrays(0)
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var huesos: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var por_vertice := huesos.size() / base.size()
	# Cada vértice pesa 100 % a un hueso: hueso · bind lo lleva al espacio del esqueleto.
	var a_esqueleto: Array[Transform3D] = []
	var nombres: Array[String] = []
	for v in base.size():
		var j := huesos[v * por_vertice]
		var hueso := skin.get_bind_bone(j)
		if hueso < 0:
			hueso = _esqueleto.find_bone(skin.get_bind_name(j))
		a_esqueleto.append(_global_base[hueso] * skin.get_bind_pose(j))
		nombres.append(_esqueleto.get_bone_name(hueso))
	for f in malla.get_blend_shape_count():
		var clave := String(malla.get_blend_shape_name(f))
		var forma: PackedVector3Array = formas[f][Mesh.ARRAY_VERTEX]
		var suma := {}
		var cuenta := {}
		for v in base.size():
			var d := a_esqueleto[v] * forma[v] - a_esqueleto[v] * base[v]
			suma[nombres[v]] = suma.get(nombres[v], Vector3.ZERO) + d
			cuenta[nombres[v]] = cuenta.get(nombres[v], 0) + 1
		var deltas := {}
		for hueso in suma:
			deltas[hueso] = suma[hueso] / cuenta[hueso]
		_deltas[clave] = deltas
	# Altura: el punto más alto del cuerpo, en la base y con cada blend shape.
	var maximo := {}
	for s in cuerpo.mesh.get_surface_count():
		var vs: PackedVector3Array = cuerpo.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		maximo[""] = maxf(maximo.get("", -INF), _maximo_y(vs))
		var fs := cuerpo.mesh.surface_get_blend_shape_arrays(s)
		for f in fs.size():
			var clave := String(cuerpo.mesh.get_blend_shape_name(f))
			maximo[clave] = maxf(maximo.get(clave, -INF), _maximo_y(fs[f][Mesh.ARRAY_VERTEX]))
	_altura_base = maximo[""]
	for clave in maximo:
		if clave != "":
			_delta_altura[clave] = maximo[clave] - _altura_base


static func _maximo_y(vs: PackedVector3Array) -> float:
	var m := -INF
	for v in vs:
		m = maxf(m, v.y)
	return m


func _pintar(f: FichaPersonaje) -> void:
	_materiales["M_Piel"].set_shader_parameter("color_principal", f.color_piel)
	if _materiales.has("M_Cabello"):
		_materiales["M_Cabello"].set_shader_parameter("color_principal", f.color_cabello)
	var traje: ShaderMaterial = _materiales.get("M_Traje")
	if traje:
		traje.set_shader_parameter("color_principal", f.color_principal)
		traje.set_shader_parameter("color_secundario", f.color_secundario)
		traje.set_shader_parameter("color_claro", f.color_claro)
		traje.set_shader_parameter("color_detalle", f.color_detalle)


func _parametro(nombre: String, valor: Variant) -> void:
	for m: ShaderMaterial in _materiales.values():
		m.set_shader_parameter(nombre, valor)
