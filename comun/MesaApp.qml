import QtQuick
import QtQuick.Controls
import "Mesa.js" as M

// Pantalla común para personas VIDENTES de los juegos de cartas por turnos
// (La Escoba, La Mosca, Chinchón, Desconfío). Cada juego la usa así:
//     MesaApp { reglas: R.reglas() }
// Todo lo que se muestra sale de reglas.vista(estado, yo):
//   titulo, turno, zonas [{nombre, cartas, ocultas}], rivales [{nombre, texto, leToca}],
//   mano, marcadas, multiple, manoTexto, puntos, porQueNo,
//   acciones [{texto, accion, carta, conSeleccion, minimo, maximo}]
// Tocar una carta: si hay una sola jugada con esa carta, se hace; si hay varias, se elige.
// Con "multiple" las cartas se eligen tocándolas y después se usa un botón.
// Juega en las mismas mesas que MesaVisionApp.qml (no videntes).

Item {
    id: r
    anchors.fill: parent

    property var reglas: null
    property string nombreJugador: ""
    property real fs: 16
    property real escala: 1.6
    readonly property real f: fs * escala
    readonly property real m: f * 0.4
    readonly property string titulo: reglas ? reglas.NOMBRE : ""

    MotorMesa {
        id: mo
        audios: audiosMesa
        juego: r.reglas ? r.reglas.JUEGO : ""
        reglas: r.reglas
        nombreJugador: r.nombreJugador
        vozActiva: mo.cfg.voz
        onErrorRecibido: (t) => r.avisar(t)
    }
    readonly property var cfg: mo.cfg
    readonly property bool enMesa: mo.rol !== "" || dlgInvitado.visible     // main.qml no revisa el portapapeles durante una partida
    function entrarDesdeEnlace(servidor, mesa) { mo.entrarDesdeEnlace(servidor, mesa) }
    readonly property var estado: mo.estado
    readonly property int yo: mo.yo
    readonly property var vista: estado && reglas ? reglas.vista(estado, yo) : null
    readonly property bool miTurno: estado !== null && estado.fase === "jugando" && estado.turno === yo

    property bool verMenu: false
    property bool verReglas: false
    property bool preguntarSalir: false
    property bool preguntarAbandonar: false
    property var opcionesCarta: []
    property var seleccion: []
    property string toast: ""
    property int ultimoAviso: -1
    property int ultimaVersion: -1

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#3ccf7a"
    readonly property color cRojo: "#ff6b6b"
    readonly property color cGris: "#2a2a2a"

    function avisar(t) { toast = t; tToast.restart() }
    Timer { id: tToast; interval: 3500; onTriggered: r.toast = "" }

    function accionesDeCarta(c) { return vista ? vista.acciones.filter(a => a.carta === c && !a.conSeleccion) : [] }
    function tocarCarta(c) {
        if (!vista) return
        if (vista.multiple && miTurno) {
            let s = seleccion.slice()
            let k = s.indexOf(c)
            if (k >= 0) s.splice(k, 1); else s.push(c)
            seleccion = s
            return
        }
        let A = accionesDeCarta(c)
        if (!A.length) { avisar(!miTurno ? "Todavía no te toca" : (vista.porQueNo || "Esa carta no se puede jugar ahora")); return }
        if (A.length === 1) { mo.hacer(A[0].accion); return }
        opcionesCarta = A
    }
    function hacerAccion(a) {
        if (a.conSeleccion) {
            let n = seleccion.length
            let mn = a.minimo || 1, mx = a.maximo || 99
            if (n < mn) { avisar("Primero elegí " + (mn === 1 ? "las cartas" : "por lo menos " + mn + " cartas") + " tocándolas"); return }
            if (n > mx) { avisar("Elegiste " + n + ": como máximo son " + mx); return }
            let x = JSON.parse(JSON.stringify(a.accion))
            x.cartas = seleccion.slice()
            seleccion = []
            mo.hacer(x)
            return
        }
        mo.hacer(a.accion)
    }

    // Atrás (lo llama main.qml)
    signal salirConfirmado()
    signal cerrarTodo()         // cierra Juegos y Runik
    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (dlgInvitado.visible) { dlgInvitado.cerrar(); return }
        if (avisoEnlace.visible) { avisoEnlace.cerrar(); return }
        if (opcionesCarta.length) { opcionesCarta = []; return }
        if (preguntarAbandonar) { preguntarAbandonar = false; return }
        if (verMenu) { verMenu = false; return }
        if (verReglas) { verReglas = false; return }
        if (preguntarSalir) { preguntarSalir = false; return }
        if (mo.rol === "") { r.salirConfirmado(); return }   // desde el inicio: vuelve al menú de juegos
        preguntarSalir = true
    }

    Connections {
        target: mo
        function onEstadoChanged() {
            let e = mo.estado
            if (e && e.aviso && e.aviso.n !== r.ultimoAviso) {
                r.ultimoAviso = e.aviso.n
                if (e.aviso.texto && !audiosMesa.guardar(e.aviso.texto)) mo.hablar(e.aviso.texto)
            }
            if (!e) { r.ultimoAviso = -1; r.ultimaVersion = -1 }
            if (e && e.version !== r.ultimaVersion) {
                r.ultimaVersion = e.version
                r.seleccion = []
                r.opcionesCarta = []
            }
        }
    }

    function tamCarta(n, W, H) {      // alto de carta para que entren n cartas en W x H
        let mejor = 0
        n = Math.max(1, n)
        for (let filas = 1; filas <= 3; filas++) {
            let porFila = Math.ceil(n / filas)
            let w = (W - r.m * 0.5 * (porFila - 1)) / porFila
            let h = Math.min(w / 0.65, (H - r.m * 0.5 * (filas - 1)) / filas)
            if (h > mejor) mejor = h
        }
        return Math.max(r.f, mejor)
    }

    Rectangle { anchors.fill: parent; color: "#000000" }

    // ================== INICIO ==================
    Flickable {
        id: inicio
        visible: mo.rol === "" && !dlgInvitado.visible
        anchors.fill: parent
        anchors.topMargin: r.SafeArea.margins.top
        anchors.bottomMargin: r.SafeArea.margins.bottom
        contentHeight: colInicio.height + r.f * 2
        clip: true
        Column {
            id: colInicio
            x: r.m * 2
            y: r.m * 2
            width: inicio.width - r.m * 4
            spacing: r.m * 1.5
            Texto { text: r.titulo.toUpperCase(); font.pixelSize: r.f * 2; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
            Rectangle {
                width: parent.width
                height: txtJugas.implicitHeight + r.m * 2
                color: "#000000"
                border.color: r.cVerde
                border.width: 3
                radius: r.m
                Texto {
                    id: txtJugas
                    anchors.centerIn: parent
                    width: parent.width - r.m * 2
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Jugás como: " + mo.miNombre().toUpperCase() + "\n(el nombre se cambia en el menú de Juegos)"
                    font.pixelSize: r.f * 0.85
                }
            }
            Texto { text: "Mesa"; font.pixelSize: r.f * 0.8 }
            Campo {
                width: parent.width
                text: r.cfg.mesa
                inputMethodHints: Qt.ImhNoPredictiveText
                onTextChanged: if (activeFocus) r.cfg.mesa = text.trim() !== "" ? text.trim() : "1"
            }
            Row {
                spacing: r.m
                visible: r.reglas && r.reglas.MAX_JUGADORES > 2
                Texto { text: "Compus:"; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: r.reglas ? Math.min(3, r.reglas.MAX_JUGADORES - 1) : 0
                    Boton { texto: String(index + 1); marcado: r.cfg.compus === index + 1; onClick: r.cfg.compus = index + 1 }
                }
            }
            Flow {
                width: parent.width
                spacing: r.m
                visible: r.reglas && r.reglas.LIMITES.length > 0
                Repeater {
                    model: r.reglas ? r.reglas.LIMITES : []
                    Boton { texto: r.reglas.textoLimite(modelData); marcado: mo.limite() === modelData; onClick: r.cfg.limite = modelData }
                }
            }
            Boton {
                width: parent.width
                readonly property int nC: Math.max(1, Math.min(r.cfg.compus, r.reglas ? r.reglas.MAX_JUGADORES - 1 : 1))
                texto: "Jugar contra " + (nC === 1 ? "la compu" : nC + " compus")
                color: "#1d4d2c"
                onClick: mo.crearMesa("solo")
            }
            Boton {
                width: parent.width
                texto: mo.buscando ? "Buscando servidor…" : "Unirme a la mesa " + r.cfg.mesa
                onClick: {
                    if (mo.buscando) return
                    if (r.cfg.autoBuscar) mo.unirmeBuscando()
                    else mo.unirme()
                }
            }
            Boton { width: parent.width; texto: "Invitar a alguien que está en casa"; onClick: dlgInvitado.abrir() }
            Boton { width: parent.width; texto: "Invitar a alguien que está fuera de casa"; onClick: dlgInvitado.abrir(true) }
            Boton { width: parent.width; texto: "Buscar el servidor solo: " + (r.cfg.autoBuscar ? "Sí" : "No"); onClick: r.cfg.autoBuscar = !r.cfg.autoBuscar }
            Texto { text: "Servidor (jsonwss o IP del celular que creó la mesa)"; font.pixelSize: r.f * 0.8; width: parent.width; wrapMode: Text.WordWrap }
            Campo {
                width: parent.width
                text: r.cfg.servidor
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                onTextChanged: if (activeFocus && text.trim() !== "") r.cfg.servidor = text.trim()
            }
            Boton { width: parent.width; texto: "Reglas"; onClick: r.verReglas = true }
        }
    }

    DialogoInvitado { id: dlgInvitado; fs: r.f; onCrear: (i) => mo.crearMesa(dlgInvitado.porInternet ? "jsonwss" : "propio", i) }
    AvisoEnlace { id: avisoEnlace; fs: r.f; avisos: mo.avisos }

    // Audios de hasta 30 segundos entre los jugadores
    AudioMesa {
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

        Rectangle {
            id: barra
            width: parent.width
            height: Math.max(colBarra.height, btnMenu.height) + r.m * 2
            color: r.miTurno ? "#3a2a00" : "#141414"
            Column {
                id: colBarra
                x: r.m
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - botonesBarra.width - r.m * 3
                Texto {
                    visible: text !== ""
                    width: parent.width
                    elide: Text.ElideRight
                    color: r.cAmarillo
                    font.pixelSize: r.f * 0.75
                    text: r.vista && r.estado.fase === "jugando" ? r.vista.titulo : ""
                }
                Texto {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: r.f * 0.85
                    text: !r.estado ? (mo.conectado ? "Buscando la mesa " + mo.nombreMesa() : (mo.conectando ? "Conectando…" : "Sin conexión. Reintentando…"))
                          : r.estado.fase === "esperando" ? "Esperando que empiece la partida"
                          : r.vista.turno
                }
            }
            Row {
                id: botonesBarra
                anchors.right: parent.right
                anchors.rightMargin: r.m
                anchors.verticalCenter: parent.verticalCenter
                spacing: r.m
                Boton { visible: audiosMesa.disponible; texto: audiosMesa.textoBoton; color: "#1d4d2c"; onClick: audiosMesa.tocar() }
                Boton { id: btnMenu; texto: "Menú"; onClick: r.verMenu = true }
            }
        }

        // ---- Esperando jugadores ----
        Column {
            visible: !r.estado || r.estado.fase === "esperando"
            anchors.top: barra.bottom
            anchors.topMargin: r.m * 2
            x: r.m * 2
            width: parent.width - r.m * 4
            spacing: r.m * 1.5
            Texto { text: "Mesa " + r.cfg.mesa; font.pixelSize: r.f * 1.3 }
            Texto {
                visible: mo.servidorPropio
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Los demás ponen de servidor: " + mo.textoIps()
                color: r.cAmarillo
            }
            Repeater {
                model: r.estado ? r.estado.jugadores : []
                Texto { text: "• " + modelData.nombre + (index === r.yo ? " (vos)" : "") }
            }
            Texto {
                visible: mo.rol === "invitado" && r.estado !== null
                width: parent.width; wrapMode: Text.WordWrap
                text: "Esperando que el que creó la mesa empiece la partida"
            }
            Boton { visible: mo.rol === "anfitrion" && r.estado && r.estado.jugadores.length >= r.reglas.MIN_JUGADORES; width: parent.width
                    texto: "Empezar la partida"; color: "#1d4d2c"; onClick: mo.hacer({ accion: "empezar" }) }
            Row {
                spacing: r.m
                visible: mo.rol === "anfitrion"
                Boton { texto: "+ Compu"; onClick: mo.agregarCpu() }
                Boton { texto: "− Compu"; onClick: mo.quitarCpu() }
            }
            Boton { texto: "Salir de la mesa"; onClick: mo.salir() }
        }

        readonly property bool enJuego: r.estado !== null && r.estado.fase !== "esperando" && r.vista !== null

        // ---- Rivales ----
        Flow {
            id: rivales
            visible: mesa.enJuego
            anchors.top: barra.bottom
            anchors.topMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            spacing: r.m
            Repeater {
                model: mesa.enJuego ? r.vista.rivales : []
                Rectangle {
                    width: Math.min(rivales.width, txtRiv.implicitWidth + r.m * 2)
                    height: txtRiv.implicitHeight + r.m
                    radius: r.m
                    color: "#000000"
                    border.width: modelData.leToca ? 4 : 2
                    border.color: modelData.leToca ? r.cAmarillo : "#ffffff"
                    Texto {
                        id: txtRiv
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, rivales.width - r.m * 2)
                        wrapMode: Text.WordWrap
                        font.pixelSize: r.f * 0.7
                        text: modelData.nombre + ": " + modelData.texto
                    }
                }
            }
        }

        // ---- Zonas de la mesa (mesa, pozo, baza, pila…) ----
        Column {
            id: zonas
            visible: mesa.enJuego
            anchors.top: rivales.bottom
            anchors.topMargin: r.m
            anchors.bottom: acciones.top
            anchors.bottomMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            spacing: r.m * 0.5
            Repeater {
                id: repZonas
                model: mesa.enJuego ? r.vista.zonas : []
                Item {
                    id: zona
                    width: zonas.width
                    height: Math.max(0, (zonas.height - zonas.spacing * (repZonas.count - 1)) / Math.max(1, repZonas.count))
                    readonly property int nCartas: modelData.cartas.length + (modelData.ocultas > 0 ? 1 : 0)
                    readonly property real hc: r.tamCarta(nCartas, width, height - txtZona.height - r.m * 0.5)
                    Texto { id: txtZona; width: parent.width; elide: Text.ElideRight; font.pixelSize: r.f * 0.7; color: "#c0c0c0"; text: modelData.nombre }
                    Flow {
                        anchors.top: txtZona.bottom
                        anchors.topMargin: r.m * 0.5
                        width: parent.width
                        spacing: r.m * 0.5
                        Dorso {
                            visible: modelData.ocultas > 0
                            height: zona.hc
                            width: height * 0.65
                            cantidad: modelData.ocultas
                        }
                        Repeater {
                            model: modelData.cartas
                            Carta { carta: modelData; height: zona.hc; width: height * 0.65 }
                        }
                    }
                }
            }
        }

        // ---- Acciones (las que no son de una carta) ----
        Flow {
            id: acciones
            visible: mesa.enJuego && r.estado.fase === "jugando"
            anchors.bottom: txtMano.top
            anchors.bottomMargin: r.m * 0.5
            x: r.m
            width: parent.width - r.m * 2
            spacing: r.m
            Repeater {
                model: mesa.enJuego ? r.vista.acciones.filter(a => !a.carta) : []
                Boton {
                    texto: modelData.texto + (modelData.conSeleccion ? " (" + r.seleccion.length + ")" : "")
                    color: modelData.conSeleccion ? (r.seleccion.length ? "#1d4d2c" : "#202a20") : "#1c2a48"
                    onClick: r.hacerAccion(modelData)
                }
            }
        }
        Texto {
            id: txtMano
            visible: mesa.enJuego && text !== ""
            anchors.bottom: mano.top
            anchors.bottomMargin: r.m * 0.5
            x: r.m
            width: parent.width - r.m * 2
            wrapMode: Text.WordWrap
            font.pixelSize: r.f * 0.7
            color: r.cVerde
            text: !mesa.enJuego ? "" : (r.vista.multiple && r.miTurno ? "Tocá las cartas para elegirlas. " : "") + r.vista.manoTexto
        }

        // ---- Mi mano ----
        ListView {
            id: mano
            visible: mesa.enJuego && r.estado.fase === "jugando" && r.yo >= 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            height: visible ? Math.min(parent.height * 0.25, r.width * 0.2 / 0.65) : 0
            orientation: ListView.Horizontal
            spacing: r.m * 0.4
            clip: true
            model: mesa.enJuego ? r.vista.mano : []
            delegate: Carta {
                carta: modelData
                height: mano.height * 0.9
                width: height * 0.65
                y: elegida ? 0 : mano.height * 0.1
                elegida: r.seleccion.indexOf(modelData) >= 0
                resaltada: r.miTurno && !r.vista.multiple && r.vista.marcadas.indexOf(modelData) >= 0
                apagada: r.miTurno && !r.vista.multiple && r.accionesDeCarta(modelData).length === 0
                onTocada: r.tocarCarta(modelData)
            }
        }

        // ---- Fin de mano / partida / abandonada ----
        Rectangle {
            visible: r.estado !== null && (r.estado.fase === "finMano" || r.estado.fase === "finPartida" || r.estado.fase === "abandonada")
            anchors.centerIn: parent
            width: parent.width * 0.92
            height: Math.min(parent.height * 0.9, colFin.height + r.f * 2)
            color: "#000000"
            border.color: r.cAmarillo
            border.width: 4
            radius: r.m
            Flickable {
                id: finFlick
                anchors.fill: parent
                anchors.margins: r.f
                contentHeight: colFin.height
                clip: true
                Column {
                    id: colFin
                    width: finFlick.width
                    spacing: r.m * 1.5
                    Texto { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: r.f * 0.95; text: r.estado ? r.estado.resumen : "" }
                    Texto { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: r.f * 0.85; color: r.cAmarillo; text: r.vista ? r.vista.puntos : "" }
                    Boton { visible: r.estado && r.estado.fase === "finMano"; width: parent.width; texto: "Repartir otra mano"; color: "#1d4d2c"
                            onClick: mo.hacer({ accion: "siguiente" }) }
                    Boton { visible: r.estado && r.estado.fase === "finPartida" && mo.rol === "anfitrion"; width: parent.width
                            texto: "Jugar otra partida"; color: "#1d4d2c"; onClick: mo.partidaNueva() }
                    Boton { visible: r.estado && (r.estado.fase === "abandonada" || r.estado.fase === "finPartida"); width: parent.width
                            texto: "Volver al inicio"; onClick: mo.salir() }
                }
            }
        }
    }

    // ================== ELEGIR JUGADA (varias con la misma carta) ==================
    Capa {
        visible: r.opcionesCarta.length > 0
        titulo: "¿Qué hacés?"
        Repeater {
            model: r.opcionesCarta
            Boton { width: parent.width; texto: modelData.texto; onClick: { let a = modelData; r.opcionesCarta = []; r.hacerAccion(a) } }
        }
        Boton { width: parent.width; texto: "Cancelar"; color: r.cGris; onClick: r.opcionesCarta = [] }
    }

    // ================== MENÚ ==================
    Capa {
        visible: r.verMenu
        titulo: "Menú"
        Boton { width: parent.width; texto: "Voz: " + (r.cfg.voz ? "Sí" : "No"); onClick: r.cfg.voz = !r.cfg.voz }
        Boton { width: parent.width; texto: "Cartas: " + (r.cfg.imagenes ? "con dibujo" : "simples y grandes"); onClick: r.cfg.imagenes = !r.cfg.imagenes }
        Boton { width: parent.width; texto: "Reglas"; onClick: { r.verMenu = false; r.verReglas = true } }
        Texto { visible: mo.servidorPropio; width: parent.width; wrapMode: Text.WordWrap; text: "Mi IP: " + mo.textoIps(); color: r.cAmarillo }
        Texto { visible: r.vista !== null; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: r.f * 0.75; color: r.cAmarillo
                text: r.vista ? r.vista.puntos : "" }
        Texto {
            width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: r.f * 0.75
            text: r.estado && r.estado.historial.length ? r.estado.historial.slice(-6).join("\n") : ""
        }
        Boton { visible: mo.rol === "anfitrion"; width: parent.width; texto: "Empezar partida nueva"; onClick: { r.verMenu = false; mo.partidaNueva() } }
        Boton { width: parent.width; texto: "Abandonar partida"; color: "#5a1d1d"; onClick: { r.verMenu = false; r.preguntarAbandonar = true } }
        Boton { width: parent.width; texto: "Salir"; color: "#5a1d1d"; onClick: { r.verMenu = false; r.preguntarSalir = true } }
        Boton { width: parent.width; texto: "Volver al juego"; color: r.cGris; onClick: r.verMenu = false }
    }
    Capa {
        visible: r.preguntarAbandonar
        titulo: "¿Abandonás la partida?"
        Boton { width: parent.width; texto: "No, seguir jugando"; onClick: r.preguntarAbandonar = false }
        Boton { width: parent.width; texto: "Sí, abandonar"; color: "#5a1d1d"; onClick: { r.preguntarAbandonar = false; mo.abandonar() } }
    }
    Capa {
        visible: r.preguntarSalir
        titulo: "¿Querés salir de " + r.titulo + "?"
        Boton { width: parent.width; texto: "No, seguir jugando"; onClick: r.preguntarSalir = false }
        Boton { width: parent.width; texto: "Volver al menú de juegos"; color: "#5a1d1d"; onClick: { r.preguntarSalir = false; mo.abandonar(); r.salirConfirmado() } }
        Boton { width: parent.width; texto: "Cerrar todo"; color: "#5a1d1d"; onClick: { r.preguntarSalir = false; mo.abandonar(); r.cerrarTodo() } }
    }
    Capa {
        visible: r.verReglas
        titulo: "Reglas: " + r.titulo
        Texto { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: r.f * 0.8; text: r.reglas ? r.reglas.REGLAS : "" }
        Boton { width: parent.width; texto: "Cerrar"; color: r.cGris; onClick: r.verReglas = false }
    }

    // Aviso (errores)
    Rectangle {
        visible: r.toast !== ""
        z: 300
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.4
        width: Math.min(parent.width * 0.92, txtToast.implicitWidth + r.f * 2)
        height: txtToast.implicitHeight + r.f
        radius: r.m
        color: "#e0000000"
        border.color: r.cRojo
        border.width: 3
        Texto { id: txtToast; anchors.centerIn: parent; width: parent.width - r.f; wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter; text: r.toast }
        MouseArea { anchors.fill: parent; onClicked: r.toast = "" }
    }

    // ================== Componentes ==================
    component Texto: Text {
        color: "#ffffff"
        font.pixelSize: r.f
        font.bold: true
    }
    component Boton: Rectangle {
        id: b
        property string texto: ""
        property bool marcado: false
        signal click()
        width: tb.implicitWidth + r.f * 1.2
        height: tb.implicitHeight + r.f * 0.8
        radius: r.m
        color: "#1c2a48"
        border.color: marcado ? r.cAmarillo : "#ffffff"
        border.width: marcado ? 4 : 2
        opacity: ma.pressed ? 0.7 : 1
        Text { id: tb; anchors.centerIn: parent; width: Math.min(implicitWidth, b.width - r.f); wrapMode: Text.WordWrap
               horizontalAlignment: Text.AlignHCenter; text: b.texto; color: "#ffffff"; font.pixelSize: r.f * 0.85; font.bold: true
               Accessible.ignored: true }
        MouseArea { id: ma; anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.texto
        Accessible.onPressAction: b.click()
    }
    component Campo: TextField {
        color: "#ffffff"
        font.pixelSize: r.f
        font.bold: true
        background: Rectangle { implicitHeight: r.f * 2.2; color: "#000000"; border.color: "#ffffff"; border.width: 2; radius: r.m * 0.5 }
    }
    component Dorso: Rectangle {
        property int cantidad: 0
        radius: width * 0.08
        color: "#1c2a48"
        border.color: "#ffffff"
        border.width: 2
        Rectangle { anchors.fill: parent; anchors.margins: parent.width * 0.1; color: "transparent"; border.color: "#6070a0"; border.width: 2; radius: parent.radius }
        Text { anchors.centerIn: parent; text: String(parent.cantidad); color: "#ffffff"; font.pixelSize: parent.width * 0.4; font.bold: true }
        Accessible.role: Accessible.StaticText
        Accessible.name: cantidad + " cartas boca abajo"
    }
    component Carta: Rectangle {
        id: ca
        property string carta: ""
        property bool resaltada: false
        property bool apagada: false
        property bool elegida: false
        signal tocada()
        readonly property string p: carta !== "" ? M.palo(carta) : ""
        readonly property color tinta: ({ e: "#6f9bff", b: "#5fd36f", o: "#ffcc33", c: "#ff6060" })[p] || "#ffffff"
        radius: width * 0.08
        color: "#000000"
        border.width: elegida || resaltada ? Math.max(4, width * 0.06) : 2
        border.color: elegida ? r.cVerde : (resaltada ? r.cAmarillo : "#ffffff")
        opacity: apagada ? 0.45 : 1
        Image {
            id: img
            anchors.fill: parent
            anchors.margins: ca.border.width
            fillMode: Image.PreserveAspectFit
            source: r.cfg.imagenes && ca.carta !== "" ? Qt.resolvedUrl("../imgs/" + ca.carta + ".png") : ""
            visible: status === Image.Ready
            smooth: true
            mipmap: true
        }
        Column {
            visible: !img.visible
            anchors.centerIn: parent
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ca.carta !== "" ? M.numero(ca.carta) : ""
                   color: ca.tinta; font.pixelSize: ca.width * 0.5; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ca.p ? M.NOMBRE_PALO[ca.p].toUpperCase() : ""
                   color: ca.tinta; font.pixelSize: ca.width * 0.16; font.bold: true }
        }
        Rectangle {
            visible: ca.elegida
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: -width * 0.25
            width: ca.width * 0.35; height: width; radius: width / 2
            color: r.cVerde
            Text { anchors.centerIn: parent; text: "✓"; color: "#000000"; font.pixelSize: parent.width * 0.7; font.bold: true }
        }
        MouseArea { anchors.fill: parent; onClicked: ca.tocada() }
        Accessible.role: Accessible.Button
        Accessible.name: ca.carta !== "" ? M.nombreCarta(ca.carta) + (ca.elegida ? ", elegida" : "") : ""
        Accessible.onPressAction: ca.tocada()
    }
    component Capa: Rectangle {
        id: capa
        property string titulo: ""
        default property alias contenido: colCapa.data
        anchors.fill: parent
        z: 200
        color: "#ee000000"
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

    Component.onDestruction: mo.salir()
}
