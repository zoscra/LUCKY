class_name ControladorCombate
extends Node
## Controlador de combate por turnos con:
##  - Máquina de estados de fases: ROBO -> PRINCIPAL -> FIN.
##  - Reloj de Ajedrez en tiempo real: cada jugador tiene 300 s (5 min) para
##    TODA la partida; solo corre el reloj del jugador activo.
##
## Conecta las señales para actualizar tu UI y llama a iniciar_combate() para
## empezar. avanzar_fase() hace avanzar la máquina de estados.

enum Fase { ROBO, PRINCIPAL, FIN }

## Se emite cuando el reloj de cualquier jugador llega a 0. [param ganador]
## es el número (1 o 2) del jugador que NO se quedó sin tiempo.
signal partida_terminada_por_tiempo(ganador: int)
signal fase_cambiada(fase: Fase, jugador: int)
signal turno_cambiado(jugador: int)
signal reloj_actualizado(tiempo_j1: float, tiempo_j2: float)
signal mana_cambiado(jugador: int, actual: int, maximo: int)
signal robar_carta(jugador: int, cantidad: int)

const TIEMPO_INICIAL := 300.0  # 5 minutos por jugador para toda la partida.
const MANA_MAXIMO_TOPE := 10

var combate_activo: bool = false
var jugador_activo: int = 1  # 1 o 2.
var fase_actual: Fase = Fase.ROBO

var tiempo_jugador1: float = TIEMPO_INICIAL
var tiempo_jugador2: float = TIEMPO_INICIAL

# Maná por jugador, indexado por el número de jugador (1 y 2).
var mana_actual := {1: 0, 2: 0}
var mana_maximo := {1: 0, 2: 0}


## Reinicia y comienza un combate desde cero (turno del Jugador 1, fase ROBO).
func iniciar_combate() -> void:
	combate_activo = true
	jugador_activo = 1
	tiempo_jugador1 = TIEMPO_INICIAL
	tiempo_jugador2 = TIEMPO_INICIAL
	mana_actual = {1: 0, 2: 0}
	mana_maximo = {1: 0, 2: 0}
	fase_actual = Fase.ROBO
	_entrar_en_robo()
	reloj_actualizado.emit(tiempo_jugador1, tiempo_jugador2)


func _process(delta: float) -> void:
	if not combate_activo:
		return

	# El Reloj de Ajedrez SOLO descuenta tiempo al jugador cuyo turno está
	# activo. Se resta en tiempo real usando delta para máxima precisión.
	if jugador_activo == 1:
		tiempo_jugador1 = maxf(0.0, tiempo_jugador1 - delta)
		if tiempo_jugador1 <= 0.0:
			_terminar_por_tiempo(2)
			return
	else:
		tiempo_jugador2 = maxf(0.0, tiempo_jugador2 - delta)
		if tiempo_jugador2 <= 0.0:
			_terminar_por_tiempo(1)
			return

	reloj_actualizado.emit(tiempo_jugador1, tiempo_jugador2)


## Avanza a la siguiente fase. Al salir de FIN, pasa el turno al rival e
## invierte de inmediato los relojes de ajedrez (cambia el jugador activo).
func avanzar_fase() -> void:
	if not combate_activo:
		return

	match fase_actual:
		Fase.ROBO:
			fase_actual = Fase.PRINCIPAL
			fase_cambiada.emit(fase_actual, jugador_activo)
		Fase.PRINCIPAL:
			fase_actual = Fase.FIN
			fase_cambiada.emit(fase_actual, jugador_activo)
		Fase.FIN:
			_cambiar_turno()  # Invierte el reloj (cambia el jugador activo).
			fase_actual = Fase.ROBO
			_entrar_en_robo()


## Intenta gastar maná del jugador activo. Devuelve true si pudo pagarse.
func gastar_mana(cantidad: int) -> bool:
	if int(mana_actual[jugador_activo]) < cantidad:
		return false
	mana_actual[jugador_activo] = int(mana_actual[jugador_activo]) - cantidad
	mana_cambiado.emit(jugador_activo, mana_actual[jugador_activo], mana_maximo[jugador_activo])
	return true


func tiempo_de(jugador: int) -> float:
	return tiempo_jugador1 if jugador == 1 else tiempo_jugador2


# --- Internos ---

func _entrar_en_robo() -> void:
	# ROBO: +1 al maná máximo, restaura el maná actual y roba una carta.
	mana_maximo[jugador_activo] = mini(int(mana_maximo[jugador_activo]) + 1, MANA_MAXIMO_TOPE)
	mana_actual[jugador_activo] = mana_maximo[jugador_activo]
	fase_cambiada.emit(fase_actual, jugador_activo)
	mana_cambiado.emit(jugador_activo, mana_actual[jugador_activo], mana_maximo[jugador_activo])
	robar_carta.emit(jugador_activo, 1)


func _cambiar_turno() -> void:
	jugador_activo = 2 if jugador_activo == 1 else 1
	turno_cambiado.emit(jugador_activo)


func _terminar_por_tiempo(ganador: int) -> void:
	combate_activo = false
	reloj_actualizado.emit(tiempo_jugador1, tiempo_jugador2)
	partida_terminada_por_tiempo.emit(ganador)
