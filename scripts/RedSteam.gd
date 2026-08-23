class_name RedSteam
extends Node
## Capa de red P2P sobre Steam (GodotSteam). Multijugador directo entre dos
## jugadores, sin servidores dedicados: Lobby de Steam + paquetes P2P.
##
## Requiere el addon **GodotSteam** instalado (expone el singleton global
## `Steam`). Para que este script pueda vivir en el proyecto ANTES de instalar
## GodotSteam (fase de desarrollo local), el singleton se obtiene de forma
## dinámica con Engine.get_singleton("Steam"); así el proyecto compila igual y,
## cuando GodotSteam está presente, todas las llamadas funcionan como
## `Steam.metodo(...)`. Si prefieres el estilo directo, sustituye `_steam.` por
## `Steam.` una vez tengas el addon instalado.
##
## Flujo típico:
##   Anfitrión:  crear_lobby()  -> señal lobby_creado(lobby_id)
##   Invitado:   unirse_a_lobby(lobby_id_del_amigo)
##   Ambos:      al detectarse el rival -> señal rival_conectado(steam_id)
##               enviar_carta_jugada(i), enviar_efecto(...), enviar_fin_turno()

signal lobby_creado(lobby_id: int)
signal lobby_unido(lobby_id: int)
signal rival_conectado(steam_id: int)
signal carta_rival_jugada(id_carta_en_mano: int)
signal efecto_rival_recibido(tipo_efecto: String, valor: int)
signal turno_rival_finalizado
signal reloj_rival_recibido(tiempo_restante: float)
signal posible_trampa_detectada(motivo: String)

enum Mensaje { JUGAR_CARTA, EFECTO, FIN_TURNO, SYNC_RELOJ }

const CANAL_P2P := 0
const INTERVALO_SYNC_RELOJ := 5.0
# Margen (segundos) tolerado al verificar el reloj del rival, para absorber
# la latencia de red.
const TOLERANCIA_RELOJ := 2.0

# Valores de los enums de GodotSteam. Se definen aquí para que el script
# compile aunque el addon no esté instalado todavía; coinciden con la API.
const LOBBY_TYPE_PUBLIC := 2
const P2P_SEND_UNRELIABLE := 0
const P2P_SEND_RELIABLE := 2
const RESULTADO_OK := 1        # k_EResultOK
const CHAT_ENTRADA_OK := 1     # k_EChatRoomEnterResponseSuccess

var steam_id_propio: int = 0
var lobby_id: int = 0
var id_rival: int = 0
var en_partida: bool = false

## Referencia opcional al reloj local para poder enviar su tiempo restante.
var controlador_combate: ControladorCombate = null

# Referencia dinámica al singleton `Steam` (null si GodotSteam no está).
var _steam = null

# Estado interno del control de autoridad del reloj del rival.
var _ultimo_reloj_rival: float = -1.0
var _ultimo_reloj_ts: float = 0.0
var _acumulador_sync: float = 0.0


func _ready() -> void:
	_steam = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
	if _steam == null:
		push_warning("RedSteam: GodotSteam (singleton `Steam`) no está disponible. Red deshabilitada.")
		set_process(false)
		return
	_conectar_senales_steam()
	inicializar_steam()


func inicializar_steam() -> void:
	if _steam == null:
		return
	var resultado: Dictionary = _steam.steamInitEx()
	if int(resultado.get("status", 1)) != 0:
		push_error("RedSteam: fallo al inicializar Steam -> %s" % resultado.get("verbal", "desconocido"))
		return
	steam_id_propio = int(_steam.getSteamID())


# --- Lobby ---

func crear_lobby(max_jugadores: int = 2) -> void:
	if _steam == null:
		return
	_steam.createLobby(LOBBY_TYPE_PUBLIC, max_jugadores)


func unirse_a_lobby(id: int) -> void:
	if _steam == null:
		return
	_steam.joinLobby(id)


func salir_del_lobby() -> void:
	if lobby_id != 0 and _steam != null:
		_steam.leaveLobby(lobby_id)
	lobby_id = 0
	id_rival = 0
	en_partida = false


# --- Envío de jugadas ---

## Serializa y envía al rival la carta jugada (su índice en la mano).
func enviar_carta_jugada(id_carta_en_mano: int) -> void:
	_enviar({ "t": Mensaje.JUGAR_CARTA, "carta": id_carta_en_mano }, true)


## Envía un efecto concreto que el rival debe aplicar (daño, veneno, etc.).
func enviar_efecto(tipo_efecto: String, valor: int) -> void:
	_enviar({ "t": Mensaje.EFECTO, "efecto": tipo_efecto, "valor": valor }, true)


func enviar_fin_turno() -> void:
	_enviar({ "t": Mensaje.FIN_TURNO }, true)


## Envía mi tiempo de reloj restante para que el rival lo verifique.
func enviar_sincronizacion_reloj() -> void:
	if controlador_combate == null:
		return
	var mi_tiempo := controlador_combate.tiempo_de(_mi_numero_jugador())
	_enviar({ "t": Mensaje.SYNC_RELOJ, "tiempo": mi_tiempo }, false)


# --- Bucle de red ---

func _process(delta: float) -> void:
	if _steam == null:
		return

	# Sincronización periódica del reloj (anticheat básico) cada 5 s.
	if en_partida:
		_acumulador_sync += delta
		if _acumulador_sync >= INTERVALO_SYNC_RELOJ:
			_acumulador_sync = 0.0
			enviar_sincronizacion_reloj()

	_leer_paquetes_p2p()


func _leer_paquetes_p2p() -> void:
	var disponibles: int = _steam.getAvailableP2PPacketSize(CANAL_P2P)
	while disponibles > 0:
		var paquete: Dictionary = _steam.readP2PPacket(disponibles, CANAL_P2P)
		if not paquete.is_empty():
			# GodotSteam usa "remote_steam_id" (versiones recientes) o
			# "steam_id_remote" (antiguas).
			var remitente := int(paquete.get("remote_steam_id", paquete.get("steam_id_remote", 0)))
			var datos: Variant = bytes_to_var(paquete["data"])
			if typeof(datos) == TYPE_DICTIONARY:
				_procesar_paquete(remitente, datos)
		disponibles = _steam.getAvailableP2PPacketSize(CANAL_P2P)


func _procesar_paquete(_remitente: int, datos: Dictionary) -> void:
	match int(datos.get("t", -1)):
		Mensaje.JUGAR_CARTA:
			carta_rival_jugada.emit(int(datos.get("carta", -1)))
		Mensaje.EFECTO:
			efecto_rival_recibido.emit(String(datos.get("efecto", "")), int(datos.get("valor", 0)))
		Mensaje.FIN_TURNO:
			turno_rival_finalizado.emit()
		Mensaje.SYNC_RELOJ:
			_verificar_reloj_rival(float(datos.get("tiempo", 0.0)))


# --- Control de autoridad / anticheat del reloj ---

func _verificar_reloj_rival(tiempo_declarado: float) -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	reloj_rival_recibido.emit(tiempo_declarado)

	if _ultimo_reloj_rival >= 0.0:
		var transcurrido := ahora - _ultimo_reloj_ts
		# El reloj del rival nunca debería SUBIR, ni bajar más rápido que el
		# tiempo real transcurrido (dando margen por latencia).
		if tiempo_declarado > _ultimo_reloj_rival + TOLERANCIA_RELOJ:
			posible_trampa_detectada.emit("El reloj del rival aumentó de forma imposible.")
		elif (_ultimo_reloj_rival - tiempo_declarado) > transcurrido + TOLERANCIA_RELOJ:
			posible_trampa_detectada.emit("El reloj del rival bajó más rápido que el tiempo real.")

	_ultimo_reloj_rival = tiempo_declarado
	_ultimo_reloj_ts = ahora


# --- Señales de Steam ---

func _conectar_senales_steam() -> void:
	_steam.lobby_created.connect(_on_lobby_created)
	_steam.lobby_joined.connect(_on_lobby_joined)
	_steam.join_requested.connect(_on_join_requested)
	_steam.lobby_chat_update.connect(_on_lobby_chat_update)
	_steam.p2p_session_request.connect(_on_p2p_session_request)
	_steam.p2p_session_connect_fail.connect(_on_p2p_session_connect_fail)


func _on_lobby_created(resultado: int, nuevo_lobby_id: int) -> void:
	if resultado == RESULTADO_OK:
		lobby_id = nuevo_lobby_id
		lobby_creado.emit(lobby_id)
	else:
		push_error("RedSteam: no se pudo crear el lobby (código %d)." % resultado)


func _on_lobby_joined(nuevo_lobby_id: int, _permissions: int, _locked: bool, respuesta: int) -> void:
	if respuesta != CHAT_ENTRADA_OK:
		push_error("RedSteam: no se pudo unir al lobby (respuesta %d)." % respuesta)
		return
	lobby_id = nuevo_lobby_id
	_detectar_rival()
	lobby_unido.emit(lobby_id)


func _on_join_requested(id_lobby: int, _amigo_id: int) -> void:
	# El jugador aceptó una invitación desde el overlay de Steam.
	unirse_a_lobby(id_lobby)


func _on_lobby_chat_update(_id_lobby: int, id_cambiado: int, _hizo_cambio: int, estado: int) -> void:
	# estado 1 = alguien entró; otros valores = salió/desconectó/expulsado.
	if estado == 1:
		_detectar_rival()
	elif id_cambiado == id_rival:
		id_rival = 0
		en_partida = false


func _on_p2p_session_request(remote_id: int) -> void:
	# Solo aceptamos sesiones de quien ya está en nuestro lobby.
	if remote_id == id_rival or _es_miembro_del_lobby(remote_id):
		_steam.acceptP2PSessionWithUser(remote_id)


func _on_p2p_session_connect_fail(steam_id: int, _codigo: int) -> void:
	push_error("RedSteam: fallo de sesión P2P con %d." % steam_id)


# --- Helpers ---

func _detectar_rival() -> void:
	if lobby_id == 0 or _steam == null:
		return
	var num: int = _steam.getNumLobbyMembers(lobby_id)
	for i in num:
		var miembro: int = _steam.getLobbyMemberByIndex(lobby_id, i)
		if miembro != steam_id_propio:
			id_rival = miembro
			en_partida = true
			rival_conectado.emit(id_rival)
			return


func _es_miembro_del_lobby(steam_id: int) -> bool:
	if lobby_id == 0 or _steam == null:
		return false
	var num: int = _steam.getNumLobbyMembers(lobby_id)
	for i in num:
		if int(_steam.getLobbyMemberByIndex(lobby_id, i)) == steam_id:
			return true
	return false


func _enviar(paquete: Dictionary, fiable: bool) -> void:
	if _steam == null or id_rival == 0:
		return
	var datos := var_to_bytes(paquete)
	var tipo_envio := P2P_SEND_RELIABLE if fiable else P2P_SEND_UNRELIABLE
	_steam.sendP2PPacket(id_rival, datos, tipo_envio, CANAL_P2P)


func _mi_numero_jugador() -> int:
	# Convención: el dueño (creador) del lobby es el Jugador 1.
	if _steam == null:
		return 1
	return 1 if steam_id_propio == int(_steam.getLobbyOwner(lobby_id)) else 2
