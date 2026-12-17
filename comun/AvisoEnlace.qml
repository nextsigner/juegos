import QtQuick

// Cartel que aparece al crear un servidor o una mesa (videntes): el enlace para el invitado ya está en el
// portapapeles y se puede compartir en otra aplicación.
// En la versión para no videntes se dice con la voz y "Compartir el enlace" es una opción de la mesa.
// "voz" y activar() son para el modo exploración del Truco (truco/Exploracion.qml).

Rectangle {
    id: a
    anchors.fill: parent
    z: 41
    visible: false
    color: "#000000"

    property real fs: 24
    property var avisos: null           // el PushOver del juego
    property string problema: ""
    signal dijo(string texto)           // para el modo accesibilidad del Truco

    function cerrar() { visible = false }
    function compartir() {
        problema = avisos.compartir() ? "" : "No se pudo abrir el menú Compartir. " + (avisos.copiado ? "El enlace está copiado: pegalo en WhatsApp" : "")
        if (problema !== "") dijo(problema)
    }

    Connections {
        target: a.avisos
        function onEnlaceCopiado() {
            a.problema = ""
            flick.contentY = 0
            a.visible = true
            a.dijo(titulo.text + ". " + explica.text)
        }
        function onEnlaceChanged() { if (a.avisos.enlace === "") a.cerrar() }       // se salió de la mesa
        function onInvitadoEntro() { a.cerrar() }
    }

    MouseArea { anchors.fill: parent }      // no deja tocar lo de abajo

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: a.SafeArea.margins.top
        anchors.bottomMargin: a.SafeArea.margins.bottom
        contentHeight: col.height + a.fs * 2
        clip: true
        Column {
            id: col
            x: a.fs
            y: a.fs
            width: flick.width - a.fs * 2
            spacing: a.fs * 0.8
            Titulo {
                id: titulo
                text: a.avisos && a.avisos.copiado ? "✓ El enlace ya se copió en el portapapeles" : "El enlace de la mesa está listo"
                color: "#3ccf7a"
                font.pixelSize: a.fs * 1.5
            }
            Titulo {
                id: explica
                text: a.avisos && a.avisos.copiado ? "Pegalo en un mensaje para tu invitado, o tocá Compartir" : "No se pudo copiar. Tocá Compartir para mandárselo a tu invitado"
            }
            Opcion { texto: "COMPARTIR EN OTRA APLICACIÓN"; color: "#1d4d2c"; border.color: "#3ccf7a"; onClick: a.compartir() }
            Opcion { texto: "IR A LA MESA"; onClick: a.cerrar() }
            Titulo { visible: a.problema !== ""; text: a.problema; color: "#ff6b6b" }
            Titulo {
                visible: a.avisos !== null && a.avisos.porInternet
                color: a.avisos && a.avisos.publicado === "no" ? "#ff6b6b" : "#ffffff"
                text: !a.avisos ? "" : a.avisos.publicado === "si" ? "También quedó publicado en internet: si tu invitado abre Juegos en Runik, entra solo a la mesa"
                    : a.avisos.publicado === "no" ? "Todavía no se pudo publicar en internet, así que tu invitado no va a entrar solo. " + a.avisos.problema + ". Se sigue intentando. Mientras tanto, mandale el enlace"
                    : "Publicando el enlace en internet…"
            }
            Titulo { text: a.avisos ? a.avisos.enlace : ""; font.pixelSize: a.fs * 0.7; wrapMode: Text.WrapAnywhere; Accessible.ignored: true }
        }
    }

    component Titulo: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: "#ffffff"
        font.pixelSize: a.fs
        font.bold: true
    }
    component Opcion: Rectangle {
        id: o
        property string texto: ""
        signal click()
        readonly property string voz: texto.toLowerCase()
        function activar() { click() }
        width: parent.width
        height: Math.max(a.fs * 2.8, t.implicitHeight + a.fs)
        radius: a.fs * 0.3
        color: "#000000"
        border.color: "#ffffff"
        border.width: 3
        Text {
            id: t
            anchors.centerIn: parent
            width: parent.width - a.fs
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: o.texto
            color: "#ffffff"
            font.pixelSize: a.fs * 1.2
            font.bold: true
            Accessible.ignored: true
        }
        MouseArea { anchors.fill: parent; onClicked: o.click() }
        Accessible.role: Accessible.Button
        Accessible.name: voz
        Accessible.onPressAction: o.click()
    }
}
