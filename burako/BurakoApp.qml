import QtQuick
import QtQuick.Controls
import QtCore
import "../comun"
import "../comun/Mesa.js" as M
import "Burako.js" as B

// BURAKO (solo para videntes). En el celular cada jugador tiene su atril y los juegos de su equipo.
// La mesa se ve en la pestaña LA MESA y, si el celular está conectado a una tele como escritorio (Smart Connect),
// en la MESA DE BURAKO: otra ventana de Runik en esa pantalla (MesaTv.qml), que se conecta a la misma partida.
Item {
    id: r
    anchors.fill: parent
    property string nombreJugador: ""
    property real fs: 16
    readonly property real f: fs * 1.6
    readonly property real m: f * 0.4
    readonly property var reglas: B.reglas()

    MotorMesa {
        id: mo
        audios: audiosMesa
        juego: "burako"
        reglas: r.reglas
        nombreJugador: r.nombreJugador
        // Suelen estar todos en la misma habitación: habla solo el celular que creó la mesa
        vozActiva: mo.rol === "invitado" ? local.vozInvitado : mo.cfg.voz
        onErrorRecibido: (t) => r.avisar(t)
    }
    Settings { id: local; category: "runik-burako-atril"; property bool vozInvitado: false; property string orden: "color" }
    readonly property var cfg: mo.cfg
    readonly property bool enMesa: mo.rol !== ""        // main.qml no revisa el portapapeles durante una partida
    function entrarDesdeEnlace(servidor, mesa) { mo.entrarDesdeEnlace(servidor, mesa) }
    readonly property var e: mo.estado
    readonly property int yo: mo.yo
    readonly property bool jugando: e !== null && e.fase === "jugando"
    readonly property bool sentado: jugando && yo >= 0
    readonly property bool miTurno: sentado && e.turno === yo
    readonly property int miEquipo: sentado ? B.equipo(e, yo) : -1
    readonly property var mano: sentado ? B.ordenar(e.manos[yo], local.orden) : []
    property var sel: []
    readonly property var propuesta: sel.length >= 3 ? B.acomodar(sel) : null
    property bool verTablero: false     // la pestaña LA MESA
    readonly property bool enTablero: verTablero || (jugando && yo < 0)
    property bool verMenu: false
    property bool verReglas: false
    property bool preguntarSalir: false
    property bool preguntarAbandonar: false
    property var pantallas: []          // para elegir en cuál abrir la Mesa
    property bool eligiendoPantalla: false
    property int ranuraTv: 0
    property string toast: ""
    property int ultimoAviso: -1
    property int ultimaPartida: -1

    signal salirConfirmado()
    signal cerrarTodo()                 // cierra Juegos y Runik
    signal verMesa(string servidor, string mesa)    // este equipo pasa a mostrar la mesa, sin jugar

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#1d4d2c"
    readonly property color cRojo: "#5a1d1d"
    readonly property color cGris: "#2a2a2a"

    function avisar(t) { toast = t; tToast.restart() }
    Timer { id: tToast; interval: 4500; onTriggered: r.toast = "" }

    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (avisoEnlace.visible) { avisoEnlace.cerrar(); return }
        if (eligiendoPantalla) { eligiendoPantalla = false; return }
        if (preguntarAbandonar) { preguntarAbandonar = false; return }
        if (verReglas) { verReglas = false; return }
        if (verMenu) { verMenu = false; return }
        if (preguntarSalir) { preguntarSalir = false; return }
        if (mo.rol === "") { r.salirConfirmado(); return }
        if (verTablero) { verTablero = false; return }
        preguntarSalir = true
    }

    readonly property bool enPartida: mo.rol !== ""
    onEnPartidaChanged: if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = enPartida
    onMiTurnoChanged: if (miTurno) { mo.vibrar(350); verTablero = false }
    Connections {
        target: mo
        function onEstadoChanged() {
            let e = mo.estado
            if (!e) { r.ultimoAviso = -1; r.sel = []; return }
            if (e.aviso && e.aviso.n !== r.ultimoAviso) {
                r.ultimoAviso = e.aviso.n
                if (e.aviso.texto && !audiosMesa.guardar(e.aviso.texto)) mo.hablar(e.aviso.texto)
            }
            // Las elegidas que siguen en la mano quedan elegidas
            let H = e.manos && r.yo >= 0 ? e.manos[r.yo] : []
            if (r.sel.some(x => H.indexOf(x) < 0)) r.sel = r.sel.filter(x => H.indexOf(x) >= 0)
        }
    }

    // ---------- Jugar ----------
    function tocarFicha(x) {
        let s = sel.slice(), k = s.indexOf(x)
        if (k >= 0) s.splice(k, 1); else s.push(x)
        sel = s
    }
    function puede(conRobo) {
        if (!miTurno) { avisar("Todavía no te toca"); return false }
        if (conRobo && !e.robo) { avisar("Primero tomá del mazo o el pozo"); return false }
        return true
    }
    function bajar() {
        if (!puede(true)) return
        if (sel.length < 3) { avisar("Elegí 3 fichas o más tocándolas"); return }
        hacer({ accion: "bajar", fichas: sel })
    }
    function agregarA(j) {
        if (!sel.length) return
        if (!puede(true)) return
        hacer({ accion: "agregar", juego: j.id, fichas: sel })
    }
    function hacer(a) {
        let x = B.revisar(e, yo, a)
        if (x.error) { avisar(x.error); return }
        mo.hacer(a)
    }
    function descartar() {
        if (!puede(true)) return
        if (sel.length !== 1) { avisar("Elegí una sola ficha para dejar en el pozo"); return }
        mo.hacer({ accion: "descartar", ficha: sel[0] })
    }
    function entra(j) { return miTurno && e.robo && sel.length > 0 && B.acomodar(j.fichas.concat(sel)) !== null }

    // ---------- Mesa ----------
    function crear(internet) { mo.sinAviso = false; mo.crearMesa(internet ? "jsonwss" : "propio", null) }
    function contraCompus() {
        // También con servidor propio, así se puede ver la mesa en la tele
        mo.sinAviso = true
        mo.crearMesa("propio", null)
        for (let k = 0; k < Math.max(1, Math.min(3, cfg.compus)); k++) mo.agregarCpu()
        mo.hacer({ accion: "empezar" })
    }
    function cambiarParejas() {
        let J = mo.est.jugadores
        if (J.length < 3) return
        J.splice(1, 0, J.pop())
        mo.est.version++
        mo.publicar()
    }

    // ---------- La Mesa de Burako en la tele ----------
    readonly property bool hayVentanas: typeof instancias !== "undefined" && typeof instancias.abrirEnPantalla === "function"
    property double ahora: 0
    Timer { interval: 3000; repeat: true; running: mo.rol === "anfitrion"; triggeredOnStart: true; onTriggered: r.ahora = Date.now() }
    readonly property bool teleAnda: mo.vioMesa > 0 && Math.max(ahora, mo.vioMesa) - mo.vioMesa < 20000
    function abrirMesaTv() {
        if (!hayVentanas) { avisar("Esta versión de Runik no puede abrir otra ventana. Hay que actualizar Runik"); return }
        pantallas = instancias.pantallas()
        eligiendoPantalla = true
    }
    function lanzarMesa(id) {
        eligiendoPantalla = false
        verMenu = false
        let carpeta = decodeURIComponent(String(Qt.resolvedUrl("..")).replace(/^file:\/\//, "")).replace(/\/+$/, "")
        let srv = mo.servidorPropio ? "127.0.0.1:" + mo.puertoPropio : cfg.servidor.trim()
        // Si ya había una abierta, se reemplaza
        if (ranuraTv > 0) ranuraTv = instancias.abrirEnPantalla(paramMesa(carpeta, srv), id, ranuraTv)
        else ranuraTv = instancias.abrirEnPantalla(paramMesa(carpeta, srv), id)
        avisar(ranuraTv > 0 ? "Abriendo la Mesa de Burako. Puede tardar unos segundos" : "Runik no pudo abrir otra ventana")
    }
    function paramMesa(carpeta, srv) { return "folder=" + carpeta + "|juego=burako|mesatv=1|servidor=" + srv + "|mesa=" + mo.nombreMesa() }
    function cerrarMesaTv() { if (ranuraTv > 0) instancias.cerrar(ranuraTv); ranuraTv = 0; mo.vioMesa = 0; verMenu = false }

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
            Texto { text: "BURAKO"; font.pixelSize: r.f * 2; width: parent.width; horizontalAlignment: Text.AlignHCenter }
            Texto { width: parent.width; text: "Jugás como: " + mo.miNombre() + ". El nombre se cambia en el menú de Juegos"; font.pixelSize: r.f * 0.8 }
            Texto { text: "Partida a:" }
            Row {
                spacing: r.m
                Repeater { model: r.reglas.LIMITES
                    Boton { required property var modelData; width: r.f * 4.5; texto: String(modelData); marcado: mo.limite() === modelData; onClick: r.cfg.limite = modelData } }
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
            height: Math.max(txtTurno.height, btnMenu.height) + r.m
            color: r.miTurno ? "#6a4a00" : "#141414"
            Texto {
                id: txtTurno
                x: r.m
                anchors.verticalCenter: parent.verticalCenter
                width: botonesBarra.x - r.m * 2
                maximumLineCount: 2
                elide: Text.ElideRight
                text: !r.e ? (mo.conectado ? "Buscando la mesa " + mo.nombreMesa() : mo.conectando ? "Conectando…" : "Sin conexión. Reintentando…")
                      : r.e.fase === "esperando" ? "Esperando que empiece" : r.jugando ? B.textoTurno(r.e, r.yo) : ""
            }
            Row {
                id: botonesBarra
                anchors.right: parent.right
                anchors.rightMargin: r.m
                anchors.verticalCenter: parent.verticalCenter
                spacing: r.m
                Boton { visible: audiosMesa.disponible; texto: audiosMesa.textoBoton; color: r.cVerde; onClick: audiosMesa.tocar() }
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
                Texto { visible: r.e !== null; width: parent.width; text: "Burako a " + (r.e ? r.e.limite : "") + ". Jugadores:"; font.pixelSize: r.f * 1.2 }
                Repeater {
                    model: r.e ? r.e.jugadores : []
                    Texto { required property var modelData; required property int index
                            width: colEspera.width
                            color: r.e.jugadores.length === 4 ? (index % 2 ? r.cAmarillo : "#3cff8a") : "#ffffff"
                            text: "• " + modelData.nombre + (index === r.yo ? " (vos)" : "") }
                }
                Texto { visible: r.e !== null && r.e.jugadores.length === 4; width: parent.width; text: "Los del mismo color son pareja"; font.pixelSize: r.f * 0.8 }
                Boton { visible: mo.rol === "anfitrion" && r.e !== null && r.e.jugadores.length === 4; width: parent.width; texto: "CAMBIAR LAS PAREJAS"; onClick: r.cambiarParejas() }
                Boton { visible: mo.rol === "anfitrion" && r.e !== null && r.e.jugadores.length >= 2; width: parent.width; texto: "EMPEZAR LA PARTIDA"; color: r.cVerde; onClick: mo.hacer({ accion: "empezar" }) }
                BotonTele {}
                Boton { visible: mo.avisos.enlace !== ""; width: parent.width; texto: "INVITAR: COMPARTIR EL ENLACE"; onClick: if (!mo.avisos.compartir()) r.avisar(mo.avisos.copiado ? "El enlace está copiado: pegalo en WhatsApp" : "No se pudo compartir") }
                Row {
                    visible: mo.rol === "anfitrion"
                    spacing: r.m
                    Boton { width: (colEspera.width - r.m) / 2; texto: "+ COMPU"; onClick: mo.agregarCpu() }
                    Boton { width: (colEspera.width - r.m) / 2; texto: "− COMPU"; onClick: mo.quitarCpu() }
                }
                Texto { visible: mo.servidorPropio; width: parent.width; font.pixelSize: r.f * 0.8; color: r.cAmarillo; text: "Los demás abren el enlace, o ponen de servidor: " + mo.textoIps() }
                Texto { visible: mo.rol === "invitado" && r.e !== null; width: parent.width; text: "La partida la empieza el que creó la mesa" }
                Boton { width: parent.width; texto: "SALIR DE LA MESA"; color: r.cRojo; onClick: mo.salir() }
            }
        }

        // ---- Pestañas ----
        Row {
            id: tabs
            visible: r.sentado
            anchors.top: barra.bottom
            anchors.topMargin: r.m * 0.5
            x: r.m
            spacing: r.m
            Boton { width: (mesa.width - r.m * 3) / 2; texto: "MIS FICHAS"; marcado: !r.verTablero; onClick: r.verTablero = false }
            Boton { width: (mesa.width - r.m * 3) / 2; texto: "LA MESA"; marcado: r.verTablero; onClick: r.verTablero = true }
        }
        Tablero {
            visible: r.jugando && r.enTablero
            anchors.top: tabs.visible ? tabs.bottom : barra.bottom
            anchors.topMargin: r.m
            anchors.bottom: parent.bottom
            anchors.bottomMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            estado: r.e
            yo: r.yo
            f: r.f * 0.8
        }

        // ---- Mis fichas: juegos de mi equipo, qué hacer y el atril ----
        Item {
            id: atril
            visible: r.sentado && !r.verTablero
            anchors.top: tabs.bottom
            anchors.topMargin: r.m * 0.5
            anchors.bottom: parent.bottom
            x: r.m
            width: parent.width - r.m * 2
            readonly property var misJuegos: r.miEquipo >= 0 ? r.e.juegos[r.miEquipo] : []
            // Acostado: juegos a la izquierda y atril a la derecha
            readonly property real wA: mesa.acostada ? width * 0.55 : width

            Item {
                id: zonaMios
                width: mesa.acostada ? atril.width - atril.wA - r.m : atril.width
                height: mesa.acostada ? atril.height : (atril.height - acciones.height) * 0.4
                Texto { id: tMios; width: parent.width; font.pixelSize: r.f * 0.75; maximumLineCount: 2; elide: Text.ElideRight
                        text: !r.sentado ? "" : atril.misJuegos.length === 0 ? "Todavía no hay juegos de tu equipo en la mesa"
                              : r.sel.length && r.miTurno && r.e.robo ? "Tocá el juego marcado en verde para agregar las fichas elegidas"
                              : "Juegos de tu equipo: " + B.puntosBajados(r.e, r.miEquipo) + " puntos" }
                Flickable {
                    id: flMios
                    anchors.top: tMios.bottom
                    anchors.topMargin: r.m * 0.5
                    anchors.bottom: parent.bottom
                    width: parent.width
                    contentHeight: flujoMios.height + r.m
                    clip: true
                    readonly property real tit: r.f * 0.7
                    readonly property real t: B.tamanoQueEntra(atril.misJuegos.map(j => j.fichas.length), width - r.m, height, 1.35, r.m, tit, Math.min(r.f * 0.95, (width - r.m) / 14), r.f * 1.9)
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    Flow {
                        id: flujoMios
                        x: r.m * 0.5
                        width: parent.width - r.m
                        spacing: r.m
                        Repeater {
                            model: atril.misJuegos
                            JuegoFichas { required property var modelData
                                          juego: modelData; t: flMios.t; titulo: flMios.tit; marcado: r.entra(modelData); onTocado: r.agregarA(modelData) }
                        }
                    }
                }
            }

            Column {
                id: acciones
                anchors.right: parent.right
                y: mesa.acostada ? 0 : zonaMios.height + r.m * 0.5
                width: atril.wA
                spacing: r.m * 0.6
                // Tomar: mazo o pozo
                Row {
                    visible: r.miTurno && !r.e.robo
                    spacing: r.m
                    Boton { width: (acciones.width - r.m) / 2; height: r.f * 3.4; color: r.cVerde; texto: "TOMAR DEL MAZO"; onClick: mo.hacer({ accion: "mazo" }) }
                    Boton {
                        id: bPozo
                        readonly property var pz: r.sentado ? r.e.pozo : []
                        width: (acciones.width - r.m) / 2; height: r.f * 3.4
                        color: pz.length ? r.cVerde : r.cGris
                        texto: pz.length ? "" : "POZO VACÍO"
                        Accessible.name: pz.length ? "Tomar el pozo, " + pz.length + " fichas. Arriba, " + B.nombreFicha(pz[pz.length - 1]) : "Pozo vacío"
                        onClick: if (pz.length) mo.hacer({ accion: "pozo" })
                        Row {
                            visible: bPozo.pz.length > 0
                            anchors.centerIn: parent
                            spacing: r.m
                            Ficha { width: r.f * 2; ficha: bPozo.pz.length ? bPozo.pz[bPozo.pz.length - 1] : "" }
                            Texto { anchors.verticalCenter: parent.verticalCenter; text: "POZO\n(" + bPozo.pz.length + ")" }
                        }
                    }
                }
                Boton { visible: r.miTurno && r.e.robo && r.e.primera && r.e.tomada !== ""; width: parent.width
                        texto: r.sentado && r.e.tomada ? "NO QUIERO " + B.nombreFicha(r.e.tomada).toUpperCase() + ": TOMAR OTRA" : ""; onClick: mo.hacer({ accion: "cambiar" }) }
                Row {
                    visible: r.miTurno && r.e.robo
                    spacing: r.m
                    Boton { width: (acciones.width - r.m) / 2; color: r.propuesta ? r.cVerde : r.cGris
                            texto: r.propuesta ? "BAJAR " + B.nombreJuego(r.propuesta).toUpperCase() : "BAJAR JUEGO"; onClick: r.bajar() }
                    Boton { width: (acciones.width - r.m) / 2; color: r.sel.length === 1 ? r.cRojo : r.cGris
                            texto: "DEJAR EN EL POZO"; onClick: r.descartar() }
                }
                Row {
                    spacing: r.m
                    Boton { width: (acciones.width - r.m) / 2; texto: local.orden === "color" ? "ORDEN: COLOR" : "ORDEN: NÚMERO"
                            onClick: local.orden = local.orden === "color" ? "numero" : "color" }
                    Boton { width: (acciones.width - r.m) / 2; texto: r.sel.length ? "SOLTAR (" + r.sel.length + ")" : r.mano.length + " FICHAS"; onClick: r.sel = [] }
                }
            }

            Flickable {
                id: flMano
                anchors.top: acciones.bottom
                anchors.topMargin: r.m
                anchors.bottom: parent.bottom
                anchors.bottomMargin: r.m
                anchors.right: parent.right
                width: atril.wA
                contentHeight: grMano.height
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                // Lo más grande que entre, sin bajar de un tamaño cómodo para el dedo
                readonly property int columnas: {
                    let n = Math.max(1, r.mano.length)
                    for (let c = 4; c < 11; c++) {
                        let w = width / c
                        if (Math.ceil(n / c) * w * 1.35 <= height) return c
                    }
                    return mesa.acostada ? 11 : 8
                }
                Grid {
                    id: grMano
                    columns: flMano.columnas
                    Repeater {
                        model: r.mano
                        Item {
                            id: hueco
                            required property string modelData
                            width: flMano.width / flMano.columnas
                            height: width * 1.35
                            Ficha {
                                anchors.centerIn: parent
                                width: parent.width * 0.92
                                ficha: hueco.modelData
                                elegida: r.sel.indexOf(hueco.modelData) >= 0
                                nueva: r.miTurno && r.e.nuevas.indexOf(hueco.modelData) >= 0
                                scale: elegida ? 1 : 0.94
                                Rectangle {     // la marca de elegida
                                    visible: parent.elegida
                                    width: parent.width * 0.42; height: width; radius: width / 2
                                    anchors.right: parent.right; anchors.top: parent.top
                                    color: "#3cff8a"
                                    Text { anchors.centerIn: parent; text: "✓"; color: "#000000"; font.pixelSize: parent.width * 0.75; font.bold: true }
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: r.tocarFicha(hueco.modelData) }
                            Accessible.role: Accessible.Button
                            Accessible.name: B.nombreFicha(modelData) + (r.sel.indexOf(modelData) >= 0 ? ", elegida" : "")
                            Accessible.onPressAction: r.tocarFicha(modelData)
                        }
                    }
                }
            }
        }

        // ---- Fin de mano / partida / abandonada ----
        Flickable {
            visible: r.e !== null && (r.e.fase === "finMano" || r.e.fase === "finPartida" || r.e.fase === "abandonada")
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
                Cuentas { width: parent.width; estado: r.e; yo: r.yo; f: r.f }
                Boton { visible: r.e !== null && r.e.fase === "finMano" && r.yo >= 0; width: parent.width; texto: "REPARTIR OTRA MANO"; color: r.cVerde; onClick: mo.hacer({ accion: "siguiente" }) }
                Boton { visible: r.e !== null && r.e.fase !== "finMano" && mo.rol === "anfitrion"; width: parent.width; texto: "JUGAR OTRA PARTIDA"; color: r.cVerde; onClick: mo.partidaNueva() }
                Boton { visible: r.e !== null && r.e.fase !== "finMano"; width: parent.width; texto: "VOLVER AL INICIO"; onClick: mo.salir() }
            }
        }
    }

    // ================== MENÚ Y PREGUNTAS ==================
    Capa {
        visible: r.verMenu
        titulo: "Menú"
        Boton { width: parent.width; texto: "VOLVER AL JUEGO"; color: r.cVerde; onClick: r.verMenu = false }
        BotonTele {}
        Boton { visible: r.ranuraTv > 0; width: parent.width; texto: "CERRAR LA MESA DE LA TELE"; onClick: r.cerrarMesaTv() }
        Boton { visible: mo.avisos.enlace !== ""; width: parent.width; texto: "COMPARTIR EL ENLACE DE LA MESA"; onClick: mo.avisos.compartir() }
        Boton { width: parent.width; texto: "VOZ: " + (mo.vozActiva ? "SÍ" : "NO")
                onClick: { if (mo.rol === "invitado") local.vozInvitado = !local.vozInvitado; else r.cfg.voz = !r.cfg.voz } }
        Boton { width: parent.width; texto: "REGLAS"; onClick: r.verReglas = true }
        Texto { width: parent.width; visible: r.e !== null && r.e.juegos !== undefined; color: r.cAmarillo
                text: r.e && r.e.juegos ? B.vista(r.e, r.yo).equipos.map(q => q.nombre + ": " + q.puntos).join("\n") : "" }
        Texto { width: parent.width; font.pixelSize: r.f * 0.75; text: r.e ? r.e.historial.slice(-6).join("\n") : "" }
        Boton { visible: r.jugando && r.yo >= 0; width: parent.width; texto: "ABANDONAR LA PARTIDA"; color: r.cRojo; onClick: { r.verMenu = false; r.preguntarAbandonar = true } }
        Boton { width: parent.width; texto: "SALIR"; color: r.cRojo; onClick: { r.verMenu = false; r.preguntarSalir = true } }
    }
    Capa {
        visible: r.eligiendoPantalla
        titulo: r.pantallas.length >= 2 ? "¿En qué pantalla se abre la Mesa de Burako?" : "Runik ve una sola pantalla"
        Texto { width: parent.width; visible: r.pantallas.length < 2
                text: "Conectá la tele con Smart Connect en modo PC o escritorio, no duplicando el celular, y tocá Buscar otra vez." }
        Repeater {
            model: r.pantallas.length >= 2 ? r.pantallas : []
            Boton { required property var modelData; width: parent.width; color: r.cVerde
                    texto: (modelData.id === 0 ? "ESTE CELULAR" : modelData.nombre) + "\n" + modelData.ancho + " x " + modelData.alto; onClick: r.lanzarMesa(modelData.id) }
        }
        Boton { width: parent.width; visible: r.pantallas.length < 2; texto: "BUSCAR OTRA VEZ"; color: r.cVerde; onClick: r.pantallas = instancias.pantallas() }
        Boton { width: parent.width; visible: r.pantallas.length < 2; texto: "ABRIRLA IGUAL EN OTRA VENTANA"; onClick: r.lanzarMesa(-1) }
        Boton { width: parent.width; texto: "CANCELAR"; color: r.cGris; onClick: r.eligiendoPantalla = false }
    }
    Capa {
        visible: r.preguntarAbandonar
        titulo: "¿Abandonás la partida? Se termina para todos"
        Boton { width: parent.width; texto: "NO, SEGUIR JUGANDO"; onClick: r.preguntarAbandonar = false }
        Boton { width: parent.width; texto: "SÍ, ABANDONAR"; color: r.cRojo; onClick: { r.preguntarAbandonar = false; mo.abandonar() } }
    }
    Capa {
        visible: r.preguntarSalir
        titulo: "¿Querés salir del Burako?"
        Texto { width: parent.width; visible: r.jugando && r.yo >= 0; text: "Se termina la partida para todos." }
        Boton { width: parent.width; texto: "NO, SEGUIR JUGANDO"; onClick: r.preguntarSalir = false }
        Boton { width: parent.width; texto: "VOLVER AL MENÚ DE JUEGOS"; color: r.cRojo; onClick: { r.preguntarSalir = false; mo.abandonar(); r.salirConfirmado() } }
        Boton { width: parent.width; texto: "CERRAR TODO"; color: r.cRojo; onClick: { r.preguntarSalir = false; mo.abandonar(); r.cerrarTodo() } }
    }
    Capa {
        visible: r.verReglas
        titulo: "Reglas del Burako"
        Boton { width: parent.width; texto: "CERRAR"; onClick: r.verReglas = false }
        Texto { width: parent.width; font.pixelSize: r.f * 0.85; text: B.REGLAS }
    }
    Rectangle {     // avisos
        visible: r.toast !== ""
        z: 300
        anchors.horizontalCenter: parent.horizontalCenter
        y: r.SafeArea.margins.top + r.f
        width: Math.min(parent.width * 0.94, txtToast.implicitWidth + r.f * 2)
        height: txtToast.height + r.f
        radius: r.m
        color: "#000000"
        border.color: "#ff6b6b"
        border.width: 4
        Texto { id: txtToast; anchors.centerIn: parent; width: r.width * 0.94 - r.f; horizontalAlignment: Text.AlignHCenter; text: r.toast }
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
        height: tb.contentHeight + r.f * 0.9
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
    component BotonTele: Rectangle {
        id: bt
        visible: r.hayVentanas && mo.rol === "anfitrion"
        width: parent ? parent.width : 100
        height: tBt.contentHeight + r.f
        radius: r.m
        color: r.teleAnda ? "#0a3a1c" : "#5a3a00"
        border.color: r.teleAnda ? "#3cff8a" : r.cAmarillo
        border.width: 4
        Text { id: tBt; anchors.centerIn: parent; width: parent.width - r.f; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
               text: r.teleAnda ? "✓ LA MESA ESTÁ EN LA TELE. Tocá para abrirla otra vez" : "ABRIR LA MESA DE BURAKO EN LA TELE"
               color: "#ffffff"; font.pixelSize: r.f * 0.95; font.bold: true; Accessible.ignored: true }
        MouseArea { anchors.fill: parent; onClicked: r.abrirMesaTv() }
        Accessible.role: Accessible.Button
        Accessible.name: tBt.text
        Accessible.onPressAction: r.abrirMesaTv()
    }

    Component.onDestruction: {
        if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = false
        mo.salir()
    }
}
