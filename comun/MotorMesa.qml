import QtQuick
import QtCore
import QtWebSockets
import "Mesa.js" as M
import "Enlace.js" as Enlace

// Motor común de los juegos de cartas (La Escoba, La Mosca, Chinchón, Desconfío):
// la partida, la conexión y la voz. Sin interfaz. Es una copia generalizada del
// motor del jodete: lo mismo, pero las reglas vienen en "reglas" (el objeto que
// devuelve reglas() del archivo .js de cada juego) y "juego" es el nombre corto.
//
// El que crea la mesa es el ANFITRIÓN (tiene las reglas, reparte, hace jugar a las
// compus y manda el estado). Los demás solo mandan lo que quieren hacer.
//   invitado  -> {"app":"<juego>","t":"unirse","uid","nombre"}
//   invitado  -> {"app":"<juego>","t":"accion","uid","accion":{…}}
//   anfitrión -> {"app":"<juego>","t":"estado","host","estado":{…}}
//   pantalla  -> {"app":"<juego>","t":"mirar"}: solo muestra la mesa (Mesa de Burako)
//   anfitrión -> {"app":"<juego>","t":"error","para","texto"}
// Sala de jsonwss: /<juego>-<mesa>. Modo "solo": contra las compus, sin red.

Item {
    id: mo
    visible: false

    property string rol: ""             // "" | "anfitrion" | "invitado"
    property bool solo: false           // anfitrión sin red (contra las compus)
    property var est: null              // estado de trabajo (solo el anfitrión)
    property var estado: null           // estado que se muestra
    property string hostUid: ""
    property string error: ""
    property var voz: null
    property bool servidorPropio: false
    property string versionServidor: ""
    property bool porInternet: false    // la mesa que creó este celular está en el servidor de internet
    property var invitado: null         // {nombre, noVidente}: para quién es el servidor propio
    property var clientesSrv: []
    readonly property int puertoPropio: 8765
    property bool vozActiva: true
    property int pausaCpu: 1600         // cuánto tarda la compu en jugar (más en el modo no vidente, para escuchar)

    readonly property bool conectado: solo || ws.status === WebSocket.Open
    readonly property bool conectando: !solo && ws.status === WebSocket.Connecting
    readonly property bool hayRunik: typeof accesibilidad !== "undefined"
    readonly property bool hayTalkback: hayRunik && accesibilidad.talkback === true
    readonly property int yo: estado ? M.indiceDe(estado, cfg.uid) : -1
    property alias cfg: ajustes
    property alias avisos: pushOver     // el enlace de la mesa: copiado, compartir() y publicado
    property string juego: ""
    property var reglas: null
    property string nombreJugador: ""   // el nombre que se eligió en el menú de Juegos

    property string categoria: "runik-" + juego     // de los ajustes
    property bool mirando: false        // solo muestra la mesa, no se sienta: la Mesa de Burako de la tele
    property bool sinAviso: false       // no arma ni manda el enlace para invitar
    property double vioMesa: 0          // cuándo dio señales la última pantalla que solo mira
    property var audios: null           // el AudioMesa de la pantalla
    signal errorRecibido(string texto)

    Settings {
        id: ajustes
        category: mo.categoria
        property string servidor: "ws://192.168.1.12:8765"
        property string nombre: ""
        property string mesa: "1"
        property string codigo: ""       // se agrega al nombre de la mesa por internet
        property string uid: ""
        property int compus: 1
        property int limite: 0       // la opción de la partida (0 = la primera de reglas.LIMITES)
        property bool imagenes: true
        property bool voz: true
        property bool autoBuscar: true
    }

    // ---------- Servidor propio (hace lo mismo que jsonwss) ----------
    WebSocketServer {
        id: srv
        host: "0.0.0.0"
        port: mo.puertoPropio
        listen: mo.servidorPropio
        accept: true
        onClientConnected: (c) => {
            mo.clientesSrv = mo.clientesSrv.concat([c])
            c.textMessageReceived.connect((msg) => {
                let sala = mo.salaDe(c)
                for (let o of mo.clientesSrv)
                    if (o !== c && mo.salaDe(o) === sala && o.status === WebSocket.Open) o.sendTextMessage(msg)
            })
            c.statusChanged.connect(() => {
                if (c.status === WebSocket.Closed || c.status === WebSocket.Error)
                    mo.clientesSrv = mo.clientesSrv.filter(o => o !== c)
            })
        }
        onErrorStringChanged: if (errorString !== "") mo.mostrarError("No se pudo crear el servidor: " + errorString)
    }

    PushOver { id: pushOver }      // avisa por Pushover, copia y publica el enlace de la mesa
    WebSocket {
        id: ws
        active: false
        onStatusChanged: {
            if (status === WebSocket.Open) {
                mo.error = ""
                // El servidor propio ya contesta: se avisa a qué dirección conectarse
                if (mo.rol === "anfitrion" && !mo.sinAviso && (mo.servidorPropio || mo.porInternet))
                    pushOver.avisarServidor(mo.juego, mo.miNombre(), mo.nombreMesa(), mo.misIps(), mo.puertoPropio, mo.invitado,
                                            mo.porInternet ? Enlace.SERVIDOR_INTERNET : "")
                if (mo.rol === "anfitrion") mo.publicar()
                else mo.pedirLugar()
            } else if (status === WebSocket.Error) {
                mo.error = "Error de conexión"
            }
        }
        onTextMessageReceived: (msg) => mo.recibir(msg)
    }
    Timer {
        interval: 4000
        repeat: true
        running: mo.rol !== "" && !mo.solo && !mo.conectado && ws.status !== WebSocket.Connecting
        onTriggered: { ws.active = false; ws.active = true }
    }
    Timer {
        interval: 10000
        running: ws.status === WebSocket.Connecting
        onTriggered: {
            mo.mostrarError(cfg.servidor.indexOf("wss://") === 0 ? "El servidor de internet no responde. Fijate que haya internet y que en la PC estén prendidos jsonwss y ngrok"
                           : "El servidor no responde. Fijate que la mesa esté creada y que estén en la misma Wi-Fi")
            ws.active = false
        }
    }
    Timer {     // el anfitrión repite el estado cada 5 s (por si alguien se perdió un mensaje)
        interval: 5000
        repeat: true
        running: mo.rol === "anfitrion" && !mo.solo && mo.conectado
        onTriggered: { mo.prepararEstado(); mo.enviar({ t: "estado", host: cfg.uid, estado: mo.est }) }
    }
    Timer {
        interval: 3000
        repeat: true
        running: mo.rol === "invitado" && mo.conectado && mo.yo < 0 && !(mo.estado && mo.estado.fase !== "esperando")
        onTriggered: mo.pedirLugar()
    }
    // Las compus juegan (solo el anfitrión)
    // (las condiciones miran "estado", que se reemplaza en cada publicar(); "est" se modifica en el lugar)
    Timer {
        id: tCpu
        interval: mo.pausaCpu
        repeat: true
        running: mo.rol === "anfitrion" && mo.estado !== null && mo.estado.fase === "jugando"
                 && M.esCpu(mo.estado, mo.estado.turno)
        onTriggered: {
            if (!mo.est || mo.est.fase !== "jugando" || !M.esCpu(mo.est, mo.est.turno)) return
            let a = mo.reglas.cpu(mo.est, mo.est.turno)
            if (a) {
                let err = M.aplicar(mo.reglas, mo.est, mo.est.turno, a)
                if (err) console.log("compu " + mo.juego + ": " + err + " " + JSON.stringify(a))
                mo.publicar()
            }
        }
    }
    // Entre todas compus, la mano siguiente sola
    Timer {
        interval: 6000
        repeat: true
        running: mo.rol === "anfitrion" && mo.estado !== null && mo.estado.fase === "finMano"
                 && mo.estado.jugadores.every(j => j.cpu)
        onTriggered: { if (mo.est && mo.est.fase === "finMano") { M.aplicar(mo.reglas, mo.est, 0, { accion: "siguiente" }); mo.publicar() } }
    }

    function urlSala() {
        let s = cfg.servidor.trim().replace(/\/+$/, "")
        if (servidorPropio) s = "ws://127.0.0.1:" + puertoPropio
        if (s.indexOf("ws://") !== 0 && s.indexOf("wss://") !== 0) s = "ws://" + s
        if (s.indexOf("ws://") === 0 && !/:\d+$/.test(s)) s += ":" + puertoPropio
        return s + "/" + juego + "-" + nombreMesa()
    }
    function salaDe(c) {
        try {
            let u = String(c.url)
            let k = u.indexOf("/", u.indexOf("//") + 2)
            return k >= 0 ? u.slice(k) : ""
        } catch (e) { return "" }
    }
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
        return a.length ? a.join(" o ") : "no se encontró la IP, fijate que esté prendido el Wi-Fi"
    }
    function ipHablada(ip) { return String(ip).split(".").join(" punto ") }
    function ipsHabladas() {
        let a = misIps()
        return a.length ? a.map(ipHablada).join(", o ") : textoIps()
    }
    // La mesa va en el servidor de internet (jsonwss de la PC publicado con ngrok)
    function prepararInternet() {
        if (!cfg.codigo) cfg.codigo = Enlace.nuevoCodigo()
        cfg.servidor = Enlace.SERVIDOR_INTERNET
    }
    function nombreMesa() {
        let n = cfg.mesa.trim().toLowerCase().replace(/[^a-z0-9]+/g, "-")
        if (n === "") n = "1"
        return porInternet ? Enlace.mesaInternet(n, cfg.codigo) : n
    }
    // El nombre: el del menú de Juegos, si no el guardado en este juego, si no "Jugador"
    function miNombre() {
        let n = nombreJugador.trim()
        if (n === "") n = String(cfg.nombre || "").trim()
        return (n !== "" ? n : "Jugador").slice(0, 20)
    }
    function limite() {
        let L = reglas ? reglas.LIMITES : []
        if (!L || !L.length) return 0
        return L.indexOf(cfg.limite) >= 0 ? cfg.limite : L[0]
    }
    function servidorHablado() {
        let s = cfg.servidor.trim().replace(/^wss?:\/\//, "")
        return s.replace(/\./g, " punto ").replace(/:/g, " puerto ")
    }

    // ---------- Búsqueda automática del servidor en la red (como Truco Visión) ----------
    property bool buscando: false
    property var sondas: []
    property var alEncontrar: null
    function ipsDeRed() {
        let mias = misIps()
        let redes = []
        for (let ip of mias) {
            let m = /^(\d+)\.(\d+)\.(\d+)\.(\d+)$/.exec(ip)
            if (m && m[1] !== "127") {
                let base = m[1] + "." + m[2] + "." + m[3]
                if (redes.indexOf(base) < 0) redes.push(base)
            }
        }
        let L = []
        for (let b of redes.slice(0, 2))
            for (let i = 1; i < 255; i++) {
                let ip = b + "." + i
                if (mias.indexOf(ip) < 0) L.push(ip)
            }
        return L
    }
    // luego(ip o null, texto)
    function buscarServidor(luego) {
        if (buscando) return
        let L = ipsDeRed()
        if (!L.length) { luego(null, "No encontré la red Wi-Fi de este celular. Fijate que esté prendido el Wi-Fi"); return }
        buscando = true
        alEncontrar = luego
        hablar("Buscando un servidor de " + reglas.NOMBRE + " en tu red. Esperá unos segundos")
        let S = []
        for (let ip of L) {
            try {
                let so = Qt.createQmlObject("import QtWebSockets; WebSocket { property string ip: \"\"; property var est: null; property bool abierto: false }", mo, "sonda")
                so.ip = ip
                so.statusChanged.connect(() => { if (so.status === WebSocket.Open) so.abierto = true })
                so.textMessageReceived.connect((msg) => {
                    try {
                        let d = JSON.parse(msg)
                        if (d && d.app === mo.juego && d.t === "estado" && d.estado && d.estado.jugadores) {
                            so.est = d.estado
                            tEsperaEstado.interval = 300
                            tEsperaEstado.restart()
                        }
                    } catch (e) {}
                })
                so.url = "ws://" + ip + ":" + puertoPropio + "/" + juego + "-" + nombreMesa()
                so.active = true
                S.push(so)
            } catch (e) {}
        }
        sondas = S
        tConectarSondas.restart()
    }
    Timer {
        id: tConectarSondas
        interval: 4000
        onTriggered: {
            let abiertas = mo.sondas.filter(so => so.abierto)
            for (let so of mo.sondas) if (!so.abierto) { try { so.active = false; so.destroy() } catch (e) {} }
            mo.sondas = abiertas
            if (!abiertas.length) { mo.terminarBusqueda(); return }
            mo.hablar("Encontré un servidor. Buscando la mesa " + cfg.mesa)
            tEsperaEstado.interval = 6000
            tEsperaEstado.restart()
        }
    }
    Timer { id: tEsperaEstado; interval: 6000; onTriggered: mo.terminarBusqueda() }
    function terminarBusqueda() {
        tConectarSondas.stop()
        tEsperaEstado.stop()
        let S = sondas
        let elegir = (f) => { for (let so of S) if (f(so)) return so; return null }
        let mia = elegir(so => so.est && M.indiceDe(so.est, cfg.uid) >= 0)
        let libre = elegir(so => so.est && so.est.fase === "esperando" && so.est.jugadores.length < reglas.MAX_JUGADORES)
        let conMesa = elegir(so => so.est !== null)
        let so = mia || libre || conMesa || (S.length ? S[0] : null)
        let ip = so ? so.ip : ""
        let t
        if (!so) t = "No encontré ningún servidor de " + reglas.NOMBRE + " en tu red. Fijate que la otra persona haya creado la mesa y que estén en la misma Wi-Fi"
        else if (mia) t = "Encontré tu partida en " + ipHablada(ip)
        else if (libre) t = "Encontré la mesa " + cfg.mesa + " esperando jugadores, en " + ipHablada(ip)
        else if (conMesa) t = "Encontré la mesa " + cfg.mesa + " en " + ipHablada(ip) + ", pero ya empezó"
        else t = "Encontré un servidor en " + ipHablada(ip) + ", pero todavía no tiene la mesa " + cfg.mesa
        for (let x of S) { try { x.active = false; x.destroy() } catch (e) {} }
        sondas = []
        buscando = false
        let f = alEncontrar
        alEncontrar = null
        if (f) f(so ? ip : null, t)
    }
    function unirmeBuscando() {
        if (!cfg.autoBuscar) { unirme(); return }
        buscarServidor((ip, t) => {
            if (ip) { cfg.servidor = "ws://" + ip + ":" + puertoPropio; unirme(); hablar(t + ". Entrando a la mesa") }
            else mostrarError(t)
        })
    }

    // ---------- Mesa ----------
    function conectar() {
        ws.active = false
        ws.url = urlSala()
        ws.active = true
    }
    function enviar(obj) {
        if (solo || ws.status !== WebSocket.Open) return
        obj.app = juego
        obj.mesa = nombreMesa()
        obj.v = Enlace.VERSION
        ws.sendTextMessage(JSON.stringify(obj))
    }
    function pedirLugar() {
        if (mirando) { enviar({ t: "mirar" }); return }
        enviar({ t: "unirse", uid: cfg.uid, nombre: miNombre() })
    }
    Timer { interval: 8000; repeat: true; running: mo.mirando && mo.rol === "invitado" && mo.conectado; onTriggered: mo.pedirLugar() }

    // modo: "solo" | "propio" | "jsonwss"
    function crearMesa(modo, paraInvitado) {
        invitado = modo !== "solo" && paraInvitado ? paraInvitado : null
        solo = modo === "solo"
        servidorPropio = modo === "propio"
        porInternet = modo === "jsonwss"
        if (porInternet) prepararInternet()
        est = M.nuevaPartida(juego, limite())
        M.agregarJugador(reglas, est, cfg.uid, miNombre(), false)
        rol = "anfitrion"
        hostUid = cfg.uid
        if (solo) {
            let n = Math.max(1, Math.min(reglas.MAX_JUGADORES - 1, cfg.compus))
            for (let k = 0; k < n; k++) M.agregarCpu(reglas, est)
            M.aplicar(reglas, est, 0, { accion: "empezar" })
            publicar()
        } else {
            publicar()
            conectar()
        }
    }
    // Llamado por Juegos cuando llega un enlace con servidor (y mesa)
    function entrarDesdeEnlace(servidor, mesa) {
        if (servidor) cfg.servidor = servidor
        if (mesa) cfg.mesa = mesa
        hablar("Entrando a la mesa " + cfg.mesa + " del servidor " + servidorHablado())
        unirme()
    }
    function unirme() {
        solo = false
        servidorPropio = false
        porInternet = false
        estado = null
        rol = "invitado"
        conectar()
    }
    function salir() {
        rol = ""
        solo = false
        ws.active = false
        for (let c of clientesSrv) { try { c.active = false } catch (e) {} }
        clientesSrv = []
        servidorPropio = false
        porInternet = false
        pushOver.olvidar()
        estado = null
        est = null
        error = ""
    }
    function abandonar() {
        if (estado && yo >= 0 && !solo && estado.fase !== "esperando" && estado.fase !== "abandonada")
            hacer({ accion: "abandonar" })
        Qt.callLater(salir)
    }
    function partidaNueva() {
        if (rol !== "anfitrion") return
        let viejos = est ? est.jugadores.slice() : []
        est = M.nuevaPartida(juego, limite())
        for (let j of viejos) M.agregarJugador(reglas, est, j.uid, j.nombre, j.cpu)
        if (solo) M.aplicar(reglas, est, 0, { accion: "empezar" })
        publicar()
    }
    // Lo que cambia solo con el paso del tiempo (la ruleta: cuánto queda)
    function prepararEstado() { if (est && reglas && typeof reglas.antesDePublicar === "function") reglas.antesDePublicar(est) }
    function publicar() {
        if (!est) return
        prepararEstado()
        estado = JSON.parse(JSON.stringify(est))
        enviar({ t: "estado", host: cfg.uid, estado: est })
    }
    function hacer(accion) {
        if (rol === "anfitrion") {
            let err = M.aplicar(reglas, est, yo, accion)
            if (err !== "") mostrarError(err)
            publicar()
        } else {
            enviar({ t: "accion", uid: cfg.uid, accion: accion })
        }
    }
    function agregarCpu() {
        if (rol !== "anfitrion") return
        let err = M.agregarCpu(reglas, est)
        if (err) mostrarError(err)
        publicar()
    }
    function quitarCpu() {
        if (rol !== "anfitrion") return
        let err = M.quitarCpu(reglas, est)
        if (err) mostrarError(err)
        publicar()
    }
    function recibir(msg) {
        let d
        try { d = JSON.parse(msg) } catch (e) { return }
        if (!d || typeof d !== "object" || d.app !== juego) return
        if (d.t === "audio") { if (audios && rol !== "") audios.recibir(d); return }
        if (rol === "anfitrion") {
            if (d.t === "unirse" && typeof d.uid === "string" && d.uid !== cfg.uid) {
                pushOver.llegoInvitado()
                let i = M.agregarJugador(reglas, est, d.uid, String(d.nombre || "Jugador").slice(0, 20), false)
                if (i < 0) enviar({ t: "error", para: d.uid, texto: "La mesa está llena o ya empezó. Vas a quedar mirando" })
                publicar()
            } else if (d.t === "mirar") {
                vioMesa = Date.now()
                publicar()
            } else if (d.t === "accion" && typeof d.uid === "string") {
                let i = M.indiceDe(est, d.uid)
                if (i < 0) return
                let err = M.aplicar(reglas, est, i, d.accion)
                if (err !== "") enviar({ t: "error", para: d.uid, texto: err })
                publicar()
            } else if (d.t === "estado" && d.host !== cfg.uid) {
                mostrarError("Otra persona ya abrió la mesa " + nombreMesa() + ". Salí y usá otro nombre de mesa, o unite a esa")
            }
        } else if (rol === "invitado") {
            if (d.t === "estado" && d.estado && d.estado.jugadores) {
                hostUid = d.host
                if (!estado || d.estado.partida !== estado.partida || d.estado.version !== estado.version)
                    estado = d.estado
                versionServidor = String(d.v || "")
            } else if (d.t === "error" && d.para === cfg.uid) {
                mostrarError(d.texto)
            }
        }
    }
    function mostrarError(t) {
        error = t
        errorRecibido(t)
    }

    // ---------- Voz ----------
    function crearVoz() {
        try {
            voz = Qt.createQmlObject("import QtQuick; import QtTextToSpeech; TextToSpeech { }", mo, "voz")
            try { voz.locale = Qt.locale("es_AR") } catch (e) {}
        } catch (e) { voz = null }
    }
    // Por el mejor medio: TalkBack, la voz de Runik o Qt Text to Speech
    function hablar(t) {
        if (!t || !vozActiva) return
        if (audios && audios.retener(t)) return
        if (hayTalkback) { try { accesibilidad.anunciar(t); return } catch (e) {} }
        if (hayRunik && typeof accesibilidad.decir === "function") { try { accesibilidad.decir(t); return } catch (e) {} }
        if (voz) { try { voz.stop(); voz.say(t); return } catch (e) {} }
    }
    function vibrar(ms) {
        try { if (typeof dispositivo !== "undefined") dispositivo.vibrar(ms) } catch (e) {}
    }

    Component.onCompleted: {
        if (cfg.uid === "") cfg.uid = Date.now().toString(36) + Math.random().toString(36).slice(2, 10)
        crearVoz()
    }
}
