# LUCKY — Cartas del Caos

Sistema base para un roguelike de cartas estilo *Slay the Spire* / *Magic*,
escrito en **GDScript para Godot 4**. Incluye el generador de cartas
aleatorias, la persistencia de la "Run Única" con muerte permanente, el reloj
de ajedrez con máquina de estados de turno, la capa de red P2P por Steam y el
componente visual de las cartas.

> Los scripts corresponden a los 5 prompts del plan de desarrollo. Cada uno es
> independiente y está comentado en español.

## Estructura del proyecto

```
LUCKY/
├── project.godot            # Configuración + Autoload de GestionRun
├── icon.svg
├── scenes/
│   ├── Demo.tscn            # Demo local integrada (escena principal)
│   └── PruebaGenerador.tscn # Prueba de consola del generador
└── scripts/
    ├── CartaData.gd         # (Prompt 1) Recurso de datos de la carta
    ├── GeneradorCaos.gd     # (Prompt 1) Generador aleatorio "del caos"
    ├── GestionRun.gd        # (Prompt 2) Singleton de la Run Única + guardado cifrado
    ├── ControladorCombate.gd# (Prompt 3) Reloj de ajedrez + fases de turno
    ├── RedSteam.gd          # (Prompt 4) Red P2P con GodotSteam
    ├── CartaVisual.gd       # (Prompt 5) Componente de UI de la carta
    ├── PruebaGenerador.gd   # Test de consola
    └── Demo.gd              # Pegamento de la demo local
```

## Cómo probarlo (flujo recomendado)

1. Abre la carpeta como proyecto en **Godot 4** (4.3 o superior).
2. **Prompt 1 — verificar el generador:** abre `scenes/PruebaGenerador.tscn`
   y ejecútala (F6). En la consola verás 20 cartas generadas y un resumen de
   cuántas salieron *Común / Rota / Inútil*, más un mazo sesgado a "Veneno".
3. **Prompts 1 + 3 + 5 — demo jugable:** ejecuta el proyecto (F5). Se abre
   `Demo.tscn`, que genera una run, muestra la mano con las cartas y corre el
   reloj de ajedrez. Arrastra una carta hacia arriba (en fase PRINCIPAL) para
   jugarla; usa **Avanzar fase** para pasar por ROBO → PRINCIPAL → FIN.

## Los scripts, uno a uno

### `CartaData.gd` — datos de la carta (Resource)
- Campos: `nombre`, `coste_mana` (0–6), `tipo` (`Ataque`/`Defensa`/`Habilidad`/`Maldición`),
  `rareza` (`Común`/`Rota`/`Inútil`) y `efectos` (Array de diccionarios
  `{ "tipo_efecto": String, "valor": int }`).
- `to_dict()` / `from_dict()` la hacen serializable con tipos primitivos, sin
  objetos, para el guardado seguro.

### `GeneradorCaos.gd` — el generador del caos (RefCounted)
- `generar_carta_aleatoria(sesgo := "") -> CartaData`.
- Coste base aleatorio 0–6; de 1 a 3 efectos al azar entre `Danio`, `Escudo`,
  `Robo`, `Veneno`, `Curacion`, `Autodanio`.
- **Factor de suerte:** 10 % **Rota** (coste → 0 y efectos positivos ×3) y
  10 % **Inútil** (coste 5–6 y `Autodanio` masivo añadido).
- El nombre se compone de prefijos + sufijos según la rareza.
- `sesgo` aumenta la probabilidad de un efecto (lo usan los arquetipos).

### `GestionRun.gd` — la Run Única (Autoload)
Ya está declarado como Autoload en `project.godot` con el nombre `GestionRun`.
- `iniciar_nueva_run(arquetipo)`: mazo inicial de 10 cartas sesgadas
  (p. ej. `"Veneno"` favorece cartas de veneno).
- `guardar_run()` / `cargar_run()`: guardado local **cifrado** con
  `FileAccess.open_encrypted_with_pass` (dificulta trampas en el mazo).
- `destruir_run()`: borra el archivo por completo (muerte permanente).
- `recibir_danio(cantidad)`: si la vida llega a 0, dispara `destruir_run()`.

### `ControladorCombate.gd` — reloj de ajedrez + turnos (Node)
- Fases `ROBO → PRINCIPAL → FIN` con `avanzar_fase()`.
- Reloj de ajedrez: 300 s por jugador para **toda** la partida; en
  `_process(delta)` solo se descuenta al jugador activo (tiempo real, con
  `delta` para precisión).
- Al llegar a 0 emite `partida_terminada_por_tiempo(ganador)`.
- ROBO sube +1 el maná máximo, restaura el maná y pide robar carta; FIN pasa
  el turno e invierte los relojes al instante.

### `RedSteam.gd` — multijugador P2P por Steam (Node)
> Requiere el addon **GodotSteam** instalado (singleton global `Steam`). No
> está en la escena de demo; instáncialo o hazlo Autoload cuando tengas Steam.
- `crear_lobby()` / `unirse_a_lobby(id)` para emparejar a dos amigos.
- `enviar_carta_jugada(index)`, `enviar_efecto(tipo, valor)`, `enviar_fin_turno()`
  serializan la acción y la mandan por P2P.
- Envía su reloj cada 5 s y verifica el del rival (anticheat básico) emitiendo
  `posible_trampa_detectada(motivo)` ante saltos imposibles.
- Los paquetes entrantes se procesan en `_process` y se reemiten como señales
  (`carta_rival_jugada`, `efecto_rival_recibido`, ...) para que la lógica del
  juego aplique el daño o los efectos.

### `CartaVisual.gd` — carta en pantalla (PanelContainer)
- Se autoconstruye; llama a `configurar(carta, index)` para volcar una
  `CartaData`.
- Muestra coste, nombre y una lista de efectos con color (RichTextLabel).
- Estilo por rareza: **Rota** con borde dorado/neón, **Inútil** gris y
  semitransparente.
- Arrastrar la carta hacia arriba en fase principal emite `carta_lanzada(index)`.

## Notas sobre GodotSteam (Prompt 4)

Para activar la red necesitas:
1. Descargar **GodotSteam** (versión GDExtension para tu Godot 4) y copiar el
   addon en la carpeta del proyecto.
2. Añadir un `steam_appid.txt` con `480` (AppID de pruebas de Steam) junto al
   ejecutable durante el desarrollo, con el cliente de Steam abierto.
3. Instanciar `RedSteam` (o registrarlo como Autoload) y conectar sus señales.

Sin GodotSteam, `RedSteam.gd` se desactiva solo (`_ready` detecta que falta el
singleton `Steam` y no hace nada); el resto del proyecto funciona igual.
