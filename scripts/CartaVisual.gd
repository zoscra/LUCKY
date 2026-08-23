class_name CartaVisual
extends PanelContainer
## Componente de UI que representa una carta en la mano del jugador.
##
## Es autoconstruido: basta con adjuntar este script a un PanelContainer (o
## instanciar CartaVisual.new()) y llamar a configurar(carta, index). No
## necesita una escena con hijos preparados; los crea él mismo.
##
## Interacción: si el jugador hace clic y arrastra la carta hacia arriba
## durante su fase principal (puede_lanzar == true), emite carta_lanzada(index).

signal carta_lanzada(index: int)

const UMBRAL_ARRASTRE := 60.0  # px hacia arriba para considerar la carta "lanzada".
const TAM_MINIMO := Vector2(160, 220)

# Colores de borde por rareza.
const COLOR_COMUN := Color(0.60, 0.62, 0.70)
const COLOR_ROTA := Color(1.00, 0.84, 0.10)   # Dorado brillante / neón.
const COLOR_INUTIL := Color(0.38, 0.38, 0.40) # Gris desgastado.

# Colores de texto por tipo de efecto (para el RichTextLabel).
const COLORES_EFECTO := {
	"Danio": "#ff6b6b",
	"Escudo": "#5fa8ff",
	"Robo": "#c58bff",
	"Veneno": "#7bd66b",
	"Curacion": "#6bffb0",
	"Autodanio": "#ff3b3b",
}

var index: int = -1
var carta: CartaData = null
## El juego lo pone en true durante la fase PRINCIPAL del jugador dueño.
var puede_lanzar: bool = true

# Referencias a los nodos internos (creados en _construir_ui).
var _label_coste: Label
var _label_nombre: Label
var _rich_efectos: RichTextLabel
var _label_tipo: Label
var _estilo: StyleBoxFlat

# Estado de arrastre.
var _arrastrando := false
var _inicio_mouse := Vector2.ZERO
var _pos_original := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = TAM_MINIMO
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = TAM_MINIMO * 0.5
	_construir_ui()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	if carta != null:
		_refrescar()


## Vuelca los datos de una CartaData en el componente y lo redibuja.
func configurar(nueva_carta: CartaData, idx: int = -1) -> void:
	carta = nueva_carta
	index = idx
	if is_inside_tree():
		_refrescar()


# --- Construcción de la interfaz ---

func _construir_ui() -> void:
	_estilo = StyleBoxFlat.new()
	_estilo.bg_color = Color(0.11, 0.11, 0.16)
	_estilo.set_border_width_all(3)
	_estilo.set_corner_radius_all(10)
	_estilo.border_color = COLOR_COMUN
	_estilo.content_margin_left = 10
	_estilo.content_margin_right = 10
	_estilo.content_margin_top = 8
	_estilo.content_margin_bottom = 8
	add_theme_stylebox_override("panel", _estilo)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	# Cabecera: coste (izquierda) + nombre (expandido).
	var cabecera := HBoxContainer.new()
	cabecera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(cabecera)

	_label_coste = Label.new()
	_label_coste.text = "0"
	_label_coste.custom_minimum_size = Vector2(28, 28)
	_label_coste.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_coste.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_coste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label_coste.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
	cabecera.add_child(_label_coste)

	_label_nombre = Label.new()
	_label_nombre.text = "Carta"
	_label_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecera.add_child(_label_nombre)

	# Cuerpo: descripción de efectos.
	_rich_efectos = RichTextLabel.new()
	_rich_efectos.bbcode_enabled = true
	_rich_efectos.fit_content = true
	_rich_efectos.scroll_active = false
	_rich_efectos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rich_efectos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_rich_efectos)

	# Pie: tipo y rareza.
	_label_tipo = Label.new()
	_label_tipo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_tipo.add_theme_font_size_override("font_size", 11)
	_label_tipo.modulate = Color(0.8, 0.8, 0.85)
	_label_tipo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_label_tipo)


# --- Refresco visual ---

func _refrescar() -> void:
	if carta == null:
		return
	_label_coste.text = str(carta.coste_mana)
	_label_nombre.text = carta.nombre
	_rich_efectos.text = _formatear_efectos(carta)
	_label_tipo.text = "%s · %s" % [carta.tipo, carta.rareza]
	_aplicar_estilo_por_rareza(carta.rareza)


func _formatear_efectos(c: CartaData) -> String:
	if c.efectos.is_empty():
		return "[center][i]Sin efectos[/i][/center]"
	var lineas: PackedStringArray = []
	for efecto in c.efectos:
		var t := String(efecto.get("tipo_efecto", "?"))
		var v := int(efecto.get("valor", 0))
		var color := String(COLORES_EFECTO.get(t, "#dddddd"))
		lineas.append("[center][color=%s]%s %d[/color][/center]" % [color, t, v])
	return "\n".join(lineas)


func _aplicar_estilo_por_rareza(rareza: String) -> void:
	# Se parte de un estado limpio en cada refresco.
	modulate = Color.WHITE
	_estilo.shadow_size = 0
	match rareza:
		"Rota":
			# Borde dorado brillante con un halo/neón.
			_estilo.border_color = COLOR_ROTA
			_estilo.set_border_width_all(4)
			_estilo.shadow_color = Color(COLOR_ROTA.r, COLOR_ROTA.g, COLOR_ROTA.b, 0.55)
			_estilo.shadow_size = 10
			_estilo.bg_color = Color(0.16, 0.14, 0.07)
		"Inútil":
			# Apariencia gris, opaca y semitransparente.
			_estilo.border_color = COLOR_INUTIL
			_estilo.set_border_width_all(2)
			_estilo.bg_color = Color(0.10, 0.10, 0.11)
			modulate = Color(0.7, 0.7, 0.7, 0.6)
		_:
			_estilo.border_color = COLOR_COMUN
			_estilo.set_border_width_all(3)
			_estilo.bg_color = Color(0.11, 0.11, 0.16)


# --- Interacción de ratón (clic y arrastre hacia arriba) ---

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_arrastrando = true
			_inicio_mouse = get_global_mouse_position()
			_pos_original = position
			z_index = 10
		elif _arrastrando:
			_arrastrando = false
			z_index = 0
			var desplazamiento_arriba := _inicio_mouse.y - get_global_mouse_position().y
			position = _pos_original  # Vuelve a su sitio (feedback de arrastre).
			if puede_lanzar and desplazamiento_arriba >= UMBRAL_ARRASTRE:
				carta_lanzada.emit(index)
	elif event is InputEventMouseMotion and _arrastrando:
		# La carta sigue al ratón mientras se arrastra (feedback visual).
		position = _pos_original + (get_global_mouse_position() - _inicio_mouse)


# --- Feedback de hover ---

func _on_mouse_entered() -> void:
	if not _arrastrando:
		scale = Vector2(1.05, 1.05)


func _on_mouse_exited() -> void:
	if not _arrastrando:
		scale = Vector2.ONE
