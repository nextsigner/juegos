# juegos

Juegos para [Runik](https://github.com/nextsigner/runik), cada uno en dos versiones: **para personas
videntes** y **para personas no videntes**. Se abre `https://github.com/nextsigner/juegos` en Runik,
aparece el menú de juegos y cada juego se carga solo en la versión que corresponde.

## Siempre arranca en modo no vidente

Juegos se abre **siempre** en modo no vidente, sin importar lo que diga `apps.noVidente` de Runik. Esa variable no se
lee ni se cambia: el resto de Runik queda como estaba. Al abrir, un asistente hace dos preguntas:

1. **¿A qué juego querés jugar?** Truco, Jodete, La Escoba, La Mosca, Chinchón, Desconfío o Más opciones.
2. **¿Querés jugar contra la computadora?**
   - **Sí**: la partida empieza en el momento, sin red ni invitados.
   - **No, con otra persona**: se abre el juego con Unirme a la mesa e Invitar primero.
   - **Elegir otro juego**: vuelve a la primera pregunta. El gesto Atrás hace lo mismo.

Al salir de un juego se vuelve a la primera pregunta. En **Más opciones** está el resto del menú.

La versión para videntes sigue estando: **Más opciones → Modo para no videntes: Sí** la activa hasta cerrar Juegos. Si se
entra con el enlace de una mesa se saltea el asistente, y se respeta el modo que eligió quien invitó.

En el modo no vidente todo se maneja igual que en Truco Visión:

| Gesto | Qué hace |
|---|---|
| **Dos dedos a la izquierda / derecha** | Siguiente / anterior |
| **Doble toque** | Elige (abre el juego, tira la carta, hace lo que dice la pantalla) |
| **Un toque** (con TalkBack: apoyar el dedo) | Repite lo que hay en pantalla |
| **Dos dedos hacia arriba** | En los juegos: va a **la mesa**. Dice todo lo que hay y con dos dedos a los costados se recorre carta por carta |
| **Dos dedos hacia abajo** | En los juegos: vuelve a **tus cartas**, desde cualquier pantalla. Con dos dedos a los costados se recorren y con doble toque se tira |
| **Atrás** | Vuelve. Desde un juego vuelve al menú de juegos. En el menú, dos veces Atrás sale |
| **Salir** | Es la última opción del menú y de cada juego: desde la primera, un gesto con dos dedos a la derecha. En un juego pregunta si volver al menú de juegos o cerrar todo |

Con TalkBack prendido funciona igual (`accesibilidad.exploracionPropia` de Runik).

Al entrar a cualquier juego, la primera opción es siempre **Jugar contra la computadora**: es lo primero que se
escucha y con un doble toque empieza, sin red ni invitados.

Cuando te toca jugar, si estabas en la mesa vuelve solo a tus cartas. Los puntos y el turno están en la opción
**Cómo va la partida**, después de las cartas.

**Velocidad del doble toque**: hasta **1,2 segundos** entre los dos toques, la misma de Paula Fitness. La detecta
`comun/DobleToque.qml` en el menú y en todos los juegos (y `truco/Exploracion.qml` en el modo accesibilidad del
truco común), en vez del doble clic del sistema, que exige tocar muy rápido. Si entre un toque y otro cambia lo que
hay en pantalla, el segundo no activa: lo lee. Con TalkBack la velocidad la decide Android.

## Usuario de Runik

Al abrir, Juegos lee `instrucciones.json` de [Runik](https://github.com/nextsigner/runik/blob/main/INSTRUCCIONES.md) y aplica
lo que haya para el usuario de ese celular en `"juegos"`: `noVidente` (en qué modo arranca), `invitacion` (el enlace
de una mesa: pregunta si la acepta antes de entrar, en los dos modos) y `qml` (código que corre en `main.qml`). Si el usuario no está registrado, avisa por Pushover y le pide el nombre una vez que el menú está en pantalla.
Está en `comun/UsuarioRunik.qml`, que se edita en el repositorio de Runik y se copia acá.

## El menú de juegos

Además de los juegos tiene (para no videntes, en **Más opciones**):
- **Tu nombre**: el nombre del jugador, el mismo para todos los juegos. Se cambia **solo acá**:
  - Videntes: se ve grande en el menú y se cambia con **Cambiar mi nombre**: se abre una pantalla con el
    campo, "Se va a guardar: …" y el botón **GUARDAR**. Al guardar aparece "✓ Guardado. Ahora te llamás …".
  - No videntes: la opción **Tu nombre** abre Escribir tu nombre, Deletrear lo escrito, Borrar todo,
    **Guardar mi nombre** y Cancelar. Al guardar dice el nombre y lo deletrea.
  - Si no hay nombre guardado, al abrir un juego primero se pide el nombre.
  - Se guarda en `runik-juegos` y en la configuración de cada juego, y además `main.qml` se lo pasa a cada
    juego al abrirlo (propiedad `nombreJugador`). Antes se guardaba solo al salir del campo de texto, y en
    Android eso a veces no pasaba: por eso aparecía "Android". Ahora, si no hay nombre, se usa "Jugador".
- **Versión**: el número de versión (`VERSION` en `comun/Enlace.js`; hay que cambiarlo en cada subida a main). Los
  celulares que juegan juntos tienen que tener la misma. No videntes: lo dice la opción Actualizar Juegos.
- **Actualizar Juegos**: descarga la última versión de `https://github.com/nextsigner/juegos`
  (con `unik.downloadGitHubZip`) y la descomprime en la misma carpeta donde Runik tiene `juegos-main`.
  Los archivos QML ya cargados quedan en memoria, por eso hay que salir y volver a abrir Runik.
- **Crear ícono de Runik-Juegos**: pone en la pantalla de inicio de Android el ícono **runik-juegos** (con `logo.png`).
  Copia `logo.png` a la carpeta de datos de Runik, espera 3 segundos a que se grabe y llama a
  `unik.createRunikDesktopShortcut` con `git=https://github.com/nextsigner/juegos`: al tocarlo, Runik
  descarga lo último del repositorio y abre Juegos.
- **Modo para no videntes: Sí / No**: vale hasta cerrar Juegos.
- **Salir**: cierra Runik.

## Truco (`truco/`)

- `TrucoApp.qml`: el [Truco](https://github.com/nextsigner/truco) tal cual está para videntes
  (con su modo accesibilidad opcional y `Exploracion.qml`).
- `TrucoVisionApp.qml`: [Truco Visión](https://github.com/nextsigner/truco-vision), optimizado para no videntes.
- `Compu.js`: la computadora, para jugar solo en Truco Visión. Canta, contesta, miente alguna vez y no mira las
  cartas del rival. La partida contra ella no se guarda y no borra la que haya guardada contra una persona. La versión
  para videntes todavía no la tiene.
- `Truco.js`: las reglas, idénticas en los dos (y las mismas de los repos truco y truco-vision).

Si se retoma una partida guardada y el rival entra con otro celular o con la otra versión (vidente / no vidente),
recupera su lugar por el **nombre** (`retomarLugar`). El que entra con un enlace hecho para él toma siempre el lugar del
rival (`tomarLugar`), aunque el celular servidor tenga una versión anterior de Juegos. Si se crea el servidor para otro invitado, la partida empieza de cero.

Las dos versiones juegan en las mismas mesas y también contra quien use los repos `truco` o
`truco-vision` sueltos (mismos mensajes, sala `/truco-<mesa>`). La configuración (nombre, mesa,
servidor) es la misma que la de esos repos.

## Jodete (`jodete/`)

De 2 a 4 jugadores, contra la compu en el mismo celular o en red, con las mismas tres formas que el truco:
**Jugar contra la compu** (1 a 3 compus, sin red), **Invitar a alguien que está en casa**,
**Invitar a alguien que está fuera de casa** y **Unirme a la mesa** (con búsqueda automática del servidor en la Wi-Fi).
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

## Burako

Solo para **videntes**: no aparece en el menú para no videntes. Se entra desde el menú para videntes (**Más opciones**,
**Modo para no videntes**) o directo, con el enlace `https://github.com/nextsigner/juegos?param=git&juego=burako`.

De 2 a 4 jugadores. De a 4 se juega en parejas. Cada uno tiene su atril y los juegos de su equipo en el celular.

**Mesa de Burako**: la mesa para la tele. Con el celular conectado como escritorio (Smart Connect en modo PC), el que
creó la mesa toca **ABRIR LA MESA DE BURAKO EN LA TELE** y elige la pantalla. Es otra ventana de Runik
(`instancias.abrirEnPantalla`) que abre Juegos con `juego=burako|mesatv=1|servidor=…|mesa=…`, así que el celular sigue
libre para jugar. No se sienta ni habla: solo muestra. También sirve otro equipo, con **MOSTRAR LA MESA EN ESTE EQUIPO,
SIN JUGAR**.

- `Burako.js`: las reglas y la compu. Se prueban con `node pruebas/burako.js`.
- `BurakoApp.qml`: el celular de cada jugador. `MesaTv.qml`: la mesa de la tele.
- `Tablero.qml`, `JuegoFichas.qml`, `Ficha.qml` y `Cuentas.qml`: lo que comparten.

## Ruleta

Solo para **videntes**, igual que el Burako. Directo: `https://github.com/nextsigner/juegos?param=git&juego=ruleta`.

De 2 a 8 jugadores, con fichas y sin dinero. Todos empiezan con 1000, en fichas de 5 a 500. Se juega a 10 minutos, 30
minutos o 1 hora: gana el que tiene más al final, y el que se queda sin fichas queda afuera. Cada uno apuesta en el paño de
su celular y **la rueda la hace girar el que creó la mesa**. La **Mesa de Ruleta** muestra en la tele la rueda, las fichas
de todos, los últimos números y las posiciones.

- `Ruleta.js`: las reglas, el paño y las compus. Se prueban con `node pruebas/ruleta.js`.
- `RuletaApp.qml`: el celular de cada jugador. `MesaTv.qml`: la mesa de la tele.
- `Rueda.qml`, `Pano.qml` y `Posiciones.qml`: lo que comparten.
- `comun/Tele.qml`: abre la mesa de un juego en otra pantalla. Sirve para los próximos juegos con mesa en la tele.

## La Escoba, La Mosca, Chinchón y Desconfío

Los cuatro usan la misma base, en `comun/`:

- `Mesa.js`: el mazo, los jugadores, las compus, los avisos y las acciones comunes (empezar, otra mano, abandonar).
- `MotorMesa.qml`: la conexión (jsonwss, servidor en el celular o solo contra las compus), igual que el jodete.
  Sala de jsonwss: `/<juego>-<mesa>` (`/escoba-1`, `/mosca-1`, `/chinchon-1`, `/desconfio-1`).
- `MesaApp.qml` (videntes) y `MesaVisionApp.qml` (no videntes): las pantallas, que muestran lo que les da
  `vista()` de las reglas de cada juego.

Cada juego es una carpeta con sus reglas (`Escoba.js`, `Mosca.js`, `Chinchon.js`, `Desconfio.js`) y dos
archivos de una línea (`EscobaApp.qml` y `EscobaVisionApp.qml`). Cómo se juega cada uno está al principio de
su `.js` y en **Reglas**, dentro del juego.

- **La Escoba** (de 15): 2 a 4. Partida a 15, 21 o 30. Tocás una carta y, si se puede levantar de varias formas, elegís cuál.
- **La Mosca**: 2 a 4. Arrancan con 10, 15 o 20 puntos; gana el primero que llega a 0. Para cambiar cartas, se tocan para
  elegirlas y después **Juego y cambio las elegidas**.
- **Chinchón**: 2 a 4, sin comodines. La app arma tus juegos sola y te avisa con qué carta podés cortar.
  Queda afuera el que pasa 50 o 100.
- **Desconfío**: 2 a 5. Se eligen las cartas tocándolas y después **Tirar diciendo …**. Cada mano ganada suma 1.

En el modo no vidente, cuando hay que elegir varias cartas, se toca dos veces cada carta (dice "elegida")
y después la opción de tirarlas, que dice cuáles elegiste.

## El invitado

Al tocar **Invitar a alguien que está en casa**, primero se define a quién se invita: su **nombre** y si ve
el juego en modo **vidente** o **no vidente**. Quedan guardados los últimos que se usaron.
Para videntes es un cuadro (`comun/DialogoInvitado.qml`) y para no videntes la pantalla **¿A quién invitás?**.

Los dos datos van en el enlace de la mesa. El celular que entra con ese enlace juega con ese nombre y ve esa
versión, sin importar lo que tenga guardado. Vale solo para ese juego: al volver al menú, sigue con su nombre y su
modo. Si varios entran con el mismo enlace, todos quedan con el mismo nombre.

## Aviso por Pushover al crear un servidor

Cuando alguien toca **Invitar a alguien que está en casa**, en cualquier juego y en las dos versiones, y el
servidor ya está funcionando, se manda un aviso por [Pushover](https://pushover.net) al desarrollador:

```
Juan creó un servidor de Truco para Ana (no vidente). Mesa: 1
https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.50:8765&mesa=1&nombre=Ana&novidente=1
```

Está en `comun/PushOver.qml` (`sendMessage()` es la de zoolv4). Se manda una sola vez por servidor; sin
internet se reintenta hasta 3 veces, cada 15 segundos, y el juego sigue igual. No avisa al jugar contra la compu.
Con "Invitar a alguien que está en casa" la dirección es de la red local: sirve para quien esté en la misma Wi-Fi.
Con "Invitar a alguien que está fuera de casa" va la dirección de internet.

## El enlace: copiado, para compartir y publicado

Al crear el servidor o la mesa por internet, además del aviso por Pushover:

1. El enlace **queda copiado en el portapapeles** y aparece un cartel que lo dice, con el botón **Compartir en otra
   aplicación** (`comun/AvisoEnlace.qml`). En la versión para no videntes lo dice la voz, y *Compartir el enlace de la
   mesa* es una opción mientras se espera y también está en el menú.
2. Si la mesa es **por internet**, el enlace queda **publicado** en el jsonwss de juegos, por HTTP y por la misma
   dirección de ngrok: `https://….ngrok-free.dev/nota/juegos` (se puede mirar en un navegador).
3. El que abre Juegos mira esa dirección, y con el menú en pantalla la vuelve a mirar cada 15 segundos (hasta 10 minutos):
   si hay un enlace, **entra solo**
   a la mesa, con el nombre y el modo que se definieron. No hace falta mandarle nada.

El enlace publicado se borra cuando entra el invitado o cuando el que creó la mesa sale. Mientras espera se renueva
cada 3 minutos; si ese celular se apaga o queda sin internet, vence a los 15.

- **Buscar invitación**, en el menú, busca en el momento. Debajo se ve qué pasó: no hay invitación, ngrok o jsonwss
  apagados, o jsonwss con una versión vieja.
- Hay un solo enlace publicado a la vez: el último. Entra **cualquiera** que abra Juegos en ese momento.
- El celular que creó la mesa reconoce su código y no intenta entrar. Al salir de una mesa no se vuelve a entrar sola.
- Solo se aceptan enlaces al servidor de `SERVIDOR_INTERNET`. Los de la Wi-Fi no se publican: desde afuera no sirven.
- Se publica en jsonwss y no en el HTTP de wsrun porque wsrun ejecuta comandos en la PC y no tiene que verse desde internet.

## Audios entre los jugadores

En todos los juegos, en una mesa con otros celulares, está **Audio** (videntes, al lado de Menú) o **Enviar un audio** (no
videntes, después de las cartas). Graba hasta 30 segundos y a los demás de la mesa les suena solo, diciendo de quién es.

- **Videntes**: empieza a grabar al tocarlo. ENVIAR o CANCELAR.
- **No videntes**: dice "Hablá después de la vibración". Doble toque lo envía y el gesto Atrás lo cancela. Mientras se
  graba, los demás gestos no hacen nada, así no se tira una carta sin querer.
- A los 30 segundos se envía solo. Mientras se graba o suena un audio, lo que pasa en la partida se dice al terminar.

**Solo aparece si [wsrun](https://github.com/nextsigner/wsrun) 1.7 o más nuevo contesta** (se revisa al entrar a la mesa y
cada minuto). Se busca en la PC del jsonwss de la mesa, puerto 8766, y por internet en la dirección de ngrok
(`SERVIDOR_INTERNET`). Contra la computadora no aparece.

Los audios quedan guardados en la PC, en `juegos/audios` dentro de wsrun, y en cada celular, en
`Documents/runik/juegos/audios`. No se borran solos. Cada uno pesa hasta 0,7 MB.

Para grabar usa [runik-audio-record-plugin](https://github.com/nextsigner/runik-audio-record-plugin), que se descarga solo la
primera vez (hace falta una APK de Runik que cargue plugins). Está en `comun/AudioMesa.qml`. Por la mesa va solo el aviso:

```
{"app":"truco","t":"audio","uid":"…","nombre":"Juan","audio":"20261224-104400_truco_0a1b2c3d4e5f.mp3"}
```

## Pruebas (con node)

- `node pruebas/simular.js escoba/Escoba.js 50`: partidas enteras entre compus.
- `node pruebas/acciones.js escoba/Escoba.js`: juega con las opciones que muestra la pantalla y verifica que las reglas las acepten.
- `node pruebas/truco_compu.js 200`: la computadora del truco juega partidas enteras y se verifica que no espíe.
- `node pruebas/jodete_cuatro.js`: en el jodete el 4 no salta a nadie (después de un 4 le toca al siguiente;
  con 3 o 4 jugadores, si un 7 dio vuelta el sentido, "el siguiente" es el de la otra mano).
- `node pruebas/audios.js`: grabar, enviar, cancelar y escuchar los audios de la mesa, con un micrófono y un wsrun de mentira.
- `node pruebas/enlace.js`: el enlace de la mesa que se manda por Pushover y se lee del portapapeles o de la invitación publicada.

## Agregar un juego

Las pantallas para no videntes usan `DobleToque` de `comun/`, no `onDoubleClicked`.

Una carpeta con sus dos pantallas (un `Item` con `property real fs`, `property string nombreJugador`,
`function pedirSalir()` y `signal salirConfirmado()`) y una línea en la lista `juegos` de `main.qml`.
Si es un juego de cartas por turnos, alcanza con un `.js` de reglas como los de `comun/` (ver `comun/Mesa.js`). Las cartas españolas
están en `imgs/`, compartidas por todos los juegos.

## Abrir un juego desde un enlace

Con Runik, un enlace compartido con Runik (por ejemplo desde WhatsApp: mantener apretado el
mensaje → Compartir → Abrir en Runik) puede abrir un juego y entrar a una mesa:

```
https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.12:8765&mesa=1
```

- `juego`: truco, jodete, escoba, mosca, chinchon o desconfio. Se abre directo, en modo no vidente
  salvo que `novidente` sea `0`. Si todavía no hay nombre, primero lo pide.
- `servidor`: IP (puerto 8765 por defecto) o `ws://IP:puerto`. El juego entra solo a la mesa.
  Lo hacen todos los juegos, en las dos versiones. Pueden ir varias direcciones separadas por comas:
  se usa la que está en la misma red que el celular.
- `mesa`: nombre de la mesa; si no está, la que tenga guardada.
- `nombre` y `novidente` (`1` o `0`): el nombre y el modo con que juega el que entra. Si no están, los de su celular.

Runik se los pasa a la app en `unik.getProperty("parametros")`.

## Jugar por internet

**Invitar a alguien que está fuera de casa** crea la mesa en el jsonwss de juegos de la PC, publicado con ngrok. La
dirección está en `SERVIDOR_INTERNET` (`comun/Enlace.js`) y es el único lugar donde cambiarla. Pregunta por el
invitado, avisa por Pushover con el enlace y el invitado entra igual que en la Wi-Fi, pero desde cualquier lado.

El servidor lo comparten todos los que tienen Juegos, así que a la mesa se le agrega un código propio de cada
celular (`1` pasa a ser `1-x7k2p9`). Para entrar a mano hay que escribir la mesa completa; con el enlace va sola.

En la PC tienen que estar prendidos el jsonwss de juegos (puerto 8770), wsrun y `ngrok http 8766`. ngrok apunta a wsrun, que
atiende los audios y le pasa todo lo demás al 8770. Con `ngrok http 8770` se puede jugar, pero sin audios. El jsonwss de
juegos es una copia aparte del general, porque por ese pasa wsrun y no hay que publicarlo.

## Entrar a una mesa con el portapapeles

1. En un celular se crea el servidor. Llega el aviso por Pushover, se copia y se manda por WhatsApp.
2. En el otro celular se copia ese mensaje de WhatsApp (entero o solo el enlace) y se abre Juegos en Runik.
3. Juegos abre solo el juego, entra a la mesa y vacía el portapapeles.

Lo hace `tPortapapeles` en `main.qml`: cada 1,5 segundos, con Juegos en primer plano, lee `clipboard.getText()`,
y al entrar usa `clipboard.setText("")`. El enlace lo arma y lo lee `comun/Enlace.js`.

- Si en el portapapeles hay otra cosa, no se toca.
- El celular que creó el servidor reconoce su propia IP: no intenta unirse ni borra el dato.
- Durante una partida no se revisa. Para entrar a otra mesa hay que salir de la actual.
- Si falta el nombre del jugador, primero lo pide y después entra.
