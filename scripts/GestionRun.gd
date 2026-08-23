extends Node
## Singleton (Autoload) que gestiona la persistencia de la "Run Única".
##
## Reglas:
##  - El jugador solo puede tener UNA run activa.
##  - La muerte es permanente: al llegar la vida a 0, el archivo de guardado
##    se destruye por completo.
##  - El guardado va cifrado para dificultar trampas en el mazo.
##
## Configúralo como Autoload con el nombre "GestionRun"
## (Proyecto > Configuración del Proyecto > Autoload). Ya está declarado en
## project.godot.

signal run_iniciada(arquetipo: String)
signal run_guardada
signal run_cargada
signal run_destruida
signal vida_cambiada(vida_actual: int)

const RUTA_GUARDADO := "user://run_unica.save"
# NOTA: una contraseña embebida NO es seguridad criptográfica real (viaja en
# el binario), pero cumple el objetivo de evitar la manipulación casual del
# mazo guardado, que es lo que se pide para un juego de este tipo.
const CLAVE_CIFRADO := "caos-run-unica-2026"

const VIDA_BASE := 30
const CARTAS_INICIALES := 10

var run_activa: bool = false
var vida_actual: int = VIDA_BASE
var oro: int = 0
var arquetipo: String = ""
var mazo_actual: Array[CartaData] = []


## Genera un mazo inicial de 10 cartas aleatorias sesgadas por el arquetipo
## elegido y arranca la run (sobreescribe cualquier estado anterior).
func iniciar_nueva_run(arquetipo_elegido: String) -> void:
	var generador := GeneradorCaos.new()

	run_activa = true
	arquetipo = arquetipo_elegido
	vida_actual = VIDA_BASE
	oro = 0
	mazo_actual.clear()

	var sesgo := _sesgo_desde_arquetipo(arquetipo_elegido)
	for i in CARTAS_INICIALES:
		mazo_actual.append(generador.generar_carta_aleatoria(sesgo))

	guardar_run()
	run_iniciada.emit(arquetipo)
	vida_cambiada.emit(vida_actual)


## Guarda el estado actual en un archivo local cifrado.
func guardar_run() -> bool:
	var archivo := FileAccess.open_encrypted_with_pass(RUTA_GUARDADO, FileAccess.WRITE, CLAVE_CIFRADO)
	if archivo == null:
		push_error("GestionRun: no se pudo abrir el guardado para escribir (%s)." % error_string(FileAccess.get_open_error()))
		return false

	# full_objects=false: solo se serializan tipos primitivos, nunca objetos.
	archivo.store_var(_serializar_estado(), false)
	archivo.close()
	run_guardada.emit()
	return true


## Comprueba si existe un guardado y recupera la partida. Devuelve true si
## se cargó correctamente.
func cargar_run() -> bool:
	if not existe_guardado():
		return false

	var archivo := FileAccess.open_encrypted_with_pass(RUTA_GUARDADO, FileAccess.READ, CLAVE_CIFRADO)
	if archivo == null:
		push_error("GestionRun: no se pudo leer el guardado (¿clave incorrecta o archivo corrupto?).")
		return false

	var datos: Variant = archivo.get_var(false)
	archivo.close()

	if typeof(datos) != TYPE_DICTIONARY:
		push_error("GestionRun: el guardado está corrupto.")
		return false

	_deserializar_estado(datos)
	run_cargada.emit()
	vida_cambiada.emit(vida_actual)
	return true


## Borra por completo el archivo de guardado (muerte permanente) y limpia el
## estado en memoria.
func destruir_run() -> void:
	run_activa = false
	if existe_guardado():
		var err := DirAccess.remove_absolute(RUTA_GUARDADO)
		if err != OK:
			push_error("GestionRun: no se pudo borrar el guardado (%s)." % error_string(err))

	vida_actual = VIDA_BASE
	oro = 0
	arquetipo = ""
	mazo_actual.clear()
	run_destruida.emit()


func existe_guardado() -> bool:
	return FileAccess.file_exists(RUTA_GUARDADO)


## Aplica daño a la run. Si la vida llega a 0 se dispara la muerte permanente
## (destruir_run); en caso contrario se guarda el progreso.
func recibir_danio(cantidad: int) -> void:
	vida_actual = maxi(0, vida_actual - cantidad)
	vida_cambiada.emit(vida_actual)
	if vida_actual <= 0:
		destruir_run()
	else:
		guardar_run()


# --- Serialización ---

func _serializar_estado() -> Dictionary:
	var mazo_serializado: Array = []
	for carta in mazo_actual:
		mazo_serializado.append(carta.to_dict())
	return {
		"version": 1,
		"run_activa": run_activa,
		"vida_actual": vida_actual,
		"oro": oro,
		"arquetipo": arquetipo,
		"mazo": mazo_serializado,
	}


func _deserializar_estado(datos: Dictionary) -> void:
	run_activa = bool(datos.get("run_activa", false))
	vida_actual = int(datos.get("vida_actual", VIDA_BASE))
	oro = int(datos.get("oro", 0))
	arquetipo = String(datos.get("arquetipo", ""))
	mazo_actual.clear()
	for carta_dict in datos.get("mazo", []):
		mazo_actual.append(CartaData.from_dict(carta_dict))


## Traduce el arquetipo elegido al efecto que el generador debe favorecer.
func _sesgo_desde_arquetipo(arquetipo_elegido: String) -> String:
	match arquetipo_elegido:
		"Veneno":
			return "Veneno"
		"Agresivo", "Ataque":
			return "Danio"
		"Defensivo", "Defensa":
			return "Escudo"
		"Ladrón", "Robo":
			return "Robo"
		"Sanador", "Curacion":
			return "Curacion"
		_:
			return ""
