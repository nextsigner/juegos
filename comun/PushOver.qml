import QtQuick
import "Enlace.js" as Enlace

// Avisos por Pushover (https://pushover.net) al celular del desarrollador.
// sendMessage() es la misma función de zoolv4 (modules/comps/PushOver/PushOver_v1.qml).
//
// avisarServidor() la usan todos los juegos cuando alguien elige "Crear servidor y mesa en
// este celular" o "Crear mesa por internet" y el servidor ya está funcionando: manda el enlace para entrar a la mesa (Enlace.js).
// Ese mensaje se copia, se pasa por WhatsApp y el otro celular lo lee del portapapeles (main.qml).
// Si el aviso falla, el juego sigue igual (no se muestra ningún error al jugador).

Item {
    id: r
    visible: false

    property string uAviso: ""      // último aviso de servidor, para no repetirlo en cada reconexión
    property string pendiente: ""   // mensaje que falta enviar (sin internet): se reintenta
    property int intentos: 0

    readonly property var nombres: ({ truco: "Truco", jodete: "Jodete", escoba: "La Escoba", mosca: "La Mosca",
                                      chinchon: "Chinchón", desconfio: "Desconfío" })

    // ips: lista de IPs del celular; puerto: el del servidor; invitado: {nombre, noVidente} o null;
    // servidor: la dirección completa si la mesa es por internet
    function avisarServidor(juego, nombre, mesa, ips, puerto, invitado, servidor) {
        let enlace = Enlace.crear(juego, ips, puerto, mesa, invitado, servidor)
        let s = nombre + (servidor ? " creó una mesa por internet de " : " creó un servidor de ") + (nombres[juego] || juego)
              + (invitado ? " para " + invitado.nombre + " (" + (invitado.noVidente ? "no vidente" : "vidente") + ")" : "") + ". Mesa: " + mesa + "\n"
        s += enlace !== "" ? enlace : "No se encontró la IP del celular (puerto " + puerto + ")"
        if (s === uAviso) return
        uAviso = s
        intentos = 0
        pendiente = s
        sendMessage(s)
    }
    // Al salir de la mesa: el próximo servidor se vuelve a avisar aunque sea igual
    function olvidar() { uAviso = "" }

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
