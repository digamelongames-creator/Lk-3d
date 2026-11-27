extends CanvasLayer
## Interfaz de la carrera: puesto, tiempo, clasificados, barra del recorrido con un punto por mecha,
## armas y propulsión del jugador, mensajes grandes y la tabla final con las mejoras ganadas.

var carrera
var jugador
var titulo: Label
var reloj: Label
var puesto: Label
var clasif: Label
var mensaje: Label
var sub: Label
var recorrido: Control
var brazo_txt := {}
var brazo_barra := {}
var prop: ProgressBar
var prop_txt: Label
var tabla: RichTextLabel
var panel_tabla: Panel
var jefe_barra: ProgressBar
var jefe_txt: Label
var vida_barra: ProgressBar
var vida_txt: Label
var t := 0.0


class Recorrido extends Control:
	var hud

	func _draw() -> void:
		var w := size.x
		draw_rect(Rect2(0, 8, w, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(0, 8, w, 6), Color(1, 1, 1, 0.3), false, 1.0)
		var c = hud.carrera
		if c == null:
			return
		for cp in c.CONTROL.slice(1):
			var f: float = c.avance_x(cp[0])
			draw_line(Vector2(w * f, 4), Vector2(w * f, 18), Color(1, 1, 1, 0.4), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(w + 8, 18), "META", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.85, 0.3))
		for m in c.mechas:
			if m == hud.jugador:
				continue
			draw_circle(Vector2(w * c.avance(m), 11), 6, m.color_luz)
		if hud.jugador:
			var px: float = w * c.avance(hud.jugador)
			draw_circle(Vector2(px, 11), 10, Color.WHITE)
			draw_circle(Vector2(px, 11), 7, Color(0.3, 0.8, 1.0))


func _label(tam: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(4, tam / 8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _barra(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	var f := StyleBoxFlat.new()
	f.bg_color = color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.border_color = Color(1, 1, 1, 0.5)
	bg.set_border_width_all(2)
	b.add_theme_stylebox_override("fill", f)
	b.add_theme_stylebox_override("background", bg)
	return b


func _poner(c: Control, izq: float, der: float, arriba: float, desfase_y := 0.0, alto := 0.0) -> void:
	c.anchor_left = izq
	c.anchor_right = der
	c.anchor_top = arriba
	c.anchor_bottom = arriba
	c.offset_top = desfase_y
	if alto > 0.0:
		c.offset_bottom = desfase_y + alto
	add_child(c)


func preparar(p_carrera, p_jugador) -> void:
	carrera = p_carrera
	jugador = p_jugador
	titulo = _label(24, Color(1, 0.85, 0.3))
	_poner(titulo, 0.3, 0.7, 0.0, 14)
	reloj = _label(44)
	_poner(reloj, 0.4, 0.6, 0.0, 46)
	recorrido = Recorrido.new()
	recorrido.hud = self
	_poner(recorrido, 0.2, 0.78, 0.0, 108, 24)
	puesto = _label(96, Color(1, 0.9, 0.5))
	puesto.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_poner(puesto, 0.03, 0.3, 0.0, 20)
	clasif = _label(24)
	clasif.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_poner(clasif, 0.03, 0.3, 0.0, 140)
	mensaje = _label(110, Color(1, 0.85, 0.3))
	_poner(mensaje, 0.0, 1.0, 0.36)
	sub = _label(32)
	_poner(sub, 0.0, 1.0, 0.36, 140)

	for l in ["i", "d"]:
		var x0 := 0.29 if l == "i" else 0.52
		var tx := _label(20)
		_poner(tx, x0, x0 + 0.19, 0.86, -30)
		var br := _barra(Color(1, 0.6, 0.1))
		_poner(br, x0, x0 + 0.19, 0.86, 0, 18)
		brazo_txt[l] = tx
		brazo_barra[l] = br
	prop = _barra(Color(0.3, 0.9, 1.0))
	_poner(prop, 0.38, 0.62, 0.93, 0, 14)
	prop_txt = _label(16)
	_poner(prop_txt, 0.38, 0.62, 0.93, 16)

	jefe_txt = _label(26, Color(1, 0.6, 0.3))
	jefe_txt.text = "EL COLOSO DE BRONCE · su núcleo de la espalda recibe el doble"
	_poner(jefe_txt, 0.2, 0.8, 0.0, 140)
	jefe_barra = _barra(Color(0.9, 0.25, 0.1))
	_poner(jefe_barra, 0.2, 0.8, 0.0, 176, 26)
	vida_txt = _label(20)
	vida_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_poner(vida_txt, 0.03, 0.27, 0.78, -28)
	vida_barra = _barra(Color(0.25, 0.65, 1.0))
	_poner(vida_barra, 0.03, 0.27, 0.78, 0, 22)

	panel_tabla = Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.05, 0.07, 0.9)
	s.border_color = Color(1, 0.75, 0.25, 0.7)
	s.set_border_width_all(3)
	s.set_corner_radius_all(10)
	panel_tabla.add_theme_stylebox_override("panel", s)
	panel_tabla.anchor_left = 0.3
	panel_tabla.anchor_right = 0.7
	panel_tabla.anchor_top = 0.14
	panel_tabla.anchor_bottom = 0.9
	add_child(panel_tabla)
	tabla = RichTextLabel.new()
	tabla.bbcode_enabled = true
	tabla.set_anchors_preset(Control.PRESET_FULL_RECT)
	tabla.offset_left = 30
	tabla.offset_right = -30
	tabla.offset_top = 24
	tabla.offset_bottom = -24
	tabla.add_theme_font_size_override("normal_font_size", 22)
	tabla.add_theme_font_size_override("bold_font_size", 26)
	panel_tabla.add_child(tabla)
	panel_tabla.visible = false


## Cambia de misión (acueducto o catacumbas).
func poner_mision(m) -> void:
	carrera = m
	titulo.text = m.TITULO
	panel_tabla.visible = false
	jefe_barra.visible = false
	jefe_txt.visible = false
	vida_barra.visible = false
	vida_txt.visible = false


func decir(texto: String, subtexto := "") -> void:
	mensaje.text = texto
	sub.text = subtexto
	mensaje.pivot_offset = mensaje.size * 0.5
	mensaje.scale = Vector2.ONE * 1.4
	create_tween().tween_property(mensaje, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func resultados(orden: Array, premios: Array, mio: int) -> void:
	panel_tabla.visible = true
	mensaje.text = ""
	sub.text = ""
	var txt := "[center][b][color=#ffd84d]RESULTADOS · %s[/color][/b][/center]\n\n" % carrera.NOMBRE.to_upper()
	if carrera.get("cabecera") != null:
		txt += "[center]%s[/center]\n\n" % carrera.cabecera
	for i in orden.size():
		var m = orden[i]
		var pasa: bool = carrera.paso(m)
		var color := "#7fe07f" if pasa else "#ff7060"
		var yo := "  [b]← TÚ[/b]" if m == jugador else ""
		txt += "[color=%s]%dº  %s  ·  %s[/color]%s\n" % [color, i + 1, m.nombre, carrera.texto_de(m), yo]
	txt += "\n"
	if premios.is_empty():
		txt += "[center]Esta vez no hay mejoras.[/center]"
	else:
		txt += "[center][b][color=#ffd84d]¡MEJORAS GANADAS (%dº)![/color][/b]\n%s[/center]" % [mio, "\n".join(premios)]
	txt += "\n\n[center][color=#aaaaaa]Intro para volver al taller[/color][/center]"
	tabla.text = txt


func _process(d: float) -> void:
	if carrera == null or jugador == null:
		return
	t += d
	var resto: float = maxf(0.0, carrera.TIEMPO - carrera.t)
	reloj.text = "%d:%02d" % [int(resto) / 60, int(resto) % 60]
	var jefe = carrera.jefe
	var con_jefe: bool = jefe != null and carrera.fase in ["jefe_entra", "jefe"]
	jefe_barra.visible = con_jefe
	jefe_txt.visible = con_jefe
	var con_vida: bool = carrera.has_method("texto_estado")
	vida_barra.visible = (con_jefe and jugador in carrera.llegados) or con_vida
	vida_txt.visible = vida_barra.visible
	recorrido.visible = not con_jefe
	if con_vida:
		vida_barra.value = jugador.vida / jugador.vida_max
		vida_txt.text = "TU VIDA · %d puntos%s" % [carrera.puntos(jugador), " · DESTRUIDO: reapareces en unos segundos" if jugador.muerto else ""]
	if con_jefe:
		jefe_barra.value = jefe.vida / jefe.vida_max
		vida_barra.value = jugador.vida / jugador.vida_max
		var mio := int(carrera.dano_de.get(jugador, 0.0))
		if not con_vida:
			vida_txt.text = "TU VIDA · daño al Coloso %d%s" % [mio, " · DESTRUIDO" if jugador.muerto else ""]
		resto = maxf(0.0, carrera.TIEMPO_JEFE - carrera.t_fase) if carrera.fase == "jefe" else carrera.TIEMPO_JEFE
		reloj.text = "%d:%02d" % [int(resto) / 60, int(resto) % 60]
	var n: int = carrera.puesto(jugador)
	puesto.text = "%dº" % n
	puesto.add_theme_color_override("font_color", Color(0.5, 1, 0.5) if n <= carrera.CLASIFICAN and not con_vida else Color(1, 0.9, 0.5))
	if con_vida:
		clasif.text = "de %d · %s" % [carrera.mechas.size(), carrera.texto_estado()]
	else:
		clasif.text = "de %d · clasificados %d / %d" % [carrera.mechas.size(), carrera.llegados.size(), carrera.CLASIFICAN]
	recorrido.queue_redraw()
	for l in ["i", "d"]:
		var b: Dictionary = jugador.brazos[l]
		var raton := "clic der." if l == "i" else "clic izq."
		var barra: ProgressBar = brazo_barra[l]
		var f: StyleBoxFlat = barra.get_theme_stylebox("fill")
		if b.f.tipo == "disparo":
			barra.value = b.calor / 100.0
			f.bg_color = Color(1, 0.15, 0.1) if b.sobre and fmod(t, 0.3) < 0.15 else Color(1, 0.6, 0.1).lerp(Color(1, 0.2, 0.1), b.calor / 100.0)
		else:
			var listo: bool = b.t_recarga <= 0.0
			barra.value = 1.0 if listo else 1.0 - b.t_recarga / b.f.recarga
			f.bg_color = Color(1, 0.85, 0.3) if listo else Color(0.6, 0.6, 0.6)
		brazo_txt[l].text = "%s (%s)" % [b.f.nombre, raton]
	prop.value = jugador.prop / maxf(jugador.stats.prop_max, 1.0)
	prop_txt.text = ("IMPULSO (Mayús o Espacio)" if jugador.t_impulso_espera <= 0.0 else "impulso recargando...") if jugador.stats.prop_max > 0.0 else "SIN PROPULSIÓN: sin impulso"
