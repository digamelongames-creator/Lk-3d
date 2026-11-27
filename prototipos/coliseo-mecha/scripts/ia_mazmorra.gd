extends RefCounted
## Bot de la mazmorra: si hay un enemigo despierto cerca, pelea con él como en un duelo (ia.gd);
## si no, va con el grupo hacia la siguiente puerta o al centro de la sala que queda por limpiar.

const IA = preload("res://scripts/ia.gd")

var mecha
var mision
var ia
var lado := randf_range(-1.0, 1.0)


func _init(p_mecha, p_mision) -> void:
	mecha = p_mecha
	mision = p_mision
	ia = IA.new(p_mecha)
	ia.arena = false
	ia.punteria = 1.0
	ia.reflejos = 0.3


func pensar(d: float) -> void:
	var r = mecha.rival
	if r != null and not r.muerto and mecha.global_position.distance_to(r.global_position) < 60.0:
		ia.pensar(d)
		return
	mecha.gatillo_i = false
	mecha.gatillo_d = false
	var obj: Vector3 = mision.objetivo_equipo() + Vector3(0, 0, lado * 6.0)
	var a: Vector3 = obj - mecha.global_position
	a.y = 0
	if a.length() < 3.0:
		mecha.mover = Vector3.ZERO
		return
	var dir: Vector3 = a.normalized()
	mecha.mover = dir
	mecha.mirar_yaw = atan2(-dir.x, -dir.z)
	mecha.punto_mira = mecha.centro() + dir * 30.0
	if Vector2(mecha.velocity.x, mecha.velocity.z).length() < 1.5 and randf() < d * 1.5:
		mecha.mover = (dir + Vector3(0, 0, randf_range(-1, 1))).normalized()
		mecha.pedir_impulso = true
