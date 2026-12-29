import QtQuick
import "../comun"
import "Ruleta.js" as T

// MESA DE RULETA: la rueda, el paño con las fichas de todos y las posiciones, para la tele.
// No juega ni habla. La abre el celular del que creó la mesa (comun/Tele.qml), que es el que hace girar la rueda.
Item {
    id: r
    anchors.fill: parent
    focus: true
    property real fs: 16
    property string servidor: ""
    property string mesa: "1"
    readonly property real f: fs * 1.15
    readonly property bool enMesa: true         // main.qml no revisa el portapapeles
    readonly property var e: mo.estado
    readonly property bool jugando: e !== null && e.fase === "jugando"
    property double vence: 0
    property double ahora: 0
    signal salirConfirmado()
    signal cerrarTodo()

    MotorMesa {
        id: mo
        juego: "ruleta"
        categoria: "runik-ruleta-tv"            // el celular que juega usa los otros ajustes
        reglas: T.reglas()
        mirando: true
        vozActiva: false
    }
    onEChanged: if (jugando) { ahora = Date.now(); vence = ahora + e.quedan }
    Timer { interval: 500; repeat: true; running: r.jugando; onTriggered: r.ahora = Date.now() }
    Component.onCompleted: {
        if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = true
        mo.cfg.servidor = servidor
        mo.cfg.mesa = mesa
        mo.unirme()
        forceActiveFocus()
    }
    Component.onDestruction: {
        if (typeof dispositivo !== "undefined") dispositivo.pantallaEncendida = false
        mo.salir()
    }
    property bool preguntarCerrar: false
    function pedirSalir() { preguntarCerrar = !preguntarCerrar }

    component Texto: Text { color: "#ffffff"; font.pixelSize: r.f; font.bold: true }
    Rectangle { anchors.fill: parent; color: "#000000" }
    Item {
        id: todo
        anchors.fill: parent
        anchors.margins: Math.min(r.width, r.height) * 0.02      // algunas teles recortan los bordes

        // ---- Jugando ----
        Item {
            anchors.fill: parent
            visible: r.jugando
            readonly property bool ancha: width > height
            id: juego
            Item {
                id: arriba
                width: parent.width
                height: r.f * 3
                Texto {
                    id: tiempo
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: r.f * (r.jugando && r.e.ultima ? 1.6 : 2.4)
                    color: r.jugando && r.vence - r.ahora < 60000 ? "#ff6b6b" : "#ffe14d"
                    text: !r.jugando ? "" : r.e.ultima ? "¡ÚLTIMA BOLA!" : T.textoTiempo(r.vence - r.ahora)
                }
                Texto {
                    anchors.left: tiempo.right
                    anchors.leftMargin: r.f
                    anchors.right: parent.right
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: r.f * 1.2
                    text: !r.jugando ? "" : r.e.girando ? "¡NO VA MÁS!" : r.e.salidos.length ? r.e.mensaje : "HAGAN SUS APUESTAS"
                }
            }
            Item {
                id: izquierda
                anchors.top: arriba.bottom
                width: juego.ancha ? parent.width * 0.38 : parent.width
                height: juego.ancha ? parent.height - arriba.height : parent.height * 0.36
                Rueda {
                    anchors.top: parent.top
                    width: parent.width
                    height: parent.height - ultimos.height - r.f * 0.5
                    numero: r.jugando ? r.e.giro.numero : -1
                    giroId: r.jugando ? r.e.giro.id : 0
                    girando: r.jugando && r.e.girando
                }
                Row {
                    id: ultimos
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: r.f * 1.8
                    spacing: r.f * 0.2
                    Repeater {
                        model: r.jugando ? r.e.salidos.slice(0, Math.max(1, Math.floor(izquierda.width / (r.f * 2)))) : []
                        Rectangle {
                            required property int modelData
                            required property int index
                            readonly property string q: T.color(modelData)
                            width: r.f * 1.8; height: width; radius: r.f * 0.3
                            color: q === "rojo" ? "#c81414" : q === "negro" ? "#000000" : "#0a8a30"
                            border.color: index === 0 ? "#ffe14d" : "#ffffff"
                            border.width: index === 0 ? 4 : 1.5
                            Texto { anchors.centerIn: parent; text: parent.modelData }
                        }
                    }
                }
            }
            Pano {
                id: pano
                anchors.top: juego.ancha ? arriba.bottom : izquierda.bottom
                anchors.topMargin: juego.ancha ? 0 : r.f * 0.5
                anchors.right: parent.right
                width: juego.ancha ? parent.width * 0.6 : parent.width
                height: Math.min(width / 14 * 5 * 1.15, (parent.height - arriba.height) * 0.62)
                acostado: true
                fichas: T.enPano(r.e, -1)
                salio: r.jugando && !r.e.girando && r.e.salidos.length ? r.e.salidos[0] : -1
            }
            Posiciones {
                id: pos
                anchors.top: pano.bottom
                anchors.topMargin: r.f * 0.6
                anchors.right: parent.right
                width: pano.width
                estado: r.jugando ? r.e : null
                readonly property int cuantos: r.jugando ? r.e.jugadores.length : 1
                columnas: 2
                f: Math.min(r.f * 1.3, (juego.height - y) / (Math.ceil(cuantos / 2) * 2.35))
            }
        }
        // ---- Esperando ----
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.9
            spacing: r.f * 0.7
            visible: !r.e || r.e.fase === "esperando"
            component Grande: Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: r.f * 1.7 }
            Rueda { width: parent.width; height: todo.height * 0.4 }
            Grande { text: r.e ? "Ruleta a " + T.reglas().textoLimite(r.e.limite) + ". Esperando que empiece" : !mo.conectado ? "Conectando con el celular…" : "Buscando la mesa " + r.mesa }
            Grande { visible: r.e !== null; color: "#ffe14d"; text: r.e ? r.e.jugadores.map(j => j.nombre).join("   ·   ") : "" }
        }
        // ---- Fin ----
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.7
            spacing: r.f
            visible: r.e !== null && (r.e.fase === "finPartida" || r.e.fase === "abandonada")
            Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: "#ffe14d"; font.pixelSize: r.f * 2.4; text: r.e ? r.e.resumen : "" }
            Posiciones { width: parent.width; estado: r.e && r.e.fase === "finPartida" ? r.e : null; f: r.f * 1.4 }
        }
    }
    Rectangle {
        visible: r.e !== null && !mo.conectado
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: r.f
        width: tCorte.implicitWidth + r.f * 2
        height: tCorte.implicitHeight + r.f
        color: "#c81414"
        radius: r.f * 0.4
        Texto { id: tCorte; anchors.centerIn: parent; text: "Se cortó la conexión con el celular. Reintentando…" }
    }
    MouseArea { anchors.fill: parent; enabled: !r.preguntarCerrar; onDoubleClicked: r.pedirSalir() }
    Keys.onEscapePressed: r.pedirSalir()
    Rectangle {
        visible: r.preguntarCerrar
        anchors.fill: parent
        color: "#e0000000"
        MouseArea { anchors.fill: parent; onClicked: r.preguntarCerrar = false }
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.8, r.f * 26)
            spacing: r.f
            component Op: Rectangle {
                id: op
                property string texto: ""
                signal click()
                width: parent.width; height: r.f * 3; radius: r.f * 0.4; color: "#000000"; border.color: "#ffffff"; border.width: 3
                Texto { anchors.centerIn: parent; text: op.texto; font.pixelSize: r.f * 1.3 }
                MouseArea { anchors.fill: parent; onClicked: op.click() }
                Accessible.role: Accessible.Button
                Accessible.name: texto
                Accessible.onPressAction: click()
            }
            Op { texto: "SEGUIR MOSTRANDO LA MESA"; onClick: r.preguntarCerrar = false }
            Op { texto: "VOLVER A JUEGOS"; onClick: r.salirConfirmado() }
            Op { texto: "CERRAR LA MESA"; border.color: "#ff6b6b"; onClick: r.cerrarTodo() }
        }
    }
}
