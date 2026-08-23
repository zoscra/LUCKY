class_name CartaData
extends Resource
## Recurso base que representa una carta del juego.
##
## Es totalmente serializable (to_dict / from_dict) usando solo tipos
## primitivos, para poder guardar el mazo en disco cifrado sin exponer
## objetos (importante para el guardado anti-trampas de la Run Única).

# Valores válidos (referencia; el generador puede producir cualquiera de ellos).
const TIPOS := ["Ataque", "Defensa", "Habilidad", "Maldición"]
const RAREZAS := ["Común", "Rota", "Inútil"]

@export var nombre: String = "Carta sin nombre"
@export_range(0, 6) var coste_mana: int = 0
@export var tipo: String = "Ataque"
@export var rareza: String = "Común"
## Array de diccionarios. Cada efecto tiene la forma:
##   { "tipo_efecto": String, "valor": int }
@export var efectos: Array[Dictionary] = []


## Crea el diccionario de un efecto con el formato canónico.
static func crear_efecto(tipo_efecto: String, valor: int) -> Dictionary:
	return { "tipo_efecto": tipo_efecto, "valor": valor }


## Añade un efecto a la carta.
func agregar_efecto(tipo_efecto: String, valor: int) -> void:
	efectos.append(crear_efecto(tipo_efecto, valor))


## Devuelve una descripción legible de todos los efectos.
func describir_efectos() -> String:
	if efectos.is_empty():
		return "Sin efectos"
	var lineas: PackedStringArray = []
	for efecto in efectos:
		var t := String(efecto.get("tipo_efecto", "?"))
		var v := int(efecto.get("valor", 0))
		lineas.append("%s %d" % [t, v])
	return "\n".join(lineas)


## Serializa la carta a un Diccionario de tipos primitivos (sin objetos),
## seguro para escribir en el archivo de guardado.
func to_dict() -> Dictionary:
	return {
		"nombre": nombre,
		"coste_mana": coste_mana,
		"tipo": tipo,
		"rareza": rareza,
		"efectos": efectos.duplicate(true),
	}


## Reconstruye una CartaData a partir de un Diccionario (ver to_dict).
static func from_dict(datos: Dictionary) -> CartaData:
	var carta := CartaData.new()
	carta.nombre = String(datos.get("nombre", "Carta sin nombre"))
	carta.coste_mana = int(datos.get("coste_mana", 0))
	carta.tipo = String(datos.get("tipo", "Ataque"))
	carta.rareza = String(datos.get("rareza", "Común"))
	var efectos_cargados: Array[Dictionary] = []
	for efecto in datos.get("efectos", []):
		efectos_cargados.append({
			"tipo_efecto": String(efecto.get("tipo_efecto", "?")),
			"valor": int(efecto.get("valor", 0)),
		})
	carta.efectos = efectos_cargados
	return carta


func _to_string() -> String:
	var desc := describir_efectos().replace("\n", ", ")
	return "[%s] %s | Coste %d | %s | %s" % [rareza, nombre, coste_mana, tipo, desc]
