import QtQuick
import "Burako.js" as B

// La mesa entera: equipos con sus juegos, mazo y pozo. La usan la tele (MesaTv.qml) y la pestaña
// LA MESA del celular. Las fichas se achican o agrandan solas para que entre todo.
Item {
    id: tb
    property var estado: null
    property int yo: -1
    property real f: 24
    readonly property var v: estado && estado.juegos ? B.vista(estado, yo) : null
    readonly property var equipos: v ? v.equipos : []
    readonly property bool ancha: width > height
    readonly property real sep: f * 0.5

    Grid {
        id: gr
        width: parent.width
        anchors.top: parent.top
        anchors.bottom: abajo.top
        anchors.bottomMargin: tb.sep
        columns: tb.ancha ? Math.max(1, tb.equipos.length) : 1
        spacing: tb.sep
        readonly property int filas: tb.ancha ? 1 : Math.max(1, tb.equipos.length)
        Repeater {
            model: tb.equipos.length
            Rectangle {
                id: eq
                required property int index
                readonly property var q: tb.equipos[index] || null
                readonly property bool leToca: q !== null && q.jugadores.some(j => j.leToca)
                width: (gr.width - gr.spacing * (gr.columns - 1)) / gr.columns
                height: (gr.height - gr.spacing * (gr.filas - 1)) / gr.filas
                color: "#0a2a18"
                radius: tb.f * 0.4
                border.width: leToca ? 6 : 2
                border.color: leToca ? "#ffe14d" : "#ffffff"
                Column {
                    id: cab
                    x: tb.sep; y: tb.sep
                    width: parent.width - tb.sep * 2
                    Text { width: parent.width; elide: Text.ElideRight; color: "#ffffff"; font.pixelSize: tb.f * 1.1; font.bold: true
                           text: eq.q ? eq.q.nombre.toUpperCase() + ":  " + eq.q.puntos : "" }
                    Text { width: parent.width; wrapMode: Text.Wrap; color: "#ffffff"; font.pixelSize: tb.f * 0.8; font.bold: true
                           text: !eq.q ? "" : "En la mesa: " + eq.q.bajados + "   Muerto: " + (eq.q.muerto ? "tomado" : "sin tomar") }
                    Flow {
                        width: parent.width
                        spacing: tb.f * 0.8
                        Repeater {
                            model: eq.q ? eq.q.jugadores : []
                            Text { required property var modelData
                                   color: modelData.leToca ? "#ffe14d" : modelData.fichas <= 3 ? "#ff9a1f" : "#ffffff"; font.pixelSize: tb.f * 0.9; font.bold: true
                                   text: (modelData.leToca ? "▶ " : "") + modelData.nombre + ": " + modelData.fichas + (modelData.fichas === 1 ? " ficha" : " fichas") }
                        }
                    }
                }
                Item {
                    id: zonaJ
                    anchors.top: cab.bottom
                    anchors.topMargin: tb.sep
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: tb.sep
                    x: tb.sep * 1.4
                    width: parent.width - tb.sep * 2.8
                    clip: true
                    readonly property real tit: tb.f * 0.9
                    readonly property real t: B.tamanoQueEntra(eq.q ? eq.q.juegos.map(j => j.fichas.length) : [], width, height, 1.35, tb.sep, tit, tb.f * 0.7, tb.f * 2.6)
                    Flow {
                        width: parent.width
                        spacing: tb.sep
                        Repeater {
                            model: eq.q ? eq.q.juegos : []
                            JuegoFichas { required property var modelData
                                          juego: modelData; t: zonaJ.t; titulo: zonaJ.tit; ultimo: tb.estado !== null && tb.estado.ultimo === modelData.id }
                        }
                    }
                }
            }
        }
    }

    // ---- Mazo y pozo ----
    Row {
        id: abajo
        anchors.bottom: parent.bottom
        width: parent.width
        height: tb.v ? tb.f * 4.2 : 0
        visible: tb.v !== null
        spacing: tb.f
        readonly property real tf: tb.f * 2.1
        Column {
            Text { text: "MAZO"; color: "#ffffff"; font.pixelSize: tb.f * 0.85; font.bold: true }
            Ficha { width: abajo.tf; tapada: true
                Text { anchors.centerIn: parent; text: tb.v ? tb.estado.mazo.length : ""; color: "#ffffff"; font.pixelSize: tb.f * 1.1; font.bold: true } }
        }
        Column {
            id: colPozo
            width: parent.width - x
            readonly property var pozo: tb.v ? tb.estado.pozo : []
            Text { text: "POZO: " + colPozo.pozo.length; color: "#ffffff"; font.pixelSize: tb.f * 0.85; font.bold: true }
            // La de arriba a la izquierda y entera. Las demás se van tapando si no entran
            Item {
                width: parent.width
                height: abajo.tf * 1.35
                readonly property real paso: colPozo.pozo.length < 2 ? 0 : Math.min(abajo.tf * 1.05, (width - abajo.tf) / (colPozo.pozo.length - 1))
                id: filaPozo
                Repeater {
                    model: colPozo.pozo.length
                    Ficha { required property int index
                            x: index * filaPozo.paso; z: -index
                            width: abajo.tf; nueva: index === 0; ficha: colPozo.pozo[colPozo.pozo.length - 1 - index] || "" }
                }
            }
        }
    }
}
