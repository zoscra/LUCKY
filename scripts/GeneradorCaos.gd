class_name GeneradorCaos
extends RefCounted
## El "Generador del Caos": produce cartas completamente aleatorias con un
## balance intencionadamente desastroso o divino.
##
## Uso:
##   var generador := GeneradorCaos.new()
##   var carta := generador.generar_carta_aleatoria()          # sin sesgo
##   var venenosa := generador.generar_carta_aleatoria("Veneno") # sesgada

# --- Piezas para construir nombres ---
const PREFIJOS: Array[String] = [
	"Aniquilador", "Reliquia", "Brote", "Fragmento", "Vestigio",
	"Tótem", "Eco", "Colmillo", "Corona", "Susurro",
]
const SUFIJOS: Array[String] = [
	"del Caos", "Supremo", "Inútil", "del Vacío", "Olvidado",
	"Maldito", "Prohibido", "Errante", "de Ceniza", "Roto",
]
# Sufijos temáticos según la rareza resultante.
const SUFIJOS_ROTA: Array[String] = ["Supremo", "del Caos", "Divino", "Absoluto"]
const SUFIJOS_INUTIL: Array[String] = ["Inútil", "Roto", "Defectuoso", "Fallido"]

# --- Efectos ---
const EFECTOS_POSIBLES: Array[String] = [
	"Danio", "Escudo", "Robo", "Veneno", "Curacion", "Autodanio",
]
## Efectos considerados "positivos": se multiplican x3 cuando la carta es Rota.
const EFECTOS_POSITIVOS: Array[String] = [
	"Danio", "Escudo", "Robo", "Veneno", "Curacion",
]

# --- Factor de suerte ---
const PROB_ROTA := 0.10    # 10 % de que sea "Rota" (divina).
const PROB_INUTIL := 0.10  # 10 % de que sea "Inútil" (basura).
const MULTIPLICADOR_ROTA := 3
const PESO_SESGO := 4      # Cuánto más probable es el efecto del arquetipo.


## Genera una carta aleatoria. [param sesgo] es opcional: el nombre de un
## efecto ("Veneno", "Danio", ...) cuya probabilidad se incrementa.
func generar_carta_aleatoria(sesgo: String = "") -> CartaData:
	var carta := CartaData.new()

	# 1. Coste base aleatorio entre 0 y 6.
	carta.coste_mana = randi_range(0, 6)

	# 2. Entre 1 y 3 efectos al azar (con posible sesgo de arquetipo).
	var cantidad_efectos := randi_range(1, 3)
	for i in cantidad_efectos:
		var tipo_efecto := _elegir_efecto(sesgo)
		carta.agregar_efecto(tipo_efecto, _valor_para_efecto(tipo_efecto))

	# 3. Rareza según el factor de suerte.
	carta.rareza = _tirar_rareza()

	# 4. Modificadores de rareza.
	match carta.rareza:
		"Rota":
			_aplicar_rota(carta)
		"Inútil":
			_aplicar_inutil(carta)

	# 5. Tipo de carta según el efecto dominante.
	carta.tipo = _determinar_tipo(carta)

	# 6. Nombre según la rareza.
	carta.nombre = _generar_nombre(carta.rareza)

	return carta


# --- Helpers internos ---

func _tirar_rareza() -> String:
	var r := randf()
	if r < PROB_ROTA:
		return "Rota"
	elif r < PROB_ROTA + PROB_INUTIL:
		return "Inútil"
	return "Común"


func _elegir_efecto(sesgo: String) -> String:
	# Sin sesgo válido: elección uniforme.
	if sesgo == "" or not EFECTOS_POSIBLES.has(sesgo):
		return String(EFECTOS_POSIBLES.pick_random())
	# Con sesgo: se rellena una "bolsa" ponderada y se saca uno.
	var bolsa: Array[String] = []
	for efecto in EFECTOS_POSIBLES:
		bolsa.append(efecto)
		if efecto == sesgo:
			for j in PESO_SESGO:
				bolsa.append(efecto)
	return String(bolsa.pick_random())


func _valor_para_efecto(tipo_efecto: String) -> int:
	match tipo_efecto:
		"Danio":
			return randi_range(2, 12)
		"Escudo":
			return randi_range(2, 10)
		"Robo":
			return randi_range(1, 3)
		"Veneno":
			return randi_range(1, 6)
		"Curacion":
			return randi_range(1, 8)
		"Autodanio":
			return randi_range(1, 6)
		_:
			return randi_range(1, 5)


func _aplicar_rota(carta: CartaData) -> void:
	# Carta "divina": el coste baja a 0 y los efectos positivos se triplican.
	carta.coste_mana = 0
	for efecto in carta.efectos:
		if EFECTOS_POSITIVOS.has(efecto["tipo_efecto"]):
			efecto["valor"] = int(efecto["valor"]) * MULTIPLICADOR_ROTA


func _aplicar_inutil(carta: CartaData) -> void:
	# Carta "basura": coste alto y autodaño masivo añadido.
	carta.coste_mana = randi_range(5, 6)
	var golpes := randi_range(1, 2)
	for i in golpes:
		carta.agregar_efecto("Autodanio", randi_range(15, 30))


func _determinar_tipo(carta: CartaData) -> String:
	if carta.rareza == "Inútil":
		return "Maldición"
	if carta.efectos.is_empty():
		return "Habilidad"
	var principal := String(carta.efectos[0]["tipo_efecto"])
	match principal:
		"Danio", "Veneno":
			return "Ataque"
		"Escudo":
			return "Defensa"
		_:
			return "Habilidad"


func _generar_nombre(rareza: String) -> String:
	var prefijo := String(PREFIJOS.pick_random())
	var sufijo: String
	match rareza:
		"Rota":
			sufijo = String(SUFIJOS_ROTA.pick_random())
		"Inútil":
			sufijo = String(SUFIJOS_INUTIL.pick_random())
		_:
			sufijo = String(SUFIJOS.pick_random())
	return "%s %s" % [prefijo, sufijo]
