import QtQuick
import QtCore
import "Enlace.js" as Enlace

// El invitado para el que se crea el servidor: con qué nombre juega y cómo ve el juego.
// Van en el enlace de la mesa (Enlace.js) y el celular del invitado los usa a la fuerza.
// Se guardan los últimos que se usaron, para no escribirlos cada vez.

Item {
    visible: false
    property alias nombre: s.nombre
    property alias noVidente: s.noVidente
    Settings {
        id: s
        category: "runik-invitado"
        property string nombre: ""
        property bool noVidente: false
    }
    function poner(t) { s.nombre = Enlace.limpiarNombre(t) }
    function datos() { return { nombre: Enlace.limpiarNombre(s.nombre), noVidente: s.noVidente } }
}
