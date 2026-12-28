import QtQuick
import QtQuick.Controls
import QtCore
import QtWebSockets
import "Truco.js" as T
import "../comun"
import "../comun/Enlace.js" as Enlace

// Truco argentino para Runik, 2 jugadores, con flor o sin flor, por jsonwss
// o con el servidor en el propio celular ("Invitar a alguien que está en casa":
// un WebSocketServer que hace lo mismo que jsonwss, rebotar los JSON a la sala).
//
// jsonwss solo rebota los JSON a todos los de la sala, así que el que CREA la
// mesa es el anfitrión: su app tiene las reglas (Truco.js), reparte, valida
// cada jugada y manda el estado de la partida a todos. El que se UNE solo
// manda sus acciones y dibuja el estado que le llega.
//
// Mensajes (todos con "app":"truco"):
//   invitado  -> {"t":"unirse", "uid", "nombre"}
//   invitado  -> {"t":"accion", "uid", "accion": {"accion":"jugar","carta":"7e"}}
//   anfitrión -> {"t":"estado", "host": uid, "estado": {...}}
//   anfitrión -> {"t":"error",  "para": uid, "texto": "No es tu turno"}

Item {
    id: r
    anchors.fill: parent

    property real fs: 16
    // El nombre que se eligió en el menú de Juegos (main.qml lo pasa al abrir): manda sobre el guardado acá
    property string nombreJugador: ""
    function aplicarNombreJugador() { try { if (nombreJugador.trim() !== "") cfg.nombre = nombreJugador.trim().slice(0, 20) } catch (e) {} }
    onNombreJugadorChanged: aplicarNombreJugador()
    // Tamaño de letra general: subir o bajar este número para agrandar o achicar todo
    property real escala: 1.6
    readonly property real f: fs * escala
    readonly property real m: f * 0.4

    property string rol: ""             // "" (inicio) | "anfitrion" | "invitado"
    property var est: null              // estado de trabajo (solo el anfitrión)
    property var estado: null           // estado que se dibuja
    property string hostUid: ""
    property int ultimoAviso: -1
    property string error: ""
    property bool menuAbierto: false
    property bool verHistorial: false
    property bool confirmarAbandono: false
    property bool mentirAbierto: false  // panel con los tantos para mentir
    property var voz: null
    property bool servidorPropio: false // este celular es el servidor (WebSocketServer)
    property bool porInternet: false    // la mesa que creó este celular está en el servidor de internet
    property var invitado: null         // {nombre, noVidente}: para quién es el servidor propio
    property var clientesSrv: []        // conexiones al servidor propio
    readonly property int puertoPropio: 8765

    readonly property bool enMesa: rol !== "" || dlgInvitado.visible        // main.qml no revisa el portapapeles durante una partida
    readonly property bool conectado: ws.status === WebSocket.Open
    readonly property bool hayTalkback: typeof accesibilidad !== "undefined" && accesibilidad.talkback
    // Modo accesibilidad: cartas, bazas, tanteador y turno enfocables con TalkBack
    // (deslizar a los costados), doble toque para jugar, y la app avisa los cambios.
    // cfg.accesible: -1 automático (se activa solo si TalkBack está prendido), 0 no, 1 sí
    readonly property bool acc: cfg.accesible === 1 || (cfg.accesible === -1 && hayTalkback)
    property string turnoDicho: ""
    // Copias estables de las cartas y los botones: solo cambian si cambia lo que muestran,
    // así no se recrean (ni pierde el doble toque) cada vez que llega el estado
    property var manoVista: []
    property var accionesVista: []
    onYoChanged: Qt.callLater(r.actualizarVista)
    function actualizarVista() {
        let m = estado ? estado.cartas[vista] : []
        if (JSON.stringify(m) !== JSON.stringify(manoVista)) manoVista = m
        let a = estado !== null && yo >= 0 ? T.accionesPosibles(estado, yo) : []
        if (JSON.stringify(a) !== JSON.stringify(accionesVista)) accionesVista = a
    }
    // ---------- Salir con el gesto Atrás ----------
    property bool preguntarSalir: false
    signal salirConfirmado()
    signal cerrarTodo()         // cierra Juegos y Runik
    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (dlgInvitado.visible) { dlgInvitado.cerrar(); decir("No se creó la mesa"); return }
        if (avisoEnlace.visible) { avisoEnlace.cerrar(); return }
        if (preguntarSalir) { preguntarSalir = false; decir("Seguís en el juego"); return }   // Atrás otra vez: cancela
        preguntarSalir = true
        decir("¿Querés salir del juego? Podés volver al menú de juegos, cerrar todo o seguir jugando")
    }
    property int manoDicha: -1
    // Si la partida se retomó y el lugar del invitado quedó con el uid de otro celular o de la
    // otra versión del juego, juega con ese uid mientras dure la mesa
    property string uidPrestado: ""
    readonly property string miUid: uidPrestado !== "" ? uidPrestado : cfg.uid
    property bool porEnlace: false      // entró con un enlace hecho para él (con su nombre)
    property string versionServidor: ""
    readonly property int yo: estado ? T.indiceDe(estado, miUid) : -1
    function tomarLugar() {
        if (T.indiceDe(estado, cfg.uid) >= 0) { uidPrestado = ""; return }
        let u = T.lugarDeInvitado(estado, miNombre(), porEnlace)
        if (u === "" || u === uidPrestado) return
        uidPrestado = u
        pedirLugar()        // así el anfitrión pone el nombre de este invitado
    }
    readonly property int vista: yo >= 0 ? yo : 0          // desde qué lado se ve la mesa
    readonly property int rival: 1 - vista
    readonly property bool jugando: estado !== null && estado.fase === "jugando"
    readonly property bool puedoJugar: estado !== null && yo >= 0 && T.puedeJugar(estado, yo)
    readonly property var acciones: estado !== null && yo >= 0 ? T.accionesPosibles(estado, yo) : []

    // ---------- Tamaños (sirve parado en el celular y apaisado en el TV) ----------
    readonly property bool apaisado: width > height * 1.2
    readonly property real altoUtil: height - r.SafeArea.margins.top - r.SafeArea.margins.bottom - barra.height - m * 2
    readonly property real anchoMesa: apaisado ? width * 0.6 - m * 2 : width - m * 2
    readonly property real altoBoton: f * 1.85
    // Parado, debajo de la mesa va la info: tanteador, turno (hasta 2 renglones),
    // mensaje (hasta 2 renglones) y hasta 3 filas de botones.
    readonly property real reservaInfo: tanteador.height + f * (0.95 * 1.3 * 2 + 0.5) + f * (0.8 * 1.3 * 2)
                                        + 3 * (altoBoton + m * 0.6) + m * 0.6 * 5
    readonly property real cartaH: Math.max(f * 3,
        // la mesa ocupa ~2,5 alturas de carta (rival 0,32 + bazas 2×0,6 + mano 1) + textos
        Math.min(apaisado ? (altoUtil - f * 3) / 2.52 : (altoUtil - reservaInfo - f * 2.8) / 2.52,
                 (anchoMesa - m * 4) / 3 / 0.66))
    readonly property real cartaW: cartaH * 0.66

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#3ccf7a"
    readonly property color cRojo: "#ff6b6b"

    Settings {
        id: cfg
        category: "runik-truco"
        property string servidor: "ws://192.168.1.12:8765"
        property string nombre: ""
        property string mesa: "1"
        property string codigo: ""       // se agrega al nombre de la mesa por internet
        property string uid: ""
        property int meta: 30
        property bool conFlor: false
        property int faltas: 2           // falta envido: a una falta o a dos faltas
        property bool voz: true
        property bool imagenes: true     // cartas con dibujo (imgs/) o simples
        property int accesible: -1       // modo accesibilidad: -1 automático (con TalkBack), 0 no, 1 sí
        property string guardado: ""     // partida del anfitrión, para retomarla
    }

    // ---------- Servidor propio (hace lo mismo que jsonwss) ----------
    WebSocketServer {
        id: srv
        host: "0.0.0.0"             // escucha en todas las interfaces (Wi-Fi, punto de acceso)
        port: r.puertoPropio
        listen: r.servidorPropio
        accept: true
        onClientConnected: (c) => {
            r.clientesSrv = r.clientesSrv.concat([c])
            c.textMessageReceived.connect((msg) => {
                // rebota el JSON a los demás de la misma sala (/truco-<mesa>)
                let sala = r.salaDe(c)
                for (let o of r.clientesSrv)
                    if (o !== c && r.salaDe(o) === sala && o.status === WebSocket.Open) o.sendTextMessage(msg)
            })
            c.statusChanged.connect(() => {
                if (c.status === WebSocket.Closed || c.status === WebSocket.Error)
                    r.clientesSrv = r.clientesSrv.filter(o => o !== c)
            })
        }
        onErrorStringChanged: if (errorString !== "") r.mostrarError("No se pudo crear el servidor: " + errorString)
    }

    // ---------- Conexión ----------
    PushOver { id: pushOver }      // avisa por Pushover, copia y publica el enlace de la mesa
    WebSocket {
        id: ws
        active: false
        onStatusChanged: {
            if (status === WebSocket.Open) {
                r.error = ""
                // El servidor propio ya contesta: se avisa a qué dirección conectarse
                if (r.rol === "anfitrion" && (r.servidorPropio || r.porInternet))
                    pushOver.avisarServidor("truco", r.miNombre(), r.nombreMesa(), r.misIps(), r.puertoPropio, r.invitado,
                                            r.porInternet ? Enlace.SERVIDOR_INTERNET : "")
                if (r.rol === "anfitrion") r.publicar()
                else r.pedirLugar()
            } else if (status === WebSocket.Error) {
                r.mostrarError("Error de conexión: " + errorString)
            }
        }
        onTextMessageReceived: (msg) => r.recibir(msg)
    }

    Timer {         // reconexión automática
        interval: 4000
        repeat: true
        running: r.rol !== "" && !r.conectado && ws.status !== WebSocket.Connecting
        onTriggered: { ws.active = false; ws.active = true }
    }
    Timer {         // si en 10 s no conecta, se corta y la reconexión vuelve a probar
        interval: 10000
        running: ws.status === WebSocket.Connecting
        onTriggered: {
            r.mostrarError(cfg.servidor.indexOf("wss://") === 0 ? "El servidor de internet no responde. Fijate que haya internet y que en la PC estén prendidos jsonwss y ngrok"
                           : "El servidor no responde. ¿Está creada la mesa (o corriendo jsonwss) y los dos celulares en la misma Wi-Fi?")
            ws.active = false
        }
    }
    Timer {         // el anfitrión repite el estado, por si alguien entró o se reconectó
        interval: 5000
        repeat: true
        running: r.rol === "anfitrion" && r.conectado
        onTriggered: r.enviar({ t: "estado", host: cfg.uid, estado: r.est })
    }
    Timer {         // el invitado pide lugar hasta que lo sienten
        interval: 3000
        repeat: true
        running: r.rol === "invitado" && r.conectado && r.yo < 0
                 && !(r.estado && r.estado.jugadores.length >= 2)
        onTriggered: r.pedirLugar()
    }
    Timer {
        id: tSalir
        interval: 700
        onTriggered: r.salir()
    }
    Timer {
        id: borrarError
        interval: 5000
        onTriggered: r.error = ""
    }

    function urlSala() {
        let s = cfg.servidor.trim().replace(/\/+$/, "")
        if (servidorPropio) s = "ws://127.0.0.1:" + puertoPropio
        if (s.indexOf("ws://") !== 0 && s.indexOf("wss://") !== 0) s = "ws://" + s
        if (s.indexOf("ws://") === 0 && !/:\d+$/.test(s)) s += ":" + puertoPropio   // solo la IP: puerto 8765
        return s + "/truco-" + nombreMesa()
    }
    function salaDe(c) {
        try {
            let u = String(c.url)
            let k = u.indexOf("/", u.indexOf("//") + 2)
            return k >= 0 ? u.slice(k) : ""
        } catch (e) { return "" }
    }
    // IPs de este celular, para que el rival se conecte
    function misIps() {
        try {
            let L = unik.getLocalIps()
            let a = []
            for (let i = 0; i < L.length; i++) a.push(String(L[i]))
            return a
        } catch (e) { return [] }
    }
    function textoIps() {
        let a = misIps()
        return a.length ? a.join(" o ") : "(no se encontró la IP: ¿está prendido el Wi-Fi?)"
    }
    // La mesa va en el servidor de internet (jsonwss de la PC publicado con ngrok)
    function prepararInternet() {
        if (!cfg.codigo) cfg.codigo = Enlace.nuevoCodigo()
        cfg.servidor = Enlace.SERVIDOR_INTERNET
        campoServidor.text = cfg.servidor
    }
    function nombreMesa() {
        let n = cfg.mesa.trim().toLowerCase().replace(/[^a-z0-9]+/g, "-")
        if (n === "") n = "1"
        return porInternet ? Enlace.mesaInternet(n, cfg.codigo) : n
    }
    function miNombre() {
        let n = cfg.nombre.trim()
        return (n !== "" ? n : (nombreJugador.trim() !== "" ? nombreJugador.trim() : "Jugador")).slice(0, 20)
    }

    function conectar() {
        ws.active = false
        ws.url = urlSala()
        ws.active = true
    }

    function enviar(obj) {
        if (!conectado) return
        obj.app = "truco"
        obj.mesa = nombreMesa()
        obj.v = Enlace.VERSION
        ws.sendTextMessage(JSON.stringify(obj))
    }

    function pedirLugar() {
        enviar({ t: "unirse", uid: miUid, nombre: miNombre() })
    }

    function guardarCampos() {
        cfg.servidor = campoServidor.text.trim()
        cfg.nombre = campoNombre.text.trim()
        cfg.mesa = campoMesa.text.trim() !== "" ? campoMesa.text.trim() : "1"
    }

    function crearServidor(paraInvitado) {
        servidorPropio = true
        crearMesa(true, paraInvitado)
    }

    function crearMesa(propio, paraInvitado) {
        uidPrestado = ""
        porEnlace = false
        invitado = paraInvitado ? paraInvitado : null
        guardarCampos()
        servidorPropio = propio === true
        porInternet = propio !== true
        if (porInternet) prepararInternet()
        let g = null
        try { g = JSON.parse(cfg.guardado) } catch (e) {}
        if (g && g.mesa === nombreMesa() && g.estado && g.estado.fase !== "finPartida" && g.estado.fase !== "abandonada"
                && g.estado.jugadores && g.estado.flor && g.estado.envido && g.estado.envido.dicho && T.indiceDe(g.estado, cfg.uid) === 0
                // la guardada era contra otro: con este invitado se empieza una nueva
                && (!invitado || g.estado.jugadores.length < 2 || T.mismoNombre(g.estado.jugadores[1].nombre, invitado.nombre))) {
            est = g.estado                      // se retoma la partida que quedó a medias
        } else {
            est = T.nuevaPartida(cfg.meta, cfg.conFlor, cfg.faltas)
        }
        T.agregarJugador(est, cfg.uid, miNombre())
        rol = "anfitrion"
        hostUid = cfg.uid
        publicar()
        conectar()
    }

    // Llamado por Juegos cuando llega un enlace con servidor (y mesa)
    function entrarDesdeEnlace(servidor, mesa, conNombre) {
        if (servidor) campoServidor.text = servidor
        if (mesa) campoMesa.text = mesa
        unirme()
        porEnlace = conNombre === true
    }

    function unirme() {
        uidPrestado = ""
        porEnlace = false
        guardarCampos()
        servidorPropio = false
        porInternet = false
        estado = null
        rol = "invitado"
        conectar()
    }

    function salir() {
        tSalir.stop()
        confirmarAbandono = false
        rol = ""
        menuAbierto = false
        verHistorial = false
        ws.active = false
        for (let c of clientesSrv) { try { c.active = false } catch (e) {} }
        clientesSrv = []
        servidorPropio = false
        porInternet = false
        pushOver.olvidar()
        estado = null
        est = null
        ultimoAviso = -1
        turnoDicho = ""
        manoDicha = -1
    }

    // Avisa a todos que abandona y después sale de la mesa
    function abandonarPartida() {
        confirmarAbandono = false
        menuAbierto = false
        if (estado && yo >= 0 && estado.fase !== "abandonada" && estado.jugadores.length >= 2) {
            hacer({ accion: "abandonar" })
            tSalir.restart()        // un momento, para que el aviso llegue al servidor
        } else {
            salir()
        }
    }

    function partidaNueva() {
        if (rol !== "anfitrion") return
        est = T.nuevaPartida(cfg.meta, cfg.conFlor, cfg.faltas)
        T.agregarJugador(est, cfg.uid, miNombre())
        menuAbierto = false
        publicar()          // el rival queda sin lugar y lo vuelve a pedir solo
    }

    // El anfitrión manda el estado a todos y lo guarda
    function publicar() {
        if (!est) return
        estado = JSON.parse(JSON.stringify(est))
        cfg.guardado = JSON.stringify({ mesa: nombreMesa(), estado: est })
        enviar({ t: "estado", host: cfg.uid, estado: est })
    }

    // Lo que hace este jugador
    function hacer(accion) {
        if (rol === "anfitrion") {
            let err = T.aplicar(est, yo, accion)
            if (err !== "") mostrarError(err)
            publicar()
        } else {
            enviar({ t: "accion", uid: miUid, accion: accion })
        }
    }

    function recibir(msg) {
        let d
        try { d = JSON.parse(msg) } catch (e) { return }
        if (!d || typeof d !== "object" || d.app !== "truco") return
        if (d.t === "audio") { if (rol !== "") audiosMesa.recibir(d); return }
        if (rol === "anfitrion") {
            if (d.t === "unirse" && typeof d.uid === "string" && d.uid !== cfg.uid) {
                pushOver.llegoInvitado()
                let nom = String(d.nombre || "Rival").slice(0, 20)
                if (T.agregarJugador(est, d.uid, nom) < 0) T.retomarLugar(est, d.uid, nom)
                publicar()
            } else if (d.t === "accion" && typeof d.uid === "string") {
                let i = T.indiceDe(est, d.uid)
                if (i < 0) return
                let err = T.aplicar(est, i, d.accion)
                if (err !== "") enviar({ t: "error", para: d.uid, texto: err })
                publicar()
            } else if (d.t === "estado" && d.host !== cfg.uid) {
                mostrarError("Otra persona ya abrió la mesa '" + nombreMesa() + "'. Salí y usá otro nombre de mesa, o unite a esa.")
            }
        } else if (rol === "invitado") {
            if (d.t === "estado" && d.estado && d.estado.jugadores) {
                hostUid = d.host
                // solo se redibuja si cambió algo (el anfitrión lo repite cada 5 s)
                if (!estado || d.estado.partida !== estado.partida || d.estado.version !== estado.version)
                    estado = d.estado
                versionServidor = String(d.v || "")
                tomarLugar()
            } else if (d.t === "error" && d.para === miUid) {
                mostrarError(d.texto)
            }
        }
    }

    function mostrarError(t) {
        error = t
        borrarError.restart()
        decir(t)
    }

    // Se espera a que se actualicen yo, acciones, etc. antes de hablar
    onEstadoChanged: Qt.callLater(r.hablarCambios)
    function hablarCambios() {
        actualizarVista()
        let partes = []
        if (estado && estado.aviso && estado.aviso.n !== ultimoAviso) {
            let primera = ultimoAviso < 0
            ultimoAviso = estado.aviso.n
            if (!primera || rol === "invitado") partes.push(estado.aviso.texto)
        }
        // Modo accesibilidad: al repartir dice tus cartas, y avisa cuando te toca
        if (acc && estado && yo >= 0) {
            if (estado.fase === "jugando" && estado.numeroMano !== manoDicha) {
                manoDicha = estado.numeroMano
                partes.push(textoMisCartas())
            }
            let t = textoTurno()
            if (t !== turnoDicho) {
                turnoDicho = t
                let meToca = (estado.pendiente && estado.pendiente.a === yo) || t === "Te toca jugar"
                             || estado.fase === "finMano" || estado.fase === "finPartida"
                if (meToca && partes.indexOf(t) < 0) partes.push(t)
            }
        }
        if (partes.length && !audiosMesa.guardar(partes.join(". "))) decir(partes.join(". "))
    }

    // ---------- Textos para TalkBack ----------
    function listaCartas(L) {
        let n = L.map(T.nombreCarta)
        if (n.length <= 1) return n.join("")
        return n.slice(0, -1).join(", ") + " y " + n[n.length - 1]
    }
    function textoMisCartas() {
        if (!estado || yo < 0) return ""
        let c = estado.cartas[yo]
        let t = c.length === 0 ? "No te quedan cartas"
              : (c.length === 1 ? "Te queda el " : "Tus cartas: ") + listaCartas(c)
        if (estado.iniciales[yo].length === 3)
            t += T.tieneFlor(estado, yo) ? ". Tenés flor de " + T.valorFlor(estado.iniciales[yo])
                                         : ". Tu envido: " + T.envidoDe(estado.iniciales[yo])
        return t
    }
    function textoBaza(i) {
        if (!estado) return ""
        let cr = estado.jugadas[rival].length > i ? estado.jugadas[rival][i] : ""
        let cy = estado.jugadas[vista].length > i ? estado.jugadas[vista][i] : ""
        let g = estado.bazas.length > i ? estado.bazas[i] : -2
        let t = ["Primera", "Segunda", "Tercera"][i] + " baza: "
        if (cr === "" && cy === "") return t + "todavía no se jugó"
        t += (cy !== "" ? nombreLado(vista) + " jugó el " + T.nombreCarta(cy) : nombreLado(vista) + " todavía no jugó")
           + ", " + (cr !== "" ? nombreLado(rival) + " jugó el " + T.nombreCarta(cr) : nombreLado(rival) + " todavía no jugó")
        if (g === -1) t += ". Parda"
        else if (g >= 0) t += (g === yo ? ". La ganaste vos" : ". La ganó " + nombreLado(g))
        return t
    }
    // Todo junto, para el botón "Estado"
    function resumenEstado() {
        if (!estado) return conectado ? "Esperando al anfitrión" : "Sin conexión"
        if (estado.jugadores.length < 2) return textoTurno()
        let t = nombreLado(vista) + " " + estado.puntos[vista] + ", " + nombreLado(rival) + " " + estado.puntos[rival]
                + ", partida a " + estado.meta + ". "
        if (estado.fase === "jugando" || estado.fase === "finMano") {
            if (yo >= 0) t += textoMisCartas() + ". "
            for (let i = 0; i < 3; i++)
                if (estado.jugadas[0].length > i || estado.jugadas[1].length > i) t += textoBaza(i) + ". "
        }
        return t + textoTurno()
    }

    // ---------- Voz (Qt Text to Speech de Runik; si no está, TalkBack) ----------
    function crearVoz() {
        try {
            voz = Qt.createQmlObject("import QtQuick; import QtTextToSpeech; TextToSpeech { }", r, "voz")
            try { voz.locale = Qt.locale("es_AR") } catch (e) {}
        } catch (e) {
            voz = null
        }
    }
    function decir(t) {
        if (!t || audiosMesa.retener(t)) return
        // Modo accesibilidad: habla igual que el modo exploración (y lo muestra abajo)
        if (acc) { hablar(t); return }
        if (cfg.voz && voz) {
            try {
                if (typeof voz.enqueue === "function") voz.enqueue(t)
                else voz.say(t)
                return
            } catch (e) {}
        }
        if (hayTalkback) { try { accesibilidad.anunciar(t) } catch (e) {} }
    }

    // ---------- Modo exploración (Exploracion.qml, el mismo de hegel) ----------
    // Habla por el mejor medio: TalkBack, la voz de Runik o Qt Text to Speech
    function hablar(t) {
        if (!t || audiosMesa.retener(t)) return
        exploracion.dicho = t
        if (hayTalkback) { try { accesibilidad.anunciar(t); return } catch (e) {} }
        if (typeof accesibilidad !== "undefined" && typeof accesibilidad.decir === "function") {
            try { accesibilidad.decir(t); return } catch (e) {}
        }
        if (voz) { try { voz.stop(); voz.say(t); return } catch (e) {} }
        try { r.Accessible.announce(t) } catch (e) {}
    }
    function d(largo, corto) { return largo }
    onMenuAbiertoChanged: if (acc && menuAbierto) hablar("Menú abierto. Pasá el dedo para elegir")
    onMentirAbiertoChanged: if (acc && mentirAbierto) hablar("Mentir. Pasá el dedo por los números y tocá dos veces el que quieras decir")
    onVerHistorialChanged: if (acc && verHistorial) hablar("Historial. Lo último está arriba. Deslizá con dos dedos para recorrerlo")
    onAccChanged: if (!acc) exploracion.dicho = ""

    function textoTurno() {
        if (!estado) return ""
        if (estado.fase === "esperando")
            return servidorPropio ? "Esperando rival. Que ponga de servidor " + textoIps() : "Esperando rival…"
        if (estado.fase === "finPartida" || estado.fase === "abandonada") return estado.resumen
        if (estado.fase === "finMano") {
            if (estado.envido.estado !== "porMostrar") return estado.resumen
            return estado.resumen + (estado.envido.ganador === yo
                   ? ". ¡Mostrá tus tantos para repartir!"
                   : ". Esperando que " + T.nombre(estado, estado.envido.ganador) + " muestre los tantos")
        }
        if (estado.pendiente && estado.pendiente.tipo === "tantos") {
            let pt = T.textoPendiente(estado)
            if (estado.pendiente.a !== yo) return pt + "…"
            return yo === estado.manoDe ? "Envido querido: cantá tus tantos" : pt + ". ¿Son buenas?"
        }
        if (estado.pendiente) {
            let p = T.textoPendiente(estado)
            return estado.pendiente.a === yo ? p + ". ¿Querés?" : p + ". Esperando respuesta…"
        }
        if (yo < 0) return "Le toca a " + T.nombre(estado, estado.turno)
        return estado.turno === yo ? "Te toca jugar" : "Le toca a " + T.nombre(estado, estado.turno)
    }

    function nombreLado(i) {
        if (!estado) return ""
        return i === yo ? "Vos" : T.nombre(estado, i)
    }

    // ======================================================================
    Rectangle { anchors.fill: parent; color: "#000000" }

    // ---------- Pantalla de inicio ----------
    Flickable {
        id: inicio
        visible: r.rol === "" && !dlgInvitado.visible && !(r.acc && r.preguntarSalir)
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom
        contentHeight: colInicio.height + r.f * 2
        clip: true

        Column {
            id: colInicio
            x: r.f * 0.8
            y: r.f
            width: Math.min(inicio.width - r.f * 1.6, r.f * 28)
            spacing: r.f * 0.5

            Text {
                text: "TRUCO"
                color: "#ffffff"
                font.pixelSize: r.f * 2.6
                font.bold: true
                Accessible.role: Accessible.Heading
                Accessible.name: "Truco"
                property string voz: "Truco. Pantalla de inicio"
            }
            Etiqueta { text: "Servidor: la IP del celular que creó el servidor, o jsonwss (ws://IP:puerto)" }
            CampoG {
                id: campoServidor
                width: parent.width
                text: cfg.servidor
                placeholderText: "ws://192.168.1.12:8765"
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                Accessible.name: "Dirección del servidor"
            }
            Etiqueta { text: "Tu nombre" }
            CampoG {
                id: campoNombre
                width: parent.width
                text: cfg.nombre
                placeholderText: "Ej: Ricardo"
                maximumLength: 20
                Accessible.name: "Tu nombre"
            }
            Etiqueta { text: "Nombre de la mesa (los dos tienen que poner el mismo)" }
            CampoG {
                id: campoMesa
                width: parent.width
                text: cfg.mesa
                placeholderText: "1"
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                Accessible.name: "Nombre de la mesa"
            }
            BotonG {
                width: parent.width
                text: "Partida a " + cfg.meta + " puntos (tocar para cambiar)"
                onClicked: cfg.meta = cfg.meta === 30 ? 15 : 30
                Accessible.name: "Partida a " + cfg.meta + " puntos. Tocar para cambiar"
            }
            BotonG {
                width: parent.width
                text: (cfg.conFlor ? "Con flor" : "Sin flor") + " (tocar para cambiar)"
                onClicked: cfg.conFlor = !cfg.conFlor
                Accessible.name: (cfg.conFlor ? "Con flor" : "Sin flor") + ". Tocar para cambiar"
            }
            BotonG {
                width: parent.width
                text: (cfg.faltas === 1 ? "A una falta" : "A dos faltas") + " (tocar para cambiar)"
                onClicked: cfg.faltas = cfg.faltas === 1 ? 2 : 1
                Accessible.name: "Falta envido " + (cfg.faltas === 1 ? "a una falta" : "a dos faltas") + ". Tocar para cambiar"
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#e0e0e0"
                font.pixelSize: r.f * 0.7
                font.bold: true
                text: "Los puntos, la flor y las faltas los elige el que crea la mesa."
            }
            Item { width: 1; height: r.f * 0.3 }
            BotonG {
                width: parent.width
                text: "Invitar a alguien que está en casa"
                borde: r.cVerde
                onClicked: { dlgInvitado.abrir(); r.decir("Invitar a alguien que está en casa. Escribí el nombre del invitado y elegí si ve el juego en modo vidente o no vidente") }
                Accessible.name: "Invitar a alguien que está en casa, en tu misma Wi-Fi"
            }
            BotonG {
                width: parent.width
                text: "Invitar a alguien que está fuera de casa"
                borde: r.cVerde
                onClicked: { dlgInvitado.abrir(true); r.decir("Invitar a alguien que está fuera de casa. Escribí el nombre del invitado y elegí si ve el juego en modo vidente o no vidente") }
            }
            BotonG {
                width: parent.width
                text: "Unirme a la mesa"
                borde: r.cAmarillo
                onClicked: r.unirme()
            }
            BotonG {
                width: parent.width
                text: "Voz: " + (cfg.voz ? "Sí" : "No")
                onClicked: cfg.voz = !cfg.voz
                Accessible.name: "Cantar en voz alta: " + (cfg.voz ? "activado" : "desactivado")
            }
            BotonAcc { width: parent.width }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#e0e0e0"
                font.pixelSize: r.f * 0.75
                font.bold: true
                text: "Sin compu: uno toca Invitar a alguien que está en casa y le aparece su IP. "
                      + "El otro pone esa IP en Servidor, el mismo nombre de mesa, y toca Unirme. "
                      + "Tienen que estar en la misma Wi-Fi (o uno con el punto de acceso prendido). "
                      + "Si se corta la conexión, al volver a entrar se retoma la partida."
            }
        }
    }

    // ---------- Juego ----------
    Item {
        id: juego
        // con el menú, mentir o el historial abiertos, TalkBack no tiene que encontrar la mesa de abajo
        visible: r.rol !== "" && !avisoEnlace.visible && !(r.acc && (r.menuAbierto || r.mentirAbierto || r.verHistorial || r.preguntarSalir))
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom

        // Barra superior
        Rectangle {
            id: barra
            width: parent.width
            height: r.f * 2.4
            color: "#141414"
            Rectangle {
                id: luz
                x: r.m
                anchors.verticalCenter: parent.verticalCenter
                width: r.f * 0.7; height: width; radius: width / 2
                color: r.conectado ? r.cVerde : (ws.status === WebSocket.Connecting ? r.cAmarillo : r.cRojo)
                Accessible.ignored: true
            }
            Text {
                anchors.left: luz.right
                anchors.leftMargin: r.m
                anchors.right: botonesBarra.left
                anchors.rightMargin: r.m
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                color: "#ffffff"
                font.pixelSize: r.f * 0.85
                font.bold: true
                text: !r.conectado ? (ws.status === WebSocket.Connecting ? "Conectando…" : "Sin conexión")
                      : !r.estado ? "Mesa " + r.nombreMesa() + ": esperando al anfitrión…"
                      : (r.estado.jugadores.length < 2 ? "Mesa " + r.nombreMesa()
                         : r.nombreLado(r.vista) + " " + r.estado.puntos[r.vista] + "  ·  "
                           + r.nombreLado(r.rival) + " " + r.estado.puntos[r.rival] + "   (a " + r.estado.meta
                           + (r.estado.conFlor ? ", con flor)" : ", sin flor)"))
                property string voz: text.replace("  ·  ", ", ")
                Accessible.role: Accessible.StaticText
                Accessible.name: voz
            }
            Row {
                id: botonesBarra
                anchors.right: parent.right
                anchors.rightMargin: r.m * 0.5
                anchors.verticalCenter: parent.verticalCenter
                spacing: r.m * 0.5
                BotonG {
                    visible: r.acc
                    height: barra.height - r.m
                    text: "Estado"
                    onClicked: r.decir(r.resumenEstado())
                    Accessible.name: "Estado de la partida"
                    Accessible.description: "Dice los puntos, tus cartas, las bazas y a quién le toca"
                }
                BotonG {
                    visible: audiosMesa.disponible && r.yo >= 0
                    height: barra.height - r.m
                    text: audiosMesa.textoBoton
                    borde: r.cVerde
                    onClicked: audiosMesa.tocar()
                    Accessible.name: "Enviar un audio de hasta 30 segundos"
                }
                BotonG {
                    id: btnMenu
                    height: barra.height - r.m
                    text: "Menú"
                    onClicked: r.menuAbierto = true
                }
            }
        }

        Flickable {
            id: flick
            anchors.top: barra.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            contentHeight: Math.max(height, r.apaisado ? Math.max(zonaMesa.height, info.height) + r.m * 2
                                                       : info.y + info.height + r.m)
            clip: true

            // Mesa: cartas del rival, bazas y mis cartas
            Column {
                id: zonaMesa
                visible: r.estado !== null && r.estado.fase !== "esperando"
                x: r.apaisado ? r.m + (r.anchoMesa - width) / 2 : (flick.width - width) / 2
                y: r.m
                spacing: r.m * 0.6

                // Rival
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: r.m * 0.5
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#ffffff"
                        font.pixelSize: r.f * 0.85
                        font.bold: true
                        text: r.estado ? r.nombreLado(r.rival) + (r.estado.manoDe === r.rival ? " (mano)" : "") : ""
                        Accessible.ignored: true
                    }
                    Repeater {
                        model: r.estado ? r.estado.cartas[r.rival].length : 0
                        CartaV { oculta: true; w: r.cartaW * 0.32; Accessible.ignored: true }
                    }
                    property string voz: r.estado ? r.nombreLado(r.rival) + (r.estado.manoDe === r.rival ? ", es mano" : "")
                                                + (r.estado.cartas[r.rival].length === 1 ? ", le queda 1 carta"
                                                   : ", le quedan " + r.estado.cartas[r.rival].length + " cartas") : ""
                    Accessible.role: Accessible.StaticText
                    Accessible.ignored: !r.acc
                    Accessible.focusable: r.acc
                    Accessible.name: voz
                }

                // Bazas: arriba la carta del rival, abajo la mía
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: r.m
                    Repeater {
                        model: 3
                        Column {
                            id: colBaza
                            required property int index
                            readonly property string cr: r.estado && r.estado.jugadas[r.rival].length > index ? r.estado.jugadas[r.rival][index] : ""
                            readonly property string cy: r.estado && r.estado.jugadas[r.vista].length > index ? r.estado.jugadas[r.vista][index] : ""
                            readonly property int gano: r.estado && r.estado.bazas.length > index ? r.estado.bazas[index] : -2
                            spacing: r.m * 0.5
                            CartaV {
                                carta: colBaza.cr
                                w: r.cartaW * 0.6
                                resaltar: colBaza.gano === r.rival ? r.cVerde : (colBaza.gano === -1 ? r.cAmarillo : "transparent")
                                Accessible.ignored: true    // la lee la baza entera
                            }
                            CartaV {
                                carta: colBaza.cy
                                w: r.cartaW * 0.6
                                resaltar: colBaza.gano === r.vista ? r.cVerde : (colBaza.gano === -1 ? r.cAmarillo : "transparent")
                                Accessible.ignored: true
                            }
                            Accessible.role: Accessible.StaticText
                            Accessible.ignored: !r.acc
                            Accessible.focusable: r.acc
                            // cr, cy y gano para que se actualice el nombre
                            property string voz: (cr + cy + gano, r.textoBaza(index))
                            Accessible.name: voz
                        }
                    }
                }

                // Mis cartas
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: r.m
                    Repeater {
                        id: repMano
                        model: r.manoVista
                        CartaV {
                            required property string modelData
                            required property int index
                            carta: modelData
                            oculta: r.yo < 0
                            w: r.cartaW
                            resaltar: r.puedoJugar ? r.cAmarillo : "transparent"
                            MouseArea {
                                anchors.fill: parent
                                enabled: r.puedoJugar
                                onClicked: r.hacer({ accion: "jugar", carta: modelData })
                            }
                            property string voz: r.yo < 0 ? "Carta boca abajo"
                                                 : "Tu carta " + (index + 1) + " de " + repMano.count + ": " + T.nombreCarta(modelData)
                                                   + (r.puedoJugar ? ". Tocá dos veces para jugarla" : "")
                            function activar() {
                                if (r.yo < 0) return
                                if (r.puedoJugar) r.hacer({ accion: "jugar", carta: modelData })
                                else r.decir("Ahora no podés jugar. " + r.textoTurno())
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: r.yo < 0 ? "Carta boca abajo"
                                             : "Tu carta " + (index + 1) + " de " + repMano.count + ": " + T.nombreCarta(modelData)
                            Accessible.description: r.yo < 0 ? "" : (r.puedoJugar ? "Doble toque para jugarla" : "Ahora no la podés jugar")
                            Accessible.onPressAction: {
                                if (r.puedoJugar) r.hacer({ accion: "jugar", carta: modelData })
                                else r.decir("Ahora no podés jugar. " + r.textoTurno())
                            }
                        }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: r.estado !== null && r.yo >= 0
                    color: "#e0e0e0"
                    font.pixelSize: r.f * 0.75
                    font.bold: true
                    text: r.estado && r.yo >= 0 ? "Vos" + (r.estado.manoDe === r.yo ? " (mano)" : "")
                                                  + (T.tieneFlor(r.estado, r.yo)
                                                     ? "  ·  ¡tenés FLOR! (" + T.valorFlor(r.estado.iniciales[r.yo]) + ")"
                                                     : "  ·  tu envido: " + T.envidoDe(r.estado.iniciales[r.yo])) : ""
                    Accessible.role: Accessible.StaticText
                    Accessible.ignored: !r.acc
                    Accessible.focusable: r.acc
                    property string voz: r.estado && r.yo >= 0 ? (r.estado.manoDe === r.yo ? "Sos mano. " : "")
                                     + (T.tieneFlor(r.estado, r.yo) ? "Tenés flor de " + T.valorFlor(r.estado.iniciales[r.yo])
                                                                     : "Tu envido: " + T.envidoDe(r.estado.iniciales[r.yo])) : ""
                    Accessible.name: voz
                }
            }

            // Información, cantos y botones
            Column {
                id: info
                x: r.apaisado ? flick.width * 0.6 + r.m : r.m
                y: r.apaisado ? r.m : (zonaMesa.visible ? zonaMesa.y + zonaMesa.height + r.m : r.m)
                width: r.apaisado ? flick.width * 0.4 - r.m * 2 : flick.width - r.m * 2
                spacing: r.m * 0.6

                // Tanteador con fósforos: cuadrados de 5 (4 lados + la diagonal)
                Column {
                    id: tanteador
                    visible: r.estado !== null && r.estado.jugadores.length >= 2
                    width: parent.width
                    spacing: r.m * 0.5
                    readonly property int cuadrados: r.estado ? r.estado.meta / 5 : 6
                    readonly property real anchoNombre: r.f * 4.2
                    readonly property real lado: Math.min(r.f * 1.4, (width - anchoNombre - r.m * 2) / (cuadrados + 0.6))
                    Repeater {
                        model: 2
                        Row {
                            id: filaTantos
                            required property int index
                            readonly property int lado_: index === 0 ? r.vista : r.rival
                            readonly property int pts: r.estado ? r.estado.puntos[lado_] : 0
                            spacing: r.m * 0.4
                            Text {
                                width: tanteador.anchoNombre
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                color: "#ffffff"
                                font.pixelSize: r.f * 0.85
                                font.bold: true
                                text: r.nombreLado(filaTantos.lado_) + " " + filaTantos.pts
                                Accessible.ignored: true
                            }
                            Repeater {
                                model: tanteador.cuadrados
                                Row {
                                    id: celda
                                    required property int index
                                    spacing: r.m * 0.4
                                    Cuadrado {
                                        lado: tanteador.lado
                                        n: Math.max(0, Math.min(5, filaTantos.pts - celda.index * 5))
                                    }
                                    // raya que separa las malas de las buenas (partido a 30)
                                    Rectangle {
                                        visible: tanteador.cuadrados === 6 && celda.index === 2
                                        width: Math.max(2, r.f * 0.1)
                                        height: tanteador.lado
                                        color: "#ffffff"
                                    }
                                }
                            }
                            Accessible.role: Accessible.StaticText
                            Accessible.ignored: !r.acc
                            Accessible.focusable: r.acc
                            property string voz: r.nombreLado(lado_) + ": " + pts + (pts === 1 ? " punto" : " puntos")
                                             + (r.estado && r.estado.meta === 30 ? (pts < 15 ? ", en las malas" : ", en las buenas") : "")
                            Accessible.name: voz
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: r.error !== ""
                    wrapMode: Text.WordWrap
                    color: r.cRojo
                    font.pixelSize: r.f * 0.85
                    font.bold: true
                    text: r.error
                }

                // Esperando al rival
                Text {
                    width: parent.width
                    visible: r.estado === null || r.estado.fase === "esperando"
                    wrapMode: Text.WordWrap
                    color: "#ffffff"
                    font.pixelSize: r.f
                    font.bold: true
                    text: r.rol === "anfitrion" && r.servidorPropio
                          ? "Mesa '" + r.nombreMesa() + "' creada. Esperando rival…\n\nDecile que abra Truco, ponga en Servidor:\n\n"
                            + r.textoIps() + "\n\nla mesa '" + r.nombreMesa() + "', y toque Unirme a la mesa."
                          : r.rol === "anfitrion"
                          ? "Mesa '" + r.nombreMesa() + "' creada. Esperando rival…\n\nDecile que abra Truco, ponga el mismo servidor y la mesa '"
                            + r.nombreMesa() + "', y toque Unirme a la mesa."
                          : "Buscando la mesa '" + r.nombreMesa() + "'…\n\nSi tarda, fijate que alguien la haya creado con el mismo nombre y el mismo servidor."
                }

                // De quién es el turno / qué se cantó
                Rectangle {
                    width: parent.width
                    visible: r.estado !== null && r.estado.fase !== "esperando"
                    height: txtTurno.paintedHeight + r.f * 0.5
                    radius: r.f * 0.3
                    color: r.estado && r.estado.pendiente && r.estado.pendiente.a === r.yo ? "#3a2a00" : "#141414"
                    border.color: r.estado && r.estado.pendiente && r.estado.pendiente.a === r.yo ? r.cAmarillo : "#ffffff"
                    border.width: 2
                    Text {
                        id: txtTurno
                        x: r.m; y: r.f * 0.25
                        width: parent.width - r.m * 2
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: "#ffffff"
                        font.pixelSize: r.f * 0.95
                        font.bold: true
                        text: r.textoTurno()
                        Accessible.ignored: true
                    }
                    property string voz: txtTurno.text + ". Tocá dos veces para escuchar cómo va la partida"
                    function activar() { r.decir(r.resumenEstado()) }
                    Accessible.role: Accessible.StaticText
                    Accessible.focusable: true
                    Accessible.name: txtTurno.text
                }

                // El rival abandonó
                Rectangle {
                    width: parent.width
                    visible: r.estado !== null && r.estado.fase === "abandonada"
                    height: colAband.height + r.f
                    radius: r.f * 0.3
                    color: "#2a0000"
                    border.color: r.cRojo
                    border.width: Math.max(3, r.f * 0.15)
                    Column {
                        id: colAband
                        x: r.m; y: r.f * 0.5
                        width: parent.width - r.m * 2
                        spacing: r.m
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            color: "#ffffff"
                            font.pixelSize: r.f * 1.1
                            font.bold: true
                            text: r.estado && r.estado.fase === "abandonada"
                                  ? (r.estado.abandono === r.yo ? "Abandonaste la partida."
                                     : T.nombre(r.estado, r.estado.abandono) + " abandonó la partida."
                                       + (r.estado.ganador === r.yo ? " ¡Ganaste vos!" : ""))
                                  : ""
                        }
                        BotonG {
                            width: parent.width
                            visible: r.rol === "anfitrion" && r.estado !== null && r.estado.abandono !== r.yo
                            text: "Esperar otro rival en esta mesa"
                            borde: r.cVerde
                            onClicked: r.partidaNueva()
                        }
                        BotonG {
                            width: parent.width
                            text: "Volver al inicio"
                            onClicked: r.salir()
                        }
                    }
                }

                // Lo último que pasó
                Text {
                    width: parent.width
                    visible: r.estado !== null && r.estado.fase !== "esperando" && r.estado.mensaje !== ""
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2            // completo en el Historial
                    elide: Text.ElideRight
                    color: r.cAmarillo
                    font.pixelSize: r.f * 0.8
                    font.bold: true
                    text: r.estado ? r.estado.mensaje : ""
                }

                // Botones de cantos y respuestas
                Flow {
                    width: parent.width
                    spacing: r.m * 0.6
                    Repeater {
                        model: r.accionesVista
                        BotonG {
                            required property var modelData
                            text: modelData.texto
                            borde: modelData.accion === "quiero" || modelData.accion === "mostrar" ? r.cVerde
                                 : (modelData.accion === "noquiero" || modelData.accion === "mazo" ? r.cRojo
                                 : (["truco", "envido", "flor", "contraflor", "achico", "mentir"].indexOf(modelData.accion) >= 0 ? r.cAmarillo : "#ffffff"))
                            onClicked: {
                                if (modelData.accion === "mentir") r.mentirAbierto = true
                                else r.hacer({ accion: modelData.accion, canto: modelData.canto })
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: r.estado !== null && r.yo < 0 && r.estado.jugadores.length >= 2
                    wrapMode: Text.WordWrap
                    color: "#e0e0e0"
                    font.pixelSize: r.f * 0.8
                    font.bold: true
                    text: "La mesa está completa: estás mirando."
                }
            }
        }
    }

    // ---------- Menú ----------
    Rectangle {
        visible: r.menuAbierto && r.rol !== ""
        anchors.fill: parent
        color: "#e6000000"
        z: 10
        MouseArea { anchors.fill: parent; onClicked: { r.menuAbierto = false; r.confirmarAbandono = false } }
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - r.f * 2, r.f * 20)
            spacing: r.m * 1.5
            Text {
                width: parent.width
                visible: r.servidorPropio
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: "#ffffff"
                font.pixelSize: r.f * 0.9
                font.bold: true
                text: "Servidor en este celular: " + r.textoIps()
            }
            BotonG { width: parent.width; text: "Voz: " + (cfg.voz ? "Sí" : "No"); onClicked: cfg.voz = !cfg.voz }
            BotonAcc { width: parent.width }
            BotonG {
                width: parent.width
                text: "Cartas: " + (cfg.imagenes ? "con dibujo" : "simples y grandes")
                onClicked: cfg.imagenes = !cfg.imagenes
            }
            BotonG { width: parent.width; text: "Historial"; onClicked: { r.menuAbierto = false; r.verHistorial = true } }
            BotonG {
                width: parent.width
                visible: r.rol === "anfitrion"
                text: "Empezar partida nueva"
                borde: r.cAmarillo
                onClicked: r.partidaNueva()
            }
            BotonG {
                width: parent.width
                visible: !r.confirmarAbandono
                text: "Abandonar partida"
                borde: r.cRojo
                onClicked: r.confirmarAbandono = true
            }
            Text {
                width: parent.width
                visible: r.confirmarAbandono
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: "#ffffff"
                font.pixelSize: r.f
                font.bold: true
                text: "¿Seguro que querés abandonar? Tu rival va a ganar la partida."
            }
            BotonG {
                width: parent.width
                visible: r.confirmarAbandono
                text: "Sí, abandonar"
                borde: r.cRojo
                onClicked: r.abandonarPartida()
            }
            BotonG {
                width: parent.width
                visible: r.confirmarAbandono
                text: "No, seguir jugando"
                borde: r.cVerde
                onClicked: { r.confirmarAbandono = false; r.menuAbierto = false }
            }
            BotonG { width: parent.width; visible: !r.confirmarAbandono; text: "Salir"; borde: r.cRojo; onClicked: { r.menuAbierto = false; r.pedirSalir() } }
            BotonG { width: parent.width; visible: !r.confirmarAbandono; text: "Volver al juego"; borde: r.cVerde; onClicked: r.menuAbierto = false }
        }
    }

    // ---------- Mentir los tantos ----------
    function opcionMentir() {
        for (let a of acciones) if (a.accion === "mentir") return a
        return null
    }
    Rectangle {
        id: panelMentir
        readonly property var op: r.opcionMentir()
        visible: r.mentirAbierto && op !== null && r.rol !== ""
        onVisibleChanged: if (!visible) r.mentirAbierto = false
        anchors.fill: parent
        color: "#f0000000"
        z: 10
        MouseArea { anchors.fill: parent; onClicked: r.mentirAbierto = false }
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - r.f * 2, r.f * 20)
            spacing: r.m * 1.5
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: "#ffffff"
                font.pixelSize: r.f
                font.bold: true
                text: panelMentir.op && panelMentir.op.mano ? "¿Cuántos decís que tenés?"
                      : "¿Cuántos decís? (tienen que ser más de " + (r.estado ? r.estado.envido.dicho[r.estado.manoDe] : "") + ")"
            }
            Grid {
                id: gridMentir
                width: parent.width
                columns: 4
                spacing: r.m
                Repeater {
                    model: panelMentir.op ? panelMentir.op.valores : []
                    BotonG {
                        required property var modelData
                        width: (gridMentir.width - gridMentir.spacing * 3) / 4
                        text: String(modelData)
                        font.pixelSize: r.f
                        borde: r.cAmarillo
                        Accessible.name: panelMentir.op && panelMentir.op.mano ? "Tengo " + modelData : modelData + " son mejores"
                        onClicked: {
                            r.mentirAbierto = false
                            r.hacer({ accion: "tantos", valor: modelData })
                        }
                    }
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: "#e0e0e0"
                font.pixelSize: r.f * 0.75
                font.bold: true
                text: "Si ganás el envido mintiendo, al final de la mano no vas a poder mostrar los tantos y los puntos son para tu rival."
            }
            BotonG { width: parent.width; text: "Cancelar"; borde: r.cVerde; onClicked: r.mentirAbierto = false }
        }
    }

    // ---------- ¿Querés salir del juego? (gesto Atrás) ----------
    Rectangle {
        visible: r.preguntarSalir
        anchors.fill: parent
        color: "#f5000000"
        z: 20
        MouseArea { anchors.fill: parent }      // no deja tocar lo de abajo
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - r.f * 2, r.f * 20)
            spacing: r.m * 2
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: "#ffffff"
                font.pixelSize: r.f * 1.3
                font.bold: true
                text: "¿Querés salir del juego?"
                property string voz: "¿Querés salir del juego?"
                Accessible.role: Accessible.Heading
                Accessible.name: voz
            }
            BotonG {
                width: parent.width
                text: "Volver al menú de juegos"
                borde: r.cRojo
                onClicked: { r.preguntarSalir = false; r.salirConfirmado() }
            }
            BotonG {
                width: parent.width
                text: "Cerrar todo"
                borde: r.cRojo
                onClicked: { r.preguntarSalir = false; r.cerrarTodo() }
            }
            BotonG {
                width: parent.width
                text: "No, seguir jugando"
                borde: r.cVerde
                onClicked: { r.preguntarSalir = false; r.decir("Seguís en el juego") }
            }
        }
    }

    // ---------- Historial ----------
    Rectangle {
        visible: r.verHistorial && r.rol !== ""
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom
        color: "#000000"
        z: 11
        BotonG {
            id: btnCerrarHist
            x: r.m; y: r.m
            text: "Cerrar historial"
            onClicked: r.verHistorial = false
        }
        ListView {
            anchors.top: btnCerrarHist.bottom
            anchors.topMargin: r.m
            anchors.bottom: parent.bottom
            x: r.m
            width: parent.width - r.m * 2
            clip: true
            spacing: r.m * 0.5
            model: r.estado ? r.estado.historial.slice().reverse() : []
            delegate: Text {
                required property string modelData
                width: ListView.view.width
                wrapMode: Text.WordWrap
                color: "#ffffff"
                font.pixelSize: r.f * 0.85
                font.bold: true
                text: modelData
            }
        }
    }

    // ---------- Componentes ----------
    component Etiqueta: Text {
        color: "#e0e0e0"
        font.pixelSize: r.f * 0.75
        font.bold: true
        wrapMode: Text.WordWrap
        width: parent ? parent.width : implicitWidth
    }

    component BotonG: Button {
        id: bg
        property color borde: "#ffffff"
        // modo exploración: lo que se dice al pasar el dedo y qué hace el doble toque
        property string voz: "Botón, " + (bg.Accessible.name ? bg.Accessible.name : bg.text)
                             + (bg.Accessible.description ? ". " + bg.Accessible.description : "")
        function activar() { if (bg.enabled && bg.visible) bg.clicked() }
        font.pixelSize: r.f * 0.8
        font.bold: true
        padding: r.f * 0.25
        leftPadding: r.f * 0.6
        rightPadding: r.f * 0.6
        contentItem: Text {
            text: bg.text
            font: bg.font
            color: bg.enabled ? "#ffffff" : "#808080"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            Accessible.ignored: true
        }
        background: Rectangle {
            implicitHeight: r.altoBoton
            radius: r.f * 0.3
            color: bg.down ? "#404040" : "#000000"
            border.color: bg.enabled ? bg.borde : "#606060"
            border.width: Math.max(2, r.f * 0.12)
        }
    }

    component CampoG: TextField {
        id: cg
        property string voz: "Campo de texto, " + (cg.Accessible.name ? cg.Accessible.name : cg.placeholderText) + ": " + (cg.text !== "" ? cg.text : "vacío")
                             + ". Tocá dos veces para escribir"
        function activar() {
            cg.forceActiveFocus()
            cg.cursorPosition = cg.text.length
            Qt.inputMethod.show()
            r.hablar("Escribí " + cg.Accessible.name)
        }
        color: "#ffffff"
        font.pixelSize: r.f * 0.85
        font.bold: true
        placeholderTextColor: "#a0a0a0"
        selectionColor: "#ffffff"
        selectedTextColor: "#000000"
        padding: r.f * 0.35
        background: Rectangle {
            implicitHeight: r.f * 2.2
            radius: r.f * 0.25
            color: "#000000"
            border.color: cg.activeFocus ? r.cAmarillo : "#ffffff"
            border.width: cg.activeFocus ? Math.max(3, r.f * 0.18) : Math.max(2, r.f * 0.1)
        }
    }

    // Un fósforo: palito amarillo con la cabeza roja en una punta
    component Fosforo: Item {
        id: fo
        property real largo: 40
        property real grosor: 4
        property real cx: 0
        property real cy: 0
        width: largo
        height: grosor * 2.2
        x: cx - width / 2
        y: cy - height / 2
        Rectangle {
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: fo.largo - fo.grosor
            height: fo.grosor
            radius: fo.grosor * 0.3
            color: "#f0c040"
        }
        Rectangle {
            x: fo.largo - width
            anchors.verticalCenter: parent.verticalCenter
            width: fo.grosor * 2.2
            height: width
            radius: width * 0.5
            color: "#e02020"
        }
        Accessible.ignored: true
    }

    // Cuadrado de 5 fósforos: izquierda, arriba, derecha, abajo y la diagonal
    component Cuadrado: Item {
        id: cu
        property int n: 0
        property real lado: 40
        readonly property real g: Math.max(2, lado * 0.075)
        width: lado
        height: lado
        Rectangle {                     // lugar vacío
            visible: cu.n === 0
            anchors.fill: parent
            anchors.margins: cu.g
            color: "transparent"
            border.color: "#303030"
            border.width: 1
        }
        Fosforo { visible: cu.n >= 1; largo: cu.lado * 0.95; grosor: cu.g; cx: cu.g * 1.1; cy: cu.lado / 2; rotation: -90 }
        Fosforo { visible: cu.n >= 2; largo: cu.lado * 0.95; grosor: cu.g; cx: cu.lado / 2; cy: cu.g * 1.1; rotation: 0 }
        Fosforo { visible: cu.n >= 3; largo: cu.lado * 0.95; grosor: cu.g; cx: cu.lado - cu.g * 1.1; cy: cu.lado / 2; rotation: 90 }
        Fosforo { visible: cu.n >= 4; largo: cu.lado * 0.95; grosor: cu.g; cx: cu.lado / 2; cy: cu.lado - cu.g * 1.1; rotation: 180 }
        Fosforo { visible: cu.n >= 5; largo: cu.lado * 1.2; grosor: cu.g; cx: cu.lado / 2; cy: cu.lado / 2; rotation: -45 }
        Accessible.ignored: true
    }

    // Carta española dibujada (sin imágenes): número grande, palo con dibujo y nombre.
    component CartaV: Rectangle {
        id: cv
        property string carta: ""
        property bool oculta: false
        property real w: r.cartaW
        property color resaltar: "transparent"
        readonly property string p: carta !== "" ? T.palo(carta) : ""
        readonly property color tinta: ({ e: "#1340c0", b: "#1b6e2a", o: "#a87400", c: "#c01818" })[p] || "#000000"
        width: w
        height: w / 0.66
        radius: w * 0.08
        color: oculta ? "#7a1020" : (carta === "" ? "transparent" : "#fffdf5")
        border.color: resaltar.a > 0 ? resaltar : (carta === "" && !oculta ? "#505050" : "#ffffff")
        border.width: resaltar.a > 0 ? Math.max(3, w * 0.06) : Math.max(1, w * 0.02)

        // Dorso
        Rectangle {
            visible: cv.oculta
            anchors.fill: parent
            anchors.margins: cv.w * 0.1
            radius: cv.radius * 0.6
            color: "transparent"
            border.color: "#f0c040"
            border.width: Math.max(1, cv.w * 0.03)
        }
        // Frente con la imagen de imgs/ y el número grande encima
        Image {
            id: img
            anchors.fill: parent
            anchors.margins: cv.border.width
            visible: cfg.imagenes && !cv.oculta && cv.carta !== "" && status === Image.Ready
            source: cfg.imagenes && cv.carta !== "" ? Qt.resolvedUrl("../imgs/" + cv.carta + ".png") : ""
            fillMode: Image.Stretch
            smooth: true
            mipmap: true
            Accessible.ignored: true
        }
        Rectangle {
            visible: img.visible
            x: cv.width - width - cv.border.width
            y: cv.border.width
            width: Math.max(numImg.implicitWidth + cv.w * 0.075, cv.w * 0.315)
            height: numImg.implicitHeight
            radius: cv.radius * 0.6
            color: "#fffdf5"
            border.color: cv.tinta
            border.width: Math.max(1, cv.w * 0.025)
            Text {
                id: numImg
                anchors.centerIn: parent
                text: cv.carta !== "" ? T.numero(cv.carta) : ""
                color: cv.tinta
                font.pixelSize: cv.height * 0.15
                font.bold: true
                Accessible.ignored: true
            }
        }
        // Frente simple: número enorme, dibujo del palo y su nombre
        Column {
            visible: !cv.oculta && cv.carta !== "" && !img.visible
            anchors.centerIn: parent
            spacing: 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cv.carta !== "" ? T.numero(cv.carta) : ""
                color: cv.tinta
                font.pixelSize: cv.height * 0.36
                font.bold: true
                Accessible.ignored: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ({ e: "⚔️", b: "🪵", o: "🪙", c: "🏆" })[cv.p] || ""
                font.pixelSize: cv.height * 0.2
                Accessible.ignored: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: cv.p !== "" ? T.NOMBRE_PALO[cv.p].toUpperCase() : ""
                color: cv.tinta
                font.pixelSize: cv.height * 0.11
                font.bold: true
                Accessible.ignored: true
            }
        }
        Accessible.role: Accessible.StaticText
        Accessible.ignored: !r.acc
        Accessible.focusable: r.acc
        Accessible.name: oculta ? "Carta boca abajo" : (carta !== "" ? T.nombreCarta(carta) : "Lugar vacío")
    }

    // Sí/No del modo accesibilidad (en el inicio y en el menú)
    component BotonAcc: BotonG {
        text: "Modo accesibilidad: " + (r.acc ? "Sí" : "No")
        borde: r.acc ? r.cVerde : "#ffffff"
        onClicked: {
            cfg.accesible = r.acc ? 0 : 1
            if (r.acc) r.hablar("Modo accesibilidad activado. Pasá el dedo por la pantalla para escuchar qué hay. Tocá dos veces para jugar una carta o apretar un botón. Con dos dedos se desplaza la pantalla")
            else r.hablar("Modo accesibilidad desactivado")
        }
        Accessible.name: "Modo accesibilidad para TalkBack: " + (r.acc ? "activado" : "desactivado")
        Accessible.description: "Doble toque para " + (r.acc ? "desactivarlo" : "activarlo")
    }

    DialogoInvitado { id: dlgInvitado; fs: r.f; onCrear: (i) => dlgInvitado.porInternet ? r.crearMesa(false, i) : r.crearServidor(i) }
    AvisoEnlace { id: avisoEnlace; fs: r.f; avisos: pushOver; onDijo: (t) => { if (r.acc) r.hablar(t) } }

    // Audios de hasta 30 segundos entre los jugadores
    AudioMesa {
        id: audiosMesa
        z: 45
        fs: r.f
        vision: r.acc
        juego: "truco"
        enRed: r.rol !== ""
        conectado: r.conectado
        servidor: r.servidorPropio ? "" : cfg.servidor
        uid: cfg.uid
        nombre: (cfg.nombre, r.miNombre())
        enviar: (o) => r.enviar(o)
        onDijo: (t) => r.decir(t)
    }

    function pedirDedo() { exploracion.pedirDedo() }      // lo llama main.qml
    // Encima de todo (z 50). raiz es la app entera: hijoEn() saltea la propia capa.
    Exploracion {
        id: exploracion
        activo: r.acc
        raiz: r
        principal: r
        fs: r.f
    }

    Component.onCompleted: {
        aplicarNombreJugador()
        if (cfg.uid === "") cfg.uid = Date.now().toString(36) + Math.random().toString(36).slice(2, 10)
        crearVoz()
    }
}
