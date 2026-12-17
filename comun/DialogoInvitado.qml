import QtQuick
import QtQuick.Controls

// Cuadro que aparece al tocar "Invitar a alguien que está en casa" o "Invitar a alguien que está fuera de casa" (videntes):
// el nombre que se le pone al invitado y si ve el juego en modo vidente o no vidente.
// En la versión para no videntes es la pantalla "invitado" de cada juego.
// "voz" y activar() son para el modo exploración del Truco (truco/Exploracion.qml).

Rectangle {
    id: d
    anchors.fill: parent
    z: 40
    visible: false
    color: "#000000"

    property real fs: 24
    signal crear(var invitado)

    property bool noVidente: false
    property string aviso: ""
    property bool porInternet: false

    function abrir(internet) {
        porInternet = internet === true
        aviso = ""
        campo.text = inv.nombre
        noVidente = inv.noVidente
        flick.contentY = 0
        visible = true
    }
    function cerrar() {
        Qt.inputMethod.hide()
        campo.focus = false
        visible = false
    }
    function aceptar() {
        Qt.inputMethod.commit()
        if (campo.text.trim() === "") {
            aviso = "Escribí el nombre del invitado"
            flick.contentY = 0
            campo.forceActiveFocus()
            return
        }
        inv.poner(campo.text)
        inv.noVidente = noVidente
        cerrar()
        crear(inv.datos())
    }

    Invitado { id: inv }
    MouseArea { anchors.fill: parent }      // no deja tocar lo de abajo

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: d.SafeArea.margins.top
        anchors.bottomMargin: d.SafeArea.margins.bottom
        contentHeight: col.height + d.fs * 2
        clip: true
        Column {
            id: col
            x: d.fs
            y: d.fs
            width: flick.width - d.fs * 2
            spacing: d.fs * 0.7
            Titulo { text: "¿A quién invitás?"; font.pixelSize: d.fs * 1.5 }
            Titulo { text: "Nombre del invitado" }
            TextField {
                id: campo
                width: parent.width
                maximumLength: 20
                color: "#ffffff"
                font.pixelSize: d.fs * 1.3
                font.bold: true
                placeholderText: "Nombre"
                placeholderTextColor: "#a0a0a0"
                inputMethodHints: Qt.ImhNoPredictiveText
                background: Rectangle {
                    implicitHeight: d.fs * 2.6
                    color: "#000000"
                    border.color: campo.activeFocus ? "#ffe14d" : "#ffffff"
                    border.width: 4
                    radius: d.fs * 0.2
                }
                onTextEdited: d.aviso = ""
                onAccepted: { Qt.inputMethod.hide(); campo.focus = false }
                Accessible.name: "Nombre del invitado"
                property string voz: "Campo de texto, nombre del invitado: " + (text !== "" ? text : "vacío") + ". Tocá dos veces para escribir"
                function activar() { forceActiveFocus(); cursorPosition = text.length; Qt.inputMethod.show() }
            }
            Titulo { visible: d.aviso !== ""; text: d.aviso; color: "#ff6b6b" }
            Titulo { text: "¿Cómo ve el juego el invitado?" }
            Opcion { texto: "Vidente"; elegible: true; elegida: !d.noVidente; onClick: d.noVidente = false }
            Opcion { texto: "No vidente"; elegible: true; elegida: d.noVidente; onClick: d.noVidente = true }
            Item { width: 1; height: d.fs * 0.3 }
            Opcion { texto: d.porInternet ? "CREAR MESA POR INTERNET" : "CREAR SERVIDOR"; color: "#1d4d2c"; border.color: "#3ccf7a"; onClick: d.aceptar() }
            Opcion { texto: "Cancelar"; onClick: d.cerrar() }
        }
    }

    component Titulo: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: "#ffffff"
        font.pixelSize: d.fs
        font.bold: true
    }
    component Opcion: Rectangle {
        id: o
        property string texto: ""
        property bool elegible: false
        property bool elegida: false
        signal click()
        readonly property string voz: texto + (elegible ? (elegida ? ", elegido" : ", sin elegir") : "")
        function activar() { click() }
        width: parent.width
        height: Math.max(d.fs * 2.6, t.implicitHeight + d.fs)
        radius: d.fs * 0.3
        color: "#000000"
        border.color: elegida ? "#ffe14d" : "#ffffff"
        border.width: elegida ? 6 : 2
        Text {
            id: t
            anchors.centerIn: parent
            width: parent.width - d.fs
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: (o.elegida ? "✓ " : "") + o.texto
            color: "#ffffff"
            font.pixelSize: d.fs * 1.2
            font.bold: true
            Accessible.ignored: true
        }
        MouseArea { anchors.fill: parent; onClicked: o.click() }
        Accessible.role: elegible ? Accessible.RadioButton : Accessible.Button
        Accessible.name: voz
        Accessible.onPressAction: o.click()
    }
}
