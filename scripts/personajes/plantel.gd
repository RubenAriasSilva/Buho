@tool
extends RefCounted
## Plantel del menú de selección: las fichas de res://personajes/, en el orden del carrusel.
## Entre los seis cubren las cuatro complexiones, las tres estaturas y casi todas las piezas.

const FICHAS: Array = [
	preload("res://personajes/buho.tres"),
	preload("res://personajes/toro_rojo.tres"),
	preload("res://personajes/sombra.tres"),
	preload("res://personajes/chapulin.tres"),
	preload("res://personajes/el_tanque.tres"),
	preload("res://personajes/relampago.tres"),
]
