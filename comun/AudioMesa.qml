import QtQuick
import "Enlace.js" as Enlace

// Audios entre los jugadores de una mesa: se graba hasta 30 segundos y a los demás les suena solo.
// Lo usan todos los juegos, en sus dos versiones. Ver "Audios" en README.md.
//
//   grabar (runik-audio-record-plugin) -> subirlo a wsrun, que lo guarda en juegos/audios
//   -> avisar por la mesa {"t":"audio","uid","nombre","audio":"<archivo>"} -> cada uno lo baja y suena
//
// Solo está disponible si la mesa es en red y wsrun contesta (disponible). En este celular los audios
// enviados y recibidos quedan en Documents/runik/juegos/audios.
//
// Para no videntes (vision: true) no hay botones: mientras se graba, cada pantalla manda acá los
// gestos (ocupado): doble toque = terminar(), Atrás = cancelar().

Item {
    id: a
    anchors.fill: parent
    visible: ocupado || cartel !== ""      // si no, taparía la mesa para Exploracion.qml

    // ---------- Lo que pone cada juego ----------
    property string juego: ""
    property bool enRed: false          // en una mesa con otros celulares
    property bool conectado: false
    property string servidor: ""        // el de la mesa ("" si es este celular)
    property string uid: ""
    property string nombre: ""
    property bool vision: false
    property real fs: 24
    property var enviar: null           // function(objeto): lo manda a la mesa
    signal dijo(string texto)           // para decirlo en voz alta

    // ---------- Estado ----------
    property string base: ""            // dirección de wsrun, si contestó
    readonly property bool disponible: enRed && base !== ""
    property string estado: ""          // "" | preparando | grabando | enviando
    readonly property bool ocupado: estado === "preparando" || estado === "grabando"
    property bool sonando: false
    property int restan: maximo
    readonly property int maximo: 30    // segundos (wsrun tampoco acepta mucho más)
    readonly property string textoBoton: estado === "enviando" ? "Enviando…" : "Audio"

    // Del plugin
    readonly property string nombrePlugin: "runik-audio-record-plugin"
    property var grabador: null
    property var mezcla: null           // para pasarlo a mp3
    property var red: null
    property string problema: ""
    property var esperandoPlugin: []
    property var pedidos: ({})
    property bool pantallaAntes: false

    property var cola: []               // audios recibidos que faltan escuchar
    property var parlante: null
    property bool empezoASonar: false
    property string ultimo: ""
    property string aSonar: ""
    property double anunciado: 0

    // ---------- Voz ----------
    // Lo que se dice mientras se graba quedaría en el audio: se guarda y se dice al final
    property var pendientes: []
    function retener(t) {
        if (estado !== "grabando") return false
        if (!/^(Grabando|Deslizá con)/.test(t)) pendientes = pendientes.concat([t]).slice(-4)
        return true
    }
    // Lo que pasa en la partida también espera mientras suena un audio
    function guardar(t) {
        if (!ocupado && !sonando) return false
        pendientes = pendientes.concat([t]).slice(-4)
        return true
    }
    function decir(t) {
        if (!vision) { cartel = t; tCartel.restart() }
        let L = (vision && t !== "" ? [t] : [])
        if (!ocupado && !sonando) { L = L.concat(pendientes); pendientes = [] }
        if (L.length) dijo(L.join(". "))
    }
    property string cartel: ""
    Timer { id: tCartel; interval: 5000; onTriggered: a.cartel = "" }

    // ---------- ¿wsrun contesta? ----------
    property int intento: 0
    property var esperandoBase: []
    function buscarBase(luego) {
        if (luego) esperandoBase = esperandoBase.concat([luego])
        if (tBase.running) return
        let este = ++intento
        tBase.restart()
        let faltan = 0
        for (let u of Enlace.basesAudio(servidor)) {
            faltan++
            let xhr = new XMLHttpRequest()
            xhr.open("GET", u + "/juegos/estado", true)
            xhr.setRequestHeader("ngrok-skip-browser-warning", "1")
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE || este !== a.intento) return
                let o = null
                try { o = JSON.parse(xhr.responseText) } catch (e) {}
                if (xhr.status === 200 && o && o.audios === true) a.terminarBase(u)
                else if (--faltan === 0) a.terminarBase("")
            }
            xhr.send()
        }
    }
    function terminarBase(u) {
        tBase.stop()
        intento++
        if (!enRed) u = ""
        base = u
        let L = esperandoBase
        esperandoBase = []
        for (let f of L) f(u !== "")
        if (u !== "") conPlugin(null)       // que ya esté listo cuando se toque el botón
    }
    Timer { id: tBase; interval: 8000; onTriggered: a.terminarBase("") }
    Timer {     // wsrun se puede prender con la partida empezada
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: a.enRed && a.base === "" && Qt.application.state === Qt.ApplicationActive
        onTriggered: a.buscarBase(null)
    }
    onEnRedChanged: {
        if (enRed) return
        let e = estado
        estado = ""
        if (e === "preparando" || e === "grabando") soltarMicrofono()
        cola = []
        pendientes = []
        cartel = ""
        callar()
        tBase.stop()
        intento++
        esperandoBase = []
        base = ""
    }

    // ---------- Plugin ----------
    function conPlugin(luego) {
        if (red) { if (luego) luego(true); return }
        if (typeof plugins === "undefined") {
            problema = "Hay que actualizar Runik: esta versión no puede grabar"
            if (luego) luego(false)
            return
        }
        if (plugins.cargar(nombrePlugin)) { let ok = crear(); if (luego) luego(ok); return }
        if (luego) esperandoPlugin = esperandoPlugin.concat([luego])
        plugins.instalar(nombrePlugin)
    }
    Connections {
        target: typeof plugins !== "undefined" ? plugins : null
        ignoreUnknownSignals: true
        function onInstalado(cual, ok, error) {
            if (cual !== a.nombrePlugin || a.red) return
            if (ok) ok = a.crear()
            else a.problema = "No se pudo descargar el grabador. " + error
            let L = a.esperandoPlugin
            a.esperandoPlugin = []
            for (let f of L) f(ok)
        }
    }
    function crear() {
        if (red) return true
        try {
            let g = Qt.createQmlObject("import runik.AudioRecord; AudioRecord { }", a, "grabador")
            let m = Qt.createQmlObject("import runik.AudioRecord; Multipista { }", a, "mezcla")
            let t = Qt.createQmlObject("import runik.AudioRecord; Transferencia { }", a, "red")
            g.grabandoChanged.connect(a.cambioGrabando)
            g.duracionChanged.connect(a.cambioDuracion)
            g.guardado.connect(a.grabado)
            g.fallo.connect((e) => { if (a.ocupado || a.estado === "enviando") a.fallar(e) })
            m.cargada.connect((id, ms) => m.exportar(a.carpeta() + "/enviando.mp3"))
            m.noCargada.connect((id, e) => a.convertido(""))
            m.exportada.connect((archivo, ok) => a.convertido(ok ? archivo : ""))
            t.terminado.connect((pedido, codigo, cuerpo, error) => {
                let f = a.pedidos[pedido]
                delete a.pedidos[pedido]
                if (f) f(codigo, cuerpo, error)
            })
            grabador = g; mezcla = m; red = t
            return true
        } catch (e) {
            problema = "No se pudo usar el grabador"
            console.log("AudioMesa: " + e)
            return false
        }
    }
    // Desde la 1.4.0 el plugin guarda en mp3, que pesa la cuarta parte
    function hayMp3() {
        try {
            let v = String(plugins.version(nombrePlugin)).split(".").map(Number)
            return v[0] > 1 || (v[0] === 1 && v[1] >= 4)
        } catch (e) { return false }
    }
    // Documents/runik/juegos/audios: fuera de juegos-main, que se reemplaza al actualizar
    function carpeta() {
        let u = decodeURIComponent(String(Qt.resolvedUrl("."))).replace(/^file:\/\//, "").replace(/\/+$/, "")
        return u.split("/").slice(0, -2).join("/") + "/juegos/audios"
    }
    function borrar(archivo) { try { unik.deleteFile(archivo) } catch (e) {} }

    // ---------- Grabar ----------
    // El botón: empieza, o termina y envía
    function tocar() {
        if (estado === "grabando") { terminar(); return }
        if (estado !== "") { decir(estado === "enviando" ? "Todavía se está enviando el audio anterior" : "Esperá un momento"); return }
        if (!disponible) { decir("No se pueden mandar audios: la PC no contesta"); return }
        if (!red) decir("Preparando el micrófono")
        estado = "preparando"
        restan = maximo
        callar()
        conPlugin((ok) => {
            if (a.estado !== "preparando") return
            if (!ok) { a.fallar(a.problema); return }
            if (!a.vision) { a.grabar(); return }
            a.dijo("Hablá después de la vibración. Para enviarlo, tocá dos veces")
            tIntro.restart()
        })
    }
    Timer { id: tIntro; interval: 4500; onTriggered: a.grabar() }       // lo que tarda la voz en decirlo
    function grabar() { if (estado === "preparando") grabador.grabar(carpeta() + "/grabando.wav") }
    function cambioGrabando() {
        let si = grabador.grabando
        try {
            if (si) { pantallaAntes = dispositivo.pantallaEncendida; dispositivo.pantallaEncendida = true; dispositivo.vibrar(150) }
            else dispositivo.pantallaEncendida = pantallaAntes
        } catch (e) {}
        if (si && estado === "preparando") estado = "grabando"
        else if (si) grabador.detener()        // se canceló mientras Android preguntaba por el micrófono
    }
    function cambioDuracion() {
        if (estado !== "grabando") return
        restan = Math.max(0, maximo - Math.floor(grabador.duracion / 1000))
        if (grabador.duracion >= maximo * 1000) terminar()
    }
    function terminar() {
        if (estado !== "grabando") return
        estado = "enviando"
        grabador.detener()                      // sigue en grabado()
    }
    function cancelar() {
        if (!ocupado) return
        estado = ""
        soltarMicrofono()
        decir("Audio cancelado")
        siguiente()
    }
    function soltarMicrofono() {
        tIntro.stop()
        if (grabador) grabador.detener()        // grabado() lo borra
    }
    function fallar(por) {
        estado = ""
        tIntro.stop()
        decir("No se pudo mandar el audio. " + por)
        siguiente()
    }
    function grabado(archivo, ms) {
        if (estado !== "enviando") { borrar(archivo); return }
        if (ms < 700) { borrar(archivo); fallar("Fue muy corto"); return }
        decir("Enviando el audio")
        if (!hayMp3()) { convertido(""); return }
        mezcla.limpiar()
        mezcla.agregar(archivo, 0, 1)           // cargada -> exportar -> convertido()
    }
    // mp3: "" si no se pudo pasar a mp3, y se manda el wav
    function convertido(mp3) {
        mezcla.limpiar()
        let wav = carpeta() + "/grabando.wav"
        if (mp3 !== "") borrar(wav)
        if (estado !== "enviando") { borrar(mp3 !== "" ? mp3 : wav); return }
        subir(mp3 !== "" ? mp3 : wav)
    }
    function subir(archivo) {
        let ext = archivo.slice(archivo.lastIndexOf("."))
        let n = red.pedir("PUT", base + "/juegos/audio/" + juego + ext, { "ngrok-skip-browser-warning": "1" }, archivo, "")
        pedidos[n] = (codigo, cuerpo) => {
            let o = null
            try { o = JSON.parse(cuerpo) } catch (e) {}
            if (codigo === 200 && o && Enlace.audioValido(o.nombre)) {
                try { unik.cpFile(archivo, a.carpeta() + "/" + o.nombre) } catch (e) {}
                a.borrar(archivo)
                if (a.estado !== "enviando") return     // ya salió de la mesa
                if (!a.conectado) { a.fallar("Se cortó la conexión con la mesa"); return }
                a.enviar({ t: "audio", uid: a.uid, nombre: a.nombre, audio: o.nombre })
                a.estado = ""
                a.decir("Audio enviado")
                a.siguiente()
                return
            }
            a.borrar(archivo)
            if (a.estado !== "enviando") return
            if (codigo === 0) a.base = ""               // se vuelve a buscar wsrun
            a.fallar(o && o.error ? o.error : codigo === 0 ? "La PC no contesta" : "La PC contestó con el error " + codigo)
        }
    }

    // ---------- Escuchar ----------
    function recibir(d) {
        if (d.uid === uid || !Enlace.audioValido(d.audio) || d.audio === ultimo || cola.length >= 5) return
        ultimo = d.audio
        cola = cola.concat([{ audio: d.audio, nombre: Enlace.limpiarNombre(d.nombre) || "tu rival" }])
        siguiente()
    }
    function siguiente() {
        if (sonando || ocupado || !cola.length) return
        let x = cola[0]
        cola = cola.slice(1)
        sonando = true
        empezoASonar = false
        anunciado = Date.now()
        decir("Audio de " + x.nombre)
        tTope.restart()
        if (base !== "") bajar(x.audio)
        else buscarBase((ok) => { if (!a.sonando) return; if (ok) a.bajar(x.audio); else a.finSonido("No se pudo escuchar el audio: la PC no contesta") })
    }
    function bajar(archivo) {
        let url = base + "/juegos/audio/" + archivo
        if (!red) { sonar(url); return }        // sin el plugin, directo de internet
        let destino = carpeta() + "/" + archivo
        let n = red.pedir("GET", url, { "ngrok-skip-browser-warning": "1" }, "", destino)
        pedidos[n] = (codigo) => { if (a.sonando) a.sonar(codigo === 200 ? "file://" + encodeURI(destino) : url) }
    }
    function sonar(origen) {
        aSonar = origen
        tSonar.interval = Math.max(1, 1600 - (Date.now() - anunciado))      // que termine de decir de quién es
        tSonar.restart()
    }
    Timer {
        id: tSonar
        onTriggered: {
            if (!a.sonando) return
            if (!a.parlante) {
                try {
                    a.parlante = Qt.createQmlObject("import QtMultimedia; MediaPlayer { audioOutput: AudioOutput { } }", a, "parlante")
                    a.parlante.playingChanged.connect(() => {
                        if (a.parlante.playing) a.empezoASonar = true
                        else if (a.empezoASonar) a.finSonido("")
                    })
                    a.parlante.errorOccurred.connect((e, t) => { console.log("AudioMesa: " + t); a.finSonido("No se pudo escuchar el audio") })
                } catch (e) { console.log("AudioMesa: " + e); a.finSonido("Esta versión de Runik no puede reproducir audios"); return }
            }
            tTope.restart()
            a.parlante.source = ""
            a.parlante.source = a.aSonar
            a.parlante.play()
        }
    }
    Timer { id: tTope; interval: 45000; onTriggered: a.finSonido("No se pudo escuchar el audio") }
    function finSonido(error) {
        if (!sonando) return
        callar()
        decir(error)
        siguiente()
    }
    function callar() {
        tSonar.stop()
        tTope.stop()
        sonando = false
        empezoASonar = false
        if (parlante) parlante.stop()
    }

    // Android silencia el micrófono si Runik no está a la vista
    Connections {
        target: Qt.application
        function onStateChanged() { if (Qt.application.state === Qt.ApplicationSuspended) a.cancelar() }
    }
    Component.onDestruction: if (ocupado) { estado = ""; soltarMicrofono() }

    // ---------- Lo que se ve ----------
    // En el modo accesibilidad del Truco (Exploracion.qml), doble toque en cualquier lado envía
    Rectangle {
        visible: a.ocupado
        anchors.fill: parent
        color: "#000000"
        readonly property string voz: a.vision ? "Grabando" : ""
        function activar() { a.terminar() }
        MouseArea { anchors.fill: parent; enabled: !a.vision }      // no deja tocar lo de abajo
        Column {
            anchors.centerIn: parent
            width: parent.width - a.fs * 2
            spacing: a.fs
            Renglon { text: a.estado === "grabando" ? "GRABANDO" : "PREPARANDO…"; color: "#ff6b6b"; font.pixelSize: a.fs * 2 }
            Renglon { text: a.restan; font.pixelSize: a.fs * 6 }
            Rectangle {         // volumen del micrófono
                width: parent.width
                height: a.fs * 0.8
                color: "#000000"
                border.color: "#ffffff"
                border.width: 2
                Rectangle { height: parent.height; width: parent.width * Math.sqrt(a.grabador ? Math.min(1, a.grabador.nivel) : 0); color: "#ffffff" }
            }
            Renglon { visible: a.vision; text: "Doble toque: enviar\nAtrás: cancelar" }
            BotonA { visible: !a.vision; opacity: a.estado === "grabando" ? 1 : 0.4; texto: "ENVIAR"; color: "#1d4d2c"; border.color: "#3ccf7a"; onClick: a.terminar() }
            BotonA { visible: !a.vision; texto: "CANCELAR"; onClick: a.cancelar() }
        }
    }
    Rectangle {
        visible: a.cartel !== "" && !a.ocupado
        anchors.horizontalCenter: parent.horizontalCenter
        y: a.SafeArea.margins.top + a.fs * 3.5
        width: Math.min(parent.width - a.fs, txtCartel.implicitWidth + a.fs * 2)
        height: txtCartel.implicitHeight + a.fs
        radius: a.fs * 0.4
        color: "#000000"
        border.color: "#6fc8ff"
        border.width: 3
        Text {
            id: txtCartel
            anchors.centerIn: parent
            width: Math.min(implicitWidth, a.width - a.fs * 3)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: a.cartel
            color: "#ffffff"
            font.pixelSize: a.fs
            font.bold: true
        }
    }
    component Renglon: Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: "#ffffff"
        font.pixelSize: a.fs * 1.4
        font.bold: true
        Accessible.ignored: true
    }
    component BotonA: Rectangle {
        id: b
        property string texto: ""
        signal click()
        width: parent.width
        height: a.fs * 3.5
        radius: a.fs * 0.3
        color: "#000000"
        border.color: "#ffffff"
        border.width: 3
        Text { anchors.centerIn: parent; text: b.texto; color: "#ffffff"; font.pixelSize: a.fs * 1.6; font.bold: true; Accessible.ignored: true }
        MouseArea { anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: texto.toLowerCase()
        Accessible.onPressAction: b.click()
    }
}
