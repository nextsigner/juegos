import QtQuick
import QtQuick.Controls
import QtCore
import "comun/Enlace.js" as Enlace
import "comun"

// JUEGOS para Runik: un menú con varios juegos.
//
// Cada juego tiene dos pantallas: para personas no videntes (una cosa por vez a pantalla
// completa, gestos con dos dedos y voz) y para videntes. Juegos arranca siempre en modo no
// vidente, con un asistente que pregunta a qué jugar y si es contra la computadora. Las dos versiones de cada juego juegan en las mismas mesas.
//
// Para agregar un juego: una carpeta con sus dos pantallas y una línea en "juegos".

Window {
    id: w
    visible: true
    width: Qt.platform.os === 'android' ? Screen.width : 1280
    height: Qt.platform.os === 'android' ? Screen.height : 720
    color: "black"
    title: "Juegos"

    readonly property var juegos: [
        { id: "truco", nombre: "Truco", carpeta: "truco",
          videntes: "TrucoApp.qml", noVidentes: "TrucoVisionApp.qml",
          desc: "Truco argentino de a dos, con o sin flor" },
        { id: "jodete", nombre: "Jodete", carpeta: "jodete",
          videntes: "JodeteApp.qml", noVidentes: "JodeteVisionApp.qml",
          desc: "De 2 a 4 jugadores, o contra la computadora" },
        { id: "escoba", nombre: "La Escoba", carpeta: "escoba",
          videntes: "EscobaApp.qml", noVidentes: "EscobaVisionApp.qml",
          desc: "Escoba de 15, de 2 a 4 jugadores" },
        { id: "mosca", nombre: "La Mosca", carpeta: "mosca",
          videntes: "MoscaApp.qml", noVidentes: "MoscaVisionApp.qml",
          desc: "Bazas con triunfo, de 2 a 4 jugadores" },
        { id: "chinchon", nombre: "Chinchón", carpeta: "chinchon",
          videntes: "ChinchonApp.qml", noVidentes: "ChinchonVisionApp.qml",
          desc: "Juegos y escaleras, de 2 a 4 jugadores" },
        { id: "desconfio", nombre: "Desconfío", carpeta: "desconfio",
          videntes: "DesconfioApp.qml", noVidentes: "DesconfioVisionApp.qml",
          desc: "Mentir y desconfiar, de 2 a 5 jugadores" },
        // Solo para videntes: sin "noVidentes" no aparece en el menú para no videntes. "tv": su pantalla para la tele
        { id: "burako", nombre: "Burako", carpeta: "burako",
          videntes: "BurakoApp.qml", noVidentes: "", tv: "MesaTv.qml",
          desc: "De 2 a 4 jugadores. La mesa se puede ver en la tele y cada uno tiene sus fichas en el celular" },
        { id: "ruleta", nombre: "Ruleta", carpeta: "ruleta",
          videntes: "RuletaApp.qml", noVidentes: "", tv: "MesaTv.qml",
          desc: "De 2 a 8 jugadores, con fichas y por tiempo. La rueda y el paño se pueden ver en la tele" }
    ]

    property string errorCarga: ""
    property bool verLog: false
    property real fs: Math.max(12, Math.min(width, height) * 0.03)
    readonly property real f: fs * 1.6
    property var app: null              // el juego cargado
    property var juegoActual: null
    property bool modoJuego: false      // el juego abierto es la versión para no videntes
    property bool salidaConfirmada: false
    property bool atrasUnaVez: false
    property int indice: 0              // opción en pantalla (modo no vidente)
    property var voz: null

    // ---------- Modo para no videntes ----------
    // Juegos arranca SIEMPRE en modo no vidente, diga lo que diga apps.noVidente de Runik (esa variable
    // no se lee ni se cambia). Se puede apagar desde Más opciones, pero vale hasta cerrar Juegos.
    property bool noVidente: true
    function cambiarModo() {
        noVidente = !noVidente
        paso = "juego"
        juegoElegido = null
        indice = 0
        pedirDedo()
        hablar(noVidente ? "Modo para personas no videntes activado. " + textoPaso()
                         : "Modo para personas no videntes desactivado, hasta que se cierre Juegos")
    }

    // ---------- Asistente (modo no vidente) ----------
    // paso "juego": ¿a qué juego querés jugar? -> "contra": ¿contra la computadora? -> se abre el juego.
    // paso "menu": Más opciones (invitación, nombre, actualizar, ícono, modo, salir).
    property string paso: "juego"
    property var juegoElegido: null
    readonly property string pregunta: editandoNombre ? "Tu nombre"
        : preguntandoInvitacion ? textoInvitacion() + " ¿Aceptás?"
        : paso === "contra" && juegoElegido ? "¿Querés jugar " + alJuego(juegoElegido) + " contra la computadora?"
        : paso === "menu" ? "Más opciones" : "¿A qué juego querés jugar?"
    function alJuego(j) { return (j.nombre.indexOf("La ") === 0 ? "a " : "al ") + j.nombre }
    function textoPaso() { return pregunta + (/\?$/.test(pregunta) ? " " : ". ") + textoOpcion() }
    function irPaso(p, j, i) {
        juegoElegido = j || null
        paso = p
        indice = i || 0
        hablar(textoPaso())
    }
    function volverAElegir() {      // queda en el juego que se había elegido
        let i = juegoElegido ? juegos.findIndex(k => k.id === juegoElegido.id) : 0
        irPaso("juego", null, Math.max(0, i))
    }

    // ---------- Nombre del jugador (el mismo para todos los juegos) ----------
    // Se cambia SOLO desde acá, con el botón "Cambiar mi nombre" y "Guardar" (o en el
    // modo no vidente con la opción "Tu nombre"). Se guarda en "runik-juegos" y en la
    // configuración de cada juego, y además se le pasa a cada juego al abrirlo
    // (propiedad nombreJugador), así nunca aparece un nombre viejo o "Android".
    Settings { id: cfgJuegos; category: "runik-juegos" }
    Settings { id: cfgTruco; category: "runik-truco" }
    Settings { id: cfgTrucoVision; category: "runik-truco-vision" }
    Settings { id: cfgJodete; category: "runik-jodete" }
    Settings { id: cfgEscoba; category: "runik-escoba" }
    Settings { id: cfgMosca; category: "runik-mosca" }
    Settings { id: cfgChinchon; category: "runik-chinchon" }
    Settings { id: cfgDesconfio; category: "runik-desconfio" }
    Settings { id: cfgBurako; category: "runik-burako" }
    Settings { id: cfgRuleta; category: "runik-ruleta" }
    readonly property var cfgsNombre: [cfgJuegos, cfgJodete, cfgTruco, cfgTrucoVision, cfgEscoba, cfgMosca, cfgChinchon, cfgDesconfio, cfgBurako, cfgRuleta]
    property string nombreJugador: ""
    property bool editandoNombre: false
    property string modoPendiente: ""    // y cómo: "solo" (contra la computadora), "persona" o ""
    property var juegoPendiente: null    // el juego que se abre después de escribir el nombre
    property string avisoNombre: ""
    function leerNombre() {
        let n = ""
        for (let c of cfgsNombre) {
            try { let v = c.value("nombre", ""); if (v && String(v).trim() !== "") { n = String(v).trim(); break } } catch (e) {}
        }
        if (n === "") { usuario.preparar(); n = usuario.nombre }     // el que dijo en Runik
        nombreJugador = n
    }
    function limpiarNombre(t) { return String(t).replace(/\s+/g, " ").trim().slice(0, 20) }
    function guardarNombre(t) {
        let n = limpiarNombre(t)
        for (let c of cfgsNombre) { try { c.setValue("nombre", n); c.sync() } catch (e) {} }
        nombreJugador = n
        if (usuario.faltaNombre) usuario.guardarNombre(n)      // avisa qué nombre eligió el usuario nuevo
        return n
    }
    function nombreHablado() { return nombreJugador !== "" ? nombreJugador : "sin nombre" }
    function deletrear(t) {
        let L = String(t).split("").map(ch => ch === " " ? "espacio" : ch)
        return L.length ? L.join(", ") : "nada"
    }
    // ---------- Usuario de Runik e instrucciones a distancia ----------
    // Lee instrucciones.json de nextsigner/runik (ver INSTRUCCIONES.md de ese repositorio). A un usuario
    // nuevo se le pide el nombre apenas esté el menú en pantalla: no se interrumpe una partida.
    property bool pedirNombreUsuario: false
    readonly property string avisoUsuario: "Junto con tu número de usuario, el nombre le llega a Ricardo, el desarrollador de Runik, "
        + "para poder ajustar Runik a distancia para vos. Puede quedar a la vista en internet, en la lista de usuarios: también sirve un apodo."
    UsuarioRunik {
        id: usuario
        bloque: "juegos"
        desde: "Juegos"
        espera: 20000       // no hace esperar a nadie: el menú ya está en pantalla
        onListo: {
            if (typeof instrucciones.noVidente === "boolean" && !w.app && !w.editandoNombre && instrucciones.noVidente !== w.noVidente)
                w.cambiarModo()
            if (qml !== "") {
                try { w.correrQml(qml) } catch (e) { console.log("Error en el código QML de las instrucciones: " + e) }
            }
            w.pedirNombreUsuario = faltaNombre
            if (faltaNombre) tNombreUsuario.restart()
            w.revisarInstruccion()
        }
    }
    function correrQml(codigo) { Qt.createQmlObject(codigo, w.contentItem, "instrucciones_" + usuario.idUsuario) }
    onEnMenuChanged: {
        if (!enMenu) return
        if (pedirNombreUsuario) tNombreUsuario.restart()
        else if (invitacion) tInvitacion.restart()
    }

    // ---------- Invitación que llega en las instrucciones (instrucciones.json, "juegos": {"invitacion": ...}) ----------
    // Siempre se pregunta antes de entrar, en los dos modos. Al contestar queda guardado, para no preguntar
    // otra vez por la misma. Con Atrás queda para el próximo inicio. Desde Buscar invitación se puede volver a ella.
    property var invitacion: null               // {clave, de, datos, juego}: todavía sin contestar
    property bool preguntandoInvitacion: false
    property double inicioPregunta: 0
    function invitacionDeInstrucciones() {
        let i = Enlace.leerInstruccion(usuario.instrucciones.invitacion)
        if (!i) return null
        i.juego = juegoDeId(i.datos.juego)
        if (!i.juego) { console.log("Invitación a un juego desconocido: " + i.datos.juego); return null }
        return i
    }
    function revisarInstruccion() {
        let i = invitacionDeInstrucciones()
        if (!i || String(cfgJuegos.value("invitacionContestada", "") || "") === i.clave) return
        invitacion = i
        tInvitacion.restart()
    }
    Timer {
        id: tInvitacion
        interval: 600       // si no está el menú en pantalla, se pregunta al volver a él
        onTriggered: if (w.enMenu && w.invitacion && !w.pedirNombreUsuario) w.preguntarInvitacion()
    }
    function textoInvitacion() { return invitacion ? invitacion.de + " te invita a jugar " + alJuego(invitacion.juego) + "." : "" }
    function preguntarInvitacion() {
        indice = 0
        inicioPregunta = Date.now()
        preguntandoInvitacion = true
        pedirDedo()
        hablar("Tenés una invitación. " + textoInvitacion() + " ¿Aceptás? Hay dos opciones: aceptar y no aceptar. "
               + (noVidente ? "En pantalla: " + textoOpcion() : ""))
    }
    function contestarInvitacion(acepta) {
        let i = invitacion
        if (!i) return
        try { cfgJuegos.setValue("invitacionContestada", i.clave); cfgJuegos.sync() } catch (e) {}
        // Primero los datos y después cerrar la pregunta, así no se toma por el menú vacío
        if (acepta)
            datosEnlace = { juego: i.juego.id, servidor: Enlace.elegir(i.datos.servidor, misIps()), mesa: i.datos.mesa,
                            portapapeles: "", nombre: i.datos.nombre, noVidente: i.datos.noVidente }
        invitacion = null
        preguntandoInvitacion = false
        indice = 0
        if (acepta) { abrir(i.juego); return }
        paso = "juego"
        juegoElegido = null
        hablar("No aceptaste la invitación. Si cambiás de idea, tocá Buscar invitación"
               + (noVidente ? ", en Más opciones. " + textoPaso() : ""))
    }
    function dejarInvitacion() {        // Atrás: sin contestar
        invitacion = null
        preguntandoInvitacion = false
        indice = 0
        hablar("La invitación quedó para después. " + (noVidente ? textoPaso() : ""))
    }
    Timer {
        id: tNombreUsuario
        interval: 800       // después de lo que dice el menú al aparecer
        onTriggered: {
            if (!w.enMenu || !w.pedirNombreUsuario) return
            w.pedirNombreUsuario = false        // si cancela, se pregunta en el próximo inicio
            if (usuario.faltaNombre) w.empezarNombre(null)
        }
    }

    // Abre el editor del nombre (en los dos modos)
    function empezarNombre(pendiente, modo) {
        juegoPendiente = pendiente || null
        modoPendiente = modo || ""
        avisoNombre = ""
        campoNombre.text = nombreJugador
        campoNombreV.text = nombreJugador
        editandoNombre = true
        indice = 0
        if (noVidente) hablar((usuario.faltaNombre ? "¿Cómo te llamás? Escribí tu nombre. " + avisoUsuario + " " : pendiente ? "Antes de jugar, escribí tu nombre. " : "Cambiar tu nombre. ") + textoOpcion())
        else Qt.callLater(() => { campoNombreV.forceActiveFocus(); campoNombreV.selectAll(); Qt.inputMethod.show() })
    }
    function textoEscrito() {
        Qt.inputMethod.commit()      // lo que el teclado tiene a medio escribir (predictivo)
        let c = noVidente ? campoNombre : campoNombreV
        let t = c.text
        if (c.preeditText && t.indexOf(c.preeditText) < 0) t += c.preeditText
        return t
    }
    function terminarNombre(guardar) {
        let t = textoEscrito()
        if (guardar && limpiarNombre(t) === "") {
            avisoNombre = "Escribí un nombre antes de guardar"
            hablar(avisoNombre)
            return
        }
        Qt.inputMethod.hide()
        editandoNombre = false
        indice = 0
        contenedor.forceActiveFocus()
        let pend = juegoPendiente
        juegoPendiente = null
        if (guardar) {
            let n = guardarNombre(t)
            avisoNombre = "✓ Guardado. Ahora te llamás " + n.toUpperCase()
            tAvisoNombre.restart()
            hablar("Listo. Tu nombre quedó guardado: " + n + ". Se escribe: " + deletrear(n) + ". " + (pend ? "Abriendo " + pend.nombre : textoOpcion()))
            if (pend) { let mp = modoPendiente; Qt.callLater(() => abrir(pend, mp)) }
        } else {
            datosEnlace = null      // no se entra a la mesa del enlace
            hablar("No se cambió el nombre. " + textoPaso())
        }
    }
    Timer { id: tAvisoNombre; interval: 6000; onTriggered: w.avisoNombre = "" }

    // ---------- Actualizar desde el repositorio ----------
    readonly property string urlZip: "https://github.com/nextsigner/juegos/archive/refs/heads/main.zip"
    property bool actualizando: false
    property string estadoActualizacion: ""
    // Carpeta donde Runik descomprime los repos (la que contiene a juegos-main)
    function carpetaRunik() {
        let u = decodeURIComponent(String(Qt.resolvedUrl(".")))
        if (/^file:\/\/\/[A-Za-z]:/.test(u)) u = u.slice(8)        // Windows: file:///C:/...
        else u = u.replace(/^file:\/\//, "")
        u = u.replace(/\/+$/, "")
        return u.slice(0, u.lastIndexOf("/"))
    }
    function actualizar() {
        if (actualizando) { hablar("Ya se está actualizando. Esperá un momento"); return }
        if (typeof unik === "undefined" || typeof unik.downloadGitHubZip !== "function") {
            estadoActualizacion = "Esta versión de Runik no puede actualizar desde acá"
            hablar(estadoActualizacion)
            return
        }
        actualizando = true
        estadoActualizacion = "Descargando la última versión de Juegos…"
        hablar("Descargando la última versión de Juegos. Esperá un momento")
        unik.downloadGitHubZip(urlZip, "juegos_actualizacion.zip")
    }
    Connections {
        target: w.actualizando && typeof unik !== "undefined" ? unik : null
        ignoreUnknownSignals: true
        function onDownloadProgress(recibidos, total) {
            if (total > 0) w.estadoActualizacion = "Descargando… " + Math.round(recibidos * 100 / total) + "%"
        }
        function onDownloadFinished(ok, archivo) {
            if (!w.actualizando) return
            w.actualizando = false
            if (!ok) {
                w.estadoActualizacion = "No se pudo descargar. Fijate que haya internet y probá de nuevo"
            } else if (unik.uncompressZip(archivo, w.carpetaRunik())) {
                w.estadoActualizacion = "Juegos quedó actualizado. Tocá Salir y volvé a abrir Runik para usar la versión nueva"
            } else {
                w.estadoActualizacion = "Se descargó pero no se pudo descomprimir en " + w.carpetaRunik()
            }
            w.hablar(w.estadoActualizacion)
        }
    }
    // ---------- Crear ícono en el escritorio de Android ----------
    // Igual que "Crear Icono" del Main.qml de Runik: se copia logo.png a la carpeta de
    // datos de la app, se esperan unos segundos a que se grabe y recién ahí se llama a
    // createRunikDesktopShortcut (C++ con JNI). El ícono abre Runik con "git=<repo>",
    // así Runik descarga lo último de nextsigner/juegos antes de abrirlo.
    readonly property string urlRepo: "https://github.com/nextsigner/juegos"
    readonly property string nombreIcono: "runik-juegos"
    property string estadoIcono: ""
    property bool creandoIcono: false
    function crearIcono() {
        if (creandoIcono) { hablar("Ya se está creando el ícono. Esperá un momento"); return }
        if (typeof unik === "undefined" || typeof unik.createRunikDesktopShortcut !== "function") {
            estadoIcono = "Esta versión de Runik no puede crear íconos"
            hablar(estadoIcono)
            return
        }
        let origen = carpetaRunik() + "/juegos-main/logo.png"
        let propio = decodeURIComponent(String(Qt.resolvedUrl("logo.png"))).replace(/^file:\/\//, "")
        if (unik.fileExist(propio)) origen = propio
        let destino = unik.getPath(4) + "/logo_" + nombreIcono + ".png"
        if (!unik.cpFile(origen, destino)) {
            estadoIcono = "No se pudo copiar el logo. Probá Actualizar Juegos y volvé a intentar"
            hablar(estadoIcono)
            return
        }
        creandoIcono = true
        tIcono.iconPath = destino
        tIcono.v = 3
        estadoIcono = "Creando el ícono " + nombreIcono + "…"
        hablar("Creando el ícono. Esperá unos segundos")
        tIcono.start()
    }
    Timer {
        id: tIcono
        interval: 1000
        repeat: true
        property int v: 3
        property string iconPath: ""
        onTriggered: {
            if (v <= 0) {
                stop()
                unik.createRunikDesktopShortcut(w.nombreIcono, w.nombreIcono, "git=" + w.urlRepo, iconPath)
                w.creandoIcono = false
                w.estadoIcono = "Listo. Si Android pregunta, aceptá agregar el ícono " + w.nombreIcono + " a la pantalla de inicio"
                w.hablar(w.estadoIcono)
                return
            }
            v--
        }
    }

    // Un momento antes de cerrar, para que se escuche y para que el aviso de abandono llegue a la mesa
    function salirDeRunik() {
        hablar("Cerrando Juegos")
        salidaConfirmada = true
        tCerrar.restart()
    }
    Timer { id: tCerrar; interval: 1200; onTriggered: Qt.quit() }

    // ---------- Voz ----------
    readonly property bool hayRunik: typeof accesibilidad !== "undefined"
    readonly property bool hayTalkback: hayRunik && accesibilidad.talkback === true
    readonly property bool runikPasaElDedo: hayRunik && typeof accesibilidad.exploracionPropia !== "undefined"
    function hablar(t) {
        if (!t) return
        if (hayTalkback) { try { accesibilidad.anunciar(t); return } catch (e) {} }
        if (hayRunik && typeof accesibilidad.decir === "function") { try { accesibilidad.decir(t); return } catch (e) {} }
        if (voz) { try { voz.stop(); voz.say(t) } catch (e) {} }
    }
    function pedirDedo() {
        if (!runikPasaElDedo) return
        if (app && typeof app.pedirDedo === "function") app.pedirDedo()     // el truco común lo decide según su modo accesibilidad
        else accesibilidad.exploracionPropia = app ? modoJuego : noVidente
    }

    // ---------- Opciones del menú (modo no vidente: de a una) ----------
    function opciones() {
        if (editandoNombre)
            return [{ texto: "Escribir tu nombre", voz: "Escribir tu nombre. Ahora dice: " + (campoNombre.text !== "" ? campoNombre.text : "nada") + ". Tocá dos veces para abrir el teclado",
                      ir: () => abrirTecladoNombre() },
                    { texto: "Deletrear lo escrito", voz: "Deletrear lo escrito, letra por letra. Tocá dos veces para escucharlo",
                      ir: () => hablar("Dice: " + (campoNombre.text !== "" ? campoNombre.text + ". Se escribe: " + deletrear(campoNombre.text) : "nada")) },
                    { texto: "Borrar todo", voz: "Borrar todo lo escrito", ir: () => { campoNombre.text = ""; hablar("Borrado. Ahora no dice nada") } },
                    { texto: "Guardar mi nombre", voz: "Guardar mi nombre: " + (campoNombre.text !== "" ? campoNombre.text : "todavía no escribiste nada"), ir: () => terminarNombre(true) },
                    { texto: "Cancelar", voz: "Cancelar, no cambiar el nombre", ir: () => terminarNombre(false) }]
        if (preguntandoInvitacion && invitacion) {
            let que = "la invitación de " + invitacion.de + " para jugar " + alJuego(invitacion.juego)
            return [{ texto: "Aceptar", voz: "Aceptar " + que + ". Tocá dos veces para entrar a la mesa", ir: () => contestarInvitacion(true) },
                    { texto: "No aceptar", voz: "No aceptar " + que + ". Tocá dos veces para rechazarla", ir: () => contestarInvitacion(false) }]
        }
        if (paso === "contra" && juegoElegido) {
            let j = juegoElegido
            return [{ texto: "Sí, contra la computadora", voz: "Sí, contra la computadora. Tocá dos veces para empezar", ir: () => abrir(j, "solo") },
                    { texto: "No, con otra persona", voz: "No, con otra persona. Tocá dos veces para unirte a una mesa o invitar a alguien", ir: () => abrir(j, "persona") },
                    { texto: "Elegir otro juego", voz: "Elegir otro juego", ir: () => volverAElegir() }]
        }
        if (paso !== "menu") {
            let L = juegos.filter(j => j.noVidentes !== "").map(j => ({ texto: j.nombre, voz: j.nombre + ". " + j.desc + ". Tocá dos veces para elegirlo", ir: () => irPaso("contra", j) }))
            L.push({ texto: "Más opciones", voz: "Más opciones: buscar invitación, tu nombre, ayuda y actualizar. Tocá dos veces para abrirlas", ir: () => irPaso("menu") })
            L.push({ texto: "Salir", voz: "Salir: cierra toda la aplicación. Tocá dos veces para salir", ir: () => salirDeRunik() })
            return L
        }
        let L = [{ texto: "Elegir un juego", voz: "Elegir un juego. Tocá dos veces para volver", ir: () => volverAElegir() }]
        L.push({ texto: "Buscar invitación", voz: "Buscar invitación. " + (estadoInvitacion !== "" ? estadoInvitacion + ". " : "") + "Tocá dos veces para buscar si alguien te invitó a una mesa",
                 ir: () => { hablar("Buscando"); buscarInvitacion(true) } })
        L.push({ texto: "Tu nombre: " + (nombreJugador || "—"), voz: "Tu nombre: " + nombreHablado() + ". Tocá dos veces para cambiarlo", ir: () => empezarNombre(null) })
        L.push({ texto: "Cómo se usa", voz: "Cómo se usa. Tocá dos veces para escuchar la ayuda", ir: () => hablar(textoAyuda()) })
        L.push({ texto: "Modo para no videntes: Sí", voz: "Modo para personas no videntes: activado. Tocá dos veces para desactivarlo hasta que se cierre Juegos", ir: () => cambiarModo() })
        L.push({ texto: actualizando ? "Actualizando…" : "Actualizar Juegos",
                 voz: (actualizando ? estadoActualizacion : "Actualizar Juegos desde el repositorio. Tenés la versión " + Enlace.VERSION.replace(" - ", ", número ")) + ". Tocá dos veces para actualizar",
                 ir: () => actualizar() })
        L.push({ texto: creandoIcono ? "Creando ícono…" : "Crear ícono de Runik-Juegos",
                 voz: (creandoIcono ? estadoIcono : "Crear ícono de Runik Juegos en la pantalla de inicio. Abre Runik con lo último de Juegos") + ". Tocá dos veces para crearlo",
                 ir: () => crearIcono() })
        L.push({ texto: "Salir", voz: "Salir: cierra Runik. Tocá dos veces para salir", ir: () => salirDeRunik() })
        return L
    }
    readonly property var lista: opciones()
    function abrirTecladoNombre() {
        campoNombre.forceActiveFocus()
        campoNombre.cursorPosition = campoNombre.text.length
        Qt.inputMethod.show()
        hablar("Teclado abierto. Escribí tu nombre y tocá Intro del teclado para guardarlo")
    }
    function textoOpcion() { let o = lista[Math.max(0, Math.min(indice, lista.length - 1))]; return o ? o.voz : "" }
    function textoAyuda() {
        return "Juegos. Primero elegís a qué jugar y después si es contra la computadora. En la pantalla hay una sola opción por vez. Deslizá con dos dedos a la izquierda o a la derecha "
             + "para pasar a la siguiente o a la anterior, y tocá dos veces para elegir. Un toque repite. "
             + "Dentro de cada juego se usan los mismos gestos. Con el gesto Atrás volvés a la pregunta anterior, o salís del juego y volvés acá. "
             + "En todas las listas, la última opción es Salir: desde la primera, deslizá una vez a la derecha con dos dedos."
    }
    function mover(n) {
        let i = indice + n, vuelta = ""
        if (i >= lista.length) { i = 0; vuelta = "Volviste al principio. " }
        if (i < 0) { i = lista.length - 1; vuelta = "Último. " }
        indice = i
        hablar(vuelta + textoOpcion())
    }
    function activar() {
        // Un doble toque que era para lo que había antes en pantalla no contesta la invitación
        if (preguntandoInvitacion && Date.now() - inicioPregunta < 1000) return
        let o = lista[indice]
        if (o) o.ir()
    }

    // ---------- Cargar un juego ----------
    function mensajes() {
        try {
            let m = qmlErrorLogger.messages
            let L = []
            for (let i = Math.max(0, m.length - 60); i < m.length; i++) {
                let t = String(m[i])
                if (t.indexOf("Failed to start frame") < 0) L.push(t)
            }
            return L.join("\n")
        } catch (e) { return "(no hay registro de mensajes disponible)" }
    }
    // modo: "solo" empieza ya contra la computadora; "persona" muestra primero unirse e invitar
    function abrir(j, modo) {
        leerNombre()
        let enlace = datosEnlace && datosEnlace.juego === j.id ? datosEnlace : null
        // El que creó el servidor puede definir el nombre y el modo del invitado: valen para este
        // juego y no cambian los que tiene guardados este celular
        let nombre = enlace && enlace.nombre ? enlace.nombre : nombreJugador
        if (nombre === "") { empezarNombre(j, modo); return }     // primero el nombre
        modoJuego = j.noVidentes !== "" && (enlace && enlace.noVidente !== null ? enlace.noVidente : noVidente)
        datosEnlace = null
        errorCarga = ""
        cerrarJuego()
        let archivo = j.carpeta + "/" + (modoJuego ? j.noVidentes : j.videntes)
        let c = Qt.createComponent(archivo)
        if (c.status === Component.Error) { errorCarga = "Error al compilar " + archivo + ":\n\n" + c.errorString(); return }
        if (c.status !== Component.Ready) { errorCarga = archivo + " no quedó lista (estado " + c.status + ")"; return }
        let props = { fs: Qt.binding(function() { return w.fs }), nombreJugador: nombre }
        if (modoJuego && !enlace) props.modoInicio = modo || ""
        let o = c.createObject(contenedor, props)
        if (!o) { errorCarga = "Error al crear " + archivo + ":\n\n" + c.errorString() + "\n\nMensajes:\n" + mensajes(); return }
        if (typeof o.salirConfirmado !== "undefined")
            o.salirConfirmado.connect(function() { Qt.callLater(w.volverAlMenu) })
        if (typeof o.cerrarTodo !== "undefined") o.cerrarTodo.connect(w.salirDeRunik)
        if (typeof o.verMesa !== "undefined") o.verMesa.connect(function(servidor, mesa) { Qt.callLater(() => w.abrirTv(j, servidor, mesa)) })
        app = o
        juegoActual = j
        // Si había otro juego abierto, recién se destruye después de esto y al irse apaga la capa
        // que recibe los gestos con TalkBack: se vuelve a pedir
        pedirDedo()
        tDedo.restart()
        // Entrar a la mesa del enlace (si el juego lo permite)
        if (enlace && enlace.servidor !== "" && typeof o.entrarDesdeEnlace === "function") {
            Qt.callLater(() => o.entrarDesdeEnlace(enlace.servidor, enlace.mesa, enlace.nombre !== ""))
            if (enlace.portapapeles) vaciarPortapapeles(enlace.portapapeles)
        }
    }
    // La pantalla de un juego que solo muestra la mesa: la Mesa de Burako. No juega ni habla
    function abrirTv(j, servidor, mesa) {
        errorCarga = ""
        cerrarJuego()
        modoJuego = false
        let archivo = j.carpeta + "/" + j.tv
        let c = Qt.createComponent(archivo)
        if (c.status !== Component.Ready) { errorCarga = "Error al compilar " + archivo + ":\n\n" + c.errorString(); return }
        let o = c.createObject(contenedor, { fs: Qt.binding(function() { return w.fs }), servidor: servidor, mesa: mesa })
        if (!o) { errorCarga = "Error al crear " + archivo + ":\n\n" + c.errorString() + "\n\nMensajes:\n" + mensajes(); return }
        o.cerrarTodo.connect(w.salirDeRunik)
        o.salirConfirmado.connect(function() { Qt.callLater(w.volverAlMenu) })
        app = o
        juegoActual = j
        pedirDedo()
        tDedo.restart()
    }
    // ---------- Datos de un enlace (Runik: unik.getProperty("parametros")) ----------
    // Ej.: https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.12:8765&mesa=1
    //   juego    -> abre ese juego directo (truco, jodete, escoba, mosca, chinchon, desconfio)
    //   servidor -> el juego entra solo a la mesa de ese servidor (IP o ws://IP:puerto)
    //   mesa     -> nombre de la mesa (si no, la que tenga guardada)
    //   mesatv=1 -> no juega: muestra la mesa (Burako y Ruleta, para la tele)
    //   nombre, novidente (1 o 0) -> con qué nombre y en qué modo juega el invitado
    property var datosEnlace: null
    function leerParametros() {
        let p = null
        try { if (typeof unik !== "undefined" && typeof unik.getProperty === "function") p = unik.getProperty("parametros") } catch (e) {}
        if (!p || !p.juego) return
        // Se usan una sola vez
        try { unik.setProperty("parametros", {}) } catch (e) {}
        let j = juegoDeId(p.juego)
        if (!j) { console.log("Juego del enlace desconocido: " + p.juego); return }
        datosEnlace = { juego: j.id, servidor: p.servidor ? Enlace.elegir(String(p.servidor), misIps()) : "",
                        mesa: p.mesa ? String(p.mesa).trim() : "", portapapeles: "",
                        nombre: Enlace.limpiarNombre(p.nombre), noVidente: Enlace.modo(p.novidente) }
        if (Enlace.modo(p.mesatv) === true && j.tv) {
            let d = datosEnlace
            Qt.callLater(() => { w.abrirTv(j, d.servidor, d.mesa || "1"); w.datosEnlace = null })
            return true
        }
        Qt.callLater(() => w.abrir(j))
    }
    function juegoDeId(id) {
        id = String(id).trim().toLowerCase()
        for (let k of juegos) if (k.id === id || k.carpeta === id) return k
        return null
    }
    function misIps() {
        try { let L = unik.getLocalIps(), a = []; for (let i = 0; i < L.length; i++) a.push(String(L[i])); return a } catch (e) { return [] }
    }

    // ---------- Datos de una mesa en el portapapeles ----------
    // El que crea el servidor recibe por Pushover el enlace de la mesa y lo pasa por WhatsApp.
    // El que se une lo copia y abre Juegos: este Timer lo encuentra, abre el juego, entra a la
    // mesa y vacía el portapapeles. Cualquier otro texto copiado no se toca.
    property string ultimoPortapapeles: ""      // ya revisado: no se vuelve a usar mientras no cambie
    Timer {
        id: tPortapapeles
        interval: 1500
        repeat: true
        // Android solo deja leer el portapapeles con la app en primer plano
        running: Qt.application.state === Qt.ApplicationActive && !w.editandoNombre && w.errorCarga === ""
                 && !w.preguntandoInvitacion && !(w.app && w.app.enMesa === true)
        onTriggered: w.revisarPortapapeles()
    }
    function revisarPortapapeles() {
        let t = ""
        try { t = String(clipboard.getText()) } catch (e) { return }
        if (t === ultimoPortapapeles) return
        ultimoPortapapeles = t
        let d = Enlace.leer(t)
        if (!d) return
        let j = juegoDeId(d.juego)
        if (!j) { console.log("Juego del portapapeles desconocido: " + d.juego); return }
        let ips = misIps()
        // Lo copió el que creó el servidor o la mesa por internet, para mandarlo
        if (Enlace.esPropio(d.servidor, ips) || esMesaMia(d)) return
        datosEnlace = { juego: j.id, servidor: Enlace.elegir(d.servidor, ips), mesa: d.mesa, portapapeles: t,
                        nombre: d.nombre, noVidente: d.noVidente }
        abrir(j)
    }
    // Solo si sigue estando el dato que se usó
    function vaciarPortapapeles(usado) {
        try {
            if (String(clipboard.getText()) === usado) clipboard.setText("")
            // Vacío de verdad: si se vuelve a copiar el mismo dato, sirve otra vez
            if (String(clipboard.getText()) !== usado) ultimoPortapapeles = ""
        } catch (e) { console.log("No se pudo vaciar el portapapeles: " + e) }
    }
    // ---------- Invitación publicada en el servidor de internet ----------
    // El que crea una mesa por internet deja el enlace publicado un rato (comun/PushOver.qml). Al
    // empezar, o al volver a Juegos con el menú en pantalla, se mira si hay uno y se entra a la mesa.
    property string invitacionUsada: ""     // no se vuelve a entrar sola a la misma después de salir
    property double ultimaBusqueda: 0
    property bool buscandoInvitacion: false
    property int intentosInvitacion: 0
    property string estadoInvitacion: ""    // lo que se ve en el menú
    readonly property bool enMenu: !app && !editandoNombre && !datosEnlace && !preguntandoInvitacion && errorCarga === ""
    function esMesaMia(d) {
        return d.servidor === Enlace.SERVIDOR_INTERNET
            && Enlace.esMia(d.mesa, cfgsNombre.map(c => { try { return String(c.value("codigo", "") || "") } catch (e) { return "" } }))
    }
    // aMano: lo pidió la persona. Se dice el resultado, y vale volver a una mesa de la que se salió
    function buscarInvitacion(aMano) {
        if (!enMenu || (buscandoInvitacion && Date.now() - ultimaBusqueda < 20000)) return
        buscandoInvitacion = true
        ultimaBusqueda = Date.now()
        let xhr = new XMLHttpRequest()
        xhr.open("GET", Enlace.URL_INVITACION, true)
        xhr.setRequestHeader("Accept", "application/json")
        xhr.setRequestHeader("ngrok-skip-browser-warning", "1")      // si no, ngrok puede contestar con una página de aviso
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            w.buscandoInvitacion = false
            w.estadoInvitacion = xhr.status === 200 ? w.usarInvitacion(xhr.responseText, aMano === true)
                                                    : Enlace.explicar(xhr.status, xhr.responseText)
            if (aMano !== true || w.estadoInvitacion === "") return
            // Por internet no hay: puede haber una en las instrucciones, aunque ya se haya contestado
            let i = w.enMenu ? w.invitacionDeInstrucciones() : null
            if (i) { w.estadoInvitacion = ""; w.invitacion = i; w.preguntarInvitacion(); return }
            w.hablar(w.estadoInvitacion)
        }
        xhr.send()
    }
    // Con el menú en pantalla se sigue mirando, hasta 10 minutos (ngrok gratis tiene un límite de pedidos por mes)
    Timer {
        interval: 15000
        repeat: true
        running: w.enMenu && Qt.application.state === Qt.ApplicationActive && w.intentosInvitacion < 40
        onTriggered: { w.intentosInvitacion++; w.buscarInvitacion() }
    }
    // Devuelve por qué no se entró, o "" si se entra a la mesa
    function usarInvitacion(respuesta, aMano) {
        let inv = Enlace.leerInvitacion(respuesta)
        if (!enMenu) return ""
        if (!inv) return "Hay una invitación, pero no se entiende. Actualizá Juegos en los dos celulares"
        if (esMesaMia(inv.datos)) return "La invitación publicada es la que creaste en este celular"
        if (inv.clave === invitacionUsada && !aMano) return "Ya entraste a esa invitación. Para volver, tocá Buscar invitación"
        let j = juegoDeId(inv.datos.juego)
        if (!j) return "La invitación es para un juego que no está: " + inv.datos.juego
        invitacionUsada = inv.clave
        // Si además copió el enlace de WhatsApp, ya queda usado
        let copiado = ""
        try {
            let t = String(clipboard.getText()), d = Enlace.leer(t)
            if (d && d.servidor === inv.datos.servidor && d.mesa === inv.datos.mesa) { copiado = t; ultimoPortapapeles = t }
        } catch (e) {}
        datosEnlace = { juego: j.id, servidor: inv.datos.servidor, mesa: inv.datos.mesa, portapapeles: copiado,
                        nombre: inv.datos.nombre, noVidente: inv.datos.noVidente }
        abrir(j)
        return ""
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state !== Qt.ApplicationActive || Date.now() - w.ultimaBusqueda < 10000) return
            w.intentosInvitacion = 0
            w.buscarInvitacion()
        }
    }
    function cerrarJuego() {
        if (app) { app.visible = false; app.destroy(); app = null }
        juegoActual = null
    }
    function volverAlMenu() {
        cerrarJuego()
        intentosInvitacion = 0
        paso = "juego"
        juegoElegido = null
        indice = 0
        leerNombre()
        contenedor.forceActiveFocus()
        tDedo.restart()     // el juego apaga la capa de Runik al destruirse: se vuelve a pedir después
        if (noVidente) hablar("Juegos. " + textoPaso())
    }
    Timer { id: tDedo; interval: 400; onTriggered: w.pedirDedo() }

    // Gesto / botón Atrás de Android
    function atras() {
        if (errorCarga !== "") { errorCarga = ""; cerrarJuego(); return }
        if (verLog) { verLog = false; return }
        if (app && typeof app.pedirSalir === "function") { app.pedirSalir(); return }
        if (app) { volverAlMenu(); return }
        if (editandoNombre) { terminarNombre(false); return }
        if (preguntandoInvitacion) { dejarInvitacion(); return }
        if (noVidente && paso !== "juego") { volverAElegir(); return }
        // Con Escape en Runik Linux, Runik pregunta si cerrar (ver ATAJOS.md en runik)
        if (typeof atajos !== "undefined" && atajos.porEscape()) { Qt.quit(); return }
        if (atrasUnaVez) { salidaConfirmada = true; w.close(); return }
        atrasUnaVez = true
        tAtras.restart()
        hablar("Para salir de Juegos, hacé Atrás otra vez")
        avisoAtras.visible = true
    }
    Timer { id: tAtras; interval: 3000; onTriggered: { w.atrasUnaVez = false; avisoAtras.visible = false } }
    onClosing: (close) => {
        if (salidaConfirmada) return
        close.accepted = false
        atras()
    }

    Item {
        id: contenedor
        anchors.fill: parent
        focus: true
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Back) { e.accepted = true; return }
            if (w.app || !w.noVidente) return
            if (e.key === Qt.Key_Right) { w.mover(1); e.accepted = true }
            else if (e.key === Qt.Key_Left) { w.mover(-1); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { w.activar(); e.accepted = true }
            else if (e.key === Qt.Key_Space) { w.hablar(w.textoOpcion()); e.accepted = true }
        }
        Keys.onReleased: (e) => { if (e.key === Qt.Key_Back) { e.accepted = true; w.atras() } }
    }

    // ================== MENÚ PARA VIDENTES ==================
    Flickable {
        visible: !w.app && !w.noVidente
        anchors.fill: parent
        anchors.topMargin: contenedor.SafeArea.margins.top
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom
        contentHeight: colV.height + w.f * 2
        clip: true
        Column {
            id: colV
            x: w.f
            y: w.f
            width: parent.width - w.f * 2
            spacing: w.f * 0.8
            Text { width: parent.width; text: "JUEGOS"; color: "white"; font.pixelSize: w.f * 2.2; font.bold: true; horizontalAlignment: Text.AlignHCenter }
            BotonMenu { texto: w.buscandoInvitacion ? "Buscando invitación…" : "Buscar invitación"; borde: "#ffe14d"; onClick: w.buscarInvitacion(true) }
            Text {
                visible: w.estadoInvitacion !== ""
                width: colV.width
                wrapMode: Text.WordWrap
                text: w.estadoInvitacion
                color: "#ffe14d"; font.pixelSize: w.f * 0.9; font.bold: true
            }
            Repeater {
                model: w.juegos
                Rectangle {
                    width: colV.width
                    height: colJ.height + w.f
                    radius: w.f * 0.3
                    color: maJ.pressed ? "#202020" : "#000000"
                    border.color: "white"
                    border.width: 2
                    Column {
                        id: colJ
                        x: w.f * 0.6
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - w.f * 1.2
                        Text { text: modelData.nombre.toUpperCase(); color: "white"; font.pixelSize: w.f * 1.5; font.bold: true; Accessible.ignored: true }
                        Text { width: parent.width; wrapMode: Text.WordWrap; text: modelData.desc; color: "white"; font.pixelSize: w.f * 0.8; font.bold: true; Accessible.ignored: true }
                    }
                    MouseArea { id: maJ; anchors.fill: parent; onClicked: w.abrir(modelData) }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.nombre + ". " + modelData.desc
                    Accessible.onPressAction: w.abrir(modelData)
                }
            }
            Item { width: 1; height: w.f * 0.5 }
            Rectangle {
                width: colV.width
                height: colNom.height + w.f * 0.8
                radius: w.f * 0.3
                color: "#000000"
                border.color: w.nombreJugador !== "" ? "#3ccf7a" : "#ff6b6b"
                border.width: 3
                Column {
                    id: colNom
                    anchors.centerIn: parent
                    width: parent.width - w.f
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "TU NOMBRE"; color: "#c0c0c0"; font.pixelSize: w.f * 0.7; font.bold: true }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere
                           text: w.nombreJugador !== "" ? w.nombreJugador.toUpperCase() : "(SIN NOMBRE)"
                           color: "white"; font.pixelSize: w.f * 1.6; font.bold: true }
                }
                Accessible.role: Accessible.StaticText
                Accessible.name: "Tu nombre: " + w.nombreHablado()
            }
            Text {
                visible: w.avisoNombre !== "" && !w.editandoNombre
                width: colV.width
                wrapMode: Text.WordWrap
                text: w.avisoNombre
                color: "#3ccf7a"; font.pixelSize: w.f * 0.9; font.bold: true
            }
            BotonMenu { texto: "Cambiar mi nombre"; borde: "#3ccf7a"; onClick: w.empezarNombre(null) }
            Text { width: colV.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                   text: "Versión " + Enlace.VERSION; color: "white"; font.pixelSize: w.f; font.bold: true }
            BotonMenu { texto: w.actualizando ? "Actualizando…" : "Actualizar Juegos"; onClick: w.actualizar() }
            Text {
                visible: w.estadoActualizacion !== ""
                width: colV.width
                wrapMode: Text.WordWrap
                text: w.estadoActualizacion
                color: "#ffe14d"; font.pixelSize: w.f * 0.8; font.bold: true
            }
            BotonMenu { texto: w.creandoIcono ? "Creando ícono…" : "Crear ícono de Runik-Juegos"; onClick: w.crearIcono() }
            Text {
                visible: w.estadoIcono !== ""
                width: colV.width
                wrapMode: Text.WordWrap
                text: w.estadoIcono
                color: "#ffe14d"; font.pixelSize: w.f * 0.8; font.bold: true
            }
            Rectangle {
                width: colV.width
                height: txtModo.implicitHeight + w.f * 0.8
                radius: w.f * 0.3
                color: "#000000"
                border.color: "#808080"
                border.width: 1
                Text {
                    id: txtModo
                    anchors.centerIn: parent
                    width: parent.width - w.f
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Modo para no videntes: No (tocá para activarlo)"
                    color: "white"; font.pixelSize: w.f * 0.75; font.bold: true
                    Accessible.ignored: true
                }
                MouseArea { anchors.fill: parent; onClicked: w.cambiarModo() }
                Accessible.role: Accessible.Button
                Accessible.name: "Activar el modo para personas no videntes"
                Accessible.onPressAction: w.cambiarModo()
            }
            BotonMenu { texto: "Salir"; borde: "#ff6b6b"; onClick: w.salirDeRunik() }
        }
    }

    // ================== MENÚ PARA NO VIDENTES (una opción a pantalla completa) ==================
    Item {
        visible: !w.app && w.noVidente
        anchors.fill: parent
        anchors.topMargin: contenedor.SafeArea.margins.top
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom
        Rectangle {
            id: cabNV
            width: parent.width
            height: txtPregunta.implicitHeight + w.f * 0.8
            color: "#141414"
            Text { id: txtPregunta; x: w.f * 0.4; width: parent.width - w.f * 4; wrapMode: Text.WordWrap
                   anchors.verticalCenter: parent.verticalCenter; text: w.pregunta; color: "white"; font.pixelSize: w.f; font.bold: true }
            Text { anchors.right: parent.right; anchors.rightMargin: w.f * 0.4; anchors.verticalCenter: parent.verticalCenter
                   text: (w.indice + 1) + "/" + w.lista.length; color: "#ffe14d"; font.pixelSize: w.f; font.bold: true }
        }
        TextField {
            id: campoNombre
            visible: w.editandoNombre
            z: 10
            anchors.top: cabNV.bottom
            anchors.topMargin: w.f * 0.4
            x: w.f * 0.4
            width: parent.width - w.f * 0.8
            maximumLength: 20
            color: "white"
            font.pixelSize: w.f * 1.2
            font.bold: true
            background: Rectangle { implicitHeight: w.f * 2.6; color: "#000000"; border.color: campoNombre.activeFocus ? "#ffe14d" : "white"; border.width: 3; radius: w.f * 0.2 }
            inputMethodHints: Qt.ImhNoPredictiveText
            onAccepted: w.terminarNombre(true)
            Accessible.name: "Tu nombre"
        }
        Rectangle {
            anchors.top: campoNombre.visible ? campoNombre.bottom : cabNV.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: w.f * 0.4
            radius: w.f * 0.5
            color: "#000000"
            border.color: "white"
            border.width: Math.max(4, w.f * 0.25)
            Text {
                anchors.fill: parent
                anchors.margins: w.f
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                fontSizeMode: Text.Fit
                minimumPixelSize: w.f
                font.pixelSize: w.f * 4
                font.bold: true
                color: "white"
                text: w.lista[w.indice] ? w.lista[w.indice].texto.toUpperCase() : ""
            }
            Accessible.role: Accessible.Button
            Accessible.name: w.textoOpcion()
            Accessible.onPressAction: w.activar()
        }
        // Gestos: dos dedos a los costados, doble toque, un toque repite
        DobleToque { id: doble }        // más lento que el del sistema
        MouseArea {
            function enPantalla() { return (w.editandoNombre ? "nombre" : w.preguntandoInvitacion ? "invitacion" : w.paso) + ":" + w.indice }
            anchors.fill: parent
            anchors.topMargin: campoNombre.visible ? campoNombre.y + campoNombre.height : 0
            property real x0: 0
            property real y0: 0
            onPressed: (m) => { x0 = m.x; y0 = m.y; doble.apoyar(enPantalla()) }
            onCanceled: doble.olvidar()
            onReleased: (m) => {
                let dx = m.x - x0, dy = m.y - y0
                if (!w.hayTalkback && Math.abs(dx) + Math.abs(dy) <= w.f * 1.5) {
                    // Un toque repite; el segundo activa
                    if (doble.soltar(enPantalla())) w.activar()
                    else w.hablar(w.textoOpcion())
                    return
                }
                doble.olvidar()
                if (Math.max(Math.abs(dx), Math.abs(dy)) < Math.min(w.width, w.height) * 0.12) return
                if (w.hayTalkback) { if (Math.abs(dx) >= Math.abs(dy)) w.mover(dx < 0 ? 1 : -1); else w.hablar(w.textoAyuda()) }
                else w.hablar("Deslizá con dos dedos")
            }
            onClicked: (m) => {
                // Con TalkBack (sin la capa de Runik) el doble toque llega como un toque
                if (w.hayTalkback && Math.abs(m.x - x0) + Math.abs(m.y - y0) <= w.f) w.activar()
            }
        }
        DragHandler {
            target: null
            minimumPointCount: 2
            maximumPointCount: 2
            enabled: !w.hayTalkback
            property real ultDx: 0
            property real ultDy: 0
            onActiveTranslationChanged: { ultDx = activeTranslation.x; ultDy = activeTranslation.y }
            onActiveChanged: {
                if (active) { ultDx = 0; ultDy = 0; return }
                if (Math.max(Math.abs(ultDx), Math.abs(ultDy)) < Math.min(w.width, w.height) * 0.07) return
                if (Math.abs(ultDx) >= Math.abs(ultDy)) w.mover(ultDx < 0 ? 1 : -1)
                else if (ultDy < 0) w.hablar(w.textoAyuda())
                else w.hablar(w.textoOpcion())
            }
        }
    }
    // Con TalkBack, el dedo llega por la capa de Runik (solo en el menú; cada juego pide la suya)
    Connections {
        target: w.runikPasaElDedo && !w.app && w.noVidente ? accesibilidad : null
        ignoreUnknownSignals: true
        function onExplorado(x, y, fase) { if (fase === 0) w.hablar(w.textoOpcion()) }
        function onDobleToque() { w.activar() }
        function onAjustado(direccion) { w.mover(direccion > 0 ? -1 : 1) }
    }

    Rectangle {
        id: avisoAtras
        visible: false
        z: 900
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.f * 2
        width: txtAtras.implicitWidth + w.f * 2
        height: txtAtras.implicitHeight + w.f
        radius: w.f * 0.4
        color: "#202020"
        border.color: "white"
        Text { id: txtAtras; anchors.centerIn: parent; text: "Atrás otra vez para salir"; color: "white"; font.pixelSize: w.f * 0.8; font.bold: true }
    }

    Component.onCompleted: {
        try {
            voz = Qt.createQmlObject("import QtQuick; import QtTextToSpeech; TextToSpeech { }", w, "voz")
            try { voz.locale = Qt.locale("es_AR") } catch (e) {}
        } catch (e) { voz = null }
        leerNombre()
        pedirDedo()
        contenedor.forceActiveFocus()
        if (leerParametros()) return      // la mesa de la tele: sin nombre, usuario ni invitaciones
        usuario.revisar()
        buscarInvitacion()      // si no llegó con un enlace
        if (noVidente && !datosEnlace) Qt.callLater(() => w.hablar("Juegos. Deslizá con dos dedos a los costados para recorrer y tocá dos veces para elegir. " + w.textoPaso()))
    }
    Component.onDestruction: if (runikPasaElDedo) accesibilidad.exploracionPropia = false

    // ================== EDITOR DEL NOMBRE (videntes) ==================
    Rectangle {
        visible: w.editandoNombre && !w.noVidente && !w.app
        anchors.fill: parent
        z: 800
        color: "#000000"
        MouseArea { anchors.fill: parent }
        Column {
            x: w.f
            y: contenedor.SafeArea.margins.top + w.f
            width: parent.width - w.f * 2
            spacing: w.f * 0.7
            Text { width: parent.width; wrapMode: Text.WordWrap; color: "white"; font.pixelSize: w.f * 1.4; font.bold: true
                   text: w.juegoPendiente ? "Antes de jugar, escribí tu nombre" : "Escribí tu nombre" }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: "#c0c0c0"; font.pixelSize: w.f * 0.75; font.bold: true
                   text: "Es el nombre que ven los demás en todos los juegos. Escribilo y tocá GUARDAR."
                         + (usuario.faltaNombre ? " " + w.avisoUsuario + "\nTu número de usuario: " + usuario.idUsuario : "") }
            TextField {
                id: campoNombreV
                width: parent.width
                maximumLength: 20
                color: "white"
                font.pixelSize: w.f * 1.4
                font.bold: true
                placeholderText: "Tu nombre"
                placeholderTextColor: "#707070"
                inputMethodHints: Qt.ImhNoPredictiveText
                background: Rectangle { implicitHeight: w.f * 2.8; color: "#000000"; border.color: campoNombreV.activeFocus ? "#ffe14d" : "white"; border.width: 4; radius: w.f * 0.2 }
                onAccepted: w.terminarNombre(true)
                Accessible.name: "Tu nombre"
            }
            Text { width: parent.width; wrapMode: Text.WordWrap; color: "#ffe14d"; font.pixelSize: w.f * 0.9; font.bold: true
                   text: w.limpiarNombre(campoNombreV.text + campoNombreV.preeditText) !== ""
                         ? "Se va a guardar: " + w.limpiarNombre(campoNombreV.text + campoNombreV.preeditText).toUpperCase() : "Todavía no escribiste nada" }
            Text { visible: w.avisoNombre !== ""; width: parent.width; wrapMode: Text.WordWrap; color: "#ff6b6b"; font.pixelSize: w.f * 0.9; font.bold: true
                   text: w.avisoNombre }
            Rectangle {
                width: parent.width
                height: w.f * 3
                radius: w.f * 0.3
                color: maGuardar.pressed ? "#2a6a3c" : "#1d4d2c"
                border.color: "#3ccf7a"
                border.width: 4
                Text { anchors.centerIn: parent; text: "GUARDAR"; color: "white"; font.pixelSize: w.f * 1.4; font.bold: true; Accessible.ignored: true }
                MouseArea { id: maGuardar; anchors.fill: parent; onClicked: w.terminarNombre(true) }
                Accessible.role: Accessible.Button
                Accessible.name: "Guardar mi nombre"
                Accessible.onPressAction: w.terminarNombre(true)
            }
            Rectangle {
                width: parent.width
                height: w.f * 2.2
                radius: w.f * 0.3
                color: maCancelar.pressed ? "#202020" : "#000000"
                border.color: "#808080"
                border.width: 2
                Text { anchors.centerIn: parent; text: "Cancelar"; color: "white"; font.pixelSize: w.f; font.bold: true; Accessible.ignored: true }
                MouseArea { id: maCancelar; anchors.fill: parent; onClicked: w.terminarNombre(false) }
                Accessible.role: Accessible.Button
                Accessible.name: "Cancelar"
                Accessible.onPressAction: w.terminarNombre(false)
            }
        }
    }

    // ================== INVITACIÓN (videntes; la otra versión es una pregunta más del menú para no videntes) ==================
    Rectangle {
        visible: w.preguntandoInvitacion && !w.noVidente && !w.app
        anchors.fill: parent
        z: 800
        color: "#000000"
        MouseArea { anchors.fill: parent }
        Column {
            anchors.centerIn: parent
            width: parent.width - w.f * 2
            spacing: w.f
            Text { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                   text: "TENÉS UNA INVITACIÓN"; color: "#ffe14d"; font.pixelSize: w.f * 1.4; font.bold: true }
            Text { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
                   text: w.textoInvitacion() + " ¿Aceptás?"; color: "white"; font.pixelSize: w.f * 1.8; font.bold: true }
            BotonMenu { width: parent.width; texto: "ACEPTAR"; borde: "#3ccf7a"; onClick: w.contestarInvitacion(true) }
            BotonMenu { width: parent.width; texto: "NO ACEPTAR"; borde: "#ff6b6b"; onClick: w.contestarInvitacion(false) }
        }
    }

    // ---------- Panel de error / registro ----------
    Rectangle {
        visible: w.errorCarga !== "" || w.verLog
        anchors.fill: parent
        anchors.margins: w.fs
        anchors.topMargin: contenedor.SafeArea.margins.top + w.fs
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs
        z: 1000
        color: "#f0181010"
        border.color: w.errorCarga !== "" ? "#ff6060" : "#6080ff"
        border.width: 2
        radius: w.fs * 0.5
        Column {
            id: cabErr
            x: w.fs; y: w.fs
            width: parent.width - w.fs * 2
            spacing: w.fs * 0.5
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: w.errorCarga !== "" ? "⚠ El juego no pudo cargar. Copiá este texto y pasáselo a Claude:" : "Registro de mensajes de QML"
                color: "white"
                font.pixelSize: w.fs * 0.9
                font.bold: true
            }
            Row {
                spacing: w.fs * 0.5
                Boton { fs: w.fs; texto: "Copiar"; onClick: { try { clipboard.setText(txtErr.text) } catch (e) {} ; txtErr.selectAll(); txtErr.copy() } }
                Boton { fs: w.fs; texto: "Cerrar"; onClick: { w.verLog = false; w.errorCarga = "" } }
                Boton { fs: w.fs; texto: "Salir"; onClick: Qt.quit() }
            }
        }
        Flickable {
            anchors.top: cabErr.bottom
            anchors.topMargin: w.fs * 0.5
            anchors.bottom: parent.bottom
            anchors.bottomMargin: w.fs
            x: w.fs
            width: parent.width - w.fs * 2
            contentHeight: txtErr.paintedHeight
            clip: true
            TextEdit {
                id: txtErr
                width: parent.width
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: "#ffd0d0"
                font.pixelSize: w.fs * 0.7
                text: w.errorCarga !== "" ? w.errorCarga : (w.verLog ? w.mensajes() : "")
            }
        }
    }
    Rectangle {
        visible: w.errorCarga === "" && !w.verLog && !(w.app ? w.modoJuego : w.noVidente) && !(typeof ventana !== "undefined" && ventana.pip)
        z: 999
        width: w.fs * 2.2; height: width; radius: width / 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: w.fs * 0.4
        anchors.bottomMargin: contenedor.SafeArea.margins.bottom + w.fs * 0.4
        color: "#80202840"
        border.color: "#506080"
        Text { anchors.centerIn: parent; text: "log"; color: "#a0b0d0"; font.pixelSize: w.fs * 0.55; Accessible.ignored: true }
        MouseArea { anchors.fill: parent; onClicked: w.verLog = true }
        Accessible.role: Accessible.Button
        Accessible.name: "Ver registro de mensajes"
        Accessible.onPressAction: w.verLog = true
    }

    component BotonMenu: Rectangle {
        id: bm
        property string texto: ""
        property color borde: "white"
        signal click()
        width: colV.width
        height: tbm.implicitHeight + w.f * 0.9
        radius: w.f * 0.3
        color: mabm.pressed ? "#202020" : "#000000"
        border.color: bm.borde
        border.width: 2
        Text { id: tbm; anchors.centerIn: parent; width: parent.width - w.f; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter
               text: bm.texto; color: "white"; font.pixelSize: w.f * 1.1; font.bold: true; Accessible.ignored: true }
        MouseArea { id: mabm; anchors.fill: parent; onClicked: bm.click() }
        Accessible.role: Accessible.Button
        Accessible.name: bm.texto
        Accessible.onPressAction: bm.click()
    }
    component Boton: Rectangle {
        id: b
        property string texto: ""
        property real fs: 14
        signal click()
        width: t.implicitWidth + fs * 1.4
        height: fs * 2.2
        radius: height / 2
        color: ma.pressed ? "#3a4060" : "#2a3050"
        border.color: "#6070a0"
        Text { id: t; anchors.centerIn: parent; text: b.texto; color: "white"; font.pixelSize: b.fs * 0.8; Accessible.ignored: true }
        MouseArea { id: ma; anchors.fill: parent; onClicked: b.click() }
        Accessible.role: Accessible.Button
        Accessible.name: b.texto
        Accessible.onPressAction: b.click()
    }
}
