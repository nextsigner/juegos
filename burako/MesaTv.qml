import QtQuick
import "../comun"
import "Burako.js" as B

// MESA DE BURAKO: la mesa para la tele. No juega, no se sienta y no habla: mira la partida y la muestra.
// La abre el celular del que creó la mesa (BurakoApp.qml), en otra ventana de Runik y en la pantalla que se elija:
//   folder=<carpeta de juegos>|juego=burako|mesatv=1|servidor=127.0.0.1:8765|mesa=1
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
    signal salirConfirmado()
    signal cerrarTodo()

    MotorMesa {
        id: mo
        juego: "burako"
        categoria: "runik-burako-tv"            // el celular que juega usa los otros ajustes
        reglas: B.reglas()
        mirando: true
        vozActiva: false
    }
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

    Rectangle { anchors.fill: parent; color: "#000000" }
    Item {
        anchors.fill: parent
        anchors.margins: Math.min(r.width, r.height) * 0.02      // algunas teles recortan los bordes
        Text {
            id: arriba
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: "#ffe14d"
            font.pixelSize: r.f * 1.5
            font.bold: true
            text: !r.e ? "MESA DE BURAKO" : r.e.fase === "jugando" ? B.textoTurno(r.e, -1).toUpperCase() : "BURAKO A " + r.e.limite
        }
        Text {
            id: mensaje
            anchors.top: arriba.bottom
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: "#ffffff"
            font.pixelSize: r.f
            font.bold: true
            text: r.e && r.e.fase === "jugando" ? r.e.mensaje : ""
        }
        Tablero {
            anchors.top: mensaje.bottom
            anchors.topMargin: r.f * 0.4
            anchors.bottom: parent.bottom
            width: parent.width
            estado: r.e
            f: r.f
            visible: r.e !== null && r.e.fase === "jugando"
        }
        // ---- Esperando ----
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.9
            spacing: r.f
            visible: !r.e || r.e.fase === "esperando"
            component Grande: Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: "#ffffff"; font.pixelSize: r.f * 1.8; font.bold: true }
            Grande { text: r.e ? "Esperando que empiece la partida" : !mo.conectado ? "Conectando con el celular…" : "Buscando la mesa " + r.mesa }
            Repeater {
                model: r.e ? r.e.jugadores : []
                Grande { required property var modelData; required property int index
                         color: r.e.jugadores.length === 4 && index % 2 ? "#ffe14d" : "#3cff8a"; text: modelData.nombre }
            }
            Grande { visible: r.e !== null && r.e.jugadores.length === 4; font.pixelSize: r.f * 1.2; text: "Los del mismo color son pareja" }
        }
        // ---- Fin de la mano ----
        Cuentas {
            anchors.centerIn: parent
            width: parent.width * 0.85
            visible: r.e !== null && (r.e.fase === "finMano" || r.e.fase === "finPartida" || r.e.fase === "abandonada")
            estado: r.e
            f: r.f * 1.35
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
        Text { id: tCorte; anchors.centerIn: parent; text: "Se cortó la conexión con el celular. Reintentando…"; color: "#ffffff"; font.pixelSize: r.f; font.bold: true }
    }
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
                Text { anchors.centerIn: parent; text: op.texto; color: "#ffffff"; font.pixelSize: r.f * 1.3; font.bold: true }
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
    MouseArea { anchors.fill: parent; enabled: !r.preguntarCerrar; onDoubleClicked: r.pedirSalir() }
    Keys.onEscapePressed: r.pedirSalir()
}
