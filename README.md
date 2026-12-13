# juegos

Juegos para [Runik](https://github.com/nextsigner/runik), cada uno en dos versiones: **para personas
videntes** y **para personas no videntes**. Se abre `https://github.com/nextsigner/juegos` en Runik,
aparece el menú de juegos y cada juego se carga solo en la versión que corresponde.

## La variable `apps.noVidente` de Runik

Runik pregunta al primer inicio si activar la accesibilidad para personas no videntes y lo guarda en
`apps.noVidente` (el `Settings` con `id: apps` del `Main.qml` de Runik). `main.qml` lee esa misma
variable (mismo archivo de configuración, misma categoría: sin categoría en la primera ventana,
`instanciaN` en las ventanas 2 y 3):

| `apps.noVidente` | Menú de juegos | Cada juego |
|---|---|---|
| `false` | Botones grandes, texto blanco en negrita sobre negro | Versión para videntes (`TrucoApp.qml`, `JodeteApp.qml`) |
| `true` | Una opción por vez a pantalla completa, con voz | Versión para no videntes (`TrucoVisionApp.qml`, `JodeteVisionApp.qml`) |

La variable se vuelve a leer cada vez que se abre un juego. En el menú está también
**Modo para no videntes: Sí / No**, que cambia esa misma variable de Runik (sirve para probar
las dos versiones en el mismo celular).

En el modo no vidente todo se maneja igual que en Truco Visión:

| Gesto | Qué hace |
|---|---|
| **Dos dedos a la izquierda / derecha** | Siguiente / anterior |
| **Doble toque** | Elige (abre el juego, tira la carta, hace lo que dice la pantalla) |
| **Un toque** (con TalkBack: apoyar el dedo) | Repite lo que hay en pantalla |
| **Dos dedos hacia arriba** | En los juegos: las cartas jugadas en la mesa |
| **Dos dedos hacia abajo** | En los juegos: cómo va la partida (puntos, tus cartas, turno) |
| **Atrás** | Vuelve. Desde un juego vuelve al menú de juegos. En el menú, dos veces Atrás sale |

Con TalkBack prendido funciona igual (`accesibilidad.exploracionPropia` de Runik).

## El menú de juegos

Además de los juegos tiene:
- **Tu nombre**: el nombre del jugador, el mismo para el truco (las dos versiones) y el jodete.
  Cada juego también lo deja cambiar en su inicio.
- **Actualizar Juegos**: descarga la última versión de `https://github.com/nextsigner/juegos`
  (con `unik.downloadGitHubZip`) y la descomprime en la misma carpeta donde Runik tiene `juegos-main`.
  Los archivos QML ya cargados quedan en memoria, por eso hay que salir y volver a abrir Runik.
- **Crear ícono**: pone en la pantalla de inicio de Android el ícono **runik-juegos** (con `logo.png`).
  Copia `logo.png` a la carpeta de datos de Runik, espera 3 segundos a que se grabe y llama a
  `unik.createRunikDesktopShortcut` con `git=https://github.com/nextsigner/juegos`: al tocarlo, Runik
  descarga lo último del repositorio y abre Juegos.
- **Modo para no videntes: Sí / No**.
- **Salir**: cierra Runik.

## Truco (`truco/`)

- `TrucoApp.qml`: el [Truco](https://github.com/nextsigner/truco) tal cual está para videntes
  (con su modo accesibilidad opcional y `Exploracion.qml`).
- `TrucoVisionApp.qml`: [Truco Visión](https://github.com/nextsigner/truco-vision), optimizado para no videntes.
- `Truco.js`: las reglas, idénticas en los dos (y en los repos truco y truco-vision).

Las dos versiones juegan en las mismas mesas y también contra quien use los repos `truco` o
`truco-vision` sueltos (mismos mensajes, sala `/truco-<mesa>`). La configuración (nombre, mesa,
servidor) es la misma que la de esos repos.

## Jodete (`jodete/`)

De 2 a 4 jugadores, contra la compu en el mismo celular o en red, con las mismas tres formas que el truco:
**Jugar contra la compu** (1 a 3 compus, sin red), **Crear servidor y mesa en este celular**,
**Crear mesa en jsonwss** y **Unirme a la mesa** (con búsqueda automática del servidor en la Wi-Fi).
El que crea la mesa puede sumar o sacar compus y toca **Empezar la partida** cuando están todos.
Una persona vidente y una no vidente juegan en la misma mesa, cada una con su versión.

### Reglas

- Mazo español de 40 cartas. Se reparten 7 (5 si son 4 jugadores) y se da vuelta una para el pozo
  (esa primera carta no tiene efecto).
- Se tira una carta del mismo **número** o del mismo **palo** que la de arriba del pozo.
- **10, comodín**: va sobre cualquier carta y el que lo tira elige el palo.
- **12**: el siguiente levanta 2 y pierde el turno, salvo que tire otro 12 (se suman: 4, 6…).
- **11**: salta al siguiente.
- **7**: cambia el sentido de la ronda. **Jugando de a 2**, el 7 salta y **obliga a tapar**: el que lo
  tiró tiene que tirar otra carta encima (si no tiene, levanta de a una hasta poder). Por eso, de a 2,
  **no se puede cortar con un 7**. Es la única carta que obliga a tapar.
- **1**: no hace nada, pero **vale 21** en el conteo.
- Si no tenés (o no querés), levantás una. Si esa va, la podés tirar; si no, pasás.
- Con 2 cartas, antes de tirar la anteúltima hay que tocar **¡Última!**. Si te olvidás, levantás 2.
- **Cortar**: el que se queda sin cartas gana la mano. Los demás se anotan los tantos que les quedaron
  en la mano (el 1 vale 21, las demás su número). **Si cortó con el comodín, valen doble.**
- La partida es a 50, 100 o 150 puntos (se elige al crear la mesa): cuando alguien llega,
  termina y **gana el que tiene menos puntos**.

Las reglas están todas juntas en `jodete/Jodete.js` (`aplicarSinAviso` y `cortar`) para cambiarlas fácil.

### Archivos

- `Jodete.js`: las reglas y la compu (sin QML, se puede probar con node).
- `JodeteMotor.qml`: la partida, la conexión (jsonwss o servidor en el celular, sala `/jodete-<mesa>`),
  la búsqueda del servidor y la voz. Lo usan las dos pantallas.
- `JodeteApp.qml`: pantalla para videntes (rivales arriba, pozo al medio, tus cartas abajo; las que van con borde amarillo).
- `JodeteVisionApp.qml`: pantalla para no videntes (una carta u opción por vez; cuando te toca, primero las que van).

```
invitado  -> {"app":"jodete","t":"unirse","uid":"…","nombre":"Juan"}
invitado  -> {"app":"jodete","t":"accion","uid":"…","accion":{"accion":"jugar","carta":"10e","palo":"o"}}
anfitrión -> {"app":"jodete","t":"estado","host":"…","estado":{ … }}
```

Acciones: `jugar` (con `carta`, y `palo` si es el comodín), `levantar`, `pasar`, `ultima`, `empezar`,
`siguiente` y `abandonar`.

## Agregar un juego

Una carpeta con sus dos pantallas (un `Item` con `property real fs`, `function pedirSalir()` y
`signal salirConfirmado()`) y una línea en la lista `juegos` de `main.qml`. Las cartas españolas
están en `imgs/`, compartidas por todos los juegos.
