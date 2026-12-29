import QtQuick
import "Burako.js" as B

// Un juego bajado: sus fichas y arriba cuántas tiene, o si ya es canasta
Item {
    id: g
    property var juego: null
    property real t: 40                 // ancho de cada ficha
    property real titulo: 20            // alto del renglón de arriba
    property bool marcado: false        // se le pueden agregar las fichas elegidas
    property bool ultimo: false
    signal tocado()
    readonly property bool canasta: juego !== null && B.esCanasta(juego)
    width: juego ? juego.fichas.length * t : 0
    height: t * 1.35 + titulo
    Text {
        height: g.titulo
        width: Math.max(g.width, implicitWidth)
        verticalAlignment: Text.AlignVCenter
        text: !g.juego ? "" : g.canasta ? (g.juego.pura ? "★ PURA " : "IMPURA ") + g.juego.fichas.length : String(g.juego.fichas.length)
        color: g.canasta ? (g.juego.pura ? "#3cff8a" : "#ffe14d") : "#ffffff"
        font.pixelSize: g.titulo * 0.82
        font.bold: true
        Accessible.ignored: true
    }
    Rectangle {
        anchors.fill: filaFichas
        anchors.margins: -Math.max(3, g.t * 0.08)
        radius: g.t * 0.18
        visible: g.marcado || g.canasta || g.ultimo
        color: g.marcado ? "#3cff8a" : g.canasta ? (g.juego.pura ? "#3cff8a" : "#ffe14d") : "#ff9a1f"
    }
    Row {
        id: filaFichas
        y: g.titulo
        Repeater {
            model: g.juego ? g.juego.fichas : []
            Ficha { required property string modelData; required property int index
                    ficha: modelData; width: g.t; reemplaza: g.juego && g.juego.com === index ? g.juego.vale : "" }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: g.tocado() }
    Accessible.role: Accessible.Button
    Accessible.name: juego ? B.nombreJuego(juego) + ", " + B.describir(juego) + ", " + juego.fichas.length + " fichas" : ""
    Accessible.onPressAction: tocado()
}
