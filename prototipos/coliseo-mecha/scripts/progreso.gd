extends RefCounted
## Mejoras ganadas jugando (Diego, 27 nov: «a medida que juegas vas ganando mejoras»).
## Se empieza con lo de serie; las partidas reparten desbloqueos según el puesto.
## Se guarda en user://progreso.json.

const Piezas = preload("res://scripts/piezas.gd")
const Modulos = preload("res://scripts/modulos.gd")
const ARCHIVO := "user://progreso.json"

const DE_SERIE := ["piernas:bipedas", "torso:estandar", "cabeza:estandar", "arma:puno", "arma:rotativo",
	"mod:prop_peq", "mod:escudo_peq", "mod:bateria"]
## Desbloqueos por puesto en la carrera (1º, 2º, …).
const PREMIO_PUESTO := [3, 2, 2, 1, 1, 1]

var tiene := {}  # clave → true
var guardar := true


func _init(p_guardar := true) -> void:
	guardar = p_guardar
	for k in DE_SERIE:
		tiene[k] = true
	if guardar and FileAccess.file_exists(ARCHIVO):
		var f := FileAccess.open(ARCHIVO, FileAccess.READ)
		var datos = JSON.parse_string(f.get_as_text())
		if datos is Array:
			for k in datos:
				tiene[str(k)] = true


static func clave(hueco: String, id: String) -> String:
	if hueco == "brazo_i" or hueco == "brazo_d":
		return "arma:" + id
	return hueco + ":" + id


func pieza(hueco: String, id: String) -> bool:
	return tiene.has(clave(hueco, id))


func modulo(id: String) -> bool:
	return tiene.has("mod:" + id)


func todas() -> Array:
	var r := []
	for id in Piezas.PIERNAS:
		r.append("piernas:" + id)
	for id in Piezas.TORSOS:
		r.append("torso:" + id)
	for id in Piezas.CABEZAS:
		r.append("cabeza:" + id)
	for id in Piezas.ARMAS:
		r.append("arma:" + id)
	for id in Modulos.CATALOGO:
		r.append("mod:" + id)
	return r


static func nombre(k: String) -> String:
	var partes := k.split(":")
	match partes[0]:
		"piernas":
			return Piezas.PIERNAS[partes[1]].nombre
		"torso":
			return Piezas.TORSOS[partes[1]].nombre
		"cabeza":
			return Piezas.CABEZAS[partes[1]].nombre
		"arma":
			return Piezas.ARMAS[partes[1]].nombre
		"mod":
			return Modulos.CATALOGO[partes[1]].nombre
	return k


## Da `n` mejoras al azar de las que faltan; devuelve sus nombres.
func premiar(n: int) -> Array[String]:
	var faltan := todas().filter(func(k): return not tiene.has(k))
	faltan.shuffle()
	var r: Array[String] = []
	for k in faltan.slice(0, n):
		tiene[k] = true
		r.append(nombre(k))
	_guardar()
	return r


func cuantas() -> Vector2i:
	return Vector2i(tiene.size(), todas().size())


func _guardar() -> void:
	if not guardar:
		return
	var f := FileAccess.open(ARCHIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(tiene.keys()))
