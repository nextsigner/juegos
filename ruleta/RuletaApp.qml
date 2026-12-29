import QtQuick
import QtQuick.Controls
import QtCore
import "../comun"
import "Ruleta.js" as T

// RULETA (solo para videntes). Cada jugador apuesta en el paño de su celular, con sus fichas. El que creó la mesa
// tiene el botón GIRAR. La rueda y el paño con las apuestas de todos se ven en la tele (MesaTv.qml, comun/Tele.qml);
// sin tele, la rueda aparece en cada celular cuando gira.
Item {
    id: r
    anchors.fill: parent
    property string nombreJugador: ""
    property real fs: 16
    readonly property real f: fs * 1.6
    readonly property real m: f * 0.4
    readonly property var reglas: T.reglas()

    MotorMesa {
        id: mo
        audios: audiosMesa
        juego: "ruleta"
        reglas: r.reglas
        nombreJugador: r.nombreJugador
        // Suelen estar todos en la misma habitación: habla solo el celular que creó la mesa
        vozActiva: mo.rol === "invitado" ? local.vozInvitado : mo.cfg.voz
        onErrorRecibido: (t) => r.avisar(t)
    }
    Settings { id: local; category: "runik-ruleta-pantalla"; property bool vozInvitado: false; property bool rueda: true }
    readonly property var cfg: mo.cfg
    readonly property bool enMesa: mo.rol !== ""        // main.qml no revisa el portapapeles durante una partida
    function entrarDesdeEnlace(servidor, mesa) { mo.entrarDesdeEnlace(servidor, mesa) }
    readonly property var e: mo.estado
    readonly property int yo: mo.yo
    readonly property bool anfitrion: mo.rol === "anfitrion"
    readonly property bool jugando: e !== null && e.fase === "jugando"
    readonly property bool sentado: jugando && yo >= 0
    readonly property bool puedeApostar: sentado && !e.girando && !e.fuera[yo]
    readonly property int saldo: sentado ? e.saldos[yo] : 0
    readonly property int puesto: sentado ? T.apostado(e, yo) : 0
    readonly property var misFichas: T.fichas(saldo)
    property int ficha: 5               // la elegida
    property string modo: "n"           // n pleno, s caballo, l calle, q cuadro, x línea
    property int previo: -1             // el primer número de un caballo
    property bool sacando: false
    property double vence: 0
    property double ahora: 0
    property bool verRueda: false
    property int ultimoAviso: -1
    property int ultimaBola: 0          // la última que ya se mostró
    property bool eligiendoModo: false
    property bool verPosiciones: false
    property bool verMenu: false
    property bool verReglas: false
    property bool preguntarSalir: false
    property string toast: ""

    signal salirConfirmado()
    signal cerrarTodo()                 // cierra Juegos y Runik
    signal verMesa(string servidor, string mesa)    // este equipo pasa a mostrar la mesa, sin jugar

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#1d4d2c"
    readonly property color cRojo: "#5a1d1d"
    readonly property color cGris: "#2a2a2a"

    function avisar(t) { toast = t; tToast.restart() }
    Timer { id: tToast; interval: 3500; onTriggered: r.toast = "" }

    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (avisoEnlace.visible) { avisoEnlace.cerrar(); return }
        if (tele.visible) { tele.visible = false; return }
        if (eligiendoModo) { eligiendoModo = false; return }
        if (verPosiciones) { verPosiciones = false; return }
        if (verReglas) { verReglas = false; return }
        if (verMenu) { verMenu = false; return }
        if (preguntarSalir) { preguntarSalir = false; return }
        if (mo.rol === "") { r.salirConfirmado(); return }
        preguntarSalir = true
    }
    // El que se va no corta la partida de los demás, salvo que sea el que creó la mesa
    function irse(luego) {
        preguntarSalir = false
        if (anfitrion) mo.abandonar()
        else { if (sentado && !e.fuera[yo]) mo.hacer({ accion: "retirarse" }); Qt.callLater(mo.salir) }
        if (luego) luego()
    }

    readonly property bool enPartida: mo.rol !== ""
    onEnPartidaChanged: if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = enPartida
    Connections {
        target: mo
        function onEstadoChanged() {
            let e = mo.estado
            if (!e) { r.ultimoAviso = -1; r.verRueda = false; return }
            if (e.fase === "jugando") { r.ahora = Date.now(); r.vence = r.ahora + e.quedan }
            if (e.aviso && e.aviso.n !== r.ultimoAviso) {
                r.ultimoAviso = e.aviso.n
                if (e.aviso.texto && !audiosMesa.guardar(e.aviso.texto)) mo.hablar(e.aviso.texto)
            }
            if (!e.giro) { r.ultimaBola = 0; return }
            if (e.giro.id === 0) r.ultimaBola = 0
            if (e.girando) { r.previo = -1; r.sacando = false; tRueda.stop(); if (local.rueda) r.verRueda = true }
            else if (e.giro.id !== r.ultimaBola) {
                r.ultimaBola = e.giro.id
                if (r.yo >= 0 && e.netos[r.yo] > 0) mo.vibrar(500)
                tRueda.restart()
            }
            if (r.ficha > r.saldo) r.elegirFicha()
        }
    }
    Timer { id: tRueda; interval: 3000; onTriggered: r.verRueda = false }
    Timer { interval: 500; repeat: true; running: r.jugando; onTriggered: r.ahora = Date.now() }
    // Lo que hace solo el que creó la mesa: pagar cuando la bola cayó, y cortar cuando se termina el tiempo
    Timer { interval: T.DURA_GIRO + 700; running: r.anfitrion && r.jugando && r.e.girando; onTriggered: mo.hacer({ accion: "pagar" }) }
    Timer { interval: 1000; repeat: true; running: r.anfitrion && r.jugando && !r.e.girando && !r.e.ultima
            onTriggered: if (mo.est && Date.now() >= mo.est.finHost) mo.hacer({ accion: "tiempo" }) }
    Timer { interval: 30000; running: r.anfitrion && r.jugando && r.e.ultima && !r.e.girando; onTriggered: r.girar(true) }     // la última bola no espera para siempre

    // ---------- Apostar ----------
    function elegirFicha() {        // la más grande que alcanza, hasta la que estaba elegida
        let L = T.VALORES.filter(v => v <= saldo && v <= ficha)
        if (L.length) ficha = L[L.length - 1]
    }
    function tocarPano(id) {
        if (!sentado) return
        if (e.fuera[yo]) { avisar("Te quedaste sin fichas"); return }
        if (e.girando) { avisar("No va más"); return }
        let num = id.charAt(0) === "n" && id !== "negro" ? Number(id.slice(1)) : -1
        if (num >= 0) {
            let t = T.alTocar(modo, num, previo)
            if (t.falta) { previo = num; avisar("Tocá otro número pegado al " + num); return }
            previo = -1
            if (t.error) { avisar(t.error); return }
            id = t.id
        }
        if (sacando) {
            if (e.apuestas[yo][id]) mo.hacer({ accion: "sacar", id: id })
            else avisar("No tenés fichas en " + T.nombreApuesta(id))
            return
        }
        if (ficha > saldo) { avisar(saldo > 0 ? "No te alcanza: elegí una ficha más chica" : "Ya apostaste todo"); return }
        mo.hacer({ accion: "apostar", id: id, monto: ficha })
    }
    function girar(sola) {
        if (!anfitrion || !jugando || e.girando) return
        if (!e.apuestas.some((A, i) => T.apostado(e, i) > 0)) { if (!sola) avisar("Todavía no apostó nadie"); return }
        mo.hacer({ accion: "girar" })
    }
    function cuantosApostaron() { return e.apuestas.filter((A, i) => T.apostado(e, i) > 0).length + " de " + T.enJuego(e).length }
    function textoEstado() {
        if (!jugando) return ""
        if (e.girando) return "¡NO VA MÁS!"
        if (yo >= 0 && e.fuera[yo]) return "Te quedaste sin fichas. Podés seguir mirando"
        let n = yo >= 0 ? e.netos[yo] : 0
        let s = e.salidos.length ? "Salió " + T.nombreNumero(e.salidos[0]).toUpperCase() + (n > 0 ? ". ¡GANASTE " + n + "!" : n < 0 ? ". Perdiste " + (-n) : "") : "Hagan sus apuestas"
        return (e.ultima ? "¡ÚLTIMA BOLA! " : "") + s
    }

    // ---------- Mesa ----------
    function crear(internet) { mo.sinAviso = false; mo.crearMesa(internet ? "jsonwss" : "propio", null) }
    function contraCompus() {
        mo.sinAviso = true          // con servidor propio igual, para poder verla en la tele
        mo.crearMesa("propio", null)
        for (let k = 0; k < Math.max(1, Math.min(3, cfg.compus)); k++) mo.agregarCpu()
        mo.hacer({ accion: "empezar" })
    }

    Rectangle { anchors.fill: parent; color: "#000000" }

    // ================== INICIO ==================
    Flickable {
        id: inicio
        visible: mo.rol === ""
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom
        contentHeight: colInicio.height + r.f * 2
        clip: true
        Column {
            id: colInicio
            x: r.f * 0.8
            y: r.f * 0.8
            width: inicio.width - r.f * 1.6
            spacing: r.m * 1.5
            Texto { text: "RULETA"; font.pixelSize: r.f * 2; width: parent.width; horizontalAlignment: Text.AlignHCenter }
            Texto { width: parent.width; text: "Jugás como: " + mo.miNombre() + ". El nombre se cambia en el menú de Juegos"; font.pixelSize: r.f * 0.8 }
            Texto { text: "Tiempo de juego:" }
            Row {
                spacing: r.m
                Repeater { model: r.reglas.LIMITES
                    Boton { required property var modelData; width: (colInicio.width - r.m * 2) / 3; texto: r.reglas.textoLimite(modelData); marcado: mo.limite() === modelData; onClick: r.cfg.limite = modelData } }
            }
            Boton { width: parent.width; texto: "CREAR LA MESA EN CASA"; color: r.cVerde; onClick: r.crear(false) }
            Boton { width: parent.width; texto: "CREAR LA MESA POR INTERNET"; onClick: r.crear(true) }
            Boton { width: parent.width; texto: mo.buscando ? "BUSCANDO…" : "UNIRME A LA MESA " + r.cfg.mesa; onClick: if (!mo.buscando) mo.unirmeBuscando() }
            Row {
                spacing: r.m
                Texto { text: "Compus:"; anchors.verticalCenter: parent.verticalCenter }
                Repeater { model: 3
                    Boton { required property int index; width: r.f * 2.6; texto: String(index + 1); marcado: r.cfg.compus === index + 1; onClick: r.cfg.compus = index + 1 } }
            }
            Boton { width: parent.width; texto: "JUGAR CONTRA " + (r.cfg.compus === 1 ? "LA COMPU" : Math.min(3, r.cfg.compus) + " COMPUS"); onClick: r.contraCompus() }
            Boton { width: parent.width; texto: "REGLAS"; onClick: r.verReglas = true }
            Texto { width: parent.width; text: "Mesa y servidor (solo para unirse a mano)"; font.pixelSize: r.f * 0.8 }
            Campo { width: parent.width; text: r.cfg.mesa; inputMethodHints: Qt.ImhNoPredictiveText; onTextChanged: if (activeFocus) r.cfg.mesa = text.trim() !== "" ? text.trim() : "1" }
            Campo { width: parent.width; text: r.cfg.servidor; inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    onTextChanged: if (activeFocus && text.trim() !== "") r.cfg.servidor = text.trim() }
            Boton { width: parent.width; texto: "Buscar el servidor solo: " + (r.cfg.autoBuscar ? "Sí" : "No"); onClick: r.cfg.autoBuscar = !r.cfg.autoBuscar }
            Boton { width: parent.width; texto: "MOSTRAR LA MESA EN ESTE EQUIPO, SIN JUGAR"
                    onClick: {
                        if (mo.buscando) return
                        if (!r.cfg.autoBuscar) { r.verMesa(r.cfg.servidor, r.cfg.mesa); return }
                        mo.buscarServidor((ip, t) => { if (ip) r.verMesa(ip + ":" + mo.puertoPropio, mo.nombreMesa()); else r.avisar(t) })
                    } }
        }
    }

    AvisoEnlace { id: avisoEnlace; fs: r.f; avisos: mo.avisos }
    AudioMesa {     // audios de hasta 30 segundos entre los jugadores
        id: audiosMesa
        z: 250
        fs: r.f
        vision: false
        juego: mo.juego
        enRed: mo.rol !== "" && !mo.solo
        conectado: mo.conectado
        servidor: mo.servidorPropio ? "" : r.cfg.servidor
        uid: r.cfg.uid
        nombre: (r.cfg.nombre, mo.miNombre())
        enviar: (o) => mo.enviar(o)
        onDijo: (t) => mo.hablar(t)
    }

    // ================== MESA ==================
    Item {
        id: mesa
        visible: mo.rol !== "" && !avisoEnlace.visible
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom
        anchors.leftMargin: r.SafeArea.margins.left
        anchors.rightMargin: r.SafeArea.margins.right
        readonly property bool acostada: width > height

        Rectangle {
            id: barra
            width: parent.width
            height: Math.max(txtBarra.height, btnMenu.height) + r.m
            color: "#141414"
            Texto {
                id: txtBarra
                x: r.m
                anchors.verticalCenter: parent.verticalCenter
                width: botonesBarra.x - r.m * 2
                maximumLineCount: 2
                elide: Text.ElideRight
                color: r.jugando && (r.e.ultima || r.vence - r.ahora < 60000) ? "#ff8080" : "#ffffff"
                font.pixelSize: r.jugando ? r.f * 1.3 : r.f
                text: !r.e ? (mo.conectado ? "Buscando la mesa " + mo.nombreMesa() : mo.conectando ? "Conectando…" : "Sin conexión. Reintentando…")
                      : r.e.fase === "esperando" ? "Esperando que empiece" : r.jugando ? (r.e.ultima ? "FIN" : "⏱ " + T.textoTiempo(r.vence - r.ahora)) : ""
            }
            Row {
                id: botonesBarra
                anchors.right: parent.right
                anchors.rightMargin: r.m
                anchors.verticalCenter: parent.verticalCenter
                spacing: r.m
                Boton { visible: audiosMesa.disponible; texto: audiosMesa.textoBoton; color: r.cVerde; onClick: audiosMesa.tocar() }
                Boton { visible: r.jugando; texto: "PUESTOS"; onClick: r.verPosiciones = true }
                Boton { id: btnMenu; texto: "MENÚ"; onClick: r.verMenu = true }
            }
        }

        // ---- Esperando jugadores ----
        Flickable {
            visible: !r.e || r.e.fase === "esperando"
            anchors.top: barra.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            contentHeight: colEspera.height + r.f * 2
            clip: true
            Column {
                id: colEspera
                x: r.f * 0.8
                y: r.m * 2
                width: parent.width - r.f * 1.6
                spacing: r.m * 1.5
                Texto { visible: r.e !== null; width: parent.width; text: "Ruleta a " + (r.e ? r.reglas.textoLimite(r.e.limite) : "") + ". Jugadores:"; font.pixelSize: r.f * 1.2 }
                Repeater {
                    model: r.e ? r.e.jugadores : []
                    Texto { required property var modelData; required property int index; width: colEspera.width; text: "• " + modelData.nombre + (index === r.yo ? " (vos)" : "") }
                }
                Boton { visible: r.anfitrion && r.e !== null && r.e.jugadores.length >= 2; width: parent.width; texto: "EMPEZAR LA PARTIDA"; color: r.cVerde; onClick: mo.hacer({ accion: "empezar" }) }
                BotonTele {}
                Boton { visible: mo.avisos.enlace !== ""; width: parent.width; texto: "INVITAR: COMPARTIR EL ENLACE"; onClick: if (!mo.avisos.compartir()) r.avisar(mo.avisos.copiado ? "El enlace está copiado: pegalo en WhatsApp" : "No se pudo compartir") }
                Row {
                    visible: r.anfitrion
                    spacing: r.m
                    Boton { width: (colEspera.width - r.m) / 2; texto: "+ COMPU"; onClick: mo.agregarCpu() }
                    Boton { width: (colEspera.width - r.m) / 2; texto: "− COMPU"; onClick: mo.quitarCpu() }
                }
                Texto { visible: mo.servidorPropio; width: parent.width; font.pixelSize: r.f * 0.8; color: r.cAmarillo; text: "Los demás abren el enlace, o ponen de servidor: " + mo.textoIps() }
                Texto { visible: mo.rol === "invitado" && r.e !== null; width: parent.width; text: "La partida la empieza el que creó la mesa" }
                Boton { width: parent.width; texto: "SALIR DE LA MESA"; color: r.cRojo; onClick: mo.salir() }
            }
        }

        // ---- El paño ----
        Pano {
            id: pano
            visible: r.jugando
            anchors.top: barra.bottom
            anchors.topMargin: r.m * 0.5
            anchors.bottom: mesa.acostada ? parent.bottom : controles.top
            anchors.bottomMargin: r.m * 0.5
            x: r.m * 0.5
            width: (mesa.acostada ? controles.x : parent.width) - r.m
            acostado: mesa.acostada
            fichas: r.sentado ? T.enPano(r.e, r.yo) : T.enPano(r.e, -1)
            marcado: r.previo
            salio: r.jugando && !r.e.girando && r.e.salidos.length ? r.e.salidos[0] : -1
            onTocado: (id) => r.tocarPano(id)
        }
        // La rueda, mientras gira. Un toque la saca
        Rectangle {
            visible: r.jugando && r.verRueda
            anchors.fill: pano
            z: 10
            color: "#000000"
            Rueda { anchors.fill: parent; anchors.margins: r.m; numero: r.jugando ? r.e.giro.numero : -1; giroId: r.jugando ? r.e.giro.id : 0; girando: r.jugando && r.e.girando }
            MouseArea { anchors.fill: parent; onClicked: r.verRueda = false }
        }

        // ---- Fichas y botones ----
        Column {
            id: controles
            visible: r.jugando
            anchors.right: parent.right
            anchors.rightMargin: r.m * 0.5
            y: mesa.acostada ? barra.height + r.m * 0.5 : parent.height - height - r.m * 0.5
            width: mesa.acostada ? parent.width * 0.4 : parent.width - r.m
            spacing: r.m * 0.5
            Texto {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: r.f * 0.95
                color: r.sentado && !r.e.girando && r.e.netos[r.yo] > 0 ? "#3cff8a" : r.cAmarillo
                text: r.textoEstado()
            }
            Texto { width: parent.width; visible: r.sentado; horizontalAlignment: Text.AlignHCenter; text: "TENÉS " + r.saldo + (r.puesto ? "   APOSTASTE " + r.puesto : "") }
            Row {
                visible: r.sentado && !r.e.fuera[r.yo]
                spacing: r.m * 0.5
                Repeater {
                    model: T.VALORES
                    Rectangle {
                        id: fi
                        required property int modelData
                        readonly property bool elegida: r.ficha === modelData && !r.sacando
                        width: (controles.width - r.m * 0.5 * 5) / 6
                        height: Math.min(width, r.f * 2.5)
                        radius: height / 2
                        opacity: modelData <= r.saldo ? 1 : 0.3
                        color: ({ 5: "#c81414", 10: "#1550d8", 25: "#0a8a30", 50: "#d86a00", 100: "#000000", 500: "#8a1fb0" })[modelData]
                        border.color: elegida ? r.cAmarillo : "#ffffff"
                        border.width: elegida ? 7 : 2
                        Column {
                            anchors.centerIn: parent
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: fi.modelData; color: "#ffffff"; font.pixelSize: fi.height * 0.4; font.bold: true; Accessible.ignored: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "x" + (r.misFichas[fi.modelData] || 0); color: "#ffffff"; font.pixelSize: fi.height * 0.26; font.bold: true; Accessible.ignored: true }
                        }
                        MouseArea { anchors.fill: parent; onClicked: { r.ficha = fi.modelData; r.sacando = false } }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Ficha de " + modelData + (elegida ? ", elegida" : "")
                        Accessible.onPressAction: { r.ficha = modelData; r.sacando = false }
                    }
                }
            }
            Grid {
                id: gb
                visible: r.sentado && !r.e.fuera[r.yo]
                columns: 2
                spacing: r.m * 0.5
                readonly property real ancho: (controles.width - spacing) / 2
                Boton { width: gb.ancho; texto: T.MODOS.filter(x => x.id === r.modo)[0].nombre + " ▾"; marcado: r.modo !== "n"; onClick: r.eligiendoModo = true }
                Boton { width: gb.ancho; texto: r.sacando ? "TOCÁ CUÁL SACAR" : "SACAR UNA"; marcado: r.sacando; color: r.sacando ? r.cRojo : "#1c2a48"; onClick: { r.sacando = !r.sacando; r.previo = -1 } }
                Boton { width: gb.ancho; texto: "REPETIR"; onClick: mo.hacer({ accion: "repetir" }) }
                Boton { width: gb.ancho; texto: "SACAR TODO"; onClick: mo.hacer({ accion: "sacarTodo" }) }
            }
            Rectangle {
                id: bGirar
                visible: r.anfitrion
                readonly property bool listo: r.jugando && !r.e.girando
                width: parent.width
                height: r.f * 2.6
                radius: r.m
                color: !listo ? r.cGris : zg.pressed ? "#ffffff" : r.cAmarillo
                Text { anchors.centerIn: parent; width: parent.width - r.f; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: r.f * 0.6
                       text: !r.jugando ? "" : r.e.girando ? "GIRANDO…" : "GIRAR  (" + r.cuantosApostaron() + ")"
                       color: bGirar.listo ? "#000000" : "#ffffff"; font.pixelSize: r.f * 1.35; font.bold: true; Accessible.ignored: true }
                MouseArea { id: zg; anchors.fill: parent; onClicked: r.girar() }
                Accessible.role: Accessible.Button
                Accessible.name: r.jugando && r.e.girando ? "Girando" : "Girar la ruleta"
                Accessible.onPressAction: r.girar()
            }
        }

        // ---- Fin de la partida ----
        Flickable {
            visible: r.e !== null && (r.e.fase === "finPartida" || r.e.fase === "abandonada")
            anchors.top: barra.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            contentHeight: colFin.height + r.f * 2
            clip: true
            Column {
                id: colFin
                x: r.f * 0.8
                y: r.f * 0.8
                width: parent.width - r.f * 1.6
                spacing: r.m * 1.5
                Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: r.cAmarillo; font.pixelSize: r.f * 1.5; text: r.e ? r.e.resumen : "" }
                Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: r.e !== null && r.e.fase === "finPartida" && r.e.salidos.length > 0
                        text: visible ? "Última bola: " + T.nombreNumero(r.e.salidos[0]) : "" }
                Posiciones { width: parent.width; estado: r.e && r.e.fase === "finPartida" ? r.e : null; yo: r.yo; f: r.f }
                Boton { visible: r.anfitrion; width: parent.width; texto: "JUGAR OTRA PARTIDA"; color: r.cVerde; onClick: mo.partidaNueva() }
                Boton { width: parent.width; texto: "VOLVER AL INICIO"; onClick: mo.salir() }
            }
        }
    }

    // ================== MENÚ Y PREGUNTAS ==================
    Capa {
        visible: r.eligiendoModo
        titulo: "¿Qué apostás al tocar un número?"
        Repeater {
            model: [["n", "PLENO: un número. Paga 35"], ["s", "CABALLO: dos números pegados. Paga 17"], ["l", "CALLE: los tres de la fila. Paga 11"],
                    ["q", "CUADRO: cuatro números. Paga 8"], ["x", "LÍNEA: dos filas, seis números. Paga 5"]]
            Boton { required property var modelData; width: parent.width; texto: modelData[1]; marcado: r.modo === modelData[0]
                    onClick: { r.modo = modelData[0]; r.previo = -1; r.eligiendoModo = false } }
        }
        Texto { width: parent.width; font.pixelSize: r.f * 0.85; text: "Docenas, columnas, rojo, negro, par, impar, 1-18 y 19-36 se tocan directamente en el paño." }
        Boton { width: parent.width; texto: "CANCELAR"; color: r.cGris; onClick: r.eligiendoModo = false }
    }
    Capa {
        visible: r.verPosiciones && r.jugando
        titulo: "Quién va ganando"
        Posiciones { width: parent.width; estado: r.jugando ? r.e : null; yo: r.yo; f: r.f }
        Texto { width: parent.width; text: r.jugando && r.e.salidos.length ? "Últimos números: " + r.e.salidos.join(", ") : "" }
        Boton { width: parent.width; texto: "VOLVER AL JUEGO"; color: r.cVerde; onClick: r.verPosiciones = false }
    }
    Capa {
        visible: r.verMenu
        titulo: "Menú"
        Boton { width: parent.width; texto: "VOLVER AL JUEGO"; color: r.cVerde; onClick: r.verMenu = false }
        BotonTele {}
        Boton { visible: tele.ranura > 0; width: parent.width; texto: "CERRAR LA MESA DE LA TELE"; onClick: { tele.cerrarMesa(); r.verMenu = false } }
        Boton { visible: mo.avisos.enlace !== ""; width: parent.width; texto: "COMPARTIR EL ENLACE DE LA MESA"; onClick: mo.avisos.compartir() }
        Boton { width: parent.width; texto: "VER LA RUEDA EN EL CELULAR: " + (local.rueda ? "SÍ" : "NO"); onClick: { local.rueda = !local.rueda; if (!local.rueda) r.verRueda = false } }
        Boton { width: parent.width; texto: "VOZ: " + (mo.vozActiva ? "SÍ" : "NO")
                onClick: { if (mo.rol === "invitado") local.vozInvitado = !local.vozInvitado; else r.cfg.voz = !r.cfg.voz } }
        Boton { width: parent.width; texto: "REGLAS Y CUÁNTO PAGA"; onClick: r.verReglas = true }
        Boton { width: parent.width; texto: "SALIR"; color: r.cRojo; onClick: { r.verMenu = false; r.preguntarSalir = true } }
    }
    Capa {
        visible: r.preguntarSalir
        titulo: "¿Querés salir de la Ruleta?"
        Texto { width: parent.width; visible: r.jugando && r.yo >= 0; text: r.anfitrion ? "Creaste la mesa: se termina la partida para todos." : "Los demás siguen jugando. No vas a poder volver a esta partida." }
        Boton { width: parent.width; texto: "NO, SEGUIR JUGANDO"; onClick: r.preguntarSalir = false }
        Boton { width: parent.width; texto: "VOLVER AL MENÚ DE JUEGOS"; color: r.cRojo; onClick: r.irse(() => r.salirConfirmado()) }
        Boton { width: parent.width; texto: "CERRAR TODO"; color: r.cRojo; onClick: r.irse(() => r.cerrarTodo()) }
    }
    Capa {
        visible: r.verReglas
        titulo: "Reglas de la Ruleta"
        Boton { width: parent.width; texto: "CERRAR"; onClick: r.verReglas = false }
        Texto { width: parent.width; font.pixelSize: r.f * 0.85; text: T.REGLAS }
    }
    Tele { id: tele; motor: mo; fs: r.f; nombre: "Mesa de Ruleta"; onAviso: (t) => r.avisar(t); onLanzada: r.verMenu = false }
    Rectangle {     // avisos
        visible: r.toast !== ""
        z: 300
        anchors.horizontalCenter: parent.horizontalCenter
        y: r.SafeArea.margins.top + r.f
        width: parent.width * 0.94
        height: txtToast.height + r.f
        radius: r.m
        color: "#000000"
        border.color: "#ff6b6b"
        border.width: 4
        Texto { id: txtToast; anchors.centerIn: parent; width: parent.width - r.f; horizontalAlignment: Text.AlignHCenter; text: r.toast }
        MouseArea { anchors.fill: parent; onClicked: r.toast = "" }
    }

    component Texto: Text { color: "#ffffff"; font.pixelSize: r.f; font.bold: true; wrapMode: Text.WordWrap }
    component Campo: TextField {
        color: "#ffffff"
        font.pixelSize: r.f
        font.bold: true
        background: Rectangle { implicitHeight: r.f * 2.2; color: "#000000"; border.color: "#ffffff"; border.width: 2; radius: r.m * 0.5 }
    }
    component Boton: Rectangle {
        id: b
        property string texto: ""
        property bool marcado: false
        signal click()
        width: tb.implicitWidth + r.f * 1.2
        height: tb.contentHeight + r.f * 0.8
        radius: r.m
        color: "#1c2a48"
        border.color: marcado ? r.cAmarillo : "#ffffff"
        border.width: marcado ? 5 : 2
        opacity: ma.pressed ? 0.7 : 1
        Text { id: tb; anchors.centerIn: parent; width: b.width - r.f * 0.6; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
               text: b.texto; color: "#ffffff"; font.pixelSize: r.f * 0.85; font.bold: true; Accessible.ignored: true }
        MouseArea { id: ma; anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.texto
        Accessible.onPressAction: b.click()
    }
    component Capa: Rectangle {
        id: capa
        property string titulo: ""
        default property alias contenido: colCapa.data
        anchors.fill: parent
        z: 200
        color: "#f4000000"
        MouseArea { anchors.fill: parent }     // no deja tocar lo de abajo
        Flickable {
            anchors.fill: parent
            anchors.topMargin: r.SafeArea.margins.top + r.f
            anchors.bottomMargin: r.SafeArea.margins.bottom + r.f
            contentHeight: colCapa.height
            clip: true
            Column {
                id: colCapa
                x: r.f
                width: capa.width - r.f * 2
                spacing: r.m * 1.5
                Text { width: parent.width; wrapMode: Text.WordWrap; text: capa.titulo; color: "#ffffff"; font.pixelSize: r.f * 1.3; font.bold: true }
            }
        }
    }
    component BotonTele: Boton {
        visible: tele.disponible && r.anfitrion
        width: parent ? parent.width : 100
        color: tele.anda ? "#0a3a1c" : "#5a3a00"
        marcado: true
        texto: tele.anda ? "✓ LA MESA ESTÁ EN LA TELE. Tocá para abrirla otra vez" : "ABRIR LA MESA DE RULETA EN LA TELE"
        onClick: tele.abrir()
    }

    Component.onDestruction: {
        if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = false
        mo.salir()
    }
}
