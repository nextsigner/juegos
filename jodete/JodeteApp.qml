import QtQuick
import QtQuick.Controls
import "Jodete.js" as J
import "../comun"

// JODETE para personas videntes.
// Mesa con el pozo en el medio, los rivales arriba y tus cartas abajo.
// Juega en las mismas mesas que JodeteVisionApp.qml (no videntes).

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

    JodeteMotor { id: mo; audios: audiosMesa; vozActiva: mo.cfg.voz; onErrorRecibido: (t) => r.avisar(t) }
    readonly property var cfg: mo.cfg
    readonly property bool enMesa: mo.rol !== "" || dlgInvitado.visible     // main.qml no revisa el portapapeles durante una partida
    function entrarDesdeEnlace(servidor, mesa) { mo.entrarDesdeEnlace(servidor, mesa) }
    readonly property var estado: mo.estado
    readonly property int yo: mo.yo
    readonly property bool miTurno: estado !== null && estado.fase === "jugando" && estado.turno === yo

    property bool verMenu: false
    property bool verReglas: false
    property bool preguntarSalir: false
    property bool preguntarAbandonar: false
    property string cartaDoce: ""
    property string toast: ""
    property int ultimoAviso: -1

    readonly property color cAmarillo: "#ffe14d"
    readonly property color cVerde: "#3ccf7a"
    readonly property color cRojo: "#ff6b6b"
    readonly property color cGris: "#2a2a2a"

    function avisar(t) { toast = t; tToast.restart() }
    Timer { id: tToast; interval: 3500; onTriggered: r.toast = "" }

    function ordenadas(c) {
        let orden = { e: 0, b: 1, o: 2, c: 3 }
        return c.slice().sort((a, b) => orden[J.palo(a)] - orden[J.palo(b)] || J.numero(a) - J.numero(b))
    }
    function tirar(c) {
        if (!miTurno) { avisar("Todavía no te toca"); return }
        if (!J.puedeTirar(estado, yo, c)) {
            if (estado.levantada !== "") avisar("Solo podés tirar el " + J.nombreCarta(estado.levantada) + " o pasar")
            else if (estado.acumulado > 0) avisar("Tirá un 12 o levantá " + estado.acumulado)
            else if (estado.jugadores.length === 2 && J.numero(c) === 7 && estado.manos[yo].length === 1) avisar("De a dos no se puede cortar con un 7")
            else avisar("No va: tiene que ser " + J.NOMBRE_PALO_PL[estado.palo] + ", un " + J.numero(J.arriba(estado)) + " o el comodín")
            return
        }
        if (J.numero(c) === J.COMODIN) { cartaDoce = c; return }
        mo.hacer({ accion: "jugar", carta: c })
    }

    // Atrás (lo llama main.qml)
    signal salirConfirmado()
    signal cerrarTodo()         // cierra Juegos y Runik
    function pedirSalir() {
        if (audiosMesa.ocupado) { audiosMesa.cancelar(); return }
        if (dlgInvitado.visible) { dlgInvitado.cerrar(); return }
        if (avisoEnlace.visible) { avisoEnlace.cerrar(); return }
        if (cartaDoce !== "") { cartaDoce = ""; return }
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
            if (!e) r.ultimoAviso = -1
            if (r.cartaDoce !== "" && !r.miTurno) r.cartaDoce = ""
        }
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
            Texto { text: "JODETE"; font.pixelSize: r.f * 2.2; width: parent.width; horizontalAlignment: Text.AlignHCenter }
            Texto {
                width: parent.width
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: "Jugás como: " + mo.miNombre().toUpperCase() + "\n(el nombre se cambia en el menú de Juegos)"
                font.pixelSize: r.f * 0.85
                color: r.cVerde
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
                Texto { text: "Compus:"; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [1, 2, 3]
                    Boton { texto: String(modelData); marcado: r.cfg.compus === modelData; onClick: r.cfg.compus = modelData }
                }
            }
            Row {
                spacing: r.m
                Texto { text: "Partida a:"; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [50, 100, 150]
                    Boton { texto: String(modelData); marcado: r.cfg.limite === modelData; onClick: r.cfg.limite = modelData }
                }
            }
            Boton { width: parent.width; texto: "Jugar contra " + (r.cfg.compus === 1 ? "la compu" : r.cfg.compus + " compus"); color: "#1d4d2c"; onClick: mo.crearMesa("solo") }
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
        juego: "jodete"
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

        // Arriba: turno y menú
        Rectangle {
            id: barra
            width: parent.width
            height: Math.max(txtTurno.implicitHeight, btnMenu.height) + r.m * 2
            color: r.miTurno ? "#3a2a00" : "#141414"
            Texto {
                id: txtTurno
                x: r.m
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - botonesBarra.width - r.m * 3
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: !r.estado ? (mo.conectado ? "Buscando la mesa " + mo.nombreMesa() : (mo.conectando ? "Conectando…" : "Sin conexión. Reintentando…"))
                      : J.textoTurno(r.estado, r.yo)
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
            Boton { visible: mo.rol === "anfitrion" && r.estado && r.estado.jugadores.length >= 2; width: parent.width
                    texto: "Empezar la partida"; color: "#1d4d2c"; onClick: mo.hacer({ accion: "empezar" }) }
            Row {
                spacing: r.m
                visible: mo.rol === "anfitrion"
                Boton { texto: "+ Compu"; onClick: mo.agregarCpu() }
                Boton { texto: "− Compu"; onClick: mo.quitarCpu() }
            }
            Boton { texto: "Salir de la mesa"; onClick: mo.salir() }
        }

        // ---- Rivales ----
        Flow {
            id: rivales
            visible: r.estado !== null && r.estado.fase !== "esperando"
            anchors.top: barra.bottom
            anchors.topMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            spacing: r.m
            Repeater {
                model: r.estado && r.estado.fase !== "esperando" ? r.estado.jugadores.length : 0
                Rectangle {
                    visible: index !== r.yo
                    readonly property bool leToca: r.estado.fase === "jugando" && r.estado.turno === index
                    width: txtRiv.implicitWidth + r.m * 2
                    height: txtRiv.implicitHeight + r.m
                    radius: r.m
                    color: "#000000"
                    border.width: leToca ? 4 : 2
                    border.color: leToca ? r.cAmarillo : "#ffffff"
                    Texto {
                        id: txtRiv
                        anchors.centerIn: parent
                        font.pixelSize: r.f * 0.85
                        text: J.nombre(r.estado, index) + ": " + (r.estado.manos[index] ? r.estado.manos[index].length : 0)
                              + " cartas · " + (r.estado.puntos[index] || 0) + " pts"
                    }
                }
            }
        }

        // ---- Pozo ----
        Item {
            id: zonaPozo
            visible: r.estado !== null && r.estado.fase !== "esperando" && r.estado.pozo.length > 0
            anchors.top: rivales.bottom
            anchors.bottom: acciones.top
            anchors.margins: r.m
            width: parent.width
            readonly property string cartaArriba: r.estado && r.estado.pozo.length ? J.arriba(r.estado) : ""
            Carta {
                id: cartaPozo
                carta: zonaPozo.cartaArriba
                height: Math.min(parent.height - txtPozo.height - r.m, (parent.width * 0.45) / 0.65)
                width: height * 0.65
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
            }
            Column {
                anchors.left: cartaPozo.right
                anchors.leftMargin: r.m
                anchors.verticalCenter: cartaPozo.verticalCenter
                spacing: r.m
                Texto { text: "Mazo\n" + (r.estado ? r.estado.mazo.length : 0); font.pixelSize: r.f * 0.8; horizontalAlignment: Text.AlignHCenter }
                Texto { visible: r.estado && r.estado.jugadores.length > 2; text: r.estado && r.estado.sentido > 0 ? "⟳" : "⟲"; font.pixelSize: r.f * 1.6 }
            }
            Texto {
                id: txtPozo
                anchors.top: cartaPozo.bottom
                anchors.topMargin: r.m * 0.5
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: r.estado && r.estado.acumulado > 0 ? r.cRojo : "#ffffff"
                text: !r.estado || !zonaPozo.cartaArriba ? ""
                      : r.estado.acumulado > 0 ? "¡Levanta " + r.estado.acumulado + " o tira un 12!"
                      : r.estado.palo !== J.palo(zonaPozo.cartaArriba) ? "Piden " + J.NOMBRE_PALO_PL[r.estado.palo].toUpperCase()
                      : "Palo: " + J.NOMBRE_PALO_PL[r.estado.palo]
            }
        }

        // ---- Acciones ----
        Flow {
            id: acciones
            visible: r.estado !== null && r.estado.fase !== "esperando"
            anchors.bottom: mano.top
            anchors.bottomMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            spacing: r.m
            Repeater {
                model: r.estado ? J.accionesPosibles(r.estado, r.yo) : []
                Boton {
                    texto: modelData.texto
                    color: modelData.accion === "ultima" ? "#5a3a00" : (modelData.accion === "siguiente" ? "#1d4d2c" : "#1c2a48")
                    onClick: mo.hacer({ accion: modelData.accion })
                }
            }
        }

        // ---- Mi mano ----
        ListView {
            id: mano
            visible: r.estado !== null && r.estado.fase === "jugando" && r.yo >= 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: r.m
            x: r.m
            width: parent.width - r.m * 2
            height: visible ? Math.min(parent.height * 0.28, r.width * 0.22 / 0.65) : 0
            orientation: ListView.Horizontal
            spacing: r.m * 0.6
            clip: true
            model: r.estado && r.yo >= 0 && r.estado.manos[r.yo] ? r.ordenadas(r.estado.manos[r.yo]) : []
            delegate: Carta {
                carta: modelData
                height: mano.height
                width: height * 0.65
                resaltada: r.miTurno && J.puedeTirar(r.estado, r.yo, modelData)
                apagada: r.miTurno && !resaltada
                onTocada: r.tirar(modelData)
            }
        }

        // ---- Fin de mano / abandonada ----
        Rectangle {
            visible: r.estado !== null && (r.estado.fase === "finMano" || r.estado.fase === "finPartida" || r.estado.fase === "abandonada")
            anchors.centerIn: parent
            width: parent.width * 0.9
            height: colFin.height + r.f * 2
            color: "#000000"
            border.color: r.cAmarillo
            border.width: 4
            radius: r.m
            Column {
                id: colFin
                anchors.centerIn: parent
                width: parent.width - r.f * 2
                spacing: r.m * 1.5
                Texto { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: r.f * 1.2; text: r.estado ? r.estado.resumen : "" }
                Repeater {
                    model: r.estado ? r.estado.jugadores.length : 0
                    Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: J.nombre(r.estado, index) + ": " + (r.estado.puntos[index] || 0) + " puntos" }
                }
                Boton { visible: r.estado && r.estado.fase === "finMano"; width: parent.width; texto: "Repartir otra mano"; color: "#1d4d2c"
                        onClick: mo.hacer({ accion: "siguiente" }) }
                Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: r.f * 0.8
                        text: r.estado ? "Partida a " + r.estado.limite + ". Gana el que tiene menos" : "" }
                Boton { visible: r.estado && r.estado.fase === "finPartida" && mo.rol === "anfitrion"; width: parent.width
                        texto: "Jugar otra partida"; color: "#1d4d2c"; onClick: mo.partidaNueva() }
                Boton { visible: r.estado && (r.estado.fase === "abandonada" || r.estado.fase === "finPartida"); width: parent.width
                        texto: "Volver al inicio"; onClick: mo.salir() }
            }
        }
    }

    // ================== ELEGIR PALO (comodín) ==================
    Capa {
        visible: r.cartaDoce !== ""
        titulo: "Tirás el comodín. ¿Qué palo pedís?"
        Repeater {
            model: J.PALOS
            Boton { width: parent.width; texto: J.NOMBRE_PALO_PL[modelData].toUpperCase()
                    onClick: { let c = r.cartaDoce; r.cartaDoce = ""; mo.hacer({ accion: "jugar", carta: c, palo: modelData }) } }
        }
        Boton { width: parent.width; texto: "Cancelar"; color: r.cGris; onClick: r.cartaDoce = "" }
    }

    // ================== MENÚ ==================
    Capa {
        visible: r.verMenu
        titulo: "Menú"
        Boton { width: parent.width; texto: "Voz: " + (r.cfg.voz ? "Sí" : "No"); onClick: r.cfg.voz = !r.cfg.voz }
        Boton { width: parent.width; texto: "Cartas: " + (r.cfg.imagenes ? "con dibujo" : "simples y grandes"); onClick: r.cfg.imagenes = !r.cfg.imagenes }
        Boton { width: parent.width; texto: "Reglas"; onClick: { r.verMenu = false; r.verReglas = true } }
        Texto { visible: mo.servidorPropio; width: parent.width; wrapMode: Text.WordWrap; text: "Mi IP: " + mo.textoIps(); color: r.cAmarillo }
        Texto {
            width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: r.f * 0.75
            text: r.estado && r.estado.historial.length ? r.estado.historial.slice(-5).join("\n") : ""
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
        titulo: "¿Querés salir del jodete?"
        Boton { width: parent.width; texto: "No, seguir jugando"; onClick: r.preguntarSalir = false }
        Boton { width: parent.width; texto: "Volver al menú de juegos"; color: "#5a1d1d"; onClick: { r.preguntarSalir = false; mo.abandonar(); r.salirConfirmado() } }
        Boton { width: parent.width; texto: "Cerrar todo"; color: "#5a1d1d"; onClick: { r.preguntarSalir = false; mo.abandonar(); r.cerrarTodo() } }
    }
    Capa {
        visible: r.verReglas
        titulo: "Reglas del jodete"
        Texto {
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: r.f * 0.8
            text: "• Tirá una carta del mismo NÚMERO o del mismo PALO que la de arriba del pozo.\n"
                + "• 10: COMODÍN. Va sobre cualquier carta y elegís el palo.\n"
                + "• 12: el siguiente levanta 2, salvo que tire otro 12 (se suman).\n"
                + "• 11: salta al siguiente.\n"
                + "• 7: cambia el sentido. De a dos: salta y obliga a taparlo con otra carta; no se corta con un 7.\n"
                + "• 1: no hace nada, pero vale 21 en el conteo.\n"
                + "• Si no tenés, levantás una. Si va, la podés tirar; si no, pasás.\n"
                + "• Con 2 cartas, tocá ¡Última! antes de tirar. Si te olvidás, levantás 2.\n"
                + "• El que se queda sin cartas corta. Los demás se anotan los tantos que les quedaron; si cortó con el comodín, valen doble.\n"
                + "• Cuando alguien llega al límite, gana el que tiene menos puntos."
        }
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
               horizontalAlignment: Text.AlignHCenter; text: b.texto; color: "#ffffff"; font.pixelSize: r.f * 0.9; font.bold: true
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
    component Carta: Rectangle {
        id: ca
        property string carta: ""
        property bool resaltada: false
        property bool apagada: false
        signal tocada()
        readonly property string p: carta !== "" ? J.palo(carta) : ""
        readonly property color tinta: ({ e: "#6f9bff", b: "#5fd36f", o: "#ffcc33", c: "#ff6060" })[p] || "#ffffff"
        radius: width * 0.08
        color: "#000000"
        border.width: resaltada ? Math.max(4, width * 0.06) : 2
        border.color: resaltada ? r.cAmarillo : "#ffffff"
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
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ca.carta !== "" ? J.numero(ca.carta) : ""
                   color: ca.tinta; font.pixelSize: ca.width * 0.5; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ca.p ? J.NOMBRE_PALO[ca.p].toUpperCase() : ""
                   color: ca.tinta; font.pixelSize: ca.width * 0.16; font.bold: true }
        }
        MouseArea { anchors.fill: parent; onClicked: ca.tocada() }
        Accessible.role: Accessible.Button
        Accessible.name: ca.carta !== "" ? J.nombreCarta(ca.carta) : ""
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

    Component.onCompleted: aplicarNombreJugador()
    Component.onDestruction: mo.salir()
}
