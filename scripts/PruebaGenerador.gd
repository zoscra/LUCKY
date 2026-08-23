extends Node
## Prueba de consola del Generador del Caos (Prompt 1).
##
## Genera un lote de cartas e imprime cada una junto con un resumen de cuántas
## salieron Comunes / Rotas / Inútiles. Ejecuta esta escena y mira la consola
## de Godot para verificar el algoritmo del caos.

const CANTIDAD := 20


func _ready() -> void:
	randomize()
	var generador := GeneradorCaos.new()
	var conteo := {"Común": 0, "Rota": 0, "Inútil": 0}

	print("=== GENERADOR DEL CAOS: %d cartas ===" % CANTIDAD)
	for i in CANTIDAD:
		var carta := generador.generar_carta_aleatoria()
		conteo[carta.rareza] = int(conteo.get(carta.rareza, 0)) + 1
		print("%02d. %s" % [i + 1, carta])

	print("-----------------------------------")
	print("Resumen -> Común: %d | Rota: %d | Inútil: %d" % [
		conteo["Común"], conteo["Rota"], conteo["Inútil"],
	])

	# Pequeña demostración de sesgo por arquetipo (Prompt 2).
	print("\n=== Mazo sesgado a 'Veneno' (5 cartas) ===")
	for i in 5:
		print("   %s" % generador.generar_carta_aleatoria("Veneno"))
