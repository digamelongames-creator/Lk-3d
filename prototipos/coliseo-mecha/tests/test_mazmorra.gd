extends SceneTree
## godot --headless --path prototipos/coliseo-mecha -s tests/test_mazmorra.gd
## La puerta de una sala se abre al limpiarla, las bajas se apuntan, no hay fuego amigo
## y un mecha destruido reaparece en la entrada de la sala.

const Mazmorra = preload("res://scripts/mazmorra.gd")
const Fx = preload("res://scripts/fx.gd")
const Mecha = preload("res://scripts/mecha.gd")
const Proyectil = preload("res://scripts/proyectil.gd")
var fallos := 0


func ok(cond: bool, texto: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", texto)


func _initialize() -> void:
	_probar.call_deferred()


func _probar() -> void:
	var fx := Fx.new()
	root.add_child(fx)
	var mz := Mazmorra.new()
	root.add_child(mz)
	var a := Mecha.new()
	a.preparar("a", Color.GRAY, Color.CYAN, fx)
	root.add_child(a)
	var b := Mecha.new()
	b.preparar("b", Color.GRAY, Color.CYAN, fx)
	root.add_child(b)
	mz.preparar([a, b], fx)
	mz.salir()
	await physics_frame
	ok(not mz.puertas[0].get_child(0).disabled, "la puerta de la sala 1 empieza cerrada")
	a.global_position = mz._p(-60.0, mz.FY + 0.2)
	for k in 3:
		await physics_frame
	ok(mz.sala == 0, "al entrar se activa la sala 1")
	ok(mz.enemigos[0][0].despierto, "los enemigos se despiertan")
	# sin fuego amigo
	var vida_b: float = b.vida
	var p := Proyectil.new()
	p.preparar(a, b.centro() + Vector3(3, 0, 0), Vector3(-80, 0, 0), 50.0, Color.WHITE)
	fx.add_child(p)
	for k in 5:
		await physics_frame
	ok(b.vida == vida_b, "una bala de un compañero no hace daño")
	for e in mz.enemigos[0]:
		e.recibir_de(a, 1e5, false, Vector3.ZERO)
	ok(mz.bajas_de[a] == mz.enemigos[0].size(), "las bajas se apuntan (%d)" % mz.bajas_de[a])
	for k in 3:
		await physics_frame
	ok(mz.limpias.has(0) and mz.puertas[0].get_child(0).disabled, "sala limpia: la puerta se abre")
	b.recibir(1e5, false, Vector3.ZERO)
	ok(b.muerto, "el mecha puede morir")
	for k in int(mz.REAPARECER * 60) + 10:
		await physics_frame
	ok(not b.muerto and b.activo, "reaparece a los %d s" % mz.REAPARECER)
	ok(b.global_position.distance_to(mz._p(mz.SALAS[0][0] - 5.0, mz.FY)) < 8.0, "en la entrada de la sala")
	print("todo bien" if fallos == 0 else "%d fallos" % fallos)
	quit(fallos)
