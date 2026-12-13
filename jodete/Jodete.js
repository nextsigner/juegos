.pragma library
// Reglas del JODETE (mazo español de 40 cartas), de 2 a 4 jugadores.
//
// No depende de QML: la usa la app del ANFITRIÓN de la mesa, que reparte,
// valida cada jugada y hace jugar a las compus. El resultado (el "estado")
// se manda a todos por jsonwss o por el servidor del celular.
//
// Cartas: número + palo -> "1e" (1 de espada), "7o" (7 de oro), "12c".
// Palos: e = espada, b = basto, o = oro, c = copa.
//
// REGLAS
//  - Se reparten 7 cartas (5 si son 4 jugadores) y se da vuelta una para empezar el pozo.
//  - Se tira una carta del mismo NÚMERO o del mismo PALO que la de arriba del pozo.
//  - Cartas especiales:
//      1  : salta al siguiente jugador.
//      2  : el siguiente levanta 2, salvo que tire otro 2 (se acumula: 4, 6, 8…).
//      10 : cambia el sentido de la ronda (entre dos, volvés a jugar vos).
//      11 : volvés a tirar.
//      12 : cambia el palo. Se puede tirar sobre cualquier carta (menos cuando te tiraron un 2).
//  - Si no podés o no querés tirar, levantás una carta. Si esa se puede tirar,
//    la podés tirar; si no, pasás.
//  - Con dos cartas en la mano, antes de tirar la anteúltima hay que decir ¡ÚLTIMA!
//    Si te olvidás, levantás 2 de castigo.
//  - Gana la mano el primero que se queda sin cartas. La primera carta del pozo no tiene efecto.

var PALOS = ["e", "b", "o", "c"]
var NOMBRE_PALO = { e: "espada", b: "basto", o: "oro", c: "copa" }
var NOMBRE_PALO_PL = { e: "espadas", b: "bastos", o: "oros", c: "copas" }
var NUMEROS = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12]
var MAX_JUGADORES = 4

// ---------- Cartas ----------
function numero(c) { return parseInt(c, 10) }
function palo(c) { return c.charAt(c.length - 1) }
function nombreCarta(c) { return numero(c) + " de " + NOMBRE_PALO[palo(c)] }
function efecto(c) {
    switch (numero(c)) {
    case 1: return "salta al siguiente"
    case 2: return "el siguiente levanta 2"
    case 10: return "cambia el sentido"
    case 11: return "vuelve a tirar"
    case 12: return "cambia el palo"
    default: return ""
    }
}

function mazo() {
    var m = []
    for (var p = 0; p < PALOS.length; p++)
        for (var n = 0; n < NUMEROS.length; n++)
            m.push(NUMEROS[n] + PALOS[p])
    return m
}
function mezclar(a) {
    for (var i = a.length - 1; i > 0; i--) {
        var j = Math.floor(Math.random() * (i + 1))
        var t = a[i]; a[i] = a[j]; a[j] = t
    }
    return a
}

// ---------- Estado ----------
function nuevaPartida() {
    return {
        partida: Math.floor(Math.random() * 1000000000),
        version: 0,
        fase: "esperando",          // esperando | jugando | finMano | abandonada
        jugadores: [],              // [{uid, nombre, cpu}]
        manos: [],                  // cartas de cada jugador
        ganadas: [],                // manos ganadas por cada uno
        dijoUltima: [],
        mazo: [],
        pozo: [],                   // la de arriba es la última
        palo: "",                   // palo que manda (cambia con el 12)
        turno: 0,
        sentido: 1,                 // 1 o -1
        acumulado: 0,               // cartas a levantar por los 2
        levantada: "",              // carta que levantó el del turno (solo esa puede tirar)
        numeroMano: 0,
        empieza: -1,
        ganador: -1,
        abandono: -1,
        mensaje: "Esperando jugadores…",
        resumen: "",
        aviso: { n: 0, texto: "" },
        historial: []
    }
}

function nombre(e, i) { return e.jugadores[i] ? e.jugadores[i].nombre : ("Jugador " + (i + 1)) }
function indiceDe(e, uid) {
    for (var i = 0; i < e.jugadores.length; i++)
        if (e.jugadores[i].uid === uid) return i
    return -1
}
function esCpu(e, i) { return !!(e.jugadores[i] && e.jugadores[i].cpu) }
function arriba(e) { return e.pozo.length ? e.pozo[e.pozo.length - 1] : "" }
function siguiente(e, i, pasos) {
    var n = e.jugadores.length
    var k = i
    for (var s = 0; s < (pasos || 1); s++) k = ((k + e.sentido) % n + n) % n
    return k
}

function avisar(e, t) {
    if (e._buf) e._buf.push(t)
    e.historial.push(t)
    if (e.historial.length > 40) e.historial.splice(0, e.historial.length - 40)
}
function empezarCambio(e) { e._buf = [] }
function terminarCambio(e) {
    e.version++
    if (e._buf && e._buf.length) {
        e.mensaje = e._buf.join(". ")
        e.aviso = { n: e.version, texto: e.mensaje }
    }
    delete e._buf
}

// Sienta a un jugador (o lo reconoce si vuelve). Devuelve su lugar o -1.
function agregarJugador(e, uid, nom, cpu) {
    var i = indiceDe(e, uid)
    if (i >= 0) {
        if (e.jugadores[i].nombre !== nom) { e.jugadores[i].nombre = nom; e.version++ }
        return i
    }
    if (e.fase !== "esperando" || e.jugadores.length >= MAX_JUGADORES) return -1
    empezarCambio(e)
    e.jugadores.push({ uid: uid, nombre: nom, cpu: cpu === true })
    e.ganadas.push(0)
    avisar(e, nom + " se sentó a la mesa")
    terminarCambio(e)
    return e.jugadores.length - 1
}
var NOMBRES_CPU = ["Compu Pepe", "Compu Lola", "Compu Tito"]
function agregarCpu(e) {
    if (e.fase !== "esperando" || e.jugadores.length >= MAX_JUGADORES) return "La mesa está llena"
    var usados = e.jugadores.map(function (j) { return j.nombre })
    var nom = NOMBRES_CPU.filter(function (n) { return usados.indexOf(n) < 0 })[0] || ("Compu " + e.jugadores.length)
    agregarJugador(e, "cpu-" + Math.random().toString(36).slice(2, 9), nom, true)
    return ""
}
function quitarCpu(e) {
    if (e.fase !== "esperando") return "Ya empezó la partida"
    for (var i = e.jugadores.length - 1; i >= 0; i--)
        if (e.jugadores[i].cpu) {
            empezarCambio(e)
            avisar(e, e.jugadores[i].nombre + " se levantó de la mesa")
            e.jugadores.splice(i, 1)
            e.ganadas.splice(i, 1)
            terminarCambio(e)
            return ""
        }
    return "No hay compus en la mesa"
}

function repartir(e) {
    var n = e.jugadores.length
    e.numeroMano++
    e.empieza = e.numeroMano === 1 ? Math.floor(Math.random() * n) : (e.empieza + 1) % n
    var m = mezclar(mazo())
    var cuantas = n >= 4 ? 5 : 7
    e.manos = []
    e.dijoUltima = []
    for (var i = 0; i < n; i++) { e.manos.push([]); e.dijoUltima.push(false) }
    for (var k = 0; k < cuantas; k++)
        for (var j = 0; j < n; j++) e.manos[j].push(m.pop())
    e.pozo = [m.pop()]
    e.mazo = m
    e.palo = palo(e.pozo[0])
    e.sentido = 1
    e.acumulado = 0
    e.levantada = ""
    e.turno = e.empieza
    e.ganador = -1
    e.resumen = ""
    e.fase = "jugando"
    avisar(e, "Mano " + e.numeroMano + ". En el pozo está el " + nombreCarta(e.pozo[0]) + ". Empieza " + nombre(e, e.turno))
}

// Saca una carta del mazo; si se acabó, mezcla el pozo (menos la de arriba)
function sacar(e) {
    if (!e.mazo.length && e.pozo.length > 1) {
        var top = e.pozo.pop()
        e.mazo = mezclar(e.pozo)
        e.pozo = [top]
        avisar(e, "Se acabó el mazo: se mezcla el pozo")
    }
    return e.mazo.length ? e.mazo.pop() : ""
}
function levantarN(e, i, n) {
    var k = 0
    for (; k < n; k++) {
        var c = sacar(e)
        if (c === "") break
        e.manos[i].push(c)
    }
    if (e.manos[i].length > 1) e.dijoUltima[i] = false
    return k
}

// ¿Se puede tirar la carta c ahora? (sin mirar de quién es el turno)
function sePuedeTirar(e, c) {
    if (!c) return false
    var t = arriba(e)
    if (e.acumulado > 0) return numero(c) === 2
    if (numero(c) === 12) return true
    return palo(c) === e.palo || numero(c) === numero(t)
}
function puedeTirar(e, i, c) {
    if (e.fase !== "jugando" || e.turno !== i) return false
    if (e.manos[i].indexOf(c) < 0) return false
    if (e.levantada !== "" && c !== e.levantada) return false
    return sePuedeTirar(e, c)
}
function cartasTirables(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return []
    return e.manos[i].filter(function (c) { return puedeTirar(e, i, c) })
}
function puedeDecirUltima(e, i) {
    return e.fase === "jugando" && e.turno === i && e.manos[i].length === 2 && !e.dijoUltima[i]
}

// Lo que puede hacer el jugador i ahora (además de tirar cartas)
// [{accion, texto}]
function accionesPosibles(e, i) {
    var L = []
    if (i < 0) return L
    if (e.fase === "esperando") return L
    if (e.fase === "finMano") { L.push({ accion: "siguiente", texto: "Repartir otra mano" }); return L }
    if (e.fase !== "jugando" || e.turno !== i) return L
    if (puedeDecirUltima(e, i)) L.push({ accion: "ultima", texto: "¡Última!" })
    if (e.levantada !== "") L.push({ accion: "pasar", texto: "Paso" })
    else if (e.acumulado > 0) L.push({ accion: "levantar", texto: "Levantar " + e.acumulado })
    else L.push({ accion: "levantar", texto: "Levantar una carta" })
    return L
}

function textoTurno(e, yo) {
    if (e.fase === "esperando") return "Esperando que empiece la partida"
    if (e.fase === "abandonada" || e.fase === "finMano") return e.resumen
    var quien = e.turno === yo ? "Te toca" : "Le toca a " + nombre(e, e.turno)
    if (e.acumulado > 0) quien += (e.turno === yo ? ": tirá un 2 o levantá " : ": tira un 2 o levanta ") + e.acumulado
    else if (e.levantada !== "" && e.turno === yo) quien += ": podés tirar el " + nombreCarta(e.levantada) + " o pasar"
    return quien
}

function aplicar(e, i, a) {
    if (!a || typeof a !== "object") return "Acción inválida"
    empezarCambio(e)
    var err = aplicarSinAviso(e, i, a)
    terminarCambio(e)
    return err
}

function aplicarSinAviso(e, i, a) {
    if (a.accion === "abandonar") {
        if (e.fase === "abandonada") return ""
        e.fase = "abandonada"
        e.abandono = i
        e.resumen = nombre(e, i) + " abandonó la partida"
        avisar(e, e.resumen)
        return ""
    }
    if (a.accion === "empezar") {
        if (e.fase !== "esperando") return "La partida ya empezó"
        if (e.jugadores.length < 2) return "Hacen falta por lo menos 2 jugadores"
        repartir(e)
        return ""
    }
    if (a.accion === "siguiente") {
        if (e.fase !== "finMano") return "Todavía no terminó la mano"
        repartir(e)
        return ""
    }
    if (e.fase !== "jugando") return "No se está jugando"
    if (e.turno !== i) return "No es tu turno, le toca a " + nombre(e, e.turno)
    var yo = nombre(e, i)

    if (a.accion === "ultima") {
        if (!puedeDecirUltima(e, i)) return "Solo se dice ¡Última! con dos cartas en la mano"
        e.dijoUltima[i] = true
        avisar(e, yo + ": ¡Última!")
        return ""
    }
    if (a.accion === "levantar") {
        if (e.levantada !== "") return "Ya levantaste. Tirá esa carta o pasá"
        if (e.acumulado > 0) {
            var n = levantarN(e, i, e.acumulado)
            avisar(e, yo + " levanta " + n)
            e.acumulado = 0
            e.turno = siguiente(e, i)
            avisar(e, "Le toca a " + nombre(e, e.turno))
            return ""
        }
        var c = sacar(e)
        if (c === "") {
            avisar(e, "No quedan cartas para levantar. " + yo + " pasa")
            e.turno = siguiente(e, i)
            return ""
        }
        e.manos[i].push(c)
        e.dijoUltima[i] = false
        if (sePuedeTirar(e, c)) {
            e.levantada = c
            avisar(e, yo + " levanta una carta")
        } else {
            e.turno = siguiente(e, i)
            avisar(e, yo + " levanta una carta y pasa. Le toca a " + nombre(e, e.turno))
        }
        return ""
    }
    if (a.accion === "pasar") {
        if (e.levantada === "") return "Para pasar primero tenés que levantar"
        e.levantada = ""
        e.turno = siguiente(e, i)
        avisar(e, yo + " pasa. Le toca a " + nombre(e, e.turno))
        return ""
    }
    if (a.accion === "jugar") {
        var k = String(a.carta || "")
        if (e.manos[i].indexOf(k) < 0) return "No tenés esa carta"
        if (e.levantada !== "" && k !== e.levantada) return "Solo podés tirar la carta que levantaste, el " + nombreCarta(e.levantada)
        if (!sePuedeTirar(e, k)) {
            if (e.acumulado > 0) return "Te tiraron un 2: tirá otro 2 o levantá " + e.acumulado
            return "No va: tiene que ser " + NOMBRE_PALO_PL[e.palo] + " o un " + numero(arriba(e))
        }
        var quedanAntes = e.manos[i].length
        e.manos[i].splice(e.manos[i].indexOf(k), 1)
        e.pozo.push(k)
        e.levantada = ""
        var num = numero(k)
        e.palo = palo(k)
        var t = yo + " tira el " + nombreCarta(k)
        if (num === 12) {
            var p = PALOS.indexOf(a.palo) >= 0 ? a.palo : palo(k)
            e.palo = p
            t += " y pide " + NOMBRE_PALO_PL[p]
        }
        avisar(e, t)
        // ¿Ganó?
        if (e.manos[i].length === 0) {
            e.ganadas[i]++
            e.ganador = i
            e.fase = "finMano"
            e.resumen = yo + " se quedó sin cartas y ganó la mano"
            avisar(e, e.resumen)
            return ""
        }
        // ¡Última! olvidada
        if (quedanAntes === 2 && !e.dijoUltima[i]) {
            var n2 = levantarN(e, i, 2)
            avisar(e, yo + " no dijo ¡Última! y levanta " + n2 + " de castigo")
        }
        // Efectos
        var nj = e.jugadores.length
        if (num === 1) {
            var salta = siguiente(e, i)
            e.turno = siguiente(e, i, 2)
            avisar(e, "Salta a " + nombre(e, salta) + ". Le toca a " + nombre(e, e.turno))
        } else if (num === 2) {
            e.acumulado += 2
            e.turno = siguiente(e, i)
            avisar(e, nombre(e, e.turno) + " levanta " + e.acumulado + " o tira otro 2")
        } else if (num === 10) {
            e.sentido = -e.sentido
            if (nj === 2) { e.turno = i; avisar(e, "Cambia el sentido: " + yo + " vuelve a tirar") }
            else { e.turno = siguiente(e, i); avisar(e, "Cambia el sentido. Le toca a " + nombre(e, e.turno)) }
        } else if (num === 11) {
            e.turno = i
            avisar(e, yo + " vuelve a tirar")
        } else {
            e.turno = siguiente(e, i)
            avisar(e, "Le toca a " + nombre(e, e.turno))
        }
        return ""
    }
    return "Acción desconocida"
}

// ---------- La compu ----------
// Devuelve la acción que haría la compu i
function jugadaCpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    if (puedeDecirUltima(e, i) && cartasTirables(e, i).length) return { accion: "ultima" }
    var T = cartasTirables(e, i)
    if (e.levantada !== "") {
        if (T.length) return conPalo(e, i, { accion: "jugar", carta: e.levantada })
        return { accion: "pasar" }
    }
    if (!T.length) return { accion: "levantar" }
    // El que sigue tiene pocas cartas: castigarlo con 2, 1 o 10
    var sig = siguiente(e, i)
    var apurado = e.manos[sig].length <= 2
    var peso = function (c) {
        var n = numero(c)
        if (n === 12) return 0                  // el 12 se guarda para el final
        if (apurado && (n === 2 || n === 1)) return 9
        if (n === 11) return 7                  // tira y vuelve a tirar
        if (n === 2 || n === 1 || n === 10) return 5
        return 3 + (Math.random() < 0.5 ? 0.5 : 0)
    }
    T.sort(function (a, b) { return peso(b) - peso(a) })
    return conPalo(e, i, { accion: "jugar", carta: T[0] })
}
function conPalo(e, i, a) {
    if (numero(a.carta) !== 12) return a
    var cuenta = { e: 0, b: 0, o: 0, c: 0 }
    for (var k = 0; k < e.manos[i].length; k++)
        if (e.manos[i][k] !== a.carta) cuenta[palo(e.manos[i][k])]++
    var mejor = palo(a.carta)
    for (var p in cuenta) if (cuenta[p] > cuenta[mejor]) mejor = p
    a.palo = mejor
    return a
}
