extends Control
## Menú de selección: plantel de luchadores con vista 3D (gira sola y se puede girar arrastrando),
## «Personalizar» (piezas de cabeza, torso y piernas, complexión, estatura, colores y nombre),
## elección del rival y «¡A pelear!». Lo elegido pasa al combate por el autoload Seleccion.

const FichaPersonaje = preload("res://scripts/personajes/ficha_personaje.gd")
const ModeloPersonaje = preload("res://scripts/personajes/modelo_personaje.gd")
const Catalogo = preload("res://scripts/personajes/catalogo_piezas.gd")
const Plantel = preload("res://scripts/personajes/plantel.gd")
const ESCENA_COMBATE := "res://principal.tscn"
## Nombre del luchador personalizado recién creado.
const NOMBRE_PERSONALIZADO := "Tu luchador"

## Pestañas del editor: [título, ranuras de piezas que muestra].
const PESTANAS := [
	["Cabeza", ["cabello", "mascara"]],
	["Torso", ["ropa_superior", "capa"]],
	["Piernas", ["pantalon", "botas"]],
	["Cuerpo", []],
	["Colores", []],
]

## Velocidad del giro automático de la vista (rad/s).
@export var velocidad_giro := 0.6
## Radianes por píxel al arrastrar sobre la vista.
@export var sensibilidad_arrastre := 0.012

## Índice en el carrusel: el plantel y, al final, el luchador personalizado (si existe).
var _indice := 0
## Índice del rival en el plantel; el valor Plantel.FICHAS.size() significa «al azar».
var _indice_rival := 1
var _pestana := 0
var _color_editado := 0
var _arrastrando := false
var _pausa_giro := 0.0

@onready var _modelo: ModeloPersonaje = %Modelo
@onready var _giro: Node3D = %Giro
@onready var _camara: Camera3D = %Camara
@onready var _vista: SubViewportContainer = %Vista
@onready var _nombre: Label = %Nombre
@onready var _detalle: Label = %Detalle
@onready var _editor: Control = %Editor
@onready var _nombre_edit: LineEdit = %NombreEdit
@onready var _pestanas: HBoxContainer = %Pestanas
@onready var _filas: VBoxContainer = %Filas
@onready var _personalizar: Button = %Personalizar
@onready var _fila_rival: Control = %FilaRival
@onready var _rival: Label = %Rival


func _ready() -> void:
	# En el menú, el botón Atrás de Android sí cierra el juego.
	get_tree().quit_on_go_back = true
	_indice = clampi(Seleccion.indice_jugador, 0, _entradas().size() - 1)
	_indice_rival = clampi(Seleccion.indice_rival, 0, Plantel.FICHAS.size())
	_camara.look_at_from_position(Vector3(0, 1.12, 4.4), Vector3(0, 0.97, 0))
	%Anterior.pressed.connect(_cambiar.bind(-1))
	%Siguiente.pressed.connect(_cambiar.bind(1))
	%RivalAnterior.pressed.connect(_cambiar_rival.bind(-1))
	%RivalSiguiente.pressed.connect(_cambiar_rival.bind(1))
	%Pelear.pressed.connect(_pelear)
	_personalizar.toggled.connect(_on_personalizar)
	_nombre_edit.text_changed.connect(_on_nombre_editado)
	_vista.gui_input.connect(_on_vista_input)
	_crear_pestanas()
	_mostrar()
	_mostrar_rival()


func _process(delta: float) -> void:
	if _arrastrando:
		return
	_pausa_giro = maxf(_pausa_giro - delta, 0.0)
	if _pausa_giro == 0.0:
		_giro.rotation.y = wrapf(_giro.rotation.y + velocidad_giro * delta, -PI, PI)


## Luchadores del carrusel: el plantel y, al final, el personalizado (si existe).
func _entradas() -> Array:
	var lista := Plantel.FICHAS.duplicate()
	if Seleccion.personalizado:
		lista.append(Seleccion.personalizado)
	return lista


func _actual() -> FichaPersonaje:
	return _entradas()[_indice]


func _es_personalizado() -> bool:
	return _indice >= Plantel.FICHAS.size()


func _mostrar() -> void:
	var f := _actual()
	_modelo.ficha = f
	_nombre.text = f.nombre
	_actualizar_detalle()
	if _editor.visible:
		_construir_filas()


func _actualizar_detalle() -> void:
	_detalle.text = ("Personalizado · " if _es_personalizado() else "") + _actual().descripcion()


func _cambiar(paso: int) -> void:
	if _editor.visible:
		_personalizar.button_pressed = false  # cierra el editor y guarda
	_indice = wrapi(_indice + paso, 0, _entradas().size())
	_mostrar()


func _on_personalizar(activo: bool) -> void:
	if activo:
		if not _es_personalizado():
			# Se parte del luchador mostrado (reemplaza al personalizado anterior).
			var copia: FichaPersonaje = _actual().duplicate()
			copia.nombre = NOMBRE_PERSONALIZADO
			Seleccion.personalizado = copia
			_indice = Plantel.FICHAS.size()
		_nombre_edit.text = _actual().nombre
		_editor.visible = true
		_fila_rival.visible = false
		_personalizar.text = "Listo"
		_mostrar()
	else:
		_editor.visible = false
		_fila_rival.visible = true
		_personalizar.text = "Personalizar"
		Seleccion.guardar()


func _on_nombre_editado(texto: String) -> void:
	var nombre := texto.strip_edges()
	_actual().nombre = nombre if nombre != "" else NOMBRE_PERSONALIZADO
	_nombre.text = _actual().nombre


func _crear_pestanas() -> void:
	var grupo := ButtonGroup.new()
	for i in PESTANAS.size():
		var b := _boton(PESTANAS[i][0], &"BotonOpcion", Vector2(0, 52))
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = i == _pestana
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(func():
			_pestana = i
			_construir_filas())
		_pestanas.add_child(b)


func _construir_filas() -> void:
	for hijo in _filas.get_children():
		_filas.remove_child(hijo)
		hijo.queue_free()
	var f := _actual()
	for ranura in PESTANAS[_pestana][1]:
		_fila_pieza(f, ranura)
	match PESTANAS[_pestana][0]:
		"Cuerpo":
			_fila_opciones(f, "complexion", "Complexión", Catalogo.COMPLEXIONES)
			_fila_opciones(f, "estatura", "Estatura", Catalogo.ESTATURAS)
		"Colores":
			_filas_colores(f)


## Fila «Título  ‹ Pieza ›» de una ranura.
func _fila_pieza(f: FichaPersonaje, ranura: String) -> void:
	var piezas: Array = Catalogo.PIEZAS[ranura]
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	var titulo := _etiqueta(Catalogo.titulo(ranura), 22)
	titulo.custom_minimum_size.x = 130
	fila.add_child(titulo)
	var valor := _etiqueta(f.pieza(ranura)["nombre"], 26)
	valor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for paso in [-1, 1]:
		var b := _boton("‹" if paso < 0 else "›", &"BotonFlecha", Vector2(68, 60))
		b.pressed.connect(func():
			f.set(ranura, wrapi(f.get(ranura) + paso, 0, piezas.size()))
			valor.text = f.pieza(ranura)["nombre"]
			_modelo.actualizar())
		fila.add_child(b)
		if paso < 0:
			fila.add_child(valor)
	_filas.add_child(fila)


## Título y una fila de botones excluyentes para una propiedad entera de la ficha.
func _fila_opciones(f: FichaPersonaje, propiedad: String, titulo: String, opciones: Array) -> void:
	_filas.add_child(_etiqueta(titulo, 22))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var grupo := ButtonGroup.new()
	for i in opciones.size():
		var b := _boton(opciones[i], &"BotonOpcion", Vector2(0, 56))
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = f.get(propiedad) == i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			f.set(propiedad, i)
			_modelo.actualizar()
			_actualizar_detalle())
		fila.add_child(b)
	_filas.add_child(fila)


## Colores: qué color se edita (principal, secundario, piel o cabello) y la rejilla de su paleta.
func _filas_colores(f: FichaPersonaje) -> void:
	var destinos := [
		["Principal", "color_principal", Catalogo.PALETA_TRAJE],
		["Secundario", "color_secundario", Catalogo.PALETA_TRAJE],
		["Piel", "color_piel", Catalogo.PALETA_PIEL],
		["Cabello", "color_cabello", Catalogo.PALETA_CABELLO],
	]
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var grupo := ButtonGroup.new()
	for i in destinos.size():
		var b := _boton(destinos[i][0], &"BotonOpcion", Vector2(0, 52))
		b.toggle_mode = true
		b.button_group = grupo
		b.button_pressed = i == _color_editado
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func():
			_color_editado = i
			_construir_filas.call_deferred())
		fila.add_child(b)
	_filas.add_child(fila)
	var propiedad: String = destinos[_color_editado][1]
	var actual: Color = f.get(propiedad)
	var rejilla := GridContainer.new()
	rejilla.columns = 7
	rejilla.add_theme_constant_override("h_separation", 8)
	rejilla.add_theme_constant_override("v_separation", 8)
	for c: Color in destinos[_color_editado][2]:
		var muestra := _boton("", &"", Vector2(0, 50))
		muestra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = c
		estilo.set_corner_radius_all(12)
		if c.is_equal_approx(actual):
			estilo.set_border_width_all(4)
			estilo.border_color = Color.WHITE
		for nombre in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			muestra.add_theme_stylebox_override(nombre, estilo)
		muestra.pressed.connect(func():
			f.set(propiedad, c)
			_modelo.actualizar()
			_construir_filas.call_deferred())
		rejilla.add_child(muestra)
	_filas.add_child(rejilla)


func _etiqueta(texto: String, tam: int) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tam)
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return etiqueta


func _boton(texto: String, variacion: StringName, tam: Vector2) -> Button:
	var b := Button.new()
	b.text = texto
	b.theme_type_variation = variacion
	b.custom_minimum_size = tam
	b.focus_mode = Control.FOCUS_NONE
	return b


func _mostrar_rival() -> void:
	var al_azar := _indice_rival >= Plantel.FICHAS.size()
	_rival.text = "Al azar" if al_azar else Plantel.FICHAS[_indice_rival].nombre


func _cambiar_rival(paso: int) -> void:
	_indice_rival = wrapi(_indice_rival + paso, 0, Plantel.FICHAS.size() + 1)
	_mostrar_rival()


func _pelear() -> void:
	Seleccion.jugador = _actual()
	if _indice_rival < Plantel.FICHAS.size():
		Seleccion.rival = Plantel.FICHAS[_indice_rival]
	else:
		var azar := FichaPersonaje.new()
		azar.aleatorizar()
		Seleccion.rival = azar
	if Seleccion.rival.se_parece_a(Seleccion.jugador):
		# Mismo traje en los dos rincones (p. ej. Búho contra Búho): el rival se viste de otro color.
		Seleccion.rival = Seleccion.rival.con_colores_alternos(Seleccion.jugador)
	Seleccion.indice_jugador = _indice
	Seleccion.indice_rival = _indice_rival
	Seleccion.guardar()
	get_tree().change_scene_to_file(ESCENA_COMBATE)


## Arrastrar sobre la vista gira al luchador; al soltar, el giro automático espera un poco.
func _on_vista_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_arrastrando = event.pressed
		if not event.pressed:
			_pausa_giro = 2.0
	elif event is InputEventMouseMotion and _arrastrando:
		_giro.rotation.y += event.relative.x * sensibilidad_arrastre
