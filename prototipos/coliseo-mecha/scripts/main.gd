extends Node3D
## Coliseo Mecha (prototipo): tu mecha contra otro en la arena del Coliseo.
## Antes de cada combate, el taller: piernas, torso, cabeza, un arma en cada brazo y la mochila 4×4.
## Escalera de 5 gladiadores; combate a 3 rondas (gana quien gane 2), 99 segundos por ronda.
## «Jugar partida»: misión 1, la carrera del acueducto, contra 9 bots (pasan 6); las mejoras se ganan jugando.
## «-- --prueba» enfrenta a dos IA contra toda la escalera a cámara rápida y se cierra.
## «Las catacumbas»: carrera bajo tierra; los 5 primeros se encierran con el Coloso de bronce.
## «-- --prueba-carrera» corre la carrera con 10 bots a cámara rápida y se cierra
## («-- --prueba-carrera --catacumbas» para las catacumbas, «--mazmorra» para la mazmorra).
## «La mazmorra» (blockout): 5 mechas juntos contra grupos de enemigos, sala a sala, y el Coloso.

const Mecha = preload("res://scripts/mecha.gd")
const IA = preload("res://scripts/ia.gd")
const Jugador = preload("res://scripts/jugador.gd")
const Coliseo = preload("res://scripts/coliseo.gd")
const Hud = preload("res://scripts/hud.gd")
const Fx = preload("res://scripts/fx.gd")
const Modulos = preload("res://scripts/modulos.gd")
const Taller = preload("res://scripts/taller.gd")
const Piezas = preload("res://scripts/piezas.gd")
const Carrera = preload("res://scripts/carrera.gd")
const Catacumbas = preload("res://scripts/catacumbas.gd")
const Mazmorra = preload("res://scripts/mazmorra.gd")
const IAMazmorra = preload("res://scripts/ia_mazmorra.gd")
const IACarrera = preload("res://scripts/ia_carrera.gd")
const HudCarrera = preload("res://scripts/hud_carrera.gd")
const Progreso = preload("res://scripts/progreso.gd")
const NOMBRES_BOTS := ["AQUILA", "BRUTUS", "CASSIUS", "DRUSUS", "FLAVIUS", "GALBA", "LUPUS", "MAXIMUS",
	"NERO", "SPARTACUS", "TITUS", "VARUS", "CORVUS", "RUFUS"]
const CHATARRA_INICIAL := 150
const CHATARRA_DERROTA := 40

const RONDAS_PARA_GANAR := 2
const TIEMPO_RONDA := 99.0
const INICIO_J := Vector3(0, 0, 21)
const INICIO_E := Vector3(0, 0, -21)

var jugador
var enemigo
var control_j
var camara: Camera3D
var hud
var coliseo
var fx
var victorias := [0, 0]
var ronda := 0
var estado := "cuenta"
var t_estado := 0.0
var t_ronda := TIEMPO_RONDA
var prueba := false
var escala := 1.0
var animo := 0.15
var t_prueba := 0.0
var hangar
var datos := {
	"montaje": Piezas.DE_SERIE.duplicate(),
	"construccion": Modulos.desde_lista(Modulos.DE_SERIE),
	"almacen": [],
	"chatarra": CHATARRA_INICIAL,
	"rival_n": 0,
	"rival": Modulos.RIVALES[0],
}
var ganado := 0
var rotos := 0
var prueba_carrera := false
var carrera  # la misión en curso
var acueducto
var catacumbas
var mazmorra
var hud_carrera
var sol: DirectionalLight3D
var entorno: Environment
var jefe_avisado := false
var bots: Array = []
var aviso_jugador := false


func _ready() -> void:
	randomize()
	_acciones()
	prueba = "--prueba" in OS.get_cmdline_user_args()
	prueba_carrera = "--prueba-carrera" in OS.get_cmdline_user_args()
	if prueba or prueba_carrera:
		escala = 4.0
	datos.progreso = Progreso.new(not (prueba or prueba_carrera))

	_ambiente()
	coliseo = Coliseo.new()
	add_child(coliseo)
	fx = Fx.new()
	add_child(fx)
	acueducto = Carrera.new()
	add_child(acueducto)
	acueducto.terminada.connect(_fin_carrera)
	catacumbas = Catacumbas.new()
	add_child(catacumbas)
	catacumbas.terminada.connect(_fin_carrera)
	mazmorra = Mazmorra.new()
	add_child(mazmorra)
	mazmorra.terminada.connect(_fin_carrera)
	carrera = acueducto

	camara = Camera3D.new()
	camara.fov = 72
	camara.far = 600
	camara.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camara)
	camara.position = Vector3(0, 30, 60)
	camara.look_at(Vector3.ZERO)

	jugador = Mecha.new()
	jugador.preparar("TÚ · CENTURIÓN", Color(0.32, 0.42, 0.55), Color(0.3, 0.8, 1.0), fx)
	enemigo = Mecha.new()
	enemigo.preparar("GLADIADOR ROJO", Color(0.55, 0.2, 0.15), Color(1.0, 0.45, 0.15), fx)
	jugador.rival = enemigo
	enemigo.rival = jugador
	if prueba:
		control_j = IA.new(jugador)
	else:
		control_j = Jugador.new(jugador, camara)
		add_child(control_j)
	jugador.control = control_j
	enemigo.control = IA.new(enemigo)
	add_child(jugador)
	add_child(enemigo)
	jugador.golpeado.connect(_on_golpe.bind(jugador))
	enemigo.golpeado.connect(_on_golpe.bind(enemigo))
	jugador.destruido.connect(_on_destruido.bind(jugador))
	enemigo.destruido.connect(_on_destruido.bind(enemigo))
	jugador.modulo_roto.connect(func(n): hud.avisar("¡Te han roto: %s!" % n))
	jugador.modulo_roto.connect(func(_n): rotos += 1)
	enemigo.modulo_roto.connect(func(_n): rotos += 1)
	enemigo.modulo_roto.connect(func(n): hud.avisar("¡Le has roto: %s!" % n))

	hud = Hud.new()
	add_child(hud)
	hud.preparar(jugador, enemigo, null if prueba else control_j)
	hud_carrera = HudCarrera.new()
	add_child(hud_carrera)
	hud_carrera.preparar(carrera, jugador)
	hud_carrera.visible = false
	hangar = Taller.new()
	add_child(hangar)
	hangar.preparar(datos, jugador, camara)
	hangar.cambio.connect(func(): jugador.equipar(datos.montaje, datos.construccion))
	hangar.a_la_arena.connect(_a_la_arena)
	_preparar_rival()
	if prueba_carrera:
		hangar.visible = false
		var args := OS.get_cmdline_user_args()
		_empezar_carrera("catacumbas" if "--catacumbas" in args else ("mazmorra" if "--mazmorra" in args else "acueducto"))
	elif prueba:
		datos.construccion = Modulos.desde_lista(Modulos.RIVALES[1].construccion)
		datos.montaje = Modulos.RIVALES[1].montaje.duplicate()
		jugador.equipar(datos.montaje, datos.construccion)
		hangar.visible = false
		_reiniciar_combate()
	else:
		_ir_hangar()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _acciones() -> void:
	_accion("adelante", [KEY_W, KEY_UP])
	_accion("atras", [KEY_S, KEY_DOWN])
	_accion("izquierda", [KEY_A, KEY_LEFT])
	_accion("derecha", [KEY_D, KEY_RIGHT])
	_accion("impulso", [KEY_SHIFT])
	_accion("propulsor", [KEY_SPACE])
	_accion("punetazo", [KEY_F], [MOUSE_BUTTON_RIGHT])
	_accion("disparar", [], [MOUSE_BUTTON_LEFT])
	_accion("fijar", [KEY_Q], [MOUSE_BUTTON_MIDDLE])
	_accion("soltar_raton", [KEY_ESCAPE])
	_accion("reiniciar", [KEY_R])
	_accion("pantalla", [KEY_F11])
	_accion("volver", [KEY_ENTER, KEY_KP_ENTER])


func _accion(nombre: String, teclas: Array, botones: Array = []) -> void:
	if not InputMap.has_action(nombre):
		InputMap.add_action(nombre)
	for k in teclas:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(nombre, e)
	for b in botones:
		var m := InputEventMouseButton.new()
		m.button_index = b
		InputMap.action_add_event(nombre, m)


func _ambiente() -> void:
	var cielo_mat := ProceduralSkyMaterial.new()
	cielo_mat.sky_top_color = Color(0.25, 0.45, 0.75)
	cielo_mat.sky_horizon_color = Color(0.95, 0.75, 0.55)
	cielo_mat.ground_horizon_color = Color(0.7, 0.55, 0.4)
	cielo_mat.ground_bottom_color = Color(0.3, 0.25, 0.2)
	cielo_mat.sun_angle_max = 20.0
	var cielo := Sky.new()
	cielo.sky_material = cielo_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.9, 0.75, 0.6)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.2
	entorno = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-38, 35, 0)
	sol.light_color = Color(1.0, 0.9, 0.75)
	sol.light_energy = 1.4
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 160.0
	add_child(sol)


# ---------------------------------------------------------------- hangar y escalera
func _preparar_rival() -> void:
	var r: Dictionary = Modulos.RIVALES[datos.rival_n]
	datos.rival = r
	enemigo.pintar(r.nombre, r.color, r.luz)
	enemigo.equipar(r.montaje, Modulos.desde_lista(r.construccion))
	enemigo.control.punteria = r.punteria
	enemigo.control.reflejos = r.reflejos


func _ir_hangar() -> void:
	estado = "hangar"
	Engine.time_scale = 1.0
	_ambiente_mazmorra(false)
	for b in get_tree().get_nodes_in_group("balas"):
		b.queue_free()
	_quitar_bots()
	_preparar_rival()
	jugador.equipar(datos.montaje, datos.construccion)
	jugador.restablecer(Vector3(0, 0, 6), 0.0)
	enemigo.restablecer(Vector3(-9, 0, -14), PI - 0.5)
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	control_j.set_process(false)
	control_j.set_process_unhandled_input(false)
	hangar.abrir()


func _a_la_arena(modo := "duelo") -> void:
	if not Piezas.problemas(datos.montaje, datos.construccion).is_empty():
		return
	if modo in ["acueducto", "catacumbas", "mazmorra"]:
		_empezar_carrera(modo)
		return
	coliseo.abrir_puerta(false)
	hangar.visible = false
	hangar.hangar.visible = false
	hud.visible = true
	jugador.resaltar("")
	jugador.equipar(datos.montaje, datos.construccion)
	control_j.set_process(true)
	control_j.set_process_unhandled_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_reiniciar_combate()


# ---------------------------------------------------------------- carrera (misión 1)
func _montaje_al_azar() -> Array:
	for intento in 30:
		var mo := {}
		for h in ["piernas", "torso", "cabeza", "brazo_i", "brazo_d"]:
			mo[h] = Piezas.catalogo(h).keys().pick_random()
		var cons := Modulos.desde_lista(Modulos.RIVALES.pick_random().construccion)
		if Piezas.problemas(mo, cons).is_empty():
			return [mo, cons]
	return [Piezas.DE_SERIE.duplicate(), Modulos.desde_lista(Modulos.DE_SERIE)]


## Bajo tierra: sin sol ni cielo, niebla oscura; las antorchas ponen la luz.
func _ambiente_mazmorra(on: bool) -> void:
	sol.visible = not on
	entorno.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	entorno.background_color = Color(0.01, 0.01, 0.015)
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	entorno.ambient_light_color = Color(0.35, 0.3, 0.28)
	entorno.ambient_light_energy = 0.35 if on else 0.7
	entorno.fog_light_color = Color(0.08, 0.06, 0.05) if on else Color(0.9, 0.75, 0.6)
	entorno.fog_density = 0.012 if on else 0.0025


func _empezar_carrera(mapa := "acueducto") -> void:
	_quitar_bots()
	carrera = {"catacumbas": catacumbas, "mazmorra": mazmorra}.get(mapa, acueducto)
	hud_carrera.poner_mision(carrera)
	_ambiente_mazmorra(mapa == "catacumbas")
	jefe_avisado = false
	for b in get_tree().get_nodes_in_group("balas"):
		b.queue_free()
	hangar.visible = false
	hangar.hangar.visible = false
	hud.visible = false
	hud_carrera.visible = true
	hud_carrera.panel_tabla.visible = false
	jugador.resaltar("")
	jugador.equipar(datos.montaje, datos.construccion)
	coliseo.abrir_puerta(true)
	enemigo.visible = false
	enemigo.process_mode = Node.PROCESS_MODE_DISABLED
	enemigo.collision_layer = 0
	enemigo.global_position = Vector3(0, -50, 0)
	var nombres := NOMBRES_BOTS.duplicate()
	nombres.shuffle()
	var n_bots: int = carrera.get_script().get_script_constant_map().get("JUGADORES", 10) - 1
	for k in n_bots:
		var b = Mecha.new()
		var c := Color.from_hsv(randf(), randf_range(0.4, 0.8), randf_range(0.35, 0.6))
		b.preparar(nombres[k], c, Color.from_hsv(randf(), 0.8, 1.0), fx)
		var mc := _montaje_al_azar()
		b.equipar(mc[0], mc[1])
		b.control = IAMazmorra.new(b, carrera) if carrera == mazmorra else IACarrera.new(b, carrera)
		add_child(b)
		bots.append(b)
	if prueba_carrera:
		jugador.control = IAMazmorra.new(jugador, carrera) if carrera == mazmorra else IACarrera.new(jugador, carrera)
	else:
		jugador.control = control_j
		control_j.set_process(true)
		control_j.set_process_unhandled_input(true)
		control_j.mirar_a(PI / 2)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	carrera.preparar([jugador] + bots, fx)
	Engine.time_scale = escala
	aviso_jugador = false
	estado = "carrera_cuenta"
	t_estado = 0.0
	if carrera == mazmorra:
		hud_carrera.decir("LA MAZMORRA", "5 mechas juntos · limpia cada sala para abrir la puerta")
	elif carrera == catacumbas:
		hud_carrera.decir("LAS CATACUMBAS", "Los %d primeros se encierran con el Coloso de bronce" % carrera.CLASIFICAN)
	else:
		hud_carrera.decir("EL ACUEDUCTO", "Pasan los %d primeros" % carrera.CLASIFICAN)


func _quitar_bots() -> void:
	for b in bots:
		b.queue_free()
	bots.clear()
	if enemigo:
		enemigo.visible = true
		enemigo.process_mode = Node.PROCESS_MODE_INHERIT
		enemigo.collision_layer = 2
	if hud_carrera:
		hud_carrera.visible = false
	for mi in [acueducto, catacumbas]:
		if mi:
			mi.activa = false
			mi.mechas = []
	if catacumbas and catacumbas.jefe:
		catacumbas.jefe.queue_free()
		catacumbas.jefe = null


func _proceso_carrera() -> void:
	match estado:
		"carrera_cuenta":
			var n := 3 - int(t_estado - 1.5)
			if t_estado > 1.5 and n >= 1 and hud_carrera.mensaje.text != str(n):
				hud_carrera.decir(str(n))
			if t_estado >= 4.5:
				carrera.salir()
				hud_carrera.decir("¡YA!")
				animo = 1.0
				estado = "carrera"
				t_estado = 0.0
		"carrera":
			if t_estado > 1.0 and hud_carrera.mensaje.text == "¡YA!":
				hud_carrera.decir("")
			if carrera.fase == "jefe_entra" and not jefe_avisado:
				jefe_avisado = true
				# los de dentro pasan a luchar de verdad contra el Coloso
				for b in carrera.llegados:
					if carrera == mazmorra:
						break  # allí los bots ya pelean con lo que tengan delante
					if b != jugador or prueba_carrera:
						var ia = IA.new(b)
						ia.arena = false
						ia.punteria = 1.1
						ia.reflejos = 0.3
						b.control = ia
				if carrera == mazmorra:
					hud_carrera.decir("¡EL COLOSO!", "Su núcleo de la espalda recibe el doble")
				elif jugador in carrera.llegados:
					hud_carrera.decir("¡SE CIERRA LA PUERTA!", "Destruye al Coloso: su núcleo de la espalda recibe el doble")
				else:
					hud_carrera.decir("TE HAS QUEDADO FUERA", "Los %d primeros luchan contra el Coloso" % carrera.CLASIFICAN)
				animo = 1.0
				aviso_jugador = true
			if not aviso_jugador and jugador in carrera.llegados and carrera != mazmorra:
				aviso_jugador = true
				var p: int = carrera.llegados.find(jugador) + 1
				hud_carrera.decir("¡CLASIFICADO!", "Has llegado %dº" % p if carrera == acueducto else "Has llegado %dº · espera al resto en la sala" % p)
				animo = 1.0
		"carrera_fin":
			if Input.is_action_just_pressed("volver") and t_estado > 1.0:
				_ir_hangar()


func _fin_carrera(orden: Array) -> void:
	estado = "carrera_fin"
	t_estado = 0.0
	var mio: int = orden.find(jugador) + 1
	var premios: Array = []
	var n_premio: int = carrera.premio(jugador, orden)
	if n_premio > 0:
		premios = datos.progreso.premiar(n_premio)
	hud_carrera.resultados(orden, premios, mio)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if prueba_carrera:
		for i in orden.size():
			var m = orden[i]
			print("%dº %s · %s · x=%d · %s" % [i + 1, m.nombre, carrera.texto_de(m), int(m.global_position.x),
				"%s/%s/%s" % [m.montaje.piernas, m.montaje.brazo_i, m.montaje.brazo_d]])
		print("Carrera: %d llegados en %.1f s%s" % [carrera.llegados.size(), carrera.t,
			(" · Coloso %s (vida %d de %d)" % ["DERROTADO" if carrera.derrotado else "gana", carrera.jefe.vida, carrera.jefe.vida_max]) if carrera.jefe else ""])
		if carrera == mazmorra:
			print("Sala alcanzada: %d · fase %s" % [carrera.sala + 1, carrera.fase])
			for i in carrera.enemigos.size():
				for e in carrera.enemigos[i]:
					if is_instance_valid(e) and not e.muerto:
						print("  queda en la sala %d: %s en %s (despierto %s)" % [i + 1, e.tipo, e.global_position - Vector3(0, 0, carrera.Z0), e.despierto])
		print("PRUEBA: todo bien" if carrera.llegados.size() >= 1 else "PRUEBA: nadie llega a la meta")
		get_tree().quit()


# ---------------------------------------------------------------- rondas
func _nueva_ronda() -> void:
	ronda += 1
	Engine.time_scale = escala
	for b in get_tree().get_nodes_in_group("balas"):
		b.queue_free()
	jugador.restablecer(INICIO_J, 0.0)
	enemigo.restablecer(INICIO_E, PI)
	if control_j is Node:
		control_j.mirar_a(0.0)
	t_ronda = TIEMPO_RONDA
	estado = "cuenta"
	t_estado = 0.0
	hud.poner_rondas(victorias[0], victorias[1])
	hud.poner_reloj(t_ronda)
	var final: bool = victorias[0] == RONDAS_PARA_GANAR - 1 and victorias[1] == RONDAS_PARA_GANAR - 1
	hud.decir("RONDA FINAL" if final else "RONDA %d" % ronda)


func _reiniciar_combate() -> void:
	victorias = [0, 0]
	ronda = 0
	_nueva_ronda()


func _on_golpe(cantidad: float, por_punetazo: bool, quien) -> void:
	animo = minf(1.0, animo + (0.35 if por_punetazo else 0.04))
	if por_punetazo:
		_parada(0.08)
	if control_j is Node:
		if quien == jugador:
			control_j.sacudir(0.55 if por_punetazo else 0.12)
		elif por_punetazo:
			control_j.sacudir(0.35)


## Congela el tiempo un instante para que el golpe pese.
func _parada(t: float) -> void:
	if estado != "lucha":
		return
	Engine.time_scale = 0.03
	await get_tree().create_timer(t, true, false, true).timeout
	if estado == "lucha":
		Engine.time_scale = escala


func _on_destruido(quien) -> void:
	if estado != "lucha":
		return
	_fin_ronda(enemigo if quien == jugador else jugador, "K.O.")


func _fin_ronda(ganador, texto: String) -> void:
	estado = "ko"
	t_estado = 0.0
	jugador.activo = false
	enemigo.activo = false
	if ganador == jugador:
		victorias[0] += 1
	elif ganador == enemigo:
		victorias[1] += 1
	hud.poner_rondas(victorias[0], victorias[1])
	animo = 1.0
	Engine.time_scale = escala * 0.3
	var sub := "Empate" if ganador == null else ("Ganas la ronda" if ganador == jugador else "Gana %s" % enemigo.nombre)
	hud.decir(texto, sub)
	if prueba:
		print("Ronda %d: %s en %.1f s · vida %d / %d · %s" % [ronda, texto, TIEMPO_RONDA - t_ronda,
			jugador.vida, enemigo.vida, "gana A" if ganador == jugador else ("gana B" if ganador == enemigo else "empate")])


func _process(d: float) -> void:
	var real := d / maxf(Engine.time_scale, 0.001)
	t_estado += real * (escala if prueba or prueba_carrera else 1.0)

	if Input.is_action_just_pressed("pantalla"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN else Window.MODE_FULLSCREEN
	if estado == "hangar":
		return
	animo = move_toward(animo, 0.15, real * 0.25)
	coliseo.mat_publico.set_shader_parameter("animo", animo)
	if estado.begins_with("carrera"):
		_proceso_carrera()
		if prueba_carrera:
			t_prueba += real
			if t_prueba > 600.0:
				print("PRUEBA: la carrera no ha terminado a tiempo")
				get_tree().quit(1)
		return
	if Input.is_action_just_pressed("reiniciar") and not prueba and estado != "final":
		_reiniciar_combate()
		return

	animo = move_toward(animo, 0.15, real * 0.25)
	coliseo.mat_publico.set_shader_parameter("animo", animo)

	match estado:
		"cuenta":
			var n := 3 - int(t_estado)
			if t_estado > 1.2 and n >= 1 and hud.mensaje.text != str(n):
				hud.decir(str(n))
			if t_estado >= 3.0:
				estado = "lucha"
				jugador.activo = true
				enemigo.activo = true
				hud.decir("¡LUCHA!")
				animo = 0.8
		"lucha":
			if t_estado > 0.8 and hud.mensaje.text == "¡LUCHA!":
				hud.decir("")
			t_ronda -= d
			hud.poner_reloj(t_ronda)
			if t_ronda <= 0.0:
				var g = null
				if jugador.vida > enemigo.vida:
					g = jugador
				elif enemigo.vida > jugador.vida:
					g = enemigo
				_fin_ronda(g, "¡TIEMPO!")
		"ko":
			if t_estado > 1.2:
				Engine.time_scale = escala
			if t_estado > 3.5:
				if victorias[0] >= RONDAS_PARA_GANAR or victorias[1] >= RONDAS_PARA_GANAR:
					estado = "final"
					t_estado = 0.0
					var gano: bool = victorias[0] >= RONDAS_PARA_GANAR
					var era_ultimo: bool = datos.rival_n == Modulos.RIVALES.size() - 1
					ganado = datos.rival.premio if gano else CHATARRA_DERROTA
					datos.chatarra += ganado
					if gano and not era_ultimo:
						datos.rival_n += 1
					var titulo := "¡VICTORIA!" if gano else "DERROTA"
					if gano and era_ultimo:
						titulo = "¡CAMPEÓN DEL COLISEO!"
					hud.decir(titulo, "Intro para volver al taller")
					if prueba:
						print("Combate contra %s: %d - %d · módulos rotos: %d · golpes por la espalda: %d" % [datos.rival.nombre, victorias[0], victorias[1], rotos, jugador.golpes_espalda + enemigo.golpes_espalda])
						jugador.golpes_espalda = 0
						enemigo.golpes_espalda = 0
						rotos = 0
						if datos.rival_n == Modulos.RIVALES.size() - 1 and era_ultimo:
							print("PRUEBA: todo bien")
							get_tree().quit()
						else:
							if not gano:
								datos.rival_n += 1
							_preparar_rival()
							_reiniciar_combate()
				else:
					_nueva_ronda()
		"final":
			if Input.is_action_just_pressed("volver") and t_estado > 1.0:
				_ir_hangar()

	if prueba:
		t_prueba += real
		if t_prueba > 900.0:
			print("PRUEBA: el combate no ha terminado a tiempo")
			get_tree().quit(1)
