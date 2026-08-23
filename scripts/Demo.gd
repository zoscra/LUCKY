extends Control
## Demo local que integra los Prompts 1, 3 y 5:
##  - Genera una run con GestionRun (mazo aleatorio sesgado).
##  - Muestra la mano con componentes CartaVisual.
##  - Corre un ControladorCombate con Reloj de Ajedrez y fases de turno.
##
## Toda la UI se construye por código para que la escena solo necesite este
## script adjunto a un Control.

const CARTAS_EN_MANO := 7

var _combate: ControladorCombate
var _reloj_j1: Label
var _reloj_j2: Label
var _label_estado: Label
var _mano: HBoxContainer
var _log: Label


func _ready() -> void:
	randomize()
	_construir_ui()

	# Combate + reloj de ajedrez.
	_combate = ControladorCombate.new()
	add_child(_combate)
	_combate.reloj_actualizado.connect(_on_reloj_actualizado)
	_combate.fase_cambiada.connect(_on_fase_cambiada)
	_combate.turno_cambiado.connect(_on_turno_cambiado)
	_combate.mana_cambiado.connect(_on_mana_cambiado)
	_combate.partida_terminada_por_tiempo.connect(_on_partida_terminada)
	_combate.iniciar_combate()

	_nueva_run("Veneno")


# --- Construcción de la UI ---

func _construir_ui() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.07, 0.07, 0.10)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)

	var raiz := VBoxContainer.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.add_theme_constant_override("separation", 12)
	raiz.offset_left = 20
	raiz.offset_top = 20
	raiz.offset_right = -20
	raiz.offset_bottom = -20
	add_child(raiz)

	var titulo := Label.new()
	titulo.text = "LUCKY · Cartas del Caos (demo local)"
	titulo.add_theme_font_size_override("font_size", 22)
	raiz.add_child(titulo)

	# Relojes de ajedrez.
	var relojes := HBoxContainer.new()
	relojes.add_theme_constant_override("separation", 40)
	raiz.add_child(relojes)
	_reloj_j1 = _crear_label("J1  05:00", 18)
	_reloj_j2 = _crear_label("J2  05:00", 18)
	relojes.add_child(_reloj_j1)
	relojes.add_child(_reloj_j2)

	_label_estado = _crear_label("Turno del Jugador 1 · Fase ROBO", 16)
	raiz.add_child(_label_estado)

	# Botones de control.
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 12)
	raiz.add_child(botones)
	botones.add_child(_crear_boton("Avanzar fase", _on_avanzar_fase))
	botones.add_child(_crear_boton("Nueva run (Veneno)", func(): _nueva_run("Veneno")))
	botones.add_child(_crear_boton("Nueva run (Agresivo)", func(): _nueva_run("Agresivo")))

	# Separador flexible para empujar la mano hacia abajo.
	var espaciador := Control.new()
	espaciador.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(espaciador)

	_log = _crear_label("Arrastra una carta hacia arriba para jugarla.", 14)
	_log.modulate = Color(0.8, 0.85, 0.9)
	raiz.add_child(_log)

	# Contenedor de la mano.
	_mano = HBoxContainer.new()
	_mano.add_theme_constant_override("separation", 12)
	_mano.alignment = BoxContainer.ALIGNMENT_CENTER
	raiz.add_child(_mano)


func _crear_label(texto: String, tam: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	return l


func _crear_boton(texto: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(callback)
	return b


# --- Run y mano ---

func _nueva_run(arquetipo: String) -> void:
	GestionRun.iniciar_nueva_run(arquetipo)
	_registrar("Nueva run '%s' · vida %d · mazo de %d cartas." % [
		arquetipo, GestionRun.vida_actual, GestionRun.mazo_actual.size(),
	])
	_dibujar_mano()


func _dibujar_mano() -> void:
	for hijo in _mano.get_children():
		hijo.queue_free()

	var total := mini(CARTAS_EN_MANO, GestionRun.mazo_actual.size())
	for i in total:
		var visual := CartaVisual.new()
		_mano.add_child(visual)
		visual.configurar(GestionRun.mazo_actual[i], i)
		visual.puede_lanzar = _combate.fase_actual == ControladorCombate.Fase.PRINCIPAL
		visual.carta_lanzada.connect(_on_carta_lanzada)


func _on_avanzar_fase() -> void:
	_combate.avanzar_fase()


func _on_carta_lanzada(index: int) -> void:
	if index < 0 or index >= GestionRun.mazo_actual.size():
		return
	var carta: CartaData = GestionRun.mazo_actual[index]
	if not _combate.gastar_mana(carta.coste_mana):
		_registrar("Maná insuficiente para '%s' (coste %d)." % [carta.nombre, carta.coste_mana])
		return
	_registrar("Jugada: %s" % carta)


# --- Señales del combate ---

func _on_reloj_actualizado(t1: float, t2: float) -> void:
	_reloj_j1.text = "J1  %s" % _formato_tiempo(t1)
	_reloj_j2.text = "J2  %s" % _formato_tiempo(t2)


func _on_fase_cambiada(fase: ControladorCombate.Fase, jugador: int) -> void:
	_label_estado.text = "Turno del Jugador %d · Fase %s" % [jugador, ControladorCombate.Fase.keys()[fase]]
	# Solo se pueden lanzar cartas en la fase principal.
	var principal := fase == ControladorCombate.Fase.PRINCIPAL
	for visual in _mano.get_children():
		if visual is CartaVisual:
			visual.puede_lanzar = principal


func _on_turno_cambiado(jugador: int) -> void:
	_registrar("Ahora juega el Jugador %d. Los relojes se han invertido." % jugador)


func _on_mana_cambiado(jugador: int, actual: int, maximo: int) -> void:
	if jugador == _combate.jugador_activo:
		_label_estado.text += "  ·  Maná %d/%d" % [actual, maximo]


func _on_partida_terminada(ganador: int) -> void:
	_label_estado.text = "¡Se acabó el tiempo! Gana el Jugador %d" % ganador
	_registrar("Partida terminada por tiempo. Ganador: Jugador %d" % ganador)


# --- Utilidades ---

func _formato_tiempo(segundos: float) -> String:
	var s := int(ceil(segundos))
	return "%02d:%02d" % [s / 60, s % 60]


func _registrar(mensaje: String) -> void:
	print(mensaje)
	if _log != null:
		_log.text = mensaje
