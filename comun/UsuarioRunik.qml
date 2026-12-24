import QtQuick
import QtCore

// Usuario de Runik e instrucciones a distancia. Ver INSTRUCCIONES.md en nextsigner/runik.
//
// La primera vez genera un ID de 8 dígitos y lo guarda en el celular. En cada inicio, revisar() lee
// instrucciones.json de nextsigner/runik:
//   - el ID está: deja en "instrucciones" lo que hay para esta app (bloque) y en "qml" el código para correr.
//   - el ID no está: avisa por Pushover que hay un usuario nuevo (una sola vez) y, si falta, pone
//     faltaNombre en true para que la pantalla pida el nombre. guardarNombre() avisa qué nombre eligió.
//   - no se pudo leer o está mal escrito: no avisa nada y usa las últimas instrucciones que recibió.
//
// El mismo archivo está en runik, runik-start y juegos/comun: se edita en runik y se copia con
// copiar_a_runik_start.sh. El ID y el nombre son los mismos para todas las apps que corren en Runik.

Item {
    id: r
    visible: false

    property string bloque: "runik"         // qué parte de las instrucciones usa: "runik" o "juegos"
    property string desde: "Runik"          // cómo se llama la app en los avisos
    property int espera: 5000               // si no hay respuesta en este tiempo, sigue sin esperar más
    readonly property string url: "https://raw.githubusercontent.com/nextsigner/runik/main/instrucciones.json"

    property string idUsuario: ""           // texto, no número: puede empezar con 0
    property string nombre: ""
    property bool faltaNombre: false        // no está registrado y todavía no dijo su nombre
    property var instrucciones: ({})
    property string qml: ""
    property bool esperando: false
    signal listo()                          // una vez por cada revisar(): ya se puede seguir

    Settings { id: cfg; category: "runik-usuario" }
    Settings { id: cfgJuegos; category: "runik-juegos" }
    function leer(clave) { let v = cfg.value(clave, ""); return v === undefined || v === null ? "" : String(v) }
    function escribir(clave, valor) { cfg.setValue(clave, String(valor)); cfg.sync() }

    // Se puede llamar antes de que termine de cargar la ventana
    function preparar() {
        if (idUsuario !== "") return
        let id = leer("id")
        if (!/^\d{8}$/.test(id)) {
            id = String(Math.floor(Math.random() * 99999999) + 1).padStart(8, "0")
            escribir("id", id)
        }
        nombre = leer("nombre")
        idUsuario = id
    }
    Component.onCompleted: preparar()

    // Para no hacerle escribir de nuevo el nombre que ya usa en Juegos
    function nombreSugerido() { return nombre !== "" ? nombre : limpiarNombre(cfgJuegos.value("nombre", "") || "") }
    function limpiarNombre(t) { return String(t).replace(/\s+/g, " ").trim().slice(0, 20) }

    function revisar() {
        preparar()
        if (esperando) return
        esperando = true
        tEspera.restart()
        let xhr = new XMLHttpRequest()
        xhr.open("GET", url + "?r=" + Date.now())
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            let usuarios = xhr.status === 200 ? r.usuariosDe(xhr.responseText) : null
            if (usuarios) r.procesar(usuarios)
            else console.log("instrucciones.json no disponible (" + xhr.status + ")")
            r.seguir()
        }
        xhr.send()
    }
    Timer { id: tEspera; interval: r.espera; onTriggered: r.seguir() }
    function seguir() {
        if (!esperando) return
        esperando = false
        tEspera.stop()
        usar(leer("instrucciones"))
        listo()
    }

    // El contenido de instrucciones.json, o null si no es válido
    function usuariosDe(texto) {
        try {
            let j = JSON.parse(texto)
            return j && typeof j === "object" && !Array.isArray(j) ? j : null
        } catch (e) {
            console.log("instrucciones.json está mal escrito: " + e)
            return null
        }
    }
    function buscar(usuarios, id) {
        for (let k in usuarios) if (k.trim().padStart(8, "0") === id) return usuarios[k] || {}
        return null
    }
    function procesar(usuarios) {
        let u = buscar(usuarios, idUsuario)
        escribir("instrucciones", u ? JSON.stringify(u) : "")
        faltaNombre = !u && nombre === ""
        if (u) {
            if (nombre === "" && u.nombre) { nombre = limpiarNombre(u.nombre); escribir("nombre", nombre) }
            return
        }
        avisar("avisoNuevo", "Usuario nuevo de Runik. ID: " + idUsuario + ". Empezó en " + desde + ".")
        if (nombre !== "") avisarNombre()       // por si aquella vez no había internet
    }
    function usar(guardado) {
        let u = {}
        try { if (guardado !== "") u = JSON.parse(guardado) } catch (e) {}
        let b = u[bloque]
        instrucciones = b && typeof b === "object" ? b : {}
        // El código puede ser un texto o una lista de renglones
        let c = instrucciones.qml
        c = Array.isArray(c) ? c.join("\n") : typeof c === "string" ? c : ""
        qml = c.trim() === "" || /^\s*import\s/m.test(c) ? c.trim() : "import QtQuick\n" + c
    }

    // Devuelve el nombre guardado, o "" si no escribió nada
    function guardarNombre(t) {
        let n = limpiarNombre(t)
        if (n === "") return ""
        nombre = n
        faltaNombre = false
        escribir("nombre", n)
        escribir("avisoNombre", "")
        avisarNombre()
        return n
    }
    function avisarNombre() { avisar("avisoNombre", "El usuario de Runik con ID " + idUsuario + " se puso el nombre " + nombre + ".") }

    // Cada aviso se manda una sola vez. Si falla, se reintenta en el próximo inicio. La marca con la
    // hora evita que Runik y Juegos, que se abren uno detrás del otro, manden los dos el mismo aviso.
    function avisar(clave, mensaje) {
        let v = leer(clave)
        if (v === "si" || Math.abs(Date.now() - Number(v || 0)) < 60000) return
        escribir(clave, Date.now())
        let xhr = new XMLHttpRequest()
        xhr.open("POST", "https://api.pushover.net/1/messages.json", true)
        xhr.setRequestHeader("Content-type", "application/x-www-form-urlencoded")
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            r.escribir(clave, xhr.status === 200 ? "si" : "")
            if (xhr.status !== 200) console.log("Pushover: no se pudo enviar el aviso (" + xhr.status + ") " + xhr.responseText)
        }
        xhr.send("token=ay2sevo1e8h4hefhb8bck7gja5i5zy&user=udj7y27mkawju5mtmph7r7qxr6ng7b&message=" + encodeURIComponent(mensaje))
    }
}
