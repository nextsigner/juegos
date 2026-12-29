import QtQuick
import "Ruleta.js" as T

// La rueda. Cuando cambia giroId con girando en true, da vueltas y la bola cae en "numero"
Item {
    id: ru
    property int numero: -1
    property int giroId: 0
    property bool girando: false
    property int visto: 0               // el último giro ya mostrado
    readonly property real lado: Math.min(width, height)
    readonly property real paso: 360 / 37
    property real radioBola: 0.93       // 1 = el borde

    onGiroIdChanged: Qt.callLater(actualizar)
    onGirandoChanged: Qt.callLater(actualizar)
    Component.onCompleted: actualizar()
    function actualizar() {
        if (numero < 0) { visto = 0; return }       // partida nueva
        if (giroId === visto) return
        visto = giroId
        if (girando) girar(); else asentar()
    }
    function angulo() { return T.RUEDA.indexOf(numero) * paso }
    function asentar() { anima.stop(); radioBola = 0.6; brazo.rotation = disco.rotation + angulo() }
    function girar() {
        anima.stop()
        disco.rotation = disco.rotation % 360
        brazo.rotation = brazo.rotation % 360
        radioBola = 0.93
        aDisco.to = disco.rotation + 720 + Math.random() * 360
        // La bola va para el otro lado y termina en el casillero, que también se mueve
        let fin = aDisco.to + angulo()
        aBola.to = fin - 360 * Math.ceil((fin - brazo.rotation + 2600) / 360)
        anima.start()
    }
    ParallelAnimation {
        id: anima
        NumberAnimation { id: aDisco; target: disco; property: "rotation"; duration: T.DURA_GIRO; easing.type: Easing.OutQuad }
        NumberAnimation { id: aBola; target: brazo; property: "rotation"; duration: T.DURA_GIRO; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: T.DURA_GIRO * 0.62 }
            NumberAnimation { target: ru; property: "radioBola"; to: 0.6; duration: T.DURA_GIRO * 0.3; easing.type: Easing.OutBounce }
        }
    }

    Item {
        id: disco
        anchors.centerIn: parent
        width: ru.lado
        height: ru.lado
        Canvas {
            id: lienzo
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                let c = getContext("2d"), R = width / 2, s = 2 * Math.PI / 37
                c.reset()
                let circulo = (radio, relleno) => { c.beginPath(); c.arc(R, R, R * radio, 0, 2 * Math.PI); c.fillStyle = relleno; c.fill() }
                circulo(1, "#5a3414")
                circulo(0.88, "#d8b04a")
                for (let k = 0; k < 37; k++) {
                    let a = k * s - Math.PI / 2 - s / 2, q = T.color(T.RUEDA[k])
                    c.beginPath()
                    c.moveTo(R, R)
                    c.arc(R, R, R * 0.86, a, a + s)
                    c.closePath()
                    c.fillStyle = q === "rojo" ? "#c81414" : q === "negro" ? "#000000" : "#0a8a30"
                    c.fill()
                    c.lineWidth = Math.max(1, R * 0.006)
                    c.strokeStyle = "#d8b04a"
                    c.stroke()
                }
                circulo(0.5, "#d8b04a")
                circulo(0.48, "#3a200c")
            }
        }
        Repeater {
            model: 37
            Item {
                required property int index
                anchors.fill: parent
                rotation: index * ru.paso
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.085; text: T.RUEDA[index]; color: "#ffffff"; font.pixelSize: ru.lado * 0.047; font.bold: true }
            }
        }
    }
    Item {
        id: brazo
        anchors.centerIn: parent
        width: ru.lado
        height: ru.lado
        visible: ru.numero >= 0
        Rectangle {
            width: ru.lado * 0.045; height: width; radius: width / 2
            color: "#ffffff"
            border.color: "#000000"
            border.width: Math.max(1, width * 0.08)
            anchors.horizontalCenter: parent.horizontalCenter
            y: ru.lado / 2 * (1 - ru.radioBola) - height / 2
        }
    }
    // En el medio, el último número que salió
    Rectangle {
        readonly property string q: ru.numero >= 0 ? T.color(ru.numero) : ""
        anchors.centerIn: parent
        width: ru.lado * 0.36; height: width; radius: width / 2
        visible: !ru.girando && ru.numero >= 0
        color: q === "rojo" ? "#c81414" : q === "negro" ? "#000000" : "#0a8a30"
        border.color: "#ffe14d"
        border.width: Math.max(3, width * 0.03)
        Text { anchors.centerIn: parent; text: ru.numero; color: "#ffffff"; font.pixelSize: parent.width * 0.6; font.bold: true }
    }
    Accessible.role: Accessible.StaticText
    Accessible.name: girando ? "La ruleta está girando" : numero >= 0 ? "Salió el " + T.nombreNumero(numero) : "Ruleta"
}
