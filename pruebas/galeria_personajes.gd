extends Control
## Galería de prueba del luchador modular (ábrela con F6).
## - "combos": las 12 combinaciones de complexión (columnas) y estatura (filas) con un brazo
##   levantado y una rodilla doblada, para revisar que el esqueleto proporcional articula bien.
## - "plantel": los luchadores del plantel de frente y de espaldas.
## - "plantel_pose": el plantel con la misma pose, para ver cómo siguen la ropa y la capa.
## - "detalle": acercamiento a dos luchadores del plantel posados (índices en `detalle`).
## Por línea de comandos (`godot --path . res://pruebas/galeria_personajes.tscn -- <modo> <salida.png>`)
## guarda una captura y se cierra. Un tercer argumento `sin_contorno` quita el contorno (diagnóstico).

const FichaPersonaje = preload("res://scripts/personajes/ficha_personaje.gd")
const ModeloPersonaje = preload("res://scripts/personajes/modelo_personaje.gd")
const Catalogo = preload("res://scripts/personajes/catalogo_piezas.gd")
const Plantel = preload("res://scripts/personajes/plantel.gd")

@export_enum("combos", "plantel", "plantel_pose", "detalle") var modo := "combos"
## Luchadores del plantel que se ven en el modo "detalle".
@export var detalle: Array[int] = [3, 4]

var _vista: SubViewport
var _contorno := true


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		modo = args[0]
	_contorno = not args.has("sin_contorno")
	_vista = SubViewport.new()
	_vista.size = Vector2i(1800, 1500) if modo == "combos" else Vector2i(2400, 1500)
	_vista.own_world_3d = true
	_vista.msaa_3d = Viewport.MSAA_4X
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vista)
	var muestra := TextureRect.new()
	muestra.texture = _vista.get_texture()
	muestra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	muestra.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	muestra.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(muestra)
	var entorno := WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.background_mode = Environment.BG_COLOR
	entorno.environment.background_color = Color(0.52, 0.56, 0.62)
	_vista.add_child(entorno)
	if modo == "combos":
		_combos()
	elif modo == "detalle":
		_detalle()
	else:
		_plantel(modo == "plantel_pose")
	if args.size() > 1:
		for i in 6:
			await RenderingServer.frame_post_draw
		_vista.get_texture().get_image().save_png(args[1])
		get_tree().quit()


func _combos() -> void:
	for c in Catalogo.COMPLEXIONES.size():
		for e in Catalogo.ESTATURAS.size():
			var f := FichaPersonaje.new()
			f.complexion = c
			f.estatura = e
			f.cabello = 1
			f.ropa_superior = 1
			f.pantalon = 2
			f.botas = 3
			var pos := Vector3((c - 1.5) * 2.3, (2 - e) * 2.55, 0)
			_luchador(f, pos, deg_to_rad(-25), true, "%s · %s" % [Catalogo.COMPLEXIONES[c], Catalogo.ESTATURAS[e]])
	_camara(Vector3(0, 3.35, 0), 8.2)


func _plantel(posar: bool) -> void:
	var n := Plantel.FICHAS.size()
	for i in n:
		var f: FichaPersonaje = Plantel.FICHAS[i]
		var x := (i - (n - 1) / 2.0) * 1.55
		_luchador(f, Vector3(x, 2.6, 0), deg_to_rad(-20) if posar else 0.0, posar, f.nombre)
		_luchador(f, Vector3(x, 0.0, 0), deg_to_rad(160) if posar else PI, posar, f.descripcion())
	_camara(Vector3(0, 2.15, 0), 5.6)


func _detalle() -> void:
	for i in detalle.size():
		var f: FichaPersonaje = Plantel.FICHAS[detalle[i]]
		_luchador(f, Vector3((i - (detalle.size() - 1) / 2.0) * 1.25, 0, 0), deg_to_rad(-20), true, f.nombre)
	_camara(Vector3(0, 1.0, 0), 2.3)


func _luchador(f: FichaPersonaje, pos: Vector3, giro: float, posar: bool, texto: String) -> void:
	var m := ModeloPersonaje.new()
	m.ficha = f
	if not _contorno:
		m.grosor_contorno = 0.0
	m.position = pos
	m.rotation.y = giro
	_vista.add_child(m)
	if posar:
		_posar(m.esqueleto())
	var etiqueta := Label3D.new()
	etiqueta.text = texto
	etiqueta.font_size = 30
	etiqueta.pixel_size = 0.005
	etiqueta.modulate = Color(0.05, 0.05, 0.08)
	etiqueta.outline_modulate = Color(1, 1, 1, 0.8)
	etiqueta.position = pos + Vector3(0, -0.22, 0.5)
	_vista.add_child(etiqueta)


## Brazo izquierdo arriba, antebrazo doblado, rodilla derecha al frente y pierna doblada.
func _posar(sk: Skeleton3D) -> void:
	_rotar(sk, "upper_arm.L", Vector3.BACK, deg_to_rad(65))
	_rotar(sk, "forearm.L", Vector3.BACK, deg_to_rad(45))
	_rotar(sk, "upper_arm.R", Vector3.RIGHT, deg_to_rad(-50))
	_rotar(sk, "forearm.R", Vector3.RIGHT, deg_to_rad(-70))
	_rotar(sk, "thigh.R", Vector3.RIGHT, deg_to_rad(-55))
	_rotar(sk, "shin.R", Vector3.RIGHT, deg_to_rad(95))
	_rotar(sk, "spine", Vector3.UP, deg_to_rad(12))
	_rotar(sk, "head", Vector3.RIGHT, deg_to_rad(15))


## Gira un hueso alrededor de un eje del espacio del esqueleto, sobre su articulación.
func _rotar(sk: Skeleton3D, hueso: String, eje: Vector3, angulo: float) -> void:
	var b := sk.find_bone(hueso)
	var padre := sk.get_bone_parent(b)
	var global_padre := sk.get_bone_global_pose(padre) if padre >= 0 else Transform3D()
	var global := sk.get_bone_global_pose(b)
	var nueva := Basis(eje, angulo) * global.basis
	sk.set_bone_pose_rotation(b, (global_padre.basis.inverse() * nueva).get_rotation_quaternion())


func _camara(centro: Vector3, alto: float) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = alto
	cam.position = centro + Vector3(0, 0, 10)
	_vista.add_child(cam)
	cam.current = true
