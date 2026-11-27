extends Node3D
## Misión · La mazmorra (blockout, estilo WoW / Deep Rock Galactic): 5 mechas juntos contra grupos
## de enemigos en 4 salas grandes a varias alturas; la puerta de salida de cada sala solo se abre
## al limpiarla. Al final, la sala del Coloso. Se puede morir: se reaparece a los 5 s en la entrada
## de la sala a la que ha llegado el grupo. Gana el equipo si cae el Coloso; los puestos van por
## puntos (daño + 150 por baja). Formas grises sin decorado: solo se prueba el espacio y el combate.

signal terminada(clasificacion: Array)

const Proyectil = preload("res://scripts/proyectil.gd")
const Catacumbas = preload("res://scripts/catacumbas.gd")

const Z0 := -1500.0
const FY := 40.0
const JUGADORES := 5
const CLASIFICAN := 5
const TIEMPO := 480.0
const TIEMPO_JEFE := 180.0
const REAPARECER := 5.0
const X_INICIO := 0.0
const META_X := -380.0
const TITULO := "MISIÓN · LA MAZMORRA (BLOCKOUT)"
const NOMBRE := "La mazmorra"
const CATAPULTAS_Z := []
const RUTA := []
const PREMIO_PUESTO := [3, 2, 2, 1, 1]
## Salas: [x de entrada, x de salida, medio ancho]
const SALAS := [[-50.0, -110.0, 25.0], [-130.0, -200.0, 30.0], [-220.0, -280.0, 30.0], [-300.0, -380.0, 35.0]]
const CONTROL := [[-2.0, FY], [-54.0, FY], [-134.0, FY], [-224.0, FY], [-304.0, FY]]

var fx
var mechas: Array = []
var llegados: Array = []  # aquí, todos (para el HUD y el Coloso)
var activa := false
var t := 0.0
var fase := "mazmorra"  # mazmorra | jefe_entra | jefe | fin
var t_fase := 0.0
var jefe = null
var derrotado := false
var cabecera := ""
var dano_de := {}
var bajas_de := {}
var espera_golpe := {}
var sala := -1          # la sala más lejana a la que ha entrado el grupo
var limpias := {}       # índice de sala → true
var enemigos := []      # por sala: Array de Enemigo
var puertas := []       # puerta de salida de cada sala (la última no tiene)
var t_muerto := {}

var gris: StandardMaterial3D
var gris_os: StandardMaterial3D
var naranja: StandardMaterial3D
var rojo: StandardMaterial3D
var verde: StandardMaterial3D
var piedra_os: StandardMaterial3D  # para el Coloso


# ---------------------------------------------------------------- formas
func _mat(c: Color, rugoso := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugoso
	m.metallic = metal
	return m


func _luminoso(c: Color, fuerza := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = fuerza
	return m


func _vis(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	padre.add_child(mi)
	return mi


func _p(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, y, Z0 + z)


## Caja sólida dada por sus esquinas (x0 > x1 o al revés, da igual), con la cara de arriba en y1.
func _bloque(xa: float, xb: float, za: float, zb: float, y0: float, y1: float, mat: Material) -> StaticBody3D:
	var tam := Vector3(absf(xa - xb), y1 - y0, absf(za - zb))
	var c := StaticBody3D.new()
	c.position = _p((xa + xb) * 0.5, (y0 + y1) * 0.5, (za + zb) * 0.5)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	col.shape = bs
	c.add_child(col)
	_vis(c, tam, Vector3.ZERO, mat)
	add_child(c)
	return c


## Rampa de A a B (puntos de la superficie), del ancho dado.
func _rampa(a: Vector3, b: Vector3, ancho: float) -> void:
	var dir := (b - a).normalized()
	var arriba := (Vector3.UP - dir * dir.dot(Vector3.UP)).normalized()
	var lado := dir.cross(arriba).normalized()
	var largo := a.distance_to(b) + 0.8
	var c := StaticBody3D.new()
	c.transform = Transform3D(Basis(dir, arriba, lado), (a + b) * 0.5 - arriba * 0.5)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(largo, 1.0, ancho)
	col.shape = bs
	c.add_child(col)
	_vis(c, bs.size, Vector3.ZERO, naranja)
	add_child(c)


## Suelo y muros de una sala rectangular con huecos de 12 m en las dos puertas (en z = 0).
func _sala(x_ent: float, x_sal: float, medio: float, alto := 22.0, suelo := true) -> void:
	if suelo:
		_bloque(x_ent, x_sal, -medio, medio, FY - 4.0, FY, gris)
	for lado in [-1.0, 1.0]:
		_bloque(x_ent, x_sal, lado * medio, lado * (medio + 1.5), FY, FY + alto, gris_os)
	for x in [x_ent, x_sal]:
		for lado in [-1.0, 1.0]:
			_bloque(x - 0.75, x + 0.75, lado * 6.0, lado * (medio + 1.5), FY, FY + alto, gris_os)


func _pasillo(x_ent: float, x_sal: float, medio := 6.0) -> void:
	_bloque(x_ent, x_sal, -medio, medio, FY - 4.0, FY, gris)
	for lado in [-1.0, 1.0]:
		_bloque(x_ent, x_sal, lado * medio, lado * (medio + 1.5), FY, FY + 14.0, gris_os)


func _columna(x: float, z: float, alto := 18.0) -> void:
	_bloque(x - 1.5, x + 1.5, z - 1.5, z + 1.5, FY, FY + alto, gris_os)


func _ready() -> void:
	gris = _mat(Color(0.62, 0.62, 0.6))
	gris_os = _mat(Color(0.38, 0.38, 0.4))
	piedra_os = gris_os
	naranja = _mat(Color(0.85, 0.5, 0.2))
	rojo = _luminoso(Color(0.9, 0.15, 0.1), 1.5)
	verde = _luminoso(Color(0.2, 0.9, 0.3), 1.5)

	# entrada y primer pasillo
	_bloque(0.0, -30.0, -10.0, 10.0, FY - 4.0, FY, gris)
	for lado in [-1.0, 1.0]:
		_bloque(0.0, -30.0, lado * 10.0, lado * 11.5, FY, FY + 14.0, gris_os)
	_bloque(1.5, 0.0, -11.5, 11.5, FY, FY + 14.0, gris_os)
	_pasillo(-30.0, -50.0)

	# sala 1 · las columnas: cornisas a +5 a los lados con rampas
	_sala(-50.0, -110.0, 25.0)
	for lado in [-1.0, 1.0]:
		_bloque(-68.0, -104.0, lado * 12.0, lado * 25.0, FY, FY + 5.0, gris)
		_rampa(_p(-56.0, FY, lado * 18.0), _p(-68.0, FY + 5.0, lado * 18.0), 6.0)
	for pos in [Vector2(-66, -6), Vector2(-66, 6), Vector2(-84, -7), Vector2(-84, 7), Vector2(-97, -15)]:
		_columna(pos.x, pos.y)
	_pasillo(-110.0, -130.0)

	# sala 2 · la cantera: foso central a -6, cornisas altas a +8
	_bloque(-130.0, -145.0, -30.0, 30.0, FY - 4.0, FY, gris)
	_bloque(-185.0, -200.0, -30.0, 30.0, FY - 4.0, FY, gris)
	for lado in [-1.0, 1.0]:
		_bloque(-145.0, -185.0, lado * 14.0, lado * 30.0, FY - 4.0, FY, gris)
	_bloque(-145.0, -185.0, -14.0, 14.0, FY - 10.0, FY - 6.0, gris)
	_rampa(_p(-145.0, FY, 0.0), _p(-157.0, FY - 6.0, 0.0), 9.0)
	_rampa(_p(-173.0, FY - 6.0, 0.0), _p(-185.0, FY, 0.0), 9.0)
	for lado in [-1.0, 1.0]:
		_bloque(-145.0, -185.0, lado * 13.0, lado * 14.0, FY - 6.0, FY, gris_os)  # pared del foso
		_bloque(-158.0, -182.0, lado * 15.0, lado * 30.0, FY, FY + 8.0, gris)
		_rampa(_p(-146.0, FY, lado * 18.0), _p(-158.0, FY + 8.0, lado * 18.0), 6.0)
	_sala(-130.0, -200.0, 30.0, 24.0, false)
	_columna(-150.0, 0.0, 6.0)
	_columna(-180.0, 0.0, 6.0)
	_pasillo(-200.0, -220.0)

	# sala 3 · el salón: estrado central a +3, balcones a +6
	_sala(-220.0, -280.0, 30.0, 24.0)
	_bloque(-242.0, -258.0, -8.0, 8.0, FY, FY + 3.0, gris)
	_rampa(_p(-232.0, FY, 0.0), _p(-242.0, FY + 3.0, 0.0), 8.0)
	_rampa(_p(-268.0, FY, 0.0), _p(-258.0, FY + 3.0, 0.0), 8.0)
	for lado in [-1.0, 1.0]:
		_bloque(-230.0, -272.0, lado * 23.0, lado * 30.0, FY, FY + 6.0, gris)
		_rampa(_p(-262.0, FY, lado * 16.0), _p(-262.0, FY + 6.0, lado * 23.5), 6.0)
		for x in [-232.0, -268.0]:
			_columna(x, lado * 12.0, 20.0)
	_pasillo(-280.0, -300.0)

	# sala 4 · la del Coloso
	_sala(-300.0, -380.0, 35.0, 34.0)
	_bloque(-380.0, -381.5, -36.5, 36.5, FY, FY + 34.0, gris_os)
	for pos in [Vector2(-318, -20), Vector2(-318, 20), Vector2(-362, -20), Vector2(-362, 20)]:
		_columna(pos.x, pos.y, 10.0)

	# puertas de salida de las salas 1–3 (se abren al limpiarlas)
	for i in 3:
		var x: float = SALAS[i][1]
		var pu := _bloque(x - 0.6, x + 0.6, -6.0, 6.0, FY, FY + 14.0, rojo)
		puertas.append(pu)
	# puerta de entrada a la sala del Coloso (se cierra detrás del grupo)
	var pc := _bloque(-300.6, -299.4, -6.0, 6.0, FY + 14.0, FY + 28.0, rojo)
	puertas.append(pc)

	# luz de obra (es blockout)
	for x in [-20.0, -80.0, -165.0, -250.0, -340.0]:
		var l := OmniLight3D.new()
		l.position = _p(x, FY + 18.0)
		l.omni_range = 70.0
		l.light_energy = 1.2
		add_child(l)

	enemigos = [[], [], [], []]


# ---------------------------------------------------------------- enemigos por sala
## Grupos: [tipo, x, z, altura sobre el suelo]
const GRUPOS := [
	[["raso", -80, -3, 0], ["raso", -80, 3, 0], ["raso", -83, 0, 0], ["raso", -77, 0, 0], ["grande", -88, 0, 0],
		["tirador", -92, -13.5, 5], ["tirador", -92, 13.5, 5], ["tirador", -76, -13.5, 5]],
	[["raso", -162, -5, -6], ["raso", -162, 5, -6], ["raso", -166, 0, -6], ["raso", -168, -6, -6], ["raso", -168, 6, -6],
		["raso", -158, 0, -6], ["grande", -170, 0, -6], ["tirador", -170, -16.5, 8], ["tirador", -170, 16.5, 8],
		["tirador", -176, -16.5, 8], ["grande", -192, 10, 0]],
	[["raso", -236, -15, 0], ["raso", -236, -11, 0], ["raso", -232, -13, 0], ["tirador", -240, -18, 0],
		["raso", -236, 15, 0], ["raso", -236, 11, 0], ["raso", -232, 13, 0], ["tirador", -240, 18, 0],
		["grande", -250, -3, 3], ["grande", -250, 3, 3], ["tirador", -250, -24.5, 6], ["tirador", -250, 24.5, 6]],
]


func _poner_enemigos() -> void:
	for lista in enemigos:
		for e in lista:
			if is_instance_valid(e):
				e.queue_free()
	enemigos = [[], [], [], []]
	for i in GRUPOS.size():
		for g in GRUPOS[i]:
			var e := Enemigo.new()
			e.mision = self
			e.tipo = g[0]
			e.inicio = _p(g[1], FY + g[3] + 0.2, g[2])
			add_child(e)
			enemigos[i].append(e)


# ---------------------------------------------------------------- empezar
func preparar(p_mechas: Array, p_fx) -> void:
	mechas = p_mechas
	llegados = mechas.duplicate()
	fx = p_fx
	activa = false
	t = 0.0
	t_fase = 0.0
	fase = "mazmorra"
	derrotado = false
	cabecera = ""
	dano_de.clear()
	bajas_de.clear()
	espera_golpe.clear()
	t_muerto.clear()
	limpias.clear()
	sala = -1
	for i in 3:
		puertas[i].position.y = FY + 7.0
		puertas[i].get_child(0).disabled = false
		puertas[i].get_child(1).material_override = rojo
	puertas[3].position.y = FY + 21.0
	puertas[3].get_child(0).disabled = true
	if jefe:
		jefe.queue_free()
		jefe = null
	_poner_enemigos()
	for k in mechas.size():
		var m = mechas[k]
		m.restablecer(_p(-8.0 - (k / 3) * 5.0, FY + 0.2, -5.0 + (k % 3) * 5.0), PI / 2)
		m.carrera = false
		m.equipo = 1
		dano_de[m] = 0.0
		bajas_de[m] = 0


func salir() -> void:
	activa = true
	for m in mechas:
		m.activo = true


func puntos(m) -> float:
	return dano_de.get(m, 0.0) + 150.0 * bajas_de.get(m, 0)


func clasificacion() -> Array:
	var r := mechas.duplicate()
	r.sort_custom(func(a, b): return puntos(a) > puntos(b))
	return r


func puesto(m) -> int:
	return clasificacion().find(m) + 1


func avance(m) -> float:
	return avance_x(m.global_position.x)


func avance_x(x: float) -> float:
	return clampf((X_INICIO - x) / (X_INICIO - META_X), 0.0, 1.0)


func paso(_m) -> bool:
	return derrotado


func texto_de(m) -> String:
	return "%d puntos · daño %d · bajas %d" % [puntos(m), dano_de.get(m, 0.0), bajas_de.get(m, 0)]


func premio(m, orden: Array) -> int:
	if not derrotado:
		return 0
	var i := orden.find(m)
	return PREMIO_PUESTO[i] if i >= 0 and i < PREMIO_PUESTO.size() else 0


## Línea del HUD bajo el puesto.
func texto_estado() -> String:
	if fase != "mazmorra":
		return "Sala del Coloso"
	if sala < 0:
		return "Entrada · avanza hacia la primera sala"
	var n := vivos_en(sala)
	return "Sala %d de 4 · %s" % [sala + 1, ("quedan %d enemigos" % n) if n > 0 else "¡limpia! la puerta está abierta"]


func vivos_en(i: int) -> int:
	if i < 0 or i >= enemigos.size():
		return 0
	return enemigos[i].filter(func(e): return is_instance_valid(e) and not e.muerto).size()


## Adónde tiene que ir el grupo cuando no hay enemigos cerca (para los bots).
func objetivo_equipo() -> Vector3:
	if sala < 0:
		return _p(-60.0, FY)
	if fase != "mazmorra":
		return _p(-340.0, FY)
	if limpias.has(sala) or vivos_en(sala) == 0:
		var sig: int = mini(sala + 1, SALAS.size() - 1)
		return _p((SALAS[sig][0] + SALAS[sig][1]) * 0.5, FY)
	# quedan enemigos: al centro de la sala
	return _p((SALAS[sala][0] + SALAS[sala][1]) * 0.5, FY)


func enemigo_cercano(p: Vector3, maximo := 70.0):
	var mejor = null
	var dmin := maximo
	if jefe and not jefe.muerto and fase == "jefe":
		return jefe
	for lista in enemigos:
		for e in lista:
			if is_instance_valid(e) and not e.muerto and e.despierto:
				var dd: float = p.distance_to(e.global_position)
				if dd < dmin:
					dmin = dd
					mejor = e
	return mejor


# ---------------------------------------------------------------- paso
func _physics_process(d: float) -> void:
	for k in espera_golpe.keys():
		espera_golpe[k] -= d
		if espera_golpe[k] <= 0.0:
			espera_golpe.erase(k)
	if not activa or mechas.is_empty():
		return
	t += d
	t_fase += d
	# hasta dónde ha llegado el grupo
	for m in mechas:
		if m.muerto:
			continue
		var x: float = m.global_position.x
		for i in SALAS.size():
			if x < SALAS[i][0] - 3.0 and i > sala:
				_entrar_sala(i)
	# rivales de cada mecha y reapariciones
	for m in mechas:
		if m.muerto:
			t_muerto[m] = t_muerto.get(m, 0.0) + d
			if t_muerto[m] >= REAPARECER:
				t_muerto[m] = 0.0
				var e := _entrada()
				m.restablecer(e + Vector3(0, 0, randf_range(-4.0, 4.0)), PI / 2)
				m.carrera = false
				m.activo = true
			continue
		m.rival = enemigo_cercano(m.global_position)
		if m.global_position.y < FY - 20.0:
			m.reaparecer(_entrada(), PI / 2)
	# salas limpias
	for i in 3:
		if sala >= i and not limpias.has(i) and vivos_en(i) == 0:
			limpias[i] = true
			var tw := create_tween()
			tw.tween_property(puertas[i], "position:y", FY + 7.0 + 15.0, 1.2)
			puertas[i].get_child(0).disabled = true
			puertas[i].get_child(1).material_override = verde
	match fase:
		"jefe_entra":
			if t_fase > 3.5:
				fase = "jefe"
				t_fase = 0.0
				jefe.despertar()
		"jefe":
			if jefe.muerto:
				derrotado = true
				cabecera = "[color=#7fe07f][b]¡Mazmorra completada! El Coloso ha caído.[/b][/color] Puestos por puntos (daño + 150 por baja)."
				_terminar()
			elif t_fase > TIEMPO_JEFE:
				cabecera = "[color=#ff7060][b]Se acabó el tiempo contra el Coloso.[/b][/color]"
				_terminar()
	if fase == "mazmorra" and t > TIEMPO:
		cabecera = "[color=#ff7060][b]Se acabó el tiempo.[/b][/color] Nadie se lleva mejoras."
		_terminar()


func _entrada() -> Vector3:
	var i := maxi(sala, 0)
	return _p(SALAS[i][0] - 5.0, FY + 0.5) if sala >= 0 else _p(-10.0, FY + 0.5)


func _entrar_sala(i: int) -> void:
	sala = i
	for e in enemigos[i]:
		if is_instance_valid(e):
			e.despierto = true
	if i == 3:
		# sala del Coloso: se cierra la puerta detrás y sale del suelo
		fase = "jefe_entra"
		t_fase = 0.0
		puertas[3].get_child(0).disabled = false
		create_tween().tween_property(puertas[3], "position:y", FY + 7.0, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		for m in mechas:
			if m.global_position.x > -300.0:
				if m.muerto:
					continue
				m.reaparecer(_p(-306.0, FY + 0.5, randf_range(-5.0, 5.0)), PI / 2)
		jefe = Catacumbas.Coloso.new()
		jefe.mision = self
		jefe.vida_max = 3500.0 * mechas.size()
		add_child(jefe)
		jefe.global_position = _p(-345.0, FY - 22.0)
		create_tween().tween_property(jefe, "global_position:y", FY, 3.2).set_trans(Tween.TRANS_SINE)
		for m in mechas:
			m.rival = jefe


func _terminar() -> void:
	fase = "fin"
	activa = false
	for m in mechas:
		m.activo = false
	terminada.emit(clasificacion())


func empujar(m, v: Vector3, aturde: float, clave) -> void:
	m.empuje += Vector3(v.x, 0, v.z)
	m.velocity.y = maxf(m.velocity.y, v.y)
	m.t_aturdido = maxf(m.t_aturdido, aturde)
	espera_golpe[clave] = 0.8


func apuntar(quien, cantidad: float, mata: bool) -> void:
	if quien == null or not (quien in mechas):
		return
	dano_de[quien] = dano_de.get(quien, 0.0) + cantidad
	if mata:
		bajas_de[quien] = bajas_de.get(quien, 0) + 1


# ---------------------------------------------------------------- enemigo
## Enemigo de la mazmorra. «raso»: pequeño y rápido, cuerpo a cuerpo. «tirador»: se queda en su
## sitio (en las alturas) y dispara. «grande»: lento y duro, golpe en área con aviso.
class Enemigo extends CharacterBody3D:
	const DATOS := {
		"raso": {"vida": 190.0, "vel": 9.0, "dano": 35.0, "alcance": 3.0, "radio": 0.9, "cad": 1.0, "alto": 2.2},
		"tirador": {"vida": 240.0, "vel": 4.0, "dano": 22.0, "alcance": 38.0, "radio": 1.1, "cad": 1.5, "alto": 3.4},
		"grande": {"vida": 1500.0, "vel": 4.5, "dano": 110.0, "alcance": 7.0, "radio": 2.3, "cad": 2.4, "alto": 5.5},
	}
	var mision
	var tipo := "raso"
	var inicio := Vector3.ZERO
	var vida := 100.0
	var vida_max := 100.0
	var muerto := false
	var despierto := false
	var radio := 1.0
	var equipo := 2
	var f: Dictionary
	var t_ataque := 1.0
	var t_aviso := 0.0
	var objetivo = null
	var mat: StandardMaterial3D
	var luz: StandardMaterial3D
	var anillo: MeshInstance3D

	func _ready() -> void:
		f = DATOS[tipo]
		vida_max = f.vida
		vida = vida_max
		radio = f.radio
		collision_layer = 8
		collision_mask = 1 | 2 | 8
		var col := CollisionShape3D.new()
		var cs := CapsuleShape3D.new()
		cs.radius = radio
		cs.height = maxf(f.alto, radio * 2.0 + 0.1)
		col.shape = cs
		col.position.y = f.alto * 0.5
		add_child(col)
		mat = mision._mat({"raso": Color(0.75, 0.25, 0.2), "tirador": Color(0.5, 0.3, 0.7), "grande": Color(0.45, 0.12, 0.1)}[tipo], 0.6, 0.3)
		mat.emission_enabled = true
		mat.emission = Color.BLACK
		luz = mision._luminoso(Color(1.0, 0.85, 0.2), 3.0)
		match tipo:
			"raso":
				mision._vis(self, Vector3(1.6, 1.4, 1.8), Vector3(0, 1.2, 0), mat)
				mision._vis(self, Vector3(1.0, 0.3, 0.2), Vector3(0, 1.5, -0.95), luz)
				for x in [-0.6, 0.6]:
					mision._vis(self, Vector3(0.4, 0.8, 0.4), Vector3(x, 0.4, 0), mat)
			"tirador":
				mision._vis(self, Vector3(1.6, 3.0, 1.6), Vector3(0, 1.5, 0), mat)
				mision._vis(self, Vector3(0.5, 0.5, 2.0), Vector3(0.6, 2.6, -1.0), mision.gris_os)
				mision._vis(self, Vector3(1.0, 0.3, 0.2), Vector3(0, 2.8, -0.85), luz)
			"grande":
				mision._vis(self, Vector3(3.8, 3.6, 3.0), Vector3(0, 3.2, 0), mat)
				mision._vis(self, Vector3(2.0, 1.2, 1.6), Vector3(0, 5.4, -0.4), mat)
				mision._vis(self, Vector3(1.4, 0.3, 0.2), Vector3(0, 5.5, -1.25), luz)
				for x in [-2.4, 2.4]:
					mision._vis(self, Vector3(1.2, 3.4, 1.2), Vector3(x, 2.4, -0.6), mat)
				for x in [-1.0, 1.0]:
					mision._vis(self, Vector3(1.2, 1.6, 1.4), Vector3(x, 0.8, 0), mision.gris_os)
				anillo = MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0
				cm.bottom_radius = 1.0
				cm.height = 0.08
				anillo.mesh = cm
				anillo.material_override = mision._luminoso(Color(1, 0.3, 0.1), 2.0)
				anillo.position.y = 0.1
				anillo.visible = false
				add_child(anillo)
		global_position = inicio

	func centro() -> Vector3:
		return global_position + Vector3(0, f.alto * 0.55, 0)

	func cargando_golpe() -> bool:
		return t_aviso > 0.0

	func recibir(c: float, g: bool, e: Vector3, dir := Vector3.ZERO, at := 0.5) -> void:
		recibir_de(null, c, g, e, dir, at)

	func recibir_de(quien, c: float, _g: bool, e: Vector3, _dir := Vector3.ZERO, _at := 0.5) -> void:
		if muerto:
			return
		despierto = true
		var real := minf(c, vida)
		vida -= c
		if tipo != "grande":
			velocity += Vector3(e.x, 0, e.z) * 0.4
		mat.emission = Color(1, 0.7, 0.4) * 0.6
		create_tween().tween_property(mat, "emission", Color.BLACK, 0.12)
		var mata := vida <= 0.0
		mision.apuntar(quien, real, mata)
		if mata:
			muerto = true
			mision.fx.explosion(centro(), 0.6 if tipo == "raso" else (0.8 if tipo == "tirador" else 1.6))
			get_child(0).disabled = true
			visible = false
			global_position += Vector3(0, -60, 0)

	func _objetivo():
		var mejor = null
		var dmin := 1e9
		for m in mision.mechas:
			if m.muerto or not m.activo:
				continue
			var dd: float = global_position.distance_to(m.global_position)
			if dd < dmin:
				dmin = dd
				mejor = m
		return mejor

	func _physics_process(d: float) -> void:
		if muerto or not despierto or not mision.activa:
			return
		if global_position.y < mision.FY - 12.0:
			global_position = inicio  # se ha colado por el suelo (le ha pisado un mecha)
			velocity = Vector3.ZERO
		t_ataque -= d
		velocity.y -= 30.0 * d
		if objetivo == null or objetivo.muerto or randf() < d * 0.5:
			objetivo = _objetivo()
		if objetivo == null:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * d)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * d)
			move_and_slide()
			return
		var a: Vector3 = objetivo.global_position - global_position
		var dh := Vector2(a.x, a.z).length()
		var dir := Vector3(a.x, 0, a.z).normalized()
		var quiero := Vector3.ZERO
		match tipo:
			"raso":
				if t_aviso > 0.0:
					t_aviso -= d
					if t_aviso <= 0.0 and dh < f.alcance + 2.6:
						objetivo.recibir(f.dano, true, dir * 8.0, dir, 0.25)
				elif dh < f.alcance + 1.9 and t_ataque <= 0.0:
					t_aviso = 0.35
					t_ataque = f.cad
				else:
					quiero = dir * f.vel
			"tirador":
				var vuelta := inicio - global_position
				vuelta.y = 0
				if vuelta.length() > 3.0:
					quiero = vuelta.normalized() * f.vel
				if dh < f.alcance and t_ataque <= 0.0:
					t_ataque = f.cad * randf_range(0.8, 1.25)
					var desde := centro() + Vector3(0, 0.6, 0) + dir * 1.6
					var hacia: Vector3 = objetivo.centro() + objetivo.velocity * (dh / 48.0) + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 1.5
					var p = mision.Proyectil.new()
					p.preparar(self, desde, (hacia - desde).normalized() * 48.0, f.dano, Color(0.8, 0.4, 1.0), 1.2, 1.0, 3.0)
					mision.fx.add_child(p)
					mision.fx.fogonazo(desde, Color(0.8, 0.4, 1.0))
			"grande":
				if t_aviso > 0.0:
					t_aviso -= d
					anillo.visible = true
					var r: float = lerpf(1.0, f.alcance + 2.0, 1.0 - t_aviso / 0.8)
					anillo.scale = Vector3(r, 1, r)
					if t_aviso <= 0.0:
						anillo.visible = false
						mision.fx.polvo(global_position, Vector3.ZERO)
						for m in mision.mechas:
							if m.muerto:
								continue
							var b: Vector3 = m.global_position - global_position
							if Vector2(b.x, b.z).length() < f.alcance + 2.0 and absf(b.y) < 4.0:
								var db := Vector3(b.x, 0, b.z).normalized()
								m.recibir(f.dano, true, db * 22.0, db, 0.6)
				elif dh < f.alcance + 1.5 and t_ataque <= 0.0:
					t_aviso = 0.8
					t_ataque = f.cad
				else:
					quiero = dir * f.vel
		# que no se amontonen
		for lista in mision.enemigos:
			for o in lista:
				if o != self and is_instance_valid(o) and not o.muerto:
					var s: Vector3 = global_position - o.global_position
					s.y = 0
					var l := s.length()
					if l < radio + o.radio + 0.8 and l > 0.01:
						quiero += s / l * 4.0
		velocity.x = move_toward(velocity.x, quiero.x, 40.0 * d)
		velocity.z = move_toward(velocity.z, quiero.z, 40.0 * d)
		move_and_slide()
		if dh > 0.5:
			look_at(global_position + dir, Vector3.UP)
		luz.emission = Color(1.0, 0.85, 0.2) * (6.0 if t_aviso > 0.0 else 3.0)
