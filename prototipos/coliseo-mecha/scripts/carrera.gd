extends Node3D
## Misión 1 · La carrera del acueducto: 10 mechas corren por un acueducto romano hasta entrar
## en el Coliseo. Trampillas que se hunden, barredoras, rampa con catapultas sobre un abismo,
## un pasillo con balistas y drones, un puente con péndulos y la bajada hasta la meta en la arena.
## Aquí nadie muere: los golpes empujan y aturden; si te caes, vuelves al último punto de control.
## Pasan los 6 primeros en cruzar la meta.

signal terminada(clasificacion: Array)  # mechas en orden de llegada (los que no llegaron, detrás)

const Proyectil = preload("res://scripts/proyectil.gd")

const ALTO := 12.0       # altura del acueducto
const ALTO2 := 16.0      # tras el abismo
const SALIDA_X := 470.0
const META_X := 36.0
const CLASIFICAN := 6
const TIEMPO := 240.0
## Puntos de control [x, altura del suelo]
const CONTROL := [[472.0, ALTO], [392.0, ALTO], [316.0, ALTO], [270.0, ALTO2], [242.0, ALTO2], [158.0, ALTO2], [104.0, ALTO2]]
## Ruta de los bots: [x, y, medio ancho por el que pueden ir]
const RUTA := [[475.0, ALTO, 9.0], [395.0, ALTO, 9.0], [318.0, ALTO, 9.0], [289.0, 20.0, 0.0], [262.0, ALTO2, 7.0],
	[245.0, ALTO2, 8.0], [160.0, ALTO2, 7.0], [108.0, ALTO2, 2.5], [100.0, ALTO2, 2.5], [48.0, 1.0, 4.0], [10.0, 0.0, 6.0]]
const CATAPULTAS_Z := [-7.0, 0.0, 7.0]
const Z0 := 0.0
const TITULO := "MISIÓN 1 · LA CARRERA DEL ACUEDUCTO"
const NOMBRE := "Carrera del acueducto"
const X_INICIO := 500.0
var fase := "carrera"  # misma interfaz que las catacumbas (allí hay fase de jefe)
var jefe = null

var fx
var mechas: Array = []
var activa := false
var t := 0.0
var llegados: Array = []
var control_de := {}  # mecha → índice del último punto de control
var espera_golpe := {}  # [mecha, obstáculo] → tiempo hasta poder volver a golpear
var acabada := false
var t_fin := -1.0

var piedra: StandardMaterial3D
var piedra_os: StandardMaterial3D
var bronce: StandardMaterial3D
var rojo: StandardMaterial3D
var brillo: StandardMaterial3D
var barrera: StaticBody3D
var trampillas: Array = []   # {cuerpo, malla, mat, estado, t}
var t_trampillas := 0.0
var barredoras: Array = []   # {pivote, w}
var pendulos: Array = []     # {pivote, martillo, fase}
var torretas: Array = []     # {nodo, t}
var drones: Array = []
var meta_luz: OmniLight3D


# ---------------------------------------------------------------- construir
func _mat(c: Color, rugoso := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugoso
	m.metallic = metal
	return m


func _caja_visual(padre: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi


func _solido(tam: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> StaticBody3D:
	var c := StaticBody3D.new()
	c.position = pos
	c.rotation = rot
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	col.shape = bs
	c.add_child(col)
	_caja_visual(c, tam, Vector3.ZERO, mat)
	add_child(c)
	return c


## Suelo plano de x1 a x0 (x1 > x0) con la cara de arriba a la altura `y`.
func _plataforma(x0: float, x1: float, y: float, ancho: float, mat: Material) -> void:
	_solido(Vector3(x1 - x0, 1.0, ancho), Vector3((x0 + x1) * 0.5, y - 0.5, 0), mat)


## Rampa de (x_alto, y_alto) a (x_bajo, y_bajo), con la cara de arriba en esa línea.
func _rampa(xa: float, ya: float, xb: float, yb: float, ancho: float, mat: Material) -> void:
	var dx := xb - xa
	var dy := yb - ya
	var largo := sqrt(dx * dx + dy * dy)
	var ang := atan2(dy, dx)
	var arriba := Vector3(-sin(ang), cos(ang), 0)
	var centro := Vector3((xa + xb) * 0.5, (ya + yb) * 0.5, 0) - arriba * 0.5
	_solido(Vector3(largo + 0.6, 1.0, ancho), centro, mat, Vector3(0, 0, ang))


## Arcos del acueducto bajo el tramo, hasta el suelo.
func _arcos(x0: float, x1: float, y: float, ancho: float) -> void:
	var x := x0
	while x < x1:
		for z in [-ancho * 0.5 + 1.0, ancho * 0.5 - 1.0]:
			_caja_visual(self, Vector3(2.4, y - 1.0, 2.0), Vector3(x, (y - 1.0) * 0.5, z), piedra_os)
		_caja_visual(self, Vector3(2.4, 1.6, ancho), Vector3(x, y - 1.8, 0), piedra_os)
		x += 12.0


func _ready() -> void:
	piedra = _mat(Color(0.86, 0.79, 0.66))
	piedra_os = _mat(Color(0.62, 0.56, 0.47))
	bronce = _mat(Color(0.7, 0.45, 0.2), 0.4, 0.8)
	rojo = _mat(Color(0.6, 0.12, 0.08))
	brillo = StandardMaterial3D.new()
	brillo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brillo.albedo_color = Color(1.0, 0.7, 0.2)
	brillo.emission_enabled = true
	brillo.emission = Color(1.0, 0.7, 0.2)
	brillo.emission_energy_multiplier = 3.0

	# salida
	_plataforma(475.0, 500.0, ALTO, 26.0, piedra)
	_caja_visual(self, Vector3(1.5, 14, 1.5), Vector3(476, ALTO + 7, -13), piedra)
	_caja_visual(self, Vector3(1.5, 14, 1.5), Vector3(476, ALTO + 7, 13), piedra)
	_caja_visual(self, Vector3(1.6, 2.0, 27.5), Vector3(476, ALTO + 14, 0), rojo)
	barrera = _solido(Vector3(1.0, 6.0, 26.0), Vector3(SALIDA_X, ALTO + 3.0, 0), brillo)
	for z in [-13.5, 13.5]:
		_solido(Vector3(25.0, 1.4, 1.0), Vector3(487.5, ALTO + 0.7, z), piedra_os)

	# 1 · trampillas (15 × 6 losas de 4 m entre x 395 y 475)
	for i in 20:
		for j in 6:
			var x := 475.0 - 2.0 - i * 4.0
			var z := -10.0 + j * 4.0
			var mat := _mat(Color(0.8, 0.72, 0.58) if (i + j) % 2 == 0 else Color(0.72, 0.64, 0.5))
			mat.emission_enabled = true
			mat.emission = Color.BLACK
			var c := _solido(Vector3(3.9, 1.0, 3.9), Vector3(x, ALTO - 0.5, z), mat)
			trampillas.append({"cuerpo": c, "mat": mat, "estado": 0, "t": 0.0, "y": ALTO - 0.5})
	_arcos(395.0, 500.0, ALTO, 24.0)

	# 2 · barredoras
	_plataforma(318.0, 395.0, ALTO, 24.0, piedra)
	_arcos(318.0, 395.0, ALTO, 24.0)
	var w := 1.1
	for x in [382.0, 362.0, 342.0, 325.0]:
		var piv := Node3D.new()
		piv.position = Vector3(x, ALTO, 0)
		add_child(piv)
		_solido(Vector3(1.6, 4.0, 1.6), Vector3(x, ALTO + 2.0, 0), bronce)
		_caja_visual(piv, Vector3(24.0, 1.2, 1.1), Vector3(0, 1.6, 0), bronce)
		_caja_visual(piv, Vector3(24.2, 0.2, 1.2), Vector3(0, 2.25, 0), brillo)
		barredoras.append({"pivote": piv, "w": w})
		w = -w * 1.12

	# 3 · rampa, catapultas y abismo
	_rampa(290.0, 20.0, 318.0, ALTO, 24.0, piedra)
	_plataforma(284.0, 290.0, 20.0, 24.0, piedra)
	for z in CATAPULTAS_Z:
		_caja_visual(self, Vector3(5.0, 0.3, 5.0), Vector3(287.0, 20.15, z), brillo)
		_caja_visual(self, Vector3(1.0, 2.0, 5.0), Vector3(289.5, 21.0, z), bronce)
	_plataforma(245.0, 274.0, ALTO2, 24.0, piedra)
	_arcos(284.0, 318.0, 16.0, 24.0)
	_arcos(245.0, 274.0, ALTO2, 24.0)

	# 4 · pasillo de las balistas y los drones
	_plataforma(160.0, 245.0, ALTO2, 24.0, piedra)
	_arcos(160.0, 245.0, ALTO2, 24.0)
	for z in [-12.5, 12.5]:
		_solido(Vector3(85.0, 2.2, 1.0), Vector3(202.5, ALTO2 + 1.1, z), piedra_os)
	for k in 5:
		var x := 236.0 - k * 17.0
		var z := 12.5 if k % 2 == 0 else -12.5
		var tor := _solido(Vector3(2.2, 2.2, 2.2), Vector3(x, ALTO2 + 3.3, z), bronce)
		_caja_visual(tor, Vector3(0.5, 0.5, 2.6), Vector3(0, 0.3, -1.2 * signf(z)), piedra_os)
		torretas.append({"nodo": tor, "t": 0.5 + k * 0.4})
	for x in [225.0, 205.0, 190.0, 176.0]:
		_solido(Vector3(3.0, 3.0, 4.0), Vector3(x, ALTO2 + 1.5, randf_range(-6.0, 6.0)), piedra)
	for k in 5:
		var dron := Dron.new()
		dron.carrera = self
		dron.inicio = Vector3(232.0 - k * 15.0, ALTO2 + 3.0, randf_range(-6.0, 6.0))
		add_child(dron)
		drones.append(dron)

	# 5 · puente estrecho con péndulos
	_plataforma(105.0, 160.0, ALTO2, 10.0, piedra)
	_arcos(105.0, 160.0, ALTO2, 10.0)
	var fase := 0.0
	for x in [150.0, 136.0, 122.0, 110.0]:
		_caja_visual(self, Vector3(1.4, 18.0, 1.4), Vector3(x, ALTO2 + 9.0, -8.0), piedra_os)
		_caja_visual(self, Vector3(1.4, 18.0, 1.4), Vector3(x, ALTO2 + 9.0, 8.0), piedra_os)
		_caja_visual(self, Vector3(1.6, 1.6, 17.5), Vector3(x, ALTO2 + 18.0, 0), piedra_os)
		var piv := Node3D.new()
		piv.position = Vector3(x, ALTO2 + 17.5, 0)
		add_child(piv)
		_caja_visual(piv, Vector3(0.4, 13.0, 0.4), Vector3(0, -6.5, 0), bronce)
		var martillo := _caja_visual(piv, Vector3(3.0, 3.2, 6.0), Vector3(0, -14.0, 0), bronce)
		_caja_visual(martillo, Vector3(3.1, 0.3, 6.1), Vector3(0, 1.2, 0), brillo)
		pendulos.append({"pivote": piv, "martillo": martillo, "fase": fase})
		fase += 1.7

	# 6 · bajada hasta la puerta del Coliseo y meta en la arena
	_rampa(46.0, 0.0, 105.0, ALTO2, 12.0, piedra)
	var x := 50.0
	while x < 105.0:
		var h := (x - 46.0) / 59.0 * ALTO2
		if h > 2.0:
			_caja_visual(self, Vector3(2.4, h - 0.5, 10.0), Vector3(x, (h - 0.5) * 0.5, 0), piedra_os)
		x += 12.0
	for z in [-9.0, 9.0]:
		_caja_visual(self, Vector3(2.2, 12.0, 2.2), Vector3(META_X, 6.0, z), piedra)
	_caja_visual(self, Vector3(2.4, 2.4, 20.4), Vector3(META_X, 13.2, 0), piedra)
	_caja_visual(self, Vector3(0.3, 0.15, 18.0), Vector3(META_X, 0.05, 0), brillo)
	meta_luz = OmniLight3D.new()
	meta_luz.position = Vector3(META_X, 9.0, 0)
	meta_luz.light_color = Color(1, 0.8, 0.4)
	meta_luz.omni_range = 25.0
	meta_luz.light_energy = 2.0
	add_child(meta_luz)


# ---------------------------------------------------------------- empezar
## Pone a los mechas en la salida (dos filas de cinco) y cierra la barrera.
func preparar(p_mechas: Array, p_fx) -> void:
	mechas = p_mechas
	fx = p_fx
	llegados.clear()
	control_de.clear()
	espera_golpe.clear()
	acabada = false
	activa = false
	t = 0.0
	t_fin = -1.0
	barrera.process_mode = Node.PROCESS_MODE_INHERIT
	barrera.visible = true
	barrera.get_child(0).disabled = false
	for tr in trampillas:
		_trampilla_subir(tr)
	for d in drones:
		d.reiniciar()
	var orden := range(mechas.size())
	orden.shuffle()
	for k in mechas.size():
		var m = mechas[orden[k]]
		var fila := k / 5
		var col := k % 5
		m.restablecer(Vector3(487.0 + fila * 7.0, ALTO + 0.1, -10.0 + col * 5.0), PI / 2)
		m.carrera = true
		control_de[m] = 0


func salir() -> void:
	activa = true
	barrera.visible = false
	barrera.get_child(0).disabled = true
	for m in mechas:
		m.activo = true


## Posición de cada mecha: los que llegaron, por orden; los demás, por lo que han avanzado.
func clasificacion() -> Array:
	var resto := mechas.filter(func(m): return not (m in llegados))
	resto.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	return llegados + resto


func puesto(m) -> int:
	return clasificacion().find(m) + 1


func avance(m) -> float:
	return avance_x(m.global_position.x)


func avance_x(x: float) -> float:
	return clampf((X_INICIO - x) / (X_INICIO - META_X), 0.0, 1.0)


## Para la tabla final y los premios.
func paso(m) -> bool:
	return m in llegados


func texto_de(m) -> String:
	return "clasificado" if m in llegados else "eliminado"


func premio(m, orden: Array) -> int:
	var Progreso = load("res://scripts/progreso.gd")
	var i := orden.find(m)
	if m in llegados and i < Progreso.PREMIO_PUESTO.size():
		return Progreso.PREMIO_PUESTO[i]
	return 0


# ---------------------------------------------------------------- paso
func _suelo(x: float) -> float:
	if x > 318.0:
		return ALTO
	if x > 284.0:
		return ALTO
	if x > 105.0:
		return ALTO2
	if x > 46.0:
		return (x - 46.0) / 59.0 * ALTO2
	return 0.0


func _physics_process(d: float) -> void:
	for k in espera_golpe.keys():
		espera_golpe[k] -= d
		if espera_golpe[k] <= 0.0:
			espera_golpe.erase(k)
	for b in barredoras:
		b.pivote.rotation.y += b.w * d
	for p in pendulos:
		p.pivote.rotation.x = sin(t * 1.3 + p.fase) * 1.05
	if not activa or mechas.is_empty():
		return
	t += d
	_trampillas_paso(d)
	_torretas_paso(d)
	for m in mechas:
		_mecha_paso(m)
	if not acabada and (llegados.size() >= mini(CLASIFICAN, mechas.size()) or t >= TIEMPO):
		acabada = true
		t_fin = 0.0
	if acabada:
		t_fin += d
		if t_fin > 2.5:
			activa = false
			for m in mechas:
				m.activo = false
			terminada.emit(clasificacion())


func _mecha_paso(m) -> void:
	var p: Vector3 = m.global_position
	# rival = el mecha más cercano (para los golpes con estocada y la ayuda al apuntar)
	var cerca = null
	var dmin := 1e9
	for o in mechas:
		if o != m:
			var dd: float = p.distance_squared_to(o.global_position)
			if dd < dmin:
				dmin = dd
				cerca = o
	m.rival = cerca
	if m in llegados:
		return
	# meta
	if p.x < META_X and p.y < 4.0:
		llegados.append(m)
		fx.chispas(m.centro(), Vector3.UP, Color(1, 0.85, 0.3), 60, 14.0)
		return
	# puntos de control
	var i: int = control_de.get(m, 0)
	while i + 1 < CONTROL.size() and p.x < CONTROL[i + 1][0] and p.y > CONTROL[i + 1][1] - 1.0:
		i += 1
	control_de[m] = i
	# caída
	if p.y < _suelo(p.x) - 6.0:
		var c: Array = CONTROL[i]
		m.reaparecer(Vector3(c[0] - 2.0, c[1] + 0.5, randf_range(-5.0, 5.0) if c[0] > 160.0 or c[0] < 104.0 else randf_range(-2.0, 2.0)), PI / 2)
		return
	# barredoras: la viga a la altura de las piernas
	for b in barredoras:
		var piv: Node3D = b.pivote
		var r := p - piv.global_position
		if absf(r.y) > 3.2 or Vector2(r.x, r.z).length() > 12.5:
			continue
		var local := piv.global_basis.inverse() * r
		if absf(local.z) < 1.9 and not espera_golpe.has([m, piv]):
			var empuje := Vector3(r.z, 0, -r.x).normalized() * signf(b.w)
			_empujar(m, empuje * 26.0 + Vector3.UP * 9.0, 0.5, [m, piv])
	# péndulos
	for pe in pendulos:
		var mart: Node3D = pe.martillo
		var r: Vector3 = m.centro() - mart.global_position
		if absf(r.x) < 3.4 and absf(r.y) < 4.5 and absf(r.z) < 4.8 and not espera_golpe.has([m, mart]):
			var vel := cos(t * 1.3 + pe.fase)  # sentido del balanceo
			_empujar(m, Vector3(0, 8.0, -signf(vel) * 30.0), 0.6, [m, mart])
	# catapultas
	if absf(p.x - 287.0) < 2.6 and absf(p.y - 20.0) < 1.0 and m.is_on_floor():
		for z in CATAPULTAS_Z:
			if absf(p.z - z) < 2.6:
				m.velocity.y = 24.0
				m.vel_h = Vector3(-17.0, 0, 0)
				fx.polvo(p, Vector3(1, 0, 0))


func _empujar(m, v: Vector3, aturde: float, clave) -> void:
	m.empuje += Vector3(v.x, 0, v.z)
	m.velocity.y = maxf(m.velocity.y, v.y)
	m.t_aturdido = maxf(m.t_aturdido, aturde)
	espera_golpe[clave] = 0.8
	fx.chispas(m.centro(), v.normalized(), Color(1, 0.8, 0.4), 30, 12.0)


func _trampilla_subir(tr: Dictionary) -> void:
	tr.estado = 0
	tr.t = 0.0
	tr.cuerpo.position.y = tr.y
	tr.cuerpo.visible = true
	tr.cuerpo.get_child(0).disabled = false
	tr.mat.emission = Color.BLACK


func _trampillas_paso(d: float) -> void:
	t_trampillas -= d
	if t_trampillas <= 0.0:
		t_trampillas = 0.35
		for k in 4:
			var tr: Dictionary = trampillas.pick_random()
			if tr.estado == 0:
				tr.estado = 1
				tr.t = 0.9
	for tr in trampillas:
		if tr.estado == 0:
			continue
		tr.t -= d
		if tr.estado == 1:
			tr.mat.emission = Color(1.0, 0.2, 0.1) * (0.4 + 0.6 * absf(sin(tr.t * 18.0)))
			if tr.t <= 0.0:
				tr.estado = 2
				tr.t = 2.2
				tr.cuerpo.get_child(0).disabled = true
				var tw := create_tween()
				tw.tween_property(tr.cuerpo, "position:y", tr.y - 6.0, 0.4)
		elif tr.estado == 2 and tr.t <= 0.0:
			_trampilla_subir(tr)


func _torretas_paso(d: float) -> void:
	for tor in torretas:
		tor.t -= d
		if tor.t > 0.0:
			continue
		tor.t = 1.9
		var origen: Vector3 = tor.nodo.global_position
		var mejor = null
		var dmin := 32.0
		for m in mechas:
			var dd: float = origen.distance_to(m.centro())
			if dd < dmin and not (m in llegados):
				dmin = dd
				mejor = m
		if mejor == null:
			continue
		var objetivo: Vector3 = mejor.centro() + mejor.velocity * (dmin / 45.0)
		var dir := (objetivo - origen).normalized()
		var bala := Proyectil.new()
		bala.preparar(tor.nodo, origen + dir * 2.0, dir * 45.0, 0.0, Color(1.0, 0.35, 0.15), 1.6, 1.6, 15.0)
		fx.add_child(bala)
		fx.fogonazo(origen + dir * 2.0, Color(1.0, 0.5, 0.2))


# ---------------------------------------------------------------- drones
## Dron de bronce que persigue al mecha más cercano y explota al tocarlo (empuja mucho).
## Se puede derribar a tiros.
class Dron extends CharacterBody3D:
	var carrera
	var inicio := Vector3.ZERO
	var vida := 40.0
	var t_fuera := 0.0
	var mat: StandardMaterial3D

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 1
		var col := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.9
		col.shape = sh
		add_child(col)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.9
		sm.height = 1.8
		mi.mesh = sm
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.7, 0.45, 0.2)
		mat.metallic = 0.8
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = Color(1, 0.2, 0.1) * 0.4
		mi.material_override = mat
		add_child(mi)
		for k in [-1.0, 1.0]:
			var ala := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.2, 0.1, 1.6)
			ala.mesh = bm
			ala.position = Vector3(0, 0.3, 0.9 * k)
			ala.material_override = mat
			add_child(ala)
		reiniciar()

	func reiniciar() -> void:
		position = inicio
		vida = 40.0
		t_fuera = 0.0
		visible = true
		velocity = Vector3.ZERO

	func recibir(cantidad: float, _golpe: bool, _empujon: Vector3, _dir := Vector3.ZERO, _aturdido := 0.5) -> void:
		if t_fuera > 0.0:
			return
		vida -= maxf(cantidad, 10.0)
		if vida <= 0.0:
			_fuera(false)

	func _fuera(explota: bool) -> void:
		var fx = carrera.fx
		if fx:
			fx.explosion(global_position, 0.9 if explota else 0.5)
		if explota:
			for m in carrera.mechas:
				var r: Vector3 = m.centro() - global_position
				if r.length() < 6.5:
					var dir := Vector3(r.x, 0, r.z).normalized()
					m.empuje += dir * 22.0
					m.velocity.y = maxf(m.velocity.y, 10.0)
					m.t_aturdido = maxf(m.t_aturdido, 0.5)
		t_fuera = 3.5
		visible = false
		position = inicio + Vector3(0, -40, 0)

	func _physics_process(d: float) -> void:
		if not carrera.activa:
			return
		if t_fuera > 0.0:
			t_fuera -= d
			if t_fuera <= 0.0:
				reiniciar()
			return
		var mejor = null
		var dmin := 24.0
		for m in carrera.mechas:
			var dd: float = global_position.distance_to(m.centro())
			if dd < dmin:
				dmin = dd
				mejor = m
		var objetivo := inicio
		if mejor != null:
			objetivo = mejor.centro()
			if dmin < 3.2:
				_fuera(true)
				return
		var dir := objetivo - global_position
		velocity = velocity.move_toward(dir.limit_length(1.0) * (9.0 if mejor else 4.0), 20.0 * d)
		move_and_slide()
		mat.emission = Color(1, 0.2, 0.1) * (0.4 + (0.6 * absf(sin(Time.get_ticks_msec() * 0.02)) if mejor else 0.0))
