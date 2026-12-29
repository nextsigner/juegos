import QtQuick
import "Burako.js" as B

// Una ficha: fondo del color, número grande. Con "reemplaza" es un comodín y abajo dice qué número ocupa
Rectangle {
    id: fi
    property string ficha: ""
    property bool elegida: false
    property bool nueva: false
    property string reemplaza: ""
    property bool tapada: false
    readonly property string c: ficha === "" ? "" : B.color(ficha)
    readonly property color tinta: c === "m" ? "#000000" : "#ffffff"
    height: width * 1.35
    radius: width * 0.14
    color: tapada ? "#5a3a1a" : ({ r: "#c81414", a: "#1550d8", m: "#ffd400", n: "#000000", j: "#8a1fb0" })[c] || "#303030"
    border.width: Math.max(2, width * (elegida || nueva ? 0.09 : 0.04))
    border.color: elegida ? "#3cff8a" : nueva ? "#ff9a1f" : "#ffffff"
    Text {
        visible: !fi.tapada
        anchors.centerIn: parent
        anchors.verticalCenterOffset: fi.reemplaza !== "" ? -fi.height * 0.13 : 0
        text: fi.c === "j" ? "★" : fi.ficha === "" ? "" : B.numero(fi.ficha)
        color: fi.tinta
        font.pixelSize: fi.width * (fi.reemplaza !== "" ? 0.55 : 0.68)
        font.bold: true
        Accessible.ignored: true
    }
    Rectangle {
        visible: fi.reemplaza !== "" && !fi.tapada
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: fi.width * 0.1
        width: fi.width * 0.72
        height: fi.width * 0.42
        radius: height * 0.2
        color: "#ffffff"
        Text { anchors.centerIn: parent; text: fi.reemplaza; color: "#000000"; font.pixelSize: fi.width * 0.38; font.bold: true; Accessible.ignored: true }
    }
    Accessible.role: Accessible.StaticText
    Accessible.name: ficha === "" || tapada ? "" : B.nombreFicha(ficha) + (reemplaza !== "" ? " en lugar del " + reemplaza : "") + (elegida ? ", elegida" : "")
}
