extends RefCounted
## Bot de la carrera: sigue la ruta del circuito con su propio carril, salta el abismo
## con los propulsores, se desatasca con el impulso y, de paso, empuja o dispara a quien tenga cerca.

var mecha
var carrera
var i_ruta := 0
var carril := 0.0      # de -1 a 1, dónde va dentro del ancho del tramo
var t_carril := 0.0
var t_atasco := 0.0
var t_propulsor := 0.0
var t_pelea := 0.0
var agresivo := randf() < 0.5
var catapulta_z := 0.0


func _init(p_mecha, p_carrera) -> void:
	mecha = p_mecha
	carrera = p_carrera
	carril = randf_range(-1.0, 1.0)
	catapulta_z = carrera.CATAPULTAS_Z.pick_random()


func pensar(d: float) -> void:
	var p: Vector3 = mecha.global_position
	var ruta: Array = carrera.RUTA
	# el siguiente punto de la ruta por delante (la carrera va hacia -x)
	i_ruta = 0
	while i_ruta < ruta.size() - 1 and p.x < ruta[i_ruta][0] + 1.0:
		i_ruta += 1
	var r: Array = ruta[i_ruta]
	t_carril -= d
	if t_carril <= 0.0:
		t_carril = randf_range(1.5, 4.0)
		carril = clampf(carril + randf_range(-0.6, 0.6), -1.0, 1.0)
	var z: float = carril * r[2]
	if r[2] == 0.0:
		z = catapulta_z  # el punto de las catapultas
	var objetivo := Vector3(r[0], p.y, z)
	var a := objetivo - p
	a.y = 0
	var dir := a.normalized()
	mecha.mover = dir
	mecha.mirar_yaw = atan2(-dir.x, -dir.z)

	# abismo: si no ha cogido catapulta, propulsores a fondo
	t_propulsor -= d
	if p.x < 284.0 and p.x > 262.0 and p.y > 14.0:
		mecha.propulsor = true
	elif p.x < 286.0 and p.x > 283.0 and mecha.is_on_floor():
		t_propulsor = 1.2
		mecha.propulsor = true
	else:
		mecha.propulsor = t_propulsor > 0.0

	# atascado: impulso hacia delante y un saltito
	var rapidez := Vector2(mecha.velocity.x, mecha.velocity.z).length()
	if rapidez < 2.0 and mecha.t_aturdido <= 0.0:
		t_atasco += d
	else:
		t_atasco = 0.0
	if t_atasco > 1.0:
		t_atasco = 0.0
		mecha.mover = (dir + Vector3(0, 0, randf_range(-0.7, 0.7))).normalized()
		mecha.pedir_impulso = true
		t_propulsor = 0.5
	# a veces un impulso para adelantar
	elif randf() < 0.15 * d and mecha.prop > 60.0:
		mecha.pedir_impulso = true

	# pelea con el que tenga cerca
	mecha.gatillo_i = false
	mecha.gatillo_d = false
	var o = mecha.rival
	if o == null:
		return
	var ao: Vector3 = o.global_position - p
	var dist := ao.length()
	t_pelea -= d
	if dist < 22.0 and (-mecha.global_basis.z).dot(ao.normalized()) > 0.5:
		mecha.punto_mira = o.centro()
		for l in mecha.LADOS:
			var b: Dictionary = mecha.brazos[l]
			var aprieta := false
			if b.f.tipo == "disparo":
				aprieta = agresivo and b.calor < 70.0 and dist < b.f.vel * b.f.vida * 0.8
			else:
				aprieta = dist < b.f.alcance + 1.5 and b.t_recarga <= 0.0 and randf() < (5.0 if agresivo else 2.0) * d
			if l == "i":
				mecha.gatillo_i = aprieta
			else:
				mecha.gatillo_d = aprieta
	else:
		mecha.punto_mira = p + Vector3(0, 3.6, 0) + dir * 30.0
