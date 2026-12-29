import QtQuick
import "Enlace.js" as Enlace

// Avisos por Pushover (https://pushover.net) al celular del desarrollador.
// sendMessage() es la misma función de zoolv4 (modules/comps/PushOver/PushOver_v1.qml).
//
// avisarServidor() la usan todos los juegos cuando alguien elige "Invitar a alguien que está en casa"
// o "Invitar a alguien que está fuera de casa" y el servidor ya está funcionando: manda el enlace para entrar a la mesa (Enlace.js).
// Además copia el enlace en el portapapeles de este celular (señal enlaceCopiado: cada pantalla muestra
// o dice que ya está) y lo comparte con otra aplicación si se pide: compartir().
// Si la mesa es por internet, deja el enlace publicado un rato en el servidor (Enlace.URL_INVITACION):
// el invitado que abre Juegos entra solo. Se borra cuando entra, al salir de la mesa o a los 15 minutos
// de que este celular deje de renovarlo.
// Si el aviso falla, el juego sigue igual (no se muestra ningún error al jugador).

Item {
    id: r
    visible: false

    property string uAviso: ""      // último aviso de servidor, para no repetirlo en cada reconexión
    property string pendiente: ""   // mensaje que falta enviar (sin internet): se reintenta
    property int intentos: 0

    property string enlace: ""      // el de la mesa creada en este celular ("" si no hay)
    property bool copiado: false    // quedó en el portapapeles
    property bool porInternet: false
    property bool publicando: false // falta que entre el invitado: se mantiene publicado
    property string publicado: ""   // "" probando | "si" | "no"
    property string problema: ""    // por qué no se pudo publicar
    signal enlaceCopiado()
    signal invitadoEntro()

    readonly property var nombres: ({ truco: "Truco", jodete: "Jodete", escoba: "La Escoba", mosca: "La Mosca",
                                      chinchon: "Chinchón", desconfio: "Desconfío", burako: "Burako", ruleta: "Ruleta" })

    // ips: lista de IPs del celular; puerto: el del servidor; invitado: {nombre, noVidente} o null;
    // servidor: la dirección completa si la mesa es por internet
    function avisarServidor(juego, nombre, mesa, ips, puerto, invitado, servidor) {
        let nuevo = Enlace.crear(juego, ips, puerto, mesa, invitado, servidor)
        let s = nombre + (servidor ? " creó una mesa por internet de " : " creó un servidor de ") + (nombres[juego] || juego)
              + (invitado ? " para " + invitado.nombre + " (" + (invitado.noVidente ? "no vidente" : "vidente") + ")" : "") + ". Mesa: " + mesa + "\n"
        s += nuevo !== "" ? nuevo : "No se encontró la IP del celular (puerto " + puerto + ")"
        if (s === uAviso) return
        uAviso = s
        if (nuevo !== "") anunciarEnlace(nuevo, !!servidor)
        intentos = 0
        pendiente = s
        sendMessage(s)
    }
    // Al salir de la mesa: el próximo servidor se vuelve a avisar aunque sea igual
    function olvidar() {
        uAviso = ""
        retirar()
        enlace = ""
        copiado = false
    }

    // ---------- Portapapeles y compartir ----------
    function anunciarEnlace(nuevo, internet) {
        retirar()      // si había otro publicado
        enlace = nuevo
        porInternet = internet
        try { clipboard.setText(nuevo); copiado = String(clipboard.getText()) === nuevo } catch (e) { copiado = false }
        publicado = ""
        publicando = internet
        if (internet) publicar()
        enlaceCopiado()
    }
    // Abre el menú Compartir de Android. false: no se pudo (el enlace sigue copiado)
    function compartir() {
        if (enlace === "") return false
        try { return AndroidShare.compartirTexto(enlace, "Compartir el enlace de la mesa") === true } catch (e) { return false }
    }

    // ---------- Publicar el enlace en el servidor de internet ----------
    // Lo llama cada juego cuando un invitado pide lugar: ya no hace falta que esté publicado
    function llegoInvitado() { retirar(); invitadoEntro() }
    function retirar() {
        if (!publicando) return
        publicando = false
        pedir({ borrar: enlace }, null)
    }
    function publicar() {
        let e = enlace
        pedir({ texto: e, segundos: 900 }, (ok) => {
            if (r.publicando && r.enlace === e) r.publicado = ok ? "si" : "no"
            // Entró el invitado o se salió de la mesa mientras se publicaba
            else if (ok && !r.publicando) r.pedir({ borrar: e }, null)
        })
    }
    function pedir(datos, luego) {
        let xhr = new XMLHttpRequest()
        xhr.open("POST", Enlace.URL_INVITACION, true)
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.setRequestHeader("Accept", "application/json")
        xhr.setRequestHeader("ngrok-skip-browser-warning", "1")
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            r.problema = Enlace.explicar(xhr.status, xhr.responseText)
            if (xhr.status !== 200) console.log("Invitación: el servidor contestó " + xhr.status + " " + String(xhr.responseText).slice(0, 200))
            if (luego) luego(xhr.status === 200)
        }
        xhr.send(JSON.stringify(datos))
    }
    Timer {     // se renueva mientras se espera al invitado; si falló, se reintenta antes
        interval: r.publicado === "si" ? 180000 : 15000
        repeat: true
        running: r.publicando
        onTriggered: r.publicar()
    }

    function sendMessage(msg) {
        var xhr = new XMLHttpRequest();
        var url = "https://api.pushover.net/1/messages.json";
        var params = "token=ay2sevo1e8h4hefhb8bck7gja5i5zy" +
                "&user=udj7y27mkawju5mtmph7r7qxr6ng7b" +
                "&message=" + encodeURIComponent(msg);

        xhr.open("POST", url, true);
        xhr.setRequestHeader("Content-type", "application/x-www-form-urlencoded");

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status === 200) {
                if (r.pendiente === msg) r.pendiente = ""
                return
            }
            console.log("Pushover: no se pudo enviar el aviso (" + xhr.status + ") " + xhr.responseText)
            if (r.pendiente !== msg) return
            // Sin conexión o falla de Pushover: se reintenta. Un 4xx no se arregla reintentando.
            if ((xhr.status === 0 || xhr.status >= 500) && r.intentos < 3) {
                r.intentos++
                tReintento.restart()
            } else {
                r.pendiente = ""
            }
        };

        xhr.send(params);
    }
    Timer {
        id: tReintento
        interval: 15000
        onTriggered: if (r.pendiente !== "") r.sendMessage(r.pendiente)
    }
}
