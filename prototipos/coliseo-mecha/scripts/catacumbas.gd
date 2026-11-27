extends Node3D
## Misión · Las catacumbas de la Vía Apia: carrera bajo tierra, como una mazmorra (antorchas,
## nichos, techo de piedra). Puente que se derrumba sobre la lava, cuesta con rocas y barriles,
## río con plataformas que se mueven, rastrillos, cinta al revés con arañas mecánicas,
## la sala del toro mecánico y el centurión gigante. Los 5 primeros entran en la sala del jefe:
## se cierra la puerta y sale el Coloso de bronce. Hay que destruirlo para ganar (puestos por daño).
## En la carrera nadie muere; contra el Coloso, sí.

signal terminada(clasificacion: Array)

const Proyectil = preload("res://scripts/proyectil.gd")

const Z0 := 1200.0      # lejos del Coliseo
const FY := 30.0        # suelo de la entrada
const FY2 := 42.0       # suelo tras la cuesta
const X_INICIO := 785.0
const META_X := 155.0   # la puerta de la sala del jefe
const CLASIFICAN := 5
const TIEMPO := 300.0
const TIEMPO_JEFE := 150.0
const TITULO := "MISIÓN · LAS CATACUMBAS DE LA VÍA APIA"
const NOMBRE := "Catacumbas de la Vía Apia"
const CONTROL := [[778.0, FY], [732.0, FY], [652.0, FY], [568.0, FY2], [508.0, FY2], [442.0, FY2],
	[372.0, FY2], [292.0, FY2], [212.0, FY2]]
const RUTA := [[738.0, FY, 5.0], [656.0, FY, 5.0], [576.0, FY2, 5.0], [512.0, FY2, 3.0], [446.0, FY2, 6.0],
	[376.0, FY2, 6.0], [298.0, FY2, 9.0], [262.0, FY2, 9.0], [248.0, FY2, 1.5], [216.0, FY2, 6.0], [150.0, FY2, 4.0],
	[100.0, FY2, 10.0]]
const CATAPULTAS_Z := []
const PREMIO_DANO := [3, 2, 2, 1, 1]

var fx
var mechas: Array = []
var activa := false
var t := 0.0
var llegados: Array = []
var control_de := {}
var espera_golpe := {}
var acabada := false
var fase := "carrera"   # carrera | jefe_entra | jefe | fin
var t_fase := 0.0
var jefe = null
var dano_de := {}       # mecha → daño al Coloso
var derrotado := false
var cabecera := ""

var piedra: StandardMaterial3D
var piedra_os: StandardMaterial3D
var negro: StandardMaterial3D
var bronce: StandardMaterial3D
var brillo: StandardMaterial3D
var lava: StandardMaterial3D
var agua: StandardMaterial3D
var barrera: StaticBody3D
var puerta: StaticBody3D
var losas: Array = []        # {cuerpo, mat, estado, t, x, z, y}
var rodantes: Array = []     # {nodo, r, vel}
var t_rodar := 0.0
var plataformas: Array = []  # {cuerpo, fase}
var rastrillos: Array = []   # {cuerpo, fase, abajo}
var aranas: Array = []
var toro
var centurion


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


func _solido(tam: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> StaticBody3D:
	var c := StaticBody3D.new()
	c.position = pos
	c.rotation = rot
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	col.shape = bs
	c.add_child(col)
	_vis(c, tam, Vector3.ZERO, mat)
	add_child(c)
	return c


func _p(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, y, Z0 + z)


func _suelo_plano(x0: float, x1: float, y: float, ancho: float) -> void:
	_solido(Vector3(x1 - x0, 1.0, ancho), _p((x0 + x1) * 0.5, y - 0.5), piedra)


## Paredes, techo, nichos y antorchas de un tramo de túnel.
func _tunel(x0: float, x1: float, y: float, ancho: float, alto := 14.0) -> void:
	var largo := x1 - x0
	for lado in [-1.0, 1.0]:
		_solido(Vector3(largo, alto + 2.0, 1.5), _p((x0 + x1) * 0.5, y + alto * 0.5 - 1.0, lado * (ancho * 0.5 + 0.75)), piedra_os)
		var x := x0 + 3.0
		while x < x1 - 2.0:
			for fila in 3:
				_vis(self, Vector3(2.2, 0.9, 0.3), _p(x, y + 2.5 + fila * 2.0, lado * (ancho * 0.5 - 0.1)), negro)
			x += 4.0
	_vis(self, Vector3(largo, 1.5, ancho + 3.0), _p((x0 + x1) * 0.5, y + alto + 0.75), piedra_os)
	var x2 := x0 + 6.0
	var k := 0
	while x2 < x1:
		var lado := -1.0 if k % 2 == 0 else 1.0
		var zt := lado * (ancho * 0.5 - 0.4)
		_vis(self, Vector3(0.3, 0.9, 0.3), _p(x2, y + 5.5, zt), bronce)
		_vis(self, Vector3(0.35, 0.5, 0.35), _p(x2, y + 6.2, zt), brillo)
		var l := OmniLight3D.new()
		l.position = _p(x2, y + 6.5, zt * 0.85)
		l.light_color = Color(1.0, 0.6, 0.3)
		l.light_energy = 2.2
		l.omni_range = 22.0
		add_child(l)
		x2 += 22.0
		k += 1


func _ready() -> void:
	piedra = _mat(Color(0.42, 0.38, 0.33))
	piedra_os = _mat(Color(0.26, 0.24, 0.22))
	negro = _mat(Color(0.03, 0.03, 0.03))
	bronce = _mat(Color(0.65, 0.42, 0.2), 0.35, 0.85)
	brillo = _luminoso(Color(1.0, 0.65, 0.25))
	lava = _luminoso(Color(1.0, 0.35, 0.05), 2.5)
	agua = _luminoso(Color(0.1, 0.35, 0.55), 0.8)

	# 0 · salida
	_suelo_plano(735.0, 790.0, FY, 18.0)
	_tunel(735.0, 790.0, FY, 18.0)
	_solido(Vector3(1.5, 16.0, 20.0), _p(791.0, FY + 7.0), piedra_os)
	barrera = _solido(Vector3(1.0, 6.0, 18.0), _p(774.0, FY + 3.0), brillo)

	# 1 · puente que se derrumba sobre la lava
	for i in 20:
		for j in 4:
			var x := 735.0 - 2.0 - i * 4.0
			var z := -6.0 + j * 4.0
			var mat := _mat(Color(0.5, 0.45, 0.38) if (i + j) % 2 == 0 else Color(0.44, 0.4, 0.34))
			mat.emission_enabled = true
			mat.emission = Color.BLACK
			var c := _solido(Vector3(3.9, 1.0, 3.9), _p(x, FY - 0.5, z), mat)
			losas.append({"cuerpo": c, "mat": mat, "estado": 0, "t": 0.0, "x": x, "z": z, "y": c.position.y})
	_vis(self, Vector3(80.0, 0.5, 18.0), _p(695.0, 8.0), lava)
	for x in [720.0, 690.0, 662.0]:
		var l := OmniLight3D.new()
		l.position = _p(x, 14.0)
		l.light_color = Color(1.0, 0.4, 0.1)
		l.light_energy = 4.0
		l.omni_range = 30.0
		add_child(l)
	_tunel(655.0, 735.0, FY, 18.0, 16.0)

	# 2 · cuesta con rocas y barriles
	var dx := 80.0
	var dy := FY2 - FY
	var largo := sqrt(dx * dx + dy * dy)
	var ang := atan2(-dy, dx)  # el eje x de la caja va de lo alto (575) a lo bajo (655)
	var arriba := Vector3(-sin(ang), cos(ang), 0)
	_solido(Vector3(largo + 0.6, 1.0, 18.0), _p(615.0, (FY + FY2) * 0.5) - arriba * 0.5, piedra, Vector3(0, 0, ang))
	_tunel(575.0, 655.0, FY2 - 6.0, 18.0, 20.0)

	# 3 · río con plataformas que se mueven
	_suelo_plano(567.0, 576.0, FY2, 18.0)
	_suelo_plano(505.0, 513.0, FY2, 18.0)
	_vis(self, Vector3(54.0, 0.4, 18.0), _p(540.0, FY2 - 6.0), agua)
	for i in 6:
		var x := 567.0 - 4.5 - i * 9.0
		var ab := AnimatableBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(9.0, 1.0, 8.0)
		col.shape = bs
		ab.add_child(col)
		_vis(ab, Vector3(9.0, 1.0, 8.0), Vector3.ZERO, bronce)
		_vis(ab, Vector3(9.1, 0.12, 0.3), Vector3(0, 0.5, 3.9), brillo)
		_vis(ab, Vector3(9.1, 0.12, 0.3), Vector3(0, 0.5, -3.9), brillo)
		ab.position = _p(x, FY2 - 0.5)
		add_child(ab)
		plataformas.append({"cuerpo": ab, "fase": i * 1.1, "x": x})
	_tunel(505.0, 576.0, FY2, 18.0)

	# 4 · rastrillos
	_suelo_plano(445.0, 505.0, FY2, 18.0)
	_tunel(445.0, 505.0, FY2, 18.0)
	var f := 0.0
	for x in [492.0, 472.0, 452.0]:
		var c := _solido(Vector3(1.2, 12.0, 18.0), _p(x, FY2 + 6.0 + 12.0), bronce)
		for k in 7:
			_vis(c, Vector3(1.3, 12.0, 0.3), Vector3(0, 0, -7.5 + k * 2.5), piedra_os)
		rastrillos.append({"cuerpo": c, "fase": f, "abajo": false, "x": x})
		f += 1.6

	# 5 · cinta al revés con arañas
	_suelo_plano(375.0, 445.0, FY2, 18.0)
	var cinta := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(70.0, 17.0)
	cinta.mesh = pm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
void fragment() {
	float r = step(0.5, fract(UV.x * 35.0 - TIME * 3.5));
	ALBEDO = mix(vec3(0.12, 0.11, 0.1), vec3(0.55, 0.4, 0.15), r);
	ROUGHNESS = 0.6;
	METALLIC = 0.5;
}
"""
	sm.shader = sh
	cinta.material_override = sm
	cinta.position = _p(410.0, FY2 + 0.03)
	add_child(cinta)
	_tunel(375.0, 445.0, FY2, 18.0)
	for k in 8:
		var a := Arana.new()
		a.mision = self
		a.inicio = _p(432.0 - k * 6.0, FY2 + 0.6, randf_range(-6.0, 6.0))
		add_child(a)
		aranas.append(a)

	# 6 · sala del toro mecánico
	_suelo_plano(295.0, 375.0, FY2, 32.0)
	_tunel(295.0, 375.0, FY2, 32.0, 16.0)
	for pos in [Vector2(355, -8), Vector2(335, 9), Vector2(315, -6)]:
		_solido(Vector3(3.0, 16.0, 3.0), _p(pos.x, FY2 + 8.0, pos.y), piedra_os)
	toro = Toro.new()
	toro.mision = self
	add_child(toro)

	# 7 · el centurión gigante
	_suelo_plano(215.0, 295.0, FY2, 26.0)
	_tunel(215.0, 295.0, FY2, 26.0, 26.0)
	centurion = Centurion.new()
	centurion.mision = self
	add_child(centurion)

	# 8 · antesala, puerta y sala del jefe
	_suelo_plano(160.0, 215.0, FY2, 18.0)
	_tunel(160.0, 215.0, FY2, 18.0)
	puerta = _solido(Vector3(1.5, 14.0, 18.0), _p(158.0, FY2 + 7.0 + 14.0), bronce)
	_suelo_plano(30.0, 160.0, FY2, 70.0)
	_tunel(30.0, 160.0, FY2, 70.0, 34.0)
	_solido(Vector3(1.5, 36.0, 72.0), _p(29.0, FY2 + 17.0), piedra_os)
	for lado in [-1.0, 1.0]:
		_solido(Vector3(1.5, 34.0, 26.0), _p(158.5, FY2 + 17.0, lado * 22.0), piedra_os)
	for k in 4:
		var l := OmniLight3D.new()
		l.position = _p(140.0 - k * 30.0, FY2 + 20.0)
		l.light_color = Color(1.0, 0.55, 0.3)
		l.light_energy = 3.0
		l.omni_range = 45.0
		add_child(l)


# ---------------------------------------------------------------- empezar
func preparar(p_mechas: Array, p_fx) -> void:
	mechas = p_mechas
	fx = p_fx
	llegados.clear()
	control_de.clear()
	espera_golpe.clear()
	dano_de.clear()
	acabada = false
	activa = false
	derrotado = false
	cabecera = ""
	fase = "carrera"
	t = 0.0
	t_fase = 0.0
	barrera.visible = true
	barrera.get_child(0).disabled = false
	puerta.position.y = FY2 + 7.0 + 14.0
	puerta.get_child(0).disabled = true
	for l in losas:
		_losa_subir(l)
	for r in rodantes:
		r.nodo.queue_free()
	rodantes.clear()
	for a in aranas:
		a.reiniciar()
	toro.reiniciar()
	centurion.reiniciar()
	if jefe:
		jefe.queue_free()
		jefe = null
	var orden := range(mechas.size())
	orden.shuffle()
	for k in mechas.size():
		var m = mechas[orden[k]]
		m.restablecer(_p(779.0 + (k / 5) * 6.0, FY + 0.1, -7.0 + (k % 5) * 3.5), PI / 2)
		m.carrera = true
		control_de[m] = 0


func salir() -> void:
	activa = true
	barrera.visible = false
	barrera.get_child(0).disabled = true
	for m in mechas:
		m.activo = true


func clasificacion() -> Array:
	if fase == "fin" and derrotado:
		var dentro := llegados.duplicate()
		dentro.sort_custom(func(a, b): return dano_de.get(a, 0.0) > dano_de.get(b, 0.0))
		var resto := mechas.filter(func(m): return not (m in llegados))
		resto.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
		return dentro + resto
	var fuera := mechas.filter(func(m): return not (m in llegados))
	fuera.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	return llegados + fuera


func puesto(m) -> int:
	return clasificacion().find(m) + 1


func avance(m) -> float:
	return avance_x(m.global_position.x)


func avance_x(x: float) -> float:
	return clampf((X_INICIO - x) / (X_INICIO - META_X), 0.0, 1.0)


func paso(m) -> bool:
	return derrotado and m in llegados


func texto_de(m) -> String:
	if not (m in llegados):
		return "se quedó fuera"
	var d := int(dano_de.get(m, 0.0))
	return "daño al Coloso %d%s" % [d, "" if not m.muerto else " (destruido)"]


func premio(m, orden: Array) -> int:
	if not derrotado or not (m in llegados):
		return 0
	var i := orden.find(m)
	return PREMIO_DANO[i] if i < PREMIO_DANO.size() else 0


func _suelo(x: float) -> float:
	if x > 655.0:
		return FY
	if x > 575.0:
		return FY + (655.0 - x) / 80.0 * (FY2 - FY)
	return FY2


# ---------------------------------------------------------------- paso
func _physics_process(d: float) -> void:
	for k in espera_golpe.keys():
		espera_golpe[k] -= d
		if espera_golpe[k] <= 0.0:
			espera_golpe.erase(k)
	for pl in plataformas:
		var c: AnimatableBody3D = pl.cuerpo
		c.position.z = Z0 + sin(t * 0.8 + pl.fase) * 5.0
	if not activa or mechas.is_empty():
		return
	t += d
	t_fase += d
	_losas_paso(d)
	_rodantes_paso(d)
	_rastrillos_paso(d)
	match fase:
		"carrera":
			for m in mechas:
				_mecha_paso(m, d)
			if llegados.size() >= mini(CLASIFICAN, mechas.size()) or (t >= TIEMPO and not llegados.is_empty()):
				_cerrar_puerta()
			elif t >= TIEMPO:
				_terminar()
		"jefe_entra":
			if t_fase > 3.5:
				fase = "jefe"
				t_fase = 0.0
				jefe.despertar()
		"jefe":
			var vivos := llegados.filter(func(m): return not m.muerto)
			if jefe.muerto:
				derrotado = true
				cabecera = "[color=#7fe07f][b]¡El Coloso ha caído![/b][/color] Puestos por daño."
				_terminar()
			elif vivos.is_empty() or t_fase > TIEMPO_JEFE:
				cabecera = "[color=#ff7060][b]El Coloso ha ganado.[/b][/color] Nadie se lleva mejoras."
				_terminar()
		"fin":
			pass


func _terminar() -> void:
	fase = "fin"
	activa = false
	for m in mechas:
		m.activo = false
	terminada.emit(clasificacion())


func _cerrar_puerta() -> void:
	fase = "jefe_entra"
	t_fase = 0.0
	var tw := create_tween()
	tw.tween_property(puerta, "position:y", FY2 + 7.0, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	puerta.get_child(0).disabled = false
	for m in mechas:
		if m in llegados:
			m.carrera = false
			if m.global_position.x > 150.0:
				m.reaparecer(_p(145.0, FY2 + 0.5, randf_range(-6.0, 6.0)), PI / 2)
		else:
			m.activo = false
	jefe = Coloso.new()
	jefe.mision = self
	jefe.vida_max = 2500.0 * llegados.size()
	add_child(jefe)
	jefe.global_position = _p(75.0, FY2 - 22.0)
	var tw2 := create_tween()
	tw2.tween_property(jefe, "global_position:y", FY2, 3.2).set_trans(Tween.TRANS_SINE)
	for m in llegados:
		m.rival = jefe
	fx.polvo(_p(75.0, FY2), Vector3.ZERO)


func _mecha_paso(m, d: float) -> void:
	var p: Vector3 = m.global_position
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
	if p.x < META_X and p.y > FY2 - 2.0:
		llegados.append(m)
		fx.chispas(m.centro(), Vector3.UP, Color(1, 0.85, 0.3), 60, 14.0)
		return
	var i: int = control_de.get(m, 0)
	while i + 1 < CONTROL.size() and p.x < CONTROL[i + 1][0] and p.y > CONTROL[i + 1][1] - 1.0:
		i += 1
	control_de[m] = i
	if p.y < _suelo(p.x) - 6.0:
		var c: Array = CONTROL[i]
		m.reaparecer(_p(c[0] - 2.0, c[1] + 0.5, randf_range(-4.0, 4.0)), PI / 2)
		return
	# losas del puente: se hunden al pisarlas
	if p.x < 736.0 and p.x > 654.0 and m.is_on_floor():
		for l in losas:
			if l.estado == 0 and absf(l.x - p.x) < 2.0 and absf(Z0 + l.z - p.z) < 2.0:
				l.estado = 1
				l.t = 0.7
	# cinta al revés
	if p.x < 445.0 and p.x > 375.0 and m.is_on_floor():
		m.empuje.x = maxf(m.empuje.x, 7.5)
	# rocas y barriles
	for r in rodantes:
		var n: Node3D = r.nodo
		var dd: Vector3 = m.centro() - n.global_position
		if Vector2(dd.x, dd.z).length() < r.r + 1.9 and absf(dd.y) < r.r + 3.2 and not espera_golpe.has([m, n]):
			empujar(m, Vector3(24.0, 8.0, signf(dd.z) * 6.0), 0.5, [m, n])
	# rastrillos que bajan
	for ra in rastrillos:
		if ra.abajo and absf(p.x - ra.x) < 2.2 and not espera_golpe.has([m, ra.cuerpo]):
			empujar(m, Vector3(16.0, 4.0, 0), 0.3, [m, ra.cuerpo])


func empujar(m, v: Vector3, aturde: float, clave) -> void:
	m.empuje += Vector3(v.x, 0, v.z)
	m.velocity.y = maxf(m.velocity.y, v.y)
	m.t_aturdido = maxf(m.t_aturdido, aturde)
	espera_golpe[clave] = 0.8
	fx.chispas(m.centro(), v.normalized(), Color(1, 0.8, 0.4), 30, 12.0)


func _losa_subir(l: Dictionary) -> void:
	l.estado = 0
	l.t = 0.0
	l.cuerpo.position.y = l.y
	l.cuerpo.get_child(0).disabled = false
	l.mat.emission = Color.BLACK


func _losas_paso(d: float) -> void:
	for l in losas:
		if l.estado == 0:
			continue
		l.t -= d
		if l.estado == 1:
			l.mat.emission = Color(1.0, 0.3, 0.05) * (0.3 + 0.7 * absf(sin(l.t * 20.0)))
			l.cuerpo.position.y = l.y + randf_range(-0.05, 0.05)
			if l.t <= 0.0:
				l.estado = 2
				l.t = 7.0
				l.cuerpo.get_child(0).disabled = true
				create_tween().tween_property(l.cuerpo, "position:y", l.y - 20.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif l.estado == 2 and l.t <= 0.0:
			_losa_subir(l)


func _rodantes_paso(d: float) -> void:
	t_rodar -= d
	if t_rodar <= 0.0:
		t_rodar = randf_range(1.0, 1.8)
		var barril := randf() < 0.45
		var r := 1.1 if barril else 2.0
		var n := MeshInstance3D.new()
		if barril:
			var cm := CylinderMesh.new()
			cm.top_radius = r
			cm.bottom_radius = r
			cm.height = 2.4
			n.mesh = cm
			n.material_override = bronce
		else:
			var sm := SphereMesh.new()
			sm.radius = r
			sm.height = r * 2.0
			n.mesh = sm
			n.material_override = piedra
		add_child(n)
		n.global_position = _p(577.0, FY2 + r, randf_range(-7.0, 7.0))
		rodantes.append({"nodo": n, "r": r, "vel": 17.0 if barril else 12.0, "barril": barril})
	for r in rodantes.duplicate():
		var n: Node3D = r.nodo
		var x: float = n.global_position.x + r.vel * d
		n.global_position = Vector3(x, _suelo(x) + r.r, n.global_position.z)
		if r.barril:
			n.rotation = Vector3(PI / 2, 0, 0)
			n.rotate_object_local(Vector3.UP, x * 0.9)
		else:
			n.rotation.z = -x / r.r
		if x > 657.0:
			n.queue_free()
			rodantes.erase(r)


func _rastrillos_paso(_d: float) -> void:
	for ra in rastrillos:
		var ciclo := fmod(t + ra.fase, 5.5)
		var abajo := ciclo > 3.0
		var aviso := ciclo > 2.4 and ciclo <= 3.0
		var c: StaticBody3D = ra.cuerpo
		var y_obj := FY2 + 6.0 if abajo else FY2 + 6.0 + 12.0
		c.position.y = move_toward(c.position.y, y_obj, 30.0 * _d if abajo else 8.0 * _d)
		c.get_child(0).disabled = c.position.y > FY2 + 6.0 + 4.0
		ra.abajo = abajo and c.position.y > FY2 + 6.5
		(c.get_child(1) as MeshInstance3D).material_override = brillo if aviso else bronce


# ---------------------------------------------------------------- enemigos
## Araña mecánica: corre por el suelo hacia el mecha más cercano, se le pega y lo frena.
## Se suelta con un impulso o a tiros.
class Arana extends CharacterBody3D:
	var mision
	var inicio := Vector3.ZERO
	var pegada = null
	var t_pegada := 0.0
	var t_fuera := 0.0

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 1
		var col := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.6
		col.shape = sh
		add_child(col)
		var m: StandardMaterial3D = mision.bronce
		var cuerpo := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 0.8
		cuerpo.mesh = sm
		cuerpo.material_override = m
		add_child(cuerpo)
		for k in 8:
			var pata := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.1, 0.1, 1.2)
			pata.mesh = bm
			var a := TAU * k / 8.0
			pata.position = Vector3(cos(a) * 0.6, -0.2, sin(a) * 0.6)
			pata.rotation = Vector3(0.5, -a + PI / 2, 0)
			pata.material_override = m
			add_child(pata)
		var ojo := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.15
		om.height = 0.3
		ojo.mesh = om
		ojo.position = Vector3(0, 0.2, -0.5)
		ojo.material_override = mision.lava
		add_child(ojo)
		reiniciar()

	func reiniciar() -> void:
		position = inicio
		pegada = null
		t_fuera = 0.0
		visible = true
		velocity = Vector3.ZERO

	func recibir(_c: float, _g: bool, _e: Vector3, _dir := Vector3.ZERO, _at := 0.5) -> void:
		if t_fuera > 0.0:
			return
		mision.fx.explosion(global_position, 0.4)
		pegada = null
		t_fuera = 5.0
		visible = false
		position = inicio + Vector3(0, -30, 0)

	func _physics_process(d: float) -> void:
		if not mision.activa:
			return
		if t_fuera > 0.0:
			t_fuera -= d
			if t_fuera <= 0.0:
				reiniciar()
			return
		if pegada != null:
			global_position = pegada.global_position + Vector3(0.8, 2.5, 0.6)
			pegada.frenado = 0.2
			t_pegada -= d
			if t_pegada <= 0.0 or pegada.t_impulso > 0.0:
				var m = pegada
				pegada = null
				velocity = Vector3(randf_range(-6, 6), 5, randf_range(-6, 6))
				global_position = m.global_position + Vector3(2.5, 1.0, 0)
			return
		var mejor = null
		var dmin := 18.0
		for m in mision.mechas:
			var dd: float = global_position.distance_to(m.global_position)
			if dd < dmin and m.activo:
				dmin = dd
				mejor = m
		var obj := inicio
		if mejor != null:
			obj = mejor.global_position
			if dmin < 2.4:
				pegada = mejor
				t_pegada = 2.5
				return
		var a := obj - global_position
		a.y = 0
		velocity.x = move_toward(velocity.x, a.limit_length(1.0).x * (10.0 if mejor else 3.0), 30.0 * d)
		velocity.z = move_toward(velocity.z, a.limit_length(1.0).z * (10.0 if mejor else 3.0), 30.0 * d)
		velocity.y -= 30.0 * d
		move_and_slide()
		if a.length() > 0.5:
			look_at(global_position + Vector3(a.x, 0, a.z), Vector3.UP)
		if global_position.y < mision.FY2 - 8.0:
			reiniciar()


## Toro mecánico: busca al mecha más cercano de su sala, carga en línea recta y lo lanza por los aires.
## Con 250 de daño se queda aturdido 3 s.
class Toro extends CharacterBody3D:
	var mision
	var estado := "buscar"
	var t := 0.0
	var dano := 0.0
	var dir := Vector3(1, 0, 0)
	var ojos: StandardMaterial3D

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 1
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.0, 5.0, 9.0)
		col.shape = bs
		col.position.y = 2.5
		add_child(col)
		var b: StandardMaterial3D = mision.bronce
		var o: StandardMaterial3D = mision.piedra_os
		ojos = mision._luminoso(Color(1, 0.2, 0.1), 4.0)
		mision._vis(self, Vector3(4.0, 3.6, 8.0), Vector3(0, 3.6, 0), b)
		mision._vis(self, Vector3(3.0, 2.6, 2.4), Vector3(0, 3.4, -5.0), b)
		mision._vis(self, Vector3(3.2, 0.5, 0.5), Vector3(0, 4.0, -6.2), ojos)
		for k in [-1.0, 1.0]:
			mision._vis(self, Vector3(0.5, 0.5, 2.4), Vector3(1.9 * k, 5.0, -6.2), o, Vector3(0.6, 0.4 * k, 0))
			for z in [-2.8, 2.8]:
				mision._vis(self, Vector3(1.0, 2.2, 1.0), Vector3(1.4 * k, 1.1, z), o)
		reiniciar()

	func reiniciar() -> void:
		position = mision._p(340.0, mision.FY2, 0.0)
		estado = "buscar"
		t = 1.0
		dano = 0.0

	func recibir(c: float, _g: bool, _e: Vector3, _dir := Vector3.ZERO, _at := 0.5) -> void:
		if estado == "aturdido":
			return
		dano += c
		if dano >= 250.0:
			dano = 0.0
			estado = "aturdido"
			t = 3.0
			mision.fx.chispas(global_position + Vector3(0, 5, 0), Vector3.UP, Color(1, 0.8, 0.3), 60, 12.0)

	func _physics_process(d: float) -> void:
		if not mision.activa:
			return
		t -= d
		velocity.y -= 30.0 * d
		match estado:
			"buscar":
				var mejor = null
				var dmin := 60.0
				for m in mision.mechas:
					var p: Vector3 = m.global_position
					if p.x < 372.0 and p.x > 298.0 and absf(p.y - mision.FY2) < 4.0:
						var dd: float = global_position.distance_to(p)
						if dd < dmin:
							dmin = dd
							mejor = m
				velocity.x = 0.0
				velocity.z = 0.0
				if mejor != null:
					var a: Vector3 = mejor.global_position - global_position
					a.y = 0
					dir = dir.slerp(a.normalized(), clampf(3.0 * d, 0.0, 1.0)).normalized()
					look_at(global_position + dir, Vector3.UP)
					if t <= 0.0:
						estado = "carga"
						t = 1.6
				ojos.emission = Color(1, 0.2, 0.1) * (1.0 if t > 0.5 else 3.0)
			"carga":
				velocity.x = dir.x * 24.0
				velocity.z = dir.z * 24.0
				for m in mision.mechas:
					var r: Vector3 = m.global_position - (global_position + dir * 4.0)
					if Vector2(r.x, r.z).length() < 5.0 and absf(r.y) < 5.0 and not mision.espera_golpe.has([m, self]):
						var lado := Vector3(-dir.z, 0, dir.x) * signf(Vector3(-dir.z, 0, dir.x).dot(r))
						mision.empujar(m, dir * 30.0 + lado * 10.0 + Vector3.UP * 12.0, 0.8, [m, self])
				if t <= 0.0 or get_slide_collision_count() > 0 and t < 1.4:
					estado = "descanso"
					t = 1.2
			"descanso":
				velocity.x = 0.0
				velocity.z = 0.0
				if t <= 0.0:
					estado = "buscar"
					t = 0.6
			"aturdido":
				velocity.x = 0.0
				velocity.z = 0.0
				if t <= 0.0:
					estado = "buscar"
					t = 1.0
		move_and_slide()
		var p2 := global_position
		p2.x = clampf(p2.x, 300.0, 370.0)
		p2.z = clampf(p2.z, mision.Z0 - 13.0, mision.Z0 + 13.0)
		global_position = p2


## Blanco para las balas de un enemigo grande (le pasa el daño a su dueño).
class Blanco extends StaticBody3D:
	var dueno

	func recibir(c: float, g: bool, e: Vector3, dir := Vector3.ZERO, at := 0.5) -> void:
		dueno.recibir(c, g, e, dir, at)

	func recibir_de(quien, c: float, g: bool, e: Vector3, dir := Vector3.ZERO, at := 0.5) -> void:
		if dueno.has_method("recibir_de"):
			dueno.recibir_de(quien, c, g, e, dir, at)
		else:
			dueno.recibir(c, g, e, dir, at)


## Centurión gigante (unos 15 m) plantado en su sala: se pasa entre sus piernas o por los lados.
## Pisotea (onda alrededor de los pies) y barre la calzada delante de él con la espada.
## Con 400 de daño se queda aturdido 4 s.
class Centurion extends Node3D:
	var mision
	var t := 0.0
	var dano := 0.0
	var aturdido := 0.0
	var espada: Node3D
	var onda: MeshInstance3D
	var ojo: StandardMaterial3D
	var estado := "quieto"
	var t_estado := 0.0
	const X := 255.0
	const X_ESPADA := 238.0

	func _ready() -> void:
		var b: StandardMaterial3D = mision.bronce
		var o: StandardMaterial3D = mision.piedra_os
		ojo = mision._luminoso(Color(1, 0.2, 0.1), 4.0)
		position = mision._p(X, mision.FY2)
		for z in [-5.5, 5.5]:
			var pie := StaticBody3D.new()
			var col := CollisionShape3D.new()
			var cs := CylinderShape3D.new()
			cs.radius = 1.7
			cs.height = 9.0
			col.shape = cs
			col.position.y = 4.5
			pie.add_child(col)
			pie.position = Vector3(0, 0, z)
			add_child(pie)
			mision._vis(pie, Vector3(3.4, 9.0, 3.4), Vector3(0, 4.5, 0), b)
			mision._vis(pie, Vector3(4.0, 1.2, 5.0), Vector3(0, 0.6, -0.8), o)
		var torso := Blanco.new()
		torso.dueno = self
		var tc := CollisionShape3D.new()
		var tb := BoxShape3D.new()
		tb.size = Vector3(6.0, 7.0, 14.0)
		tc.shape = tb
		torso.add_child(tc)
		torso.collision_layer = 8
		torso.position = Vector3(0, 12.5, 0)
		add_child(torso)
		mision._vis(torso, Vector3(6.0, 7.0, 14.0), Vector3.ZERO, b)
		mision._vis(torso, Vector3(6.2, 1.2, 14.2), Vector3(0, -3.0, 0), o)
		mision._vis(self, Vector3(4.0, 4.0, 4.0), Vector3(0, 18.0, 0), b)
		mision._vis(self, Vector3(0.6, 0.6, 3.0), Vector3(-2.05, 18.2, 0), ojo)
		mision._vis(self, Vector3(1.0, 3.0, 6.0), Vector3(0, 21.0, 0), mision._mat(Color(0.6, 0.1, 0.08)))
		espada = Node3D.new()
		espada.position = Vector3(-3.0, 12.0, -8.0)
		add_child(espada)
		mision._vis(espada, Vector3(1.5, 6.0, 1.5), Vector3(0, -3.0, 0), b)
		mision._vis(espada, Vector3(1.0, 0.6, 14.0), Vector3(-4.0, -9.5, 6.0), o)
		mision._vis(espada, Vector3(1.05, 0.2, 14.0), Vector3(-4.0, -9.2, 6.0), mision.brillo)
		onda = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.1
		onda.mesh = cm
		onda.material_override = mision._luminoso(Color(1, 0.3, 0.1), 2.0)
		onda.position = Vector3(0, 0.1, 0)
		onda.visible = false
		add_child(onda)
		reiniciar()

	func reiniciar() -> void:
		estado = "quieto"
		t_estado = 2.0
		dano = 0.0
		aturdido = 0.0
		espada.rotation = Vector3.ZERO
		onda.visible = false

	func recibir(c: float, _g: bool, _e: Vector3, _dir := Vector3.ZERO, _at := 0.5) -> void:
		if aturdido > 0.0:
			return
		dano += c
		if dano >= 400.0:
			dano = 0.0
			aturdido = 4.0
			estado = "quieto"
			t_estado = 4.0
			onda.visible = false
			espada.rotation = Vector3.ZERO
			mision.fx.chispas(global_position + Vector3(0, 18, 0), Vector3.UP, Color(1, 0.8, 0.3), 80, 14.0)

	func _physics_process(d: float) -> void:
		if not mision.activa:
			return
		aturdido -= d
		t_estado -= d
		ojo.emission = Color(1, 0.2, 0.1) * (0.3 if aturdido > 0.0 else 4.0)
		match estado:
			"quieto":
				if t_estado <= 0.0 and aturdido <= 0.0:
					estado = "pisoton" if randf() < 0.5 else "barrido"
					t_estado = 1.0
			"pisoton":
				onda.visible = true
				var r := lerpf(1.0, 11.0, 1.0 - t_estado)
				onda.scale = Vector3(r, 1, r)
				if t_estado <= 0.0:
					onda.visible = false
					mision.fx.polvo(global_position, Vector3.ZERO)
					for m in mision.mechas:
						var a: Vector3 = m.global_position - global_position
						if Vector2(a.x, a.z).length() < 11.5 and m.is_on_floor() and not mision.espera_golpe.has([m, self]):
							var dir := Vector3(a.x, 0, a.z).normalized()
							mision.empujar(m, dir * 22.0 + Vector3.UP * 10.0, 0.6, [m, self])
					estado = "quieto"
					t_estado = randf_range(1.5, 2.5)
			"barrido":
				# levanta la espada (aviso) y barre de un lado a otro delante de él
				var k := 1.0 - t_estado
				if k < 0.8:
					espada.rotation.x = lerpf(0.0, -0.9, k / 0.8)
				else:
					var s := (k - 0.8) / 0.5
					espada.rotation.x = lerpf(-0.9, 1.0, s)
					var z_hoja: float = lerpf(-13.0, 13.0, s)
					for m in mision.mechas:
						var p: Vector3 = m.global_position
						if absf(p.x - X_ESPADA) < 3.5 and absf(p.z - (mision.Z0 + z_hoja)) < 2.6 and m.is_on_floor() and not mision.espera_golpe.has([m, espada]):
							mision.empujar(m, Vector3(0, 8.0, 30.0) , 0.7, [m, espada])
					if s >= 1.0:
						estado = "quieto"
						t_estado = randf_range(1.2, 2.2)
						espada.rotation = Vector3.ZERO


## El Coloso de bronce: jefe de la sala final. Pisotón, barrido con el brazo y lluvia de misiles.
## Su punto débil es el núcleo de la espalda (daño doble).
class Coloso extends CharacterBody3D:
	var mision
	var vida_max := 10000.0
	var vida := 10000.0
	var muerto := false
	var radio := 5.5
	var estado := "dormido"
	var t_estado := 0.0
	var objetivo = null
	var brazo: Node3D
	var onda: MeshInstance3D
	var nucleo: StandardMaterial3D
	var ojo: StandardMaterial3D
	var mat: StandardMaterial3D

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 1
		var col := CollisionShape3D.new()
		var cs := CapsuleShape3D.new()
		cs.radius = 5.5
		cs.height = 22.0
		col.shape = cs
		col.position.y = 11.0
		add_child(col)
		mat = mision._mat(Color(0.6, 0.42, 0.2), 0.35, 0.85)
		mat.emission_enabled = true
		mat.emission = Color.BLACK
		var o: StandardMaterial3D = mision.piedra_os
		ojo = mision._luminoso(Color(1, 0.15, 0.05), 5.0)
		nucleo = mision._luminoso(Color(0.3, 0.8, 1.0), 4.0)
		for x in [-3.0, 3.0]:
			mision._vis(self, Vector3(3.5, 9.0, 3.5), Vector3(x, 4.5, 0), mat)
			mision._vis(self, Vector3(4.5, 1.5, 6.0), Vector3(x, 0.75, -1.0), o)
		mision._vis(self, Vector3(11.0, 9.0, 7.0), Vector3(0, 13.5, 0), mat)
		mision._vis(self, Vector3(9.0, 2.0, 7.5), Vector3(0, 9.5, 0), o)
		mision._vis(self, Vector3(4.5, 3.5, 4.0), Vector3(0, 19.5, -0.5), mat)
		mision._vis(self, Vector3(3.0, 0.6, 0.3), Vector3(0, 19.8, -2.6), ojo)
		mision._vis(self, Vector3(3.0, 3.0, 0.6), Vector3(0, 14.0, 3.6), nucleo)
		for x in [-6.5, 6.5]:
			mision._vis(self, Vector3(2.5, 2.5, 4.0), Vector3(x, 18.5, 0), o)
		brazo = Node3D.new()
		brazo.position = Vector3(-7.0, 16.0, 0)
		add_child(brazo)
		mision._vis(brazo, Vector3(2.8, 10.0, 2.8), Vector3(0, -5.0, 0), mat)
		mision._vis(brazo, Vector3(3.6, 3.6, 3.6), Vector3(0, -11.0, 0), o)
		var otro := Node3D.new()
		otro.position = Vector3(7.0, 16.0, 0)
		add_child(otro)
		mision._vis(otro, Vector3(2.8, 10.0, 2.8), Vector3(0, -5.0, 0), mat)
		onda = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.1
		onda.mesh = cm
		onda.material_override = mision._luminoso(Color(1, 0.25, 0.1), 2.0)
		onda.position.y = 0.15
		onda.visible = false
		add_child(onda)
		vida = vida_max

	func centro() -> Vector3:
		return global_position + Vector3(0, 12.0, 0)

	func cargando_golpe() -> bool:
		return false

	func despertar() -> void:
		estado = "elegir"
		t_estado = 1.0

	func recibir(c: float, g: bool, e: Vector3, dir := Vector3.ZERO, at := 0.5) -> void:
		recibir_de(null, c, g, e, dir, at)

	func recibir_de(quien, c: float, _g: bool, _e: Vector3, dir := Vector3.ZERO, _at := 0.5) -> void:
		if muerto or estado == "dormido":
			return
		var espalda := dir.length() > 0.1 and dir.normalized().dot(-global_basis.z) > 0.3
		var dano := c * (2.0 if espalda else 1.0)
		vida -= dano
		if quien != null:
			mision.dano_de[quien] = mision.dano_de.get(quien, 0.0) + dano
		mat.emission = Color(1, 0.6, 0.3) * (0.6 if espalda else 0.25)
		var tw := create_tween()
		tw.tween_property(mat, "emission", Color.BLACK, 0.15)
		if espalda:
			mision.fx.chispas(centro() + global_basis.z * 3.8, global_basis.z, Color(0.4, 0.8, 1.0), 12, 8.0)
		if vida <= 0.0:
			vida = 0.0
			muerto = true
			estado = "muerto"
			for k in 5:
				mision.fx.explosion(centro() + Vector3(randf_range(-5, 5), randf_range(-8, 8), randf_range(-4, 4)), 3.0)
			var tw2 := create_tween().set_parallel()
			tw2.tween_property(self, "rotation:x", 1.4, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw2.tween_property(self, "position:y", position.y - 4.0, 2.0)

	func _vivos() -> Array:
		return mision.llegados.filter(func(m): return not m.muerto)

	func _physics_process(d: float) -> void:
		if muerto or estado == "dormido":
			return
		t_estado -= d
		var rabia := vida < vida_max * 0.4
		var vivos := _vivos()
		if vivos.is_empty():
			return
		if objetivo == null or objetivo.muerto or randf() < d * 0.3:
			objetivo = vivos.pick_random()
		var a: Vector3 = objetivo.global_position - global_position
		a.y = 0
		# gira despacio hacia su objetivo (por eso se le puede rodear y darle en la espalda)
		var yaw := atan2(-a.x, -a.z)
		rotation.y = rotate_toward(rotation.y, yaw, (0.9 if rabia else 0.6) * d)
		match estado:
			"elegir":
				velocity = (-global_basis.z) * (3.0 if a.length() > 18.0 else 0.0)
				velocity.y = 0.0
				move_and_slide()
				if t_estado <= 0.0:
					var cerca := a.length() < 16.0
					var r := randf()
					if cerca and r < 0.45:
						estado = "pisoton"
						t_estado = 1.2 if not rabia else 0.9
					elif r < 0.75:
						estado = "barrido"
						t_estado = 1.6
					else:
						estado = "misiles"
						t_estado = 1.0
			"pisoton":
				onda.visible = true
				var k := 1.0 - t_estado / (1.2 if not rabia else 0.9)
				var r := lerpf(2.0, 16.0, k)
				onda.scale = Vector3(r, 1, r)
				if t_estado <= 0.0:
					onda.visible = false
					mision.fx.polvo(global_position, Vector3.ZERO)
					mision.fx.explosion(global_position + Vector3(0, 1, 0), 1.5)
					for m in vivos:
						var dd: Vector3 = m.global_position - global_position
						if Vector2(dd.x, dd.z).length() < 16.5 and absf(dd.y) < 4.0:
							var dir := Vector3(dd.x, 0, dd.z).normalized()
							m.recibir(120.0, true, dir * 26.0, dir, 0.6)
					_siguiente(rabia)
			"barrido":
				var k := 1.0 - t_estado / 1.6
				if k < 0.45:
					brazo.rotation.z = lerpf(0.0, -1.2, k / 0.45)
				else:
					var s := (k - 0.45) / 0.55
					brazo.rotation = Vector3(0, lerpf(1.3, -1.3, s), lerpf(-1.2, -1.45, s))
					var frente := -global_basis.z
					for m in vivos:
						var dd: Vector3 = m.global_position - global_position
						var h := Vector3(dd.x, 0, dd.z)
						var ang := frente.signed_angle_to(h.normalized(), Vector3.UP)
						var ang_brazo: float = lerpf(1.3, -1.3, s)
						if h.length() < 20.0 and absf(ang - ang_brazo) < 0.35 and absf(dd.y) < 5.0 and not mision.espera_golpe.has([m, self]):
							var tang := Vector3(-h.z, 0, h.x).normalized() * -1.0
							m.recibir(140.0, true, tang * 30.0, h.normalized(), 0.7)
							mision.espera_golpe[[m, self]] = 1.0
				if t_estado <= 0.0:
					brazo.rotation = Vector3.ZERO
					_siguiente(rabia)
			"misiles":
				if t_estado <= 0.0:
					var n := 10 if rabia else 7
					for i in n:
						var obj = vivos.pick_random()
						var desde: Vector3 = global_position + Vector3([-6.5, 6.5].pick_random(), 20.0, 0)
						var hacia: Vector3 = obj.centro() + obj.velocity * 0.6 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
						var dir := (hacia - desde).normalized()
						var p = mision.Proyectil.new()
						p.preparar(self, desde, dir * randf_range(34.0, 44.0), 40.0, Color(1.0, 0.4, 0.1), 3.0, 1.7, 6.0)
						mision.fx.add_child(p)
					mision.fx.fogonazo(global_position + Vector3(0, 20, 0), Color(1, 0.5, 0.2))
					_siguiente(rabia)

	func _siguiente(rabia: bool) -> void:
		estado = "elegir"
		t_estado = randf_range(0.8, 1.6) if rabia else randf_range(1.4, 2.4)
