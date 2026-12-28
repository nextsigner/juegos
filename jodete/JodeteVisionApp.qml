import QtQuick
import QtQuick.Controls
import "Jodete.js" as J
import "../comun"
import "../comun/Enlace.js" as Enlace

// JODETE para personas no videntes.
// Mismos gestos que Truco Visión: una sola cosa por vez, a pantalla completa.
//   - Dos dedos a la izquierda / derecha: siguiente / anterior.
//   - Doble toque: tira la carta o hace lo que dice la pantalla.
//   - Un toque (con TalkBack: apoyar el dedo): repite lo que hay en pantalla.
//   - Dos dedos hacia arriba: la mesa, para recorrer las cartas tiradas. Hacia abajo: vuelve a tus cartas.
//   - Atrás: vuelve, o pregunta si querés salir.
// Juega en las mismas mesas que el Jodete para videntes (JodeteApp.qml).

Item {
    id: r
    anchors.fill: parent

    property real fs: 16
    // El nombre que se eligió en el menú de Juegos (main.qml lo pasa al abrir): manda sobre el guardado acá
    property string nombreJugador: ""
    function aplicarNombreJugador() { try { if (nombreJugador.trim() !== "") mo.cfg.nombre = nombreJugador.trim().slice(0, 20) } catch (e) {} }
    onNombreJugadorChanged: aplicarNombreJugador()
    property real escala: 1.6
    readonly property real f: fs * escala
    readonly property real m: f * 0.4

    JodeteMotor { id: mo; audios: audiosMesa; pausaCpu: 3500; onErrorRecibido: (t) => r.hablar(t) }
    readonly property var cfg: mo.cfg
    readonly property bool enMesa: mo.rol !== "" || pantalla === "invitado" || pantalla === "editar"     // main.qml no revisa el portapapeles durante una partida
    function entrarDesdeEnlace(servidor, mesa) { mo.entrarDesdeEnlace(servidor, mesa) }
    readonly property var estado: mo.estado
    readonly property int yo: mo.yo
    readonly property bool miTurno: estado !== null && estado.fase === "jugando" && estado.turno === yo

    // Lo que se contestó en el asistente (main.qml): "solo" = contra la computadora, empieza ya;
    // "persona" = primero unirse e invitar; "" = sin asistente (enlaces)
    property string modoInicio: ""
    property string pantalla: "inicio"   // inicio | juego | menu | palo | salir | abandonar | editar
    property string volverA: "inicio"
    property var items: []
    property int indice: 0
    readonly property var actual: items.length > 0 && indice >= 0 && indice < items.length ? items[indice] : null
    property string ultimoDicho: ""
    property int ultimoAviso: -1
    property int manoDicha: -1
    property bool teTocaba: false
    property string cartaDoce: ""        // el comodín (10) que se va a tirar (falta elegir palo)
    // La partida está en curso y este celular no tiene lugar en la mesa
    readonly property bool mirando: estado !== null && yo < 0 && estado.fase !== "esperando" && estado.fase !== "abandonada"
    readonly property string textoMirando: "No estás sentado en esta mesa: ya está completa o la partida ya había empezado. "
        + (mo.versionServidor !== Enlace.VERSION
           ? "El celular que creó el servidor tiene otra versión de Juegos. En los dos celulares hay que tocar Actualizar Juegos, salir de Runik y volver a abrirlo"
           : "Pedile al que creó el servidor que lo cree de nuevo")
    property string faseDicha: ""
    property string editando: ""

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#3ccf7a"
    readonly property color cRojo: "#ff6b6b"
    readonly property color cCeleste: "#6fc8ff"

    function hablar(t) { if (!t) return; ultimoDicho = t; mo.hablar(t) }

    // ---------- Textos ----------
    function lista(L, y) {
        if (L.length <= 1) return L.join("")
        return L.slice(0, -1).join(", ") + (y || " y ") + L[L.length - 1]
    }
    function ordenadas(c) {
        let orden = { e: 0, b: 1, o: 2, c: 3 }
        return c.slice().sort((a, b) => orden[J.palo(a)] - orden[J.palo(b)] || J.numero(a) - J.numero(b))
    }
    function textoPozo() {
        if (!estado || !estado.pozo.length) return ""
        let a = J.arriba(estado)
        let t = "Arriba del pozo: " + J.nombreCarta(a)
        if (estado.palo !== J.palo(a)) t += ". Pidieron " + J.NOMBRE_PALO_PL[estado.palo]
        if (estado.acumulado > 0) t += ". Hay que levantar " + estado.acumulado + " o tirar un 12"
        return t
    }
    function textoMisCartas() {
        if (!estado || yo < 0 || !estado.manos[yo]) return ""
        let c = ordenadas(estado.manos[yo])
        if (!c.length) return "No te quedan cartas"
        return (c.length === 1 ? "Te queda el " : "Tenés " + c.length + " cartas: ") + lista(c.map(J.nombreCarta))
    }
    function textoJugadores() {
        if (!estado) return ""
        let L = []
        for (let i = 0; i < estado.jugadores.length; i++) {
            if (i === yo) continue
            let t = J.nombre(estado, i)
            if (estado.fase === "jugando" || estado.fase === "finMano") {
                let n = estado.manos[i].length
                t += n === 1 ? " tiene 1 carta" : " tiene " + n + " cartas"
            }
            L.push(t)
        }
        return L.join(". ")
    }
    function textoTurno() {
        if (!estado) return mo.conectado ? "Buscando la mesa " + mo.nombreMesa() : "Conectando"
        return J.textoTurno(estado, yo)
    }
    function textoGanadas() {
        if (!estado || !estado.puntos) return ""
        return J.textoPuntos(estado, yo)
    }
    // Las cartas jugadas en la mesa (la de arriba primero)
    function textoMesa() {
        if (!estado) return textoTurno()
        if (estado.fase === "esperando") return textoEspera()
        if (!estado.pozo.length) return "Todavía no hay cartas en la mesa"
        let t = textoPozo()
        let T = (estado.tiradas || []).slice().reverse()
        if (!T.length) t += ". Es la carta que se dio vuelta al repartir. Todavía nadie tiró"
        else {
            let L = T.slice(0, 6).map(x => (x.j === yo ? "vos" : J.nombre(estado, x.j)) + " el " + J.nombreCarta(x.c)
                                         + (J.numero(x.c) === J.COMODIN ? ", comodín pidiendo " + J.NOMBRE_PALO_PL[x.palo] : ""))
            t += ". Lo último que se tiró: " + L.join(". Antes, ")
        }
        return t
    }
    function resumenEstado() {
        if (!estado) return textoTurno()
        if (estado.fase === "esperando") return textoEspera()
        if (estado.fase !== "jugando") return estado.resumen + ". " + textoGanadas()
        let t = textoTurno() + ". " + textoPozo() + ". " + textoMisCartas() + ". " + textoJugadores()
        if (estado.jugadores.length > 2) t += ". La ronda va " + (estado.sentido > 0 ? "para adelante" : "para atrás")
        return t + ". " + textoGanadas()
    }
    function textoEspera() {
        if (!mo.conectado) return mo.conectando ? "Conectando" : "Sin conexión. Reintentando"
        if (!estado) return "Buscando la mesa " + cfg.mesa
        let nombres = estado.jugadores.map((j, i) => i === yo ? "vos" : j.nombre)
        let t = "Mesa " + cfg.mesa + ". En la mesa: " + lista(nombres)
        if (mo.servidorPropio) t += ". Los demás ponen de servidor " + mo.ipsHabladas()
        if (mo.rol !== "anfitrion") t += ". Esperando que el que creó la mesa empiece"
        return t
    }
    function textoReglas() {
        return "Se tira una carta del mismo número o del mismo palo que la de arriba del pozo. "
             + "El 10 es el comodín: va sobre cualquier carta y elegís el palo. "
             + "El 12 le da 2 cartas al siguiente, salvo que tire otro 12, y se van sumando. "
             + "El 11 salta al siguiente. El 7 cambia el sentido; jugando de a dos, el 7 salta y obliga a taparlo con otra carta, "
             + "y no se puede cortar con un 7. El 1 no hace nada pero vale 21 en el conteo. "
             + "Si no tenés para tirar, levantás una. Si esa va, la podés tirar; si no, pasás. "
             + "Con dos cartas, antes de tirar decí Última; si te olvidás, levantás 2. "
             + "El que se queda sin cartas corta, y los demás se anotan los tantos que les quedaron en la mano. "
             + "Si cortó con el comodín, valen doble. Cuando alguien llega al límite, gana el que tiene menos puntos."
    }
    function textoAyuda() {
        return "Jodete. En la pantalla hay una sola cosa por vez: una carta o una opción. "
             + "Deslizá con dos dedos a la izquierda o a la derecha para pasar a la siguiente o a la anterior. "
             + "Tocá dos veces para tirar la carta o hacer lo que dice la pantalla. Un toque repite. "
             + "Con dos dedos hacia arriba vas a la mesa, para recorrer las cartas que ya se tiraron. Con dos dedos hacia abajo volvés a tus cartas. "
             + "Cuando te toca, el celular vibra y primero aparecen las cartas que van. "
             + "Para salir, la última opción de la lista es Salir: desde la primera, deslizá una vez a la derecha con dos dedos."
    }

    // ---------- Listas ----------
    function op(clave, texto, voz, ir, tipo) {
        return { clave: clave, tipo: tipo || "opcion", texto: texto, voz: voz || texto, ir: ir || null, carta: "" }
    }
    function itemsInicio() {
        let nC = Math.max(1, Math.min(3, cfg.compus))
        return [
            op("solo", "Jugar contra " + (nC === 1 ? "la computadora" : nC + " computadoras"),
               "Jugar contra " + (nC === 1 ? "la computadora" : nC + " computadoras") + ", en este celular. Tocá dos veces para empezar",
               () => mo.crearMesa("solo")),
            op("limite", "Partida a " + cfg.limite + " puntos", "Partida a " + cfg.limite + " puntos. Tocá dos veces para cambiar",
               () => { cfg.limite = cfg.limite >= 150 ? 50 : cfg.limite + 50; refrescarYDecir() }),
            op("compus", "Computadoras: " + nC, "Cantidad de computadoras: " + nC + ". Tocá dos veces para cambiar",
               () => { cfg.compus = nC >= 3 ? 1 : nC + 1; refrescarYDecir() }),
            mo.buscando ? op("unirme", "Buscando servidor…", "Buscando el servidor. Esperá unos segundos", () => hablar("Ya estoy buscando. Esperá un momento"))
                        : op("unirme", "Unirme a la mesa " + cfg.mesa,
                             "Unirme a la mesa " + cfg.mesa + (cfg.autoBuscar ? ". Busca solo el servidor en tu red" : ", en el servidor " + mo.servidorHablado())
                             + ". Tocá dos veces para entrar",
                             () => { if (cfg.autoBuscar) { mo.unirmeBuscando(); armar(false) } else mo.unirme() }),
            op("propio", "Invitar a alguien que está en casa",
               "Invitar a alguien que está en casa, en tu misma Wi-Fi. Primero te pregunta el nombre y el modo del invitado", () => invitar(false)),
            op("json", "Invitar a alguien que está fuera de casa", "Invitar a alguien que está fuera de casa, por internet. Primero te pregunta el nombre y el modo del invitado", () => invitar(true)),
            op("nombre", "Jugás como: " + mo.miNombre(), "Jugás como " + mo.miNombre() + ". El nombre se cambia en el menú de Juegos", null, "info"),
            op("mesa", "Mesa: " + cfg.mesa, "Nombre de la mesa: " + cfg.mesa + ". Tocá dos veces para cambiarlo", () => editar("mesa")),
            op("auto", "Buscar el servidor solo: " + (cfg.autoBuscar ? "Sí" : "No"),
               "Buscar el servidor solo en la red: " + (cfg.autoBuscar ? "activado" : "desactivado") + ". Tocá dos veces para cambiar",
               () => { cfg.autoBuscar = !cfg.autoBuscar; refrescarYDecir() }),
            op("servidor", "Servidor: " + cfg.servidor, "Servidor: " + mo.servidorHablado() + ". Tocá dos veces para cambiarlo", () => editar("servidor")),
            op("reglas", "Reglas", "Reglas del jodete. Tocá dos veces para escucharlas", () => hablar(textoReglas()), "info"),
            op("ayuda", "Cómo se usa", "Cómo se usa. Tocá dos veces para escuchar la ayuda", () => hablar(textoAyuda()), "info")
        ]
    }
    // ---------- El enlace de la mesa: ya copiado, y para compartir ----------
    function itemCompartir() {
        return op("compartir", "Compartir el enlace de la mesa",
                  "Compartir el enlace de la mesa" + (mo.avisos.copiado ? ". Ya está copiado en el portapapeles" : "")
                  + ". Tocá dos veces para mandarlo con otra aplicación, por ejemplo WhatsApp",
                  () => { if (!mo.avisos.compartir()) hablar("No se pudo abrir el menú Compartir." + (mo.avisos.copiado ? " El enlace está copiado: pegalo en un mensaje" : "")) })
    }
    Connections {
        target: mo.avisos
        function onEnlaceCopiado() {
            if (r.pantalla === "juego") r.armar(false)
            // Después de lo que se dice al crear la mesa, para que no se pisen
            tEnlace.restart()
        }
        function onInvitadoEntro() { tEnlace.stop() }
    }
    Timer {
        id: tEnlace
        interval: 2500
        onTriggered: {
            if (mo.avisos.enlace === "") return
            r.hablar((mo.avisos.copiado ? "El enlace para tu invitado ya se copió en el portapapeles. " : "El enlace para tu invitado está listo. ")
                     + (mo.avisos.publicado === "si" ? "Si tu invitado abre Juegos en Runik, entra solo. "
                        : mo.avisos.publicado === "no" ? "No se pudo publicar en internet. " + mo.avisos.problema + ". " : "")
                     + "Para compartirlo en otra aplicación, "
                     + (r.estado && r.estado.fase === "esperando" ? "pasá a la opción siguiente" : "abrí el menú"))
        }
    }
    function itemsJuego() {
        let info = [
            op("pozo", "La mesa", "La mesa: las cartas jugadas. Tocá dos veces para recorrerlas", () => arriba(), "info"),
            op("estado", "Cómo va la partida", "Cómo va la partida. Tocá dos veces para escucharlo", () => hablar(resumenEstado()), "info"),
            op("menu", "Menú", "Menú. Tocá dos veces para abrirlo", () => irA("menu"), "info")
        ]
        let audio = audiosMesa.disponible ? [op("audio", audiosMesa.estado === "enviando" ? "Enviando el audio" : "Enviar un audio",
                  "Enviar un audio de hasta 30 segundos. Tocá dos veces para grabar", () => audiosMesa.tocar())] : []
        info = audio.concat(info)
        if (!estado || estado.fase === "esperando") {
            let L = [op("espera", estado ? "Mesa " + cfg.mesa + ": " + estado.jugadores.length + " jugadores" : (mo.conectado ? "Buscando la mesa" : "Conectando"),
                        textoEspera(), () => hablar(textoEspera()), "info")]
            if (mo.avisos.enlace !== "") L.push(itemCompartir())
            if (mo.rol === "anfitrion" && estado) {
                if (estado.jugadores.length >= 2)
                    L.push(op("empezar", "Empezar la partida", "Empezar la partida con " + estado.jugadores.length + " jugadores", () => mo.hacer({ accion: "empezar" })))
                if (estado.jugadores.length < J.MAX_JUGADORES)
                    L.push(op("agregar", "Agregar una computadora", "Agregar una computadora a la mesa", () => mo.agregarCpu()))
                if (estado.jugadores.some(j => j.cpu))
                    L.push(op("quitar", "Quitar una computadora", "Quitar una computadora de la mesa", () => mo.quitarCpu()))
            }
            if (estado && estado.jugadores.length > 1) L = L.concat(audio)
            L.push(op("salirmesa", "Salir de la mesa", "Salir de la mesa y volver al inicio", () => { mo.salir(); irA("inicio") }))
            return L
        }
        if (mirando)
            return [op("mirando", "No estás sentado en esta mesa", textoMirando, () => hablar(textoMirando), "info"),
                    op("salirmesa", "Salir de la mesa", "Salir de la mesa y volver al inicio", () => { mo.salir(); irA("inicio") })].concat(info)
        if (estado.fase === "abandonada") {
            return [op("aband", estado.resumen, estado.resumen, () => hablar(estado.resumen), "info"),
                    op("volver", "Volver al inicio", "Volver al inicio", () => { mo.salir(); irA("inicio") })]
        }
        let cartas = []
        if (yo >= 0 && estado.fase === "jugando") {
            let c = ordenadas(estado.manos[yo])
            for (let i = 0; i < c.length; i++) {
                let k = c[i]
                let va = J.puedeTirar(estado, yo, k)
                cartas.push({ clave: "c" + k, tipo: "carta", carta: k, va: va, texto: J.nombreCarta(k),
                              voz: J.nombreCarta(k) + (miTurno ? (va ? ". Va" : ". No va") : "")
                                   + (c.length > 1 ? ". Carta " + (i + 1) + " de " + c.length : ""),
                              ir: () => tirar(k) })
            }
            if (miTurno) cartas.sort((a, b) => (b.va ? 1 : 0) - (a.va ? 1 : 0))   // primero las que van
        }
        let acciones = []
        for (let a of J.accionesPosibles(estado, yo)) {
            let ac = a
            acciones.push({ clave: "a" + ac.accion, tipo: "canto", carta: "", texto: ac.texto, voz: ac.texto,
                            ir: () => mo.hacer({ accion: ac.accion }) })
        }
        let L
        if (estado.fase !== "jugando") {
            L = [op("resumen", estado.resumen, estado.resumen + ". " + textoGanadas(), () => hablar(estado.resumen + ". " + textoGanadas()), "info")].concat(acciones)
            if (estado.fase === "finPartida") {
                if (mo.rol === "anfitrion") L.push(op("otra", "Jugar otra partida", "Jugar otra partida con los mismos jugadores", () => mo.partidaNueva()))
                else L.push(op("esperaotra", "Esperando otra partida", "Esperando que el que creó la mesa empiece otra partida", null, "info"))
            }
        } else if (miTurno && (estado.acumulado > 0 || cartas.every(x => !x.va))) {
            L = acciones.concat(cartas)       // no tenés nada que vaya: primero levantar
        } else {
            L = cartas.concat(acciones)
        }
        return L.concat(info)
    }
    // La mesa: primero todo junto y después cada carta tirada, de a una
    function itemsMesa() {
        let L = [op("mesatodo", textoMesa(), "La mesa. " + textoMesa(), null, "info")]
        if (!estado) return L
        // la última primero: es la que está arriba del pozo
        let tiradas = (estado.tiradas || []).slice().reverse()
        for (let i = 0; i < tiradas.length; i++) {
            let x = tiradas[i], quien = x.j === yo ? "Vos" : J.nombre(estado, x.j)
            L.push(op("t" + (tiradas.length - i) + x.c, quien.toUpperCase() + "\n" + J.nombreCarta(x.c),
                      (i === 0 ? "La de arriba. " : "") + quien + ": " + J.nombreCarta(x.c)
                      + (J.numero(x.c) === J.COMODIN ? ", comodín pidiendo " + J.NOMBRE_PALO_PL[x.palo] : ""), null, "info"))
        }
        L.push(op("volvermesa", "Volver a mis cartas", "Volver a tus cartas. Tocá dos veces, o deslizá con dos dedos hacia abajo", () => abajo()))
        return L
    }
    function itemsMenu() {
        let L = [op("volver", "Volver al juego", "Volver al juego", () => irA("juego")),
                 op("historial", "Lo último que pasó", "Lo último que pasó. Tocá dos veces para escucharlo",
                    () => hablar(estado && estado.historial.length ? estado.historial.slice(-6).join(". ") : "Todavía no pasó nada"), "info"),
                 op("reglas", "Reglas", "Reglas del jodete", () => hablar(textoReglas()), "info"),
                 op("ayuda", "Cómo se usa", "Cómo se usa", () => hablar(textoAyuda()), "info")]
        if (mo.servidorPropio)
            L.push(op("ip", "Mi IP: " + mo.textoIps(), "La IP de este celular es " + mo.ipsHabladas(), () => hablar("La IP de este celular es " + mo.ipsHabladas()), "info"))
        if (mo.avisos.enlace !== "") L.push(itemCompartir())
        if (mo.rol === "anfitrion") L.push(op("nueva", "Empezar partida nueva", "Empezar partida nueva. Los puntos vuelven a cero", () => { mo.partidaNueva(); irA("juego") }))
        L.push(op("abandonar", "Abandonar partida", "Abandonar partida. Te va a pedir confirmación", () => irA("abandonar")))
        return L
    }
    function itemsPalo() {
        let L = [op("cancelar", "Cancelar", "Cancelar, no tirar el comodín", () => { cartaDoce = ""; irA("juego") })]
        for (let p of J.PALOS) {
            let pp = p
            L.push({ clave: "p" + pp, tipo: "canto", carta: "", texto: "Pedir " + J.NOMBRE_PALO_PL[pp].toUpperCase(),
                     voz: "Pedir " + J.NOMBRE_PALO_PL[pp] + (cuantasDePalo(pp) ? ". Tenés " + cuantasDePalo(pp) : ". No tenés ninguna"),
                     ir: () => { let c = cartaDoce; cartaDoce = ""; irA("juego"); mo.hacer({ accion: "jugar", carta: c, palo: pp }) } })
        }
        return L
    }
    function cuantasDePalo(p) {
        if (!estado || yo < 0) return 0
        return estado.manos[yo].filter(c => c !== cartaDoce && J.palo(c) === p).length
    }
    // Última opción de todas las listas: desde la primera, un solo gesto hacia atrás
    function itemSalir() { return op("salir", "Salir", "Salir. Tocá dos veces para volver al menú de juegos o cerrar toda la aplicación", () => irA("salir")) }
    function itemsSalir() {
        let p = "¿Querés salir del jodete?"
        return [op("no", "No, seguir jugando", p + " No, seguir jugando", () => irA(volverA)),
                op("si", "Volver al menú de juegos", "Volver al menú de juegos. Tocá dos veces para elegir otro juego", () => { mo.abandonar(); r.salirConfirmado() }),
                op("cerrar", "Cerrar todo", "Cerrar toda la aplicación. Tocá dos veces para salir de Juegos y de Runik", () => { mo.abandonar(); r.cerrarTodo() })]
    }
    function itemsConfirmar(pregunta, si, accionSi) {
        return [op("no", "No, seguir jugando", pregunta + " No, seguir jugando", () => irA(volverA)),
                op("si", si, pregunta + " " + si, accionSi)]
    }
    // Antes de crear el servidor: con qué nombre y en qué modo juega el invitado
    Invitado { id: inv }
    property bool invitarInternet: false
    function invitar(internet) { invitarInternet = internet; irA("invitado") }
    function itemsInvitado() {
        let crear = invitarInternet ? "Crear la mesa por internet" : "Crear el servidor"
        let modo = inv.noVidente ? "no vidente" : "vidente"
        return [op("invnombre", "Nombre del invitado: " + (inv.nombre || "—"),
                   "Nombre del invitado: " + (inv.nombre || "todavía no lo escribiste") + ". Tocá dos veces para cambiarlo", () => editar("invitado")),
                op("invmodo", "El invitado es: " + modo,
                   "El invitado ve el juego en modo " + modo + ". Tocá dos veces para cambiar a " + (inv.noVidente ? "vidente" : "no vidente"),
                   () => { inv.noVidente = !inv.noVidente; refrescarYDecir() }),
                op("invcrear", crear,
                   crear + (inv.nombre ? " para " + inv.nombre + ", en modo " + modo : "") + ". Tocá dos veces para crear",
                   () => { if (inv.datos().nombre === "") hablar("Primero escribí el nombre del invitado"); else mo.crearMesa(invitarInternet ? "jsonwss" : "propio", inv.datos()) }),
                op("cancelar", "Cancelar", "Cancelar, no crear la mesa", () => irA("inicio"))]
    }
    function trasEditar() { irA(editando === "invitado" ? "invitado" : "inicio") }
    function itemsEditar() {
        let nombres = { invitado: "el nombre del invitado", nombre: "tu nombre", mesa: "el nombre de la mesa", servidor: "el servidor" }
        return [op("escribir", "Escribir " + nombres[editando],
                   "Escribir " + nombres[editando] + ". Ahora dice: " + (campo.text !== "" ? campo.text : "nada") + ". Tocá dos veces para abrir el teclado",
                   () => abrirTeclado()),
                op("listo", "Listo", "Listo, guardar " + nombres[editando], () => guardarEdicion()),
                op("cancelar", "Cancelar", "Cancelar, no cambiar " + nombres[editando], () => trasEditar())]
    }

    function armar(alPrincipio) {
        let L = pantalla === "inicio" ? (modoInicio === "persona" ? Enlace.primeroPersonas(itemsInicio()) : itemsInicio())
              : pantalla === "invitado" ? itemsInvitado()
              : pantalla === "juego" ? itemsJuego()
              : pantalla === "menu" ? itemsMenu()
              : pantalla === "mesa" ? itemsMesa()
              : pantalla === "palo" ? itemsPalo()
              : pantalla === "abandonar" ? itemsConfirmar("¿Abandonás la partida?", "Sí, abandonar", () => { mo.abandonar(); irA("inicio") })
              : pantalla === "salir" ? itemsSalir()
              : pantalla === "editar" ? itemsEditar() : []
        if (pantalla === "inicio" || pantalla === "juego" || pantalla === "menu") L = L.concat([itemSalir()])
        let clave = actual ? actual.clave : ""
        items = L
        let i = alPrincipio ? 0 : L.findIndex(x => x.clave === clave)
        indice = i >= 0 ? i : Math.max(0, Math.min(indice, L.length - 1))
    }
    function refrescarYDecir() { armar(false); decirActual() }
    function decirActual() { if (actual && !audiosMesa.ocupado) hablar(actual.voz) }
    function irA(p) {
        if (p === "menu" || p === "salir" || p === "abandonar") volverA = (pantalla === "inicio" ? "inicio" : "juego")
        if (p === "juego" && mo.rol === "") p = "inicio"
        pantalla = p
        armar(true)
        let titulo = { inicio: "Inicio", invitado: "¿A quién invitás?", juego: "", mesa: "", menu: "Menú", palo: "Tirás el comodín. Elegí qué palo pedís",
                       abandonar: "¿Abandonás la partida?", salir: "¿Querés salir del jodete?", editar: "" }[p]
        hablar((titulo ? titulo + ". " : "") + (actual ? actual.voz : ""))
    }

    function tirar(c) {
        if (!miTurno) { hablar("Todavía no podés tirar. " + textoTurno()); return }
        if (!J.puedeTirar(estado, yo, c)) {
            if (estado.levantada !== "") hablar("Solo podés tirar la que levantaste, el " + J.nombreCarta(estado.levantada) + ", o pasar")
            else if (estado.acumulado > 0) hablar("No va. Tirá un 12 o levantá " + estado.acumulado)
            else if (estado.jugadores.length === 2 && J.numero(c) === 7 && estado.manos[yo].length === 1) hablar("No va: de a dos no se puede cortar con un 7")
            else hablar("No va. Tiene que ser de " + J.NOMBRE_PALO_PL[estado.palo] + ", un " + J.numero(J.arriba(estado)) + " o el comodín")
            return
        }
        if (J.numero(c) === J.COMODIN) { cartaDoce = c; irA("palo"); return }
        mo.hacer({ accion: "jugar", carta: c })
    }

    // ---------- Gestos ----------
    function mover(n) {
        if (audiosMesa.ocupado) return      // grabando: solo vale el doble toque, que envía
        if (!items.length) return
        let i = indice + n, vuelta = ""
        if (i >= items.length) { i = 0; vuelta = "Volviste al principio. " }
        if (i < 0) { i = items.length - 1; vuelta = "Último. " }
        indice = i
        hablar(vuelta + actual.voz)
    }
    function activar() { if (audiosMesa.ocupado) { audiosMesa.terminar(); return } if (actual && typeof actual.ir === "function") actual.ir(); else decirActual() }
    // Dos dedos hacia arriba: la mesa, para recorrer las cartas que ya se tiraron.
    function arriba() {
        if (audiosMesa.ocupado) return
        if (pantalla === "inicio" || pantalla === "invitado" || pantalla === "editar") { hablar(textoAyuda()); return }
        if (!estado || estado.fase === "esperando" || estado.fase === "abandonada") { hablar(textoMesa()); return }
        irA("mesa")
    }
    // Dos dedos hacia abajo: desde cualquier lado, vuelve a tus cartas para elegir cuál tirar.
    function abajo() {
        if (audiosMesa.ocupado) return
        if (pantalla === "inicio" || pantalla === "invitado" || pantalla === "editar") { decirActual(); return }
        cartaDoce = ""
        pantalla = "juego"
        armar(true)
        let i = items.findIndex(x => x.tipo === "carta")
        if (i >= 0) { indice = i; hablar("Tus cartas. " + (miTurno && !items.some(x => x.va) ? "Ninguna va, tenés que levantar. " : "") + actual.voz) }
        else hablar((estado && estado.fase === "jugando" && !mirando ? "No te quedan cartas. " : "") + (actual ? actual.voz : ""))
    }
    function gesto(dx, dy) {
        if (Math.abs(dx) >= Math.abs(dy)) mover(dx < 0 ? 1 : -1)
        else if (dy < 0) arriba()
        else abajo()
    }

    function editar(que) {
        editando = que
        campo.text = que === "invitado" ? inv.nombre : que === "nombre" ? cfg.nombre : (que === "mesa" ? cfg.mesa : cfg.servidor)
        irA("editar")
    }
    function abrirTeclado() {
        campo.forceActiveFocus()
        campo.cursorPosition = campo.text.length
        Qt.inputMethod.show()
        hablar("Teclado abierto. Escribí y tocá Listo o Intro del teclado")
    }
    function guardarEdicion() {
        Qt.inputMethod.commit()
        let t = campo.text.trim()
        if (editando === "nombre") cfg.nombre = t.slice(0, 20)
        else if (editando === "mesa") cfg.mesa = t !== "" ? t : "1"
        else if (editando === "invitado") inv.poner(t)
        else if (editando === "servidor" && t !== "") cfg.servidor = t
        Qt.inputMethod.hide()
        gestos.forceActiveFocus()
        trasEditar()
    }

    // Atrás (lo llama main.qml)
    signal salirConfirmado()
    signal cerrarTodo()         // cierra Juegos y Runik
    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (pantalla === "mesa") { abajo(); return }
        if (pantalla === "palo") { cartaDoce = ""; irA("juego"); return }
        if (pantalla === "salir" || pantalla === "abandonar" || pantalla === "menu") { irA(volverA); return }
        if (pantalla === "editar") { Qt.inputMethod.hide(); gestos.forceActiveFocus(); trasEditar(); return }
        if (pantalla === "invitado") { irA("inicio"); return }
        if (pantalla === "inicio") { r.salirConfirmado(); return }    // vuelve al menú de juegos
        irA("salir")
    }

    // ---------- Lo que se avisa solo ----------
    Connections {
        target: mo
        function onEstadoChanged() { Qt.callLater(r.hablarCambios) }
        function onBuscandoChanged() { if (r.pantalla === "inicio") r.armar(false) }
        function onRolChanged() { if (mo.rol !== "") Qt.callLater(() => { if (r.pantalla === "inicio" || r.pantalla === "invitado") r.irA("juego") }) }
    }
    function hablarCambios() {
        let partes = []
        let alPrincipio = false
        if (estado && estado.aviso && estado.aviso.n !== ultimoAviso) {
            ultimoAviso = estado.aviso.n
            if (estado.aviso.texto) partes.push(estado.aviso.texto)
        }
        if (!estado) { ultimoAviso = -1; manoDicha = -1 }
        if (estado && yo >= 0 && estado.fase === "jugando") {
            if (estado.numeroMano !== manoDicha) {
                manoDicha = estado.numeroMano
                alPrincipio = true
                partes.push(textoMisCartas())
            }
            if (miTurno && !teTocaba) {
                alPrincipio = true
                partes.push("Te toca. " + textoPozo())
                mo.vibrar(estado.acumulado > 0 ? 400 : 150)
            }
        }
        teTocaba = miTurno
        let fase = estado ? estado.fase + (mirando ? "-mirando" : "") : ""
        if (estado && fase !== faseDicha) { faseDicha = fase; alPrincipio = true }
        if (pantalla === "mesa") {      // cuando te toca vuelve solo a tus cartas; si no, se actualiza la mesa
            if (alPrincipio) pantalla = "juego"
            else armar(false)
        }
        if (pantalla === "juego") {
            armar(alPrincipio)
            if (alPrincipio && actual && actual.clave !== "resumen") partes.push("En pantalla: " + actual.voz)
        } else if (pantalla === "palo") {
            if (!miTurno) { cartaDoce = ""; pantalla = "juego"; armar(true) }
        }
        if (partes.length && !audiosMesa.guardar(partes.join(". "))) hablar(partes.join(". "))
    }

    // ======================================================================
    Rectangle { anchors.fill: parent; color: "#000000" }

    Item {
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom

        Rectangle {
            id: cabecera
            width: parent.width
            height: txtCab.implicitHeight + r.m * 2
            color: r.miTurno ? "#3a2a00" : "#141414"
            Text {
                id: txtCab
                x: r.m; y: r.m
                width: parent.width - r.m * 2 - txtPos.width
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: "#ffffff"
                font.pixelSize: r.f * 0.9
                font.bold: true
                text: r.pantalla === "inicio" ? "JODETE"
                      : r.pantalla === "menu" ? "MENÚ"
                      : r.pantalla === "palo" ? "¿QUÉ PALO PEDÍS?"
                      : r.pantalla === "salir" ? "¿SALIR?"
                      : r.pantalla === "abandonar" ? "¿ABANDONAR?"
                      : r.pantalla === "editar" ? "EDITAR"
                      : r.pantalla === "mesa" ? "LA MESA"
                      : r.pantalla === "invitado" ? "¿A QUIÉN INVITÁS?"
                      : (r.estado && r.estado.fase === "jugando" ? "Pozo: " + J.nombreCarta(J.arriba(r.estado))
                         + (r.estado.palo !== J.palo(J.arriba(r.estado)) ? " → " + J.NOMBRE_PALO_PL[r.estado.palo] : "") + "\n" : "")
                        + r.textoTurno()
            }
            Text {
                id: txtPos
                anchors.right: parent.right
                anchors.rightMargin: r.m
                anchors.verticalCenter: parent.verticalCenter
                color: r.cAmarillo
                font.pixelSize: r.f
                font.bold: true
                text: r.items.length ? (r.indice + 1) + "/" + r.items.length : ""
            }
        }

        TextField {
            id: campo
            visible: r.pantalla === "editar"
            anchors.top: cabecera.bottom
            anchors.topMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            color: "#ffffff"
            font.pixelSize: r.f * 1.2
            font.bold: true
            inputMethodHints: r.editando === "servidor" ? (Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText)
                                                       : Qt.ImhNoPredictiveText
            maximumLength: r.editando === "nombre" || r.editando === "invitado" ? 20 : 60
            background: Rectangle {
                implicitHeight: r.f * 2.6
                color: "#000000"
                border.color: campo.activeFocus ? r.cAmarillo : "#ffffff"
                border.width: Math.max(3, r.f * 0.15)
                radius: r.f * 0.25
            }
            onTextChanged: if (r.pantalla === "editar") r.armar(false)
            onAccepted: r.guardarEdicion()
            Accessible.name: "Campo de texto"
        }

        Rectangle {
            id: tarjeta
            anchors.top: campo.visible ? campo.bottom : cabecera.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: r.m
            radius: r.f * 0.5
            readonly property var it: r.actual
            readonly property bool esCarta: it !== null && it.tipo === "carta"
            color: "#000000"
            border.width: Math.max(4, r.f * 0.25)
            border.color: !it ? "#404040"
                          : esCarta ? (r.miTurno && it.va ? r.cAmarillo : "#ffffff")
                          : it.tipo === "canto" ? r.cVerde
                          : it.tipo === "info" ? r.cCeleste : "#ffffff"
            Accessible.role: Accessible.Button
            Accessible.name: it ? it.voz : ""
            Accessible.onPressAction: r.activar()

            Item {
                id: zonaCarta
                visible: tarjeta.esCarta
                anchors.fill: parent
                anchors.margins: tarjeta.border.width + r.m
                readonly property string c: tarjeta.esCarta ? tarjeta.it.carta : ""
                readonly property string p: c !== "" ? J.palo(c) : ""
                readonly property color tinta: ({ e: "#6f9bff", b: "#5fd36f", o: "#ffcc33", c: "#ff6060" })[p] || "#ffffff"
                Image {
                    id: imgCarta
                    anchors.top: parent.top
                    anchors.bottom: rotulo.top
                    anchors.bottomMargin: r.m
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    fillMode: Image.PreserveAspectFit
                    source: r.cfg.imagenes && zonaCarta.c !== "" ? Qt.resolvedUrl("../imgs/" + zonaCarta.c + ".png") : ""
                    visible: status === Image.Ready
                    opacity: !r.miTurno || (tarjeta.it && tarjeta.it.va) ? 1 : 0.45
                    smooth: true
                    mipmap: true
                    Accessible.ignored: true
                }
                Text {
                    visible: !imgCarta.visible
                    anchors.centerIn: imgCarta
                    text: zonaCarta.c !== "" ? J.numero(zonaCarta.c) : ""
                    color: zonaCarta.tinta
                    font.pixelSize: Math.min(imgCarta.height * 0.8, parent.width * 0.6)
                    font.bold: true
                    Accessible.ignored: true
                }
                Text {
                    id: rotulo
                    anchors.bottom: parent.bottom
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: zonaCarta.tinta
                    font.pixelSize: r.f * 1.8
                    font.bold: true
                    text: zonaCarta.c !== "" ? J.numero(zonaCarta.c) + " de " + J.NOMBRE_PALO[zonaCarta.p].toUpperCase()
                                               + (r.miTurno ? (tarjeta.it.va ? "\nVA" : "\nNO VA") : "") : ""
                    Accessible.ignored: true
                }
            }
            Text {
                visible: !tarjeta.esCarta
                anchors.fill: parent
                anchors.margins: tarjeta.border.width + r.m
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                fontSizeMode: Text.Fit
                minimumPixelSize: r.f
                font.pixelSize: r.f * 4
                font.bold: true
                color: "#ffffff"
                text: tarjeta.it ? tarjeta.it.texto : ""
                Accessible.ignored: true
            }
        }
    }

    // Audios de hasta 30 segundos entre los jugadores
    AudioMesa {
        id: audiosMesa
        z: 45
        fs: r.f
        vision: true
        juego: "jodete"
        enRed: mo.rol !== "" && !mo.solo
        conectado: mo.conectado
        servidor: mo.servidorPropio ? "" : r.cfg.servidor
        uid: r.cfg.uid
        nombre: (r.cfg.nombre, mo.miNombre())
        enviar: (o) => mo.enviar(o)
        onDijo: (t) => mo.hablar(t)
        onDisponibleChanged: if (r.pantalla === "juego") r.armar(false)
        onEstadoChanged: if (r.pantalla === "juego") r.armar(false)
    }

    // ---------- Capa de gestos ----------
    Item {
        id: gestos
        anchors.fill: parent
        anchors.topMargin: r.pantalla === "editar" ? campo.y + campo.height + r.SafeArea.margins.top : 0
        z: 50
        focus: true
        readonly property real minimo: Math.min(r.width, r.height) * 0.12
        DobleToque { id: doble }        // más lento que el del sistema
        function enPantalla() { return r.pantalla + ":" + (r.actual ? r.actual.clave : "") }

        MouseArea {
            anchors.fill: parent
            property real x0: 0
            property real y0: 0
            onPressed: (m) => { x0 = m.x; y0 = m.y; doble.apoyar(gestos.enPantalla()) }
            onCanceled: doble.olvidar()
            onReleased: (m) => {
                let dx = m.x - x0, dy = m.y - y0
                if (!mo.hayTalkback && Math.abs(dx) + Math.abs(dy) <= r.f * 1.5) {
                    // Un toque repite; el segundo activa
                    if (doble.soltar(gestos.enPantalla())) r.activar()
                    else r.decirActual()
                    return
                }
                doble.olvidar()
                if (Math.max(Math.abs(dx), Math.abs(dy)) < gestos.minimo) return
                if (mo.hayTalkback) r.gesto(dx, dy)
                else r.hablar("Deslizá con dos dedos")
            }
            onClicked: (m) => {
                // Con TalkBack (sin la capa de Runik) el doble toque llega como un toque
                if (mo.hayTalkback && Math.abs(m.x - x0) + Math.abs(m.y - y0) <= r.f) r.activar()
            }
        }
        DragHandler {
            target: null
            minimumPointCount: 2
            maximumPointCount: 2
            enabled: !mo.hayTalkback
            property real ultDx: 0
            property real ultDy: 0
            onActiveTranslationChanged: { ultDx = activeTranslation.x; ultDy = activeTranslation.y }
            onActiveChanged: {
                if (active) { ultDx = 0; ultDy = 0 }
                else if (Math.max(Math.abs(ultDx), Math.abs(ultDy)) > gestos.minimo * 0.6) r.gesto(ultDx, ultDy)
            }
        }
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Right) { r.mover(1); e.accepted = true }
            else if (e.key === Qt.Key_Left) { r.mover(-1); e.accepted = true }
            else if (e.key === Qt.Key_Up) { r.arriba(); e.accepted = true }
            else if (e.key === Qt.Key_Down) { r.abajo(); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { r.activar(); e.accepted = true }
            else if (e.key === Qt.Key_Space) { r.decirActual(); e.accepted = true }
        }
    }

    readonly property bool runikPasaElDedo: mo.hayRunik && typeof accesibilidad.exploracionPropia !== "undefined"
    Connections {
        target: r.runikPasaElDedo ? accesibilidad : null
        ignoreUnknownSignals: true
        function onExplorado(x, y, fase) { if (fase === 0) r.decirActual() }
        function onDobleToque() { r.activar() }
        function onAjustado(direccion) { r.mover(direccion > 0 ? -1 : 1) }
    }

    Component.onCompleted: {
        aplicarNombreJugador()
        if (runikPasaElDedo) accesibilidad.exploracionPropia = true
        armar(true)
        gestos.forceActiveFocus()
        if (modoInicio === "solo") Qt.callLater(() => mo.crearMesa("solo"))
        else Qt.callLater(() => hablar("Jodete. Deslizá con dos dedos a los costados para recorrer y tocá dos veces para elegir. "
                                  + "Con dos dedos hacia arriba, la ayuda. En pantalla: " + (actual ? actual.voz : "")))
    }
    Component.onDestruction: { mo.salir(); if (runikPasaElDedo) accesibilidad.exploracionPropia = false }
}
