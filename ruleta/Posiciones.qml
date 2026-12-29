import QtQuick
import "Ruleta.js" as T

// Quién va ganando. columnas: en la tele van varias
Grid {
    id: po
    property var estado: null
    property int yo: -1
    property real f: 24
    property int columnas: 1
    readonly property bool fin: estado !== null && estado.fase === "finPartida"
    columns: columnas
    spacing: f * 0.4
    Repeater {
        model: po.estado && po.estado.saldos ? T.tabla(po.estado) : []
        Rectangle {
            id: re
            required property var modelData
            required property int index
            width: (po.width - po.spacing * (po.columnas - 1)) / po.columnas
            height: po.f * 1.9
            radius: po.f * 0.3
            color: "#000000"
            opacity: modelData.fuera ? 0.55 : 1
            border.width: po.fin && index === 0 && !modelData.fuera ? 5 : 2
            border.color: po.fin && index === 0 && !modelData.fuera ? "#ffe14d" : "#ffffff"
            Rectangle { id: pt; x: po.f * 0.4; anchors.verticalCenter: parent.verticalCenter; width: po.f * 0.9; height: width; radius: width / 2; color: T.COLORES[re.modelData.i % T.COLORES.length] }
            Text { id: tn; anchors.left: pt.right; anchors.leftMargin: po.f * 0.4; anchors.right: tt.left; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                   text: re.modelData.nombre + (re.modelData.i === po.yo ? " (vos)" : ""); color: "#ffffff"; font.pixelSize: po.f; font.bold: true }
            Text { id: tt; anchors.right: parent.right; anchors.rightMargin: po.f * 0.4; anchors.verticalCenter: parent.verticalCenter
                   text: re.modelData.fuera ? "AFUERA" : re.modelData.total; color: re.modelData.fuera ? "#ff6b6b" : "#ffe14d"; font.pixelSize: po.f * 1.15; font.bold: true }
        }
    }
}
