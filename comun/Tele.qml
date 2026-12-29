import QtQuick

// Abre la mesa de un juego en otra pantalla (la tele conectada como escritorio), en otra ventana de Runik.
// La otra ventana es Juegos con "juego=<id>|mesatv=1|servidor=…|mesa=…": ver abrirTv() en main.qml.
// Va encima de todo mientras se elige la pantalla.
Rectangle {
    id: te
    property var motor: null             // el MotorMesa del juego
    property real fs: 24
    property string nombre: ""          // "Mesa de Ruleta"
    property var pantallas: []
    property int ranura: 0              // la ventana de Runik que se abrió
    property double ahora: 0
    readonly property bool disponible: typeof instancias !== "undefined" && typeof instancias.abrirEnPantalla === "function"
    readonly property bool anda: motor !== null && motor.vioMesa > 0 && Math.max(ahora, motor.vioMesa) - motor.vioMesa < 20000
    signal aviso(string texto)
    signal lanzada()

    anchors.fill: parent
    z: 210
    visible: false
    color: "#f4000000"
    Timer { interval: 3000; repeat: true; running: te.motor !== null && te.motor.rol === "anfitrion"; triggeredOnStart: true; onTriggered: te.ahora = Date.now() }

    function abrir() {
        if (!disponible) { aviso("Esta versión de Runik no puede abrir otra ventana. Hay que actualizar Runik"); return }
        pantallas = instancias.pantallas()
        visible = true
    }
    function lanzar(id) {
        visible = false
        let carpeta = decodeURIComponent(String(Qt.resolvedUrl("..")).replace(/^file:\/\//, "")).replace(/\/+$/, "")
        let srv = motor.servidorPropio ? "127.0.0.1:" + motor.puertoPropio : motor.cfg.servidor.trim()
        let param = "folder=" + carpeta + "|juego=" + motor.juego + "|mesatv=1|servidor=" + srv + "|mesa=" + motor.nombreMesa()
        // Si ya había una abierta, se reemplaza
        ranura = ranura > 0 ? instancias.abrirEnPantalla(param, id, ranura) : instancias.abrirEnPantalla(param, id)
        aviso(ranura > 0 ? "Abriendo la " + nombre + ". Puede tardar unos segundos" : "Runik no pudo abrir otra ventana")
        lanzada()
    }
    function cerrarMesa() { if (ranura > 0) instancias.cerrar(ranura); ranura = 0; motor.vioMesa = 0 }

    MouseArea { anchors.fill: parent }
    Flickable {
        anchors.fill: parent
        anchors.topMargin: te.SafeArea.margins.top + te.fs
        anchors.bottomMargin: te.SafeArea.margins.bottom + te.fs
        contentHeight: col.height
        clip: true
        Column {
            id: col
            x: te.fs
            width: te.width - te.fs * 2
            spacing: te.fs * 0.6
            Titulo { font.pixelSize: te.fs * 1.3; text: te.pantallas.length >= 2 ? "¿En qué pantalla se abre la " + te.nombre + "?" : "Runik ve una sola pantalla" }
            Titulo { visible: te.pantallas.length < 2; text: "Conectá la tele con Smart Connect en modo PC o escritorio, no duplicando el celular, y tocá Buscar otra vez." }
            Repeater {
                model: te.pantallas.length >= 2 ? te.pantallas : []
                Opcion { required property var modelData; color: "#1d4d2c"
                         texto: (modelData.id === 0 ? "ESTE CELULAR" : modelData.nombre) + "\n" + modelData.ancho + " x " + modelData.alto; onClick: te.lanzar(modelData.id) }
            }
            Opcion { visible: te.pantallas.length < 2; color: "#1d4d2c"; texto: "BUSCAR OTRA VEZ"; onClick: te.pantallas = instancias.pantallas() }
            Opcion { visible: te.pantallas.length < 2; texto: "ABRIRLA IGUAL EN OTRA VENTANA"; onClick: te.lanzar(-1) }
            Opcion { texto: "CANCELAR"; onClick: te.visible = false }
        }
    }
    component Titulo: Text { width: parent.width; wrapMode: Text.WordWrap; color: "#ffffff"; font.pixelSize: te.fs; font.bold: true }
    component Opcion: Rectangle {
        id: o
        property string texto: ""
        signal click()
        width: parent.width
        height: t.contentHeight + te.fs
        radius: te.fs * 0.4
        color: "#1c2a48"
        border.color: "#ffffff"
        border.width: 2
        Text { id: t; anchors.centerIn: parent; width: parent.width - te.fs; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
               text: o.texto; color: "#ffffff"; font.pixelSize: te.fs * 0.9; font.bold: true; Accessible.ignored: true }
        MouseArea { anchors.fill: parent; onClicked: o.click() }
        Accessible.role: Accessible.Button
        Accessible.name: texto
        Accessible.onPressAction: click()
    }
}
