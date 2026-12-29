import QtQuick
import "Ruleta.js" as T

// El paño con las fichas apostadas. Acostado en la tele, parado en el celular
Item {
    id: p
    property bool acostado: false
    property var fichas: []             // de Ruleta.enPano()
    property int salio: -1              // se marca el último número
    property int marcado: -1            // el primero de un caballo
    readonly property var med: T.medidas(acostado)
    readonly property real uw: width / med.w
    readonly property real uh: height / med.h
    readonly property real um: Math.min(uw, uh)
    signal tocado(string id)
    Repeater {
        model: T.casilleros(p.acostado)
        Rectangle {
            id: ca
            required property var modelData
            readonly property int num: modelData.id.charAt(0) === "n" && modelData.id !== "negro" ? Number(modelData.id.slice(1)) : -1
            readonly property bool resalta: num >= 0 && (num === p.salio || num === p.marcado)
            x: modelData.x * p.uw; y: modelData.y * p.uh
            width: modelData.w * p.uw; height: modelData.h * p.uh
            z: resalta ? 1 : 0
            color: ({ rojo: "#c81414", negro: "#000000", cero: "#0a8a30" })[modelData.color] || "#0a4a24"
            border.color: resalta ? (num === p.marcado ? "#3cff8a" : "#ffe14d") : "#ffffff"
            border.width: resalta ? Math.max(5, p.um * 0.1) : 1.5
            Text {
                anchors.centerIn: parent
                // Los casilleros angostos y altos llevan el texto parado
                readonly property bool parado: ca.height > ca.width * 1.6
                rotation: parado ? -90 : 0
                text: ca.modelData.texto
                color: "#ffffff"
                font.bold: true
                font.pixelSize: ca.num >= 0 ? p.um * 0.62 : Math.min(p.um * 0.5, (parado ? ca.height : ca.width) / Math.max(3, ca.modelData.texto.length) * 1.4)
                Accessible.ignored: true
            }
            MouseArea { anchors.fill: parent; onClicked: p.tocado(ca.modelData.id) }
            Accessible.role: Accessible.Button
            Accessible.name: ca.num >= 0 ? T.nombreNumero(ca.num) : T.nombreApuesta(modelData.id)
            Accessible.onPressAction: p.tocado(modelData.id)
        }
    }
    Repeater {
        model: p.fichas
        Rectangle {
            required property var modelData
            readonly property var c: T.centro(modelData.id, p.acostado)
            readonly property real corre: (modelData.k - (modelData.n - 1) / 2) * p.um * 0.3
            z: 5
            height: p.um * 0.56
            width: Math.max(height, tm.implicitWidth + height * 0.35)
            radius: height / 2
            x: c.x * p.uw - width / 2 + corre
            y: c.y * p.uh - height / 2 + corre * 0.6
            color: T.COLORES[modelData.i % T.COLORES.length]
            border.color: "#000000"
            border.width: Math.max(2, height * 0.08)
            Text { id: tm; anchors.centerIn: parent; text: parent.modelData.monto; color: "#000000"; font.pixelSize: parent.height * 0.62; font.bold: true; Accessible.ignored: true }
        }
    }
}
