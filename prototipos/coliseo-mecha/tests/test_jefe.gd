extends SceneTree
## godot --headless --path prototipos/coliseo-mecha -s tests/test_jefe.gd
## El Coloso recibe golpes y tiros (doble por la espalda) y apunta el daño de cada mecha.

const Mecha = preload("res://scripts/mecha.gd")
const Fx = preload("res://scripts/fx.gd")
const Catacumbas = preload("res://scripts/catacumbas.gd")
const Piezas = preload("res://scripts/piezas.gd")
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
	var c := Catacumbas.new()
	root.add_child(c)
	var m := Mecha.new()
	m.preparar("a", Color.GRAY, Color.CYAN, fx)
	root.add_child(m)
	var mo := Piezas.DE_SERIE.duplicate()
	m.equipar(mo, [])
	c.preparar([m], fx)
	c.salir()
	c.llegados = [m]
	c._cerrar_puerta()
	var jefe = c.jefe
	await physics_frame
	await physics_frame
	jefe.global_position = c._p(75.0, c.FY2)
	jefe.rotation.y = 0.0  # mira hacia -z
	jefe.despertar()
	# delante del Coloso, mirándolo
	m.reaparecer(c._p(75.0, c.FY2 + 0.2, -9.0), 0.0)
	m.rotation.y = PI
	m.mirar_yaw = PI
	m.activo = true
	m.carrera = false
	for k in 10:
		await physics_frame
	var antes: float = jefe.vida
	for k in 80:
		m.gatillo_i = k % 40 == 0
		await physics_frame
	ok(jefe.vida < antes, "el puño le hace daño al Coloso (%s -> %s)" % [antes, jefe.vida])
	ok(c.dano_de.get(m, 0.0) > 0.0, "se apunta el daño del mecha")
	var d0: float = c.dano_de.get(m, 0.0)
	jefe.recibir_de(m, 100.0, false, Vector3.ZERO, Vector3(0, 0, -1))
	jefe.recibir_de(m, 100.0, false, Vector3.ZERO, Vector3(0, 0, 1))
	ok(is_equal_approx(c.dano_de[m] - d0, 300.0), "por la espalda, doble (%s)" % (c.dano_de[m] - d0))
	jefe.recibir_de(m, 1e6, false, Vector3.ZERO, Vector3.ZERO)
	ok(jefe.muerto, "el Coloso cae")
	print("todo bien" if fallos == 0 else "%d fallos" % fallos)
	quit(fallos)
