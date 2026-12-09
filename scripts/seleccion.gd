extends Node
## Autoload: lo que se eligió en el menú para el próximo combate (fichas del jugador y del rival)
## y el luchador personalizado, que se guarda en user://luchador.cfg junto con la última elección.
## Si no hay nada elegido (p. ej. al abrir principal.tscn directo), el combate usa sus fichas.

const FichaPersonaje = preload("res://scripts/personajes/ficha_personaje.gd")
const RUTA := "user://luchador.cfg"

var jugador: FichaPersonaje
var rival: FichaPersonaje
## Luchador que el jugador armó en «Personalizar» (null si aún no hay).
var personalizado: FichaPersonaje
## Última elección del menú: índice en el carrusel del jugador y del rival.
var indice_jugador := 0
var indice_rival := 1


func _ready() -> void:
	cargar()


func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RUTA) != OK:
		return
	var datos = cfg.get_value("personalizado", "ficha", {})
	if datos is Dictionary and not datos.is_empty():
		personalizado = FichaPersonaje.new()
		personalizado.desde_dict(datos)
	indice_jugador = int(cfg.get_value("menu", "jugador", 0))
	indice_rival = int(cfg.get_value("menu", "rival", 1))


func guardar() -> void:
	var cfg := ConfigFile.new()
	if personalizado:
		cfg.set_value("personalizado", "ficha", personalizado.a_dict())
	cfg.set_value("menu", "jugador", indice_jugador)
	cfg.set_value("menu", "rival", indice_rival)
	var error := cfg.save(RUTA)
	if error != OK:
		push_warning("No se pudo guardar %s (error %d)" % [RUTA, error])
