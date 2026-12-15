import QtQuick

// Doble toque propio para las pantallas de personas no videntes, con la misma velocidad que
// Paula Fitness: hasta 1,2 segundos entre los dos toques. El doble clic del sistema exige
// tocar mucho más rápido. Con TalkBack no se usa: ahí el doble toque lo detecta Android.
//
// "clave" es lo que hay en pantalla. Si entre un toque y otro cambió (por ejemplo porque jugó
// el rival), el segundo cuenta como primero: nunca se activa algo que no se llegó a escuchar.

Item {
    visible: false
    property int intervalo: 1200        // entre soltar el primer toque y apoyar el segundo, en ms
    property int maximoApoyado: 900     // más que esto es dejar el dedo apoyado, no un toque

    property double ultimo: 0
    property double apoyo: 0
    property string claveAnterior: ""
    property bool segundo: false

    // Al apoyar el dedo
    function apoyar(clave) {
        apoyo = Date.now()
        segundo = ultimo > 0 && apoyo - ultimo <= intervalo && clave === claveAnterior
    }
    // Al soltarlo sin haberlo movido. true: es el segundo toque, hay que activar
    function soltar(clave) {
        let ahora = Date.now()
        let es = segundo && clave === claveAnterior
        let corto = ahora - apoyo < maximoApoyado
        olvidar()
        if (!corto) return false
        if (es) return true
        ultimo = ahora
        claveAnterior = clave
        return false
    }
    function olvidar() { ultimo = 0; segundo = false; claveAnterior = "" }
}
