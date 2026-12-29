import QtQuick
import "Burako.js" as B

// Las cuentas al terminar la mano, un equipo por columna
Column {
    id: cu
    property var estado: null
    property int yo: -1
    property real f: 24
    readonly property var cuentas: estado && estado.detalle ? estado.detalle : []
    readonly property var filas: [["Fichas bajadas", d => d.fichas], ["Canastas puras: ", d => d.puras * 200, "puras"], ["Canastas impuras: ", d => d.impuras * 100, "impuras"],
                                  ["Cierre", d => d.cierre], ["Sin tomar el muerto", d => d.muerto], ["Quedaron en la mano", d => d.enMano], ["ESTA MANO", d => d.total], ["TOTAL", d => d.acumulado]]
    spacing: f * 0.35
    Text { width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; color: "#ffe14d"; font.pixelSize: cu.f * 1.2; font.bold: true
           text: cu.estado ? cu.estado.resumen : "" }
    component Celda: Text { color: "#ffffff"; font.pixelSize: cu.f * 0.85; font.bold: true; wrapMode: Text.Wrap }
    Row {
        visible: cu.cuentas.length > 0
        width: parent.width
        Celda { width: parent.width * 0.4; text: "" }
        Repeater { model: cu.cuentas
            Celda { required property var modelData; width: cu.width * 0.6 / cu.cuentas.length; horizontalAlignment: Text.AlignRight; text: B.nombreEquipo(cu.estado, modelData.equipo, cu.yo) } }
    }
    Repeater {
        model: cu.cuentas.length ? cu.filas : []
        Row {
            id: ren
            required property var modelData
            required property int index
            readonly property bool fuerte: index >= cu.filas.length - 2
            width: cu.width
            Celda { width: parent.width * 0.4; color: ren.fuerte ? "#ffe14d" : "#ffffff"
                    text: ren.modelData[2] ? ren.modelData[0] + cu.cuentas.map(d => d[ren.modelData[2]]).join(" / ") : ren.modelData[0] }
            Repeater { model: cu.cuentas
                Celda { required property var modelData; width: cu.width * 0.6 / cu.cuentas.length; horizontalAlignment: Text.AlignRight
                        color: ren.fuerte ? "#ffe14d" : "#ffffff"; font.pixelSize: cu.f * (ren.fuerte ? 1.15 : 0.85); text: ren.modelData[1](modelData) } }
        }
    }
}
