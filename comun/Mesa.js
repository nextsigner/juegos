.pragma library
// Base común de los juegos de cartas por turnos (La Escoba, La Mosca, Chinchón, Desconfío).
//
// Cada juego tiene su archivo de reglas (ej. escoba/Escoba.js) con una función reglas()
// que devuelve un objeto R:
//   R.JUEGO, R.NOMBRE, R.MIN_JUGADORES, R.MAX_JUGADORES
//   R.LIMITES (ej. [15, 21, 30]) y R.textoLimite(n): la opción de la partida (o LIMITES vacío)
//   R.REGLAS: texto de las reglas
//   R.empezar(e): prepara la partida (puntos iniciales, etc.)
//   R.repartir(e): reparte una mano y deja e.fase = "jugando"
//   R.accion(e, i, a): aplica la acción del jugador i. Devuelve "" o el texto del error
//   R.cpu(e, i): la acción que hace la compu cuando le toca (o null)
//   R.vista(e, yo): lo que ve el jugador yo (ver MesaApp.qml / MesaVisionApp.qml)
//
// Este archivo tiene todo lo demás: el mazo, los jugadores, las compus, los avisos,
// y aplicar() con las acciones comunes (empezar, siguiente mano, abandonar).
//
// Cartas: número + palo -> "1e" (1 de espada), "7o" (7 de oro), "12c".
// Palos: e = espada, b = basto, o = oro, c = copa.

var PALOS = ["e", "b", "o", "c"]
var NOMBRE_PALO = { e: "espada", b: "basto", o: "oro", c: "copa" }
var NOMBRE_PALO_PL = { e: "espadas", b: "bastos", o: "oros", c: "copas" }
var NUMEROS = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12]
var NOMBRE_NUMERO_PL = { 1: "unos", 2: "doses", 3: "treses", 4: "cuatros", 5: "cincos", 6: "seises",
                         7: "sietes", 10: "dieces", 11: "onces", 12: "doces" }

// ---------- Cartas ----------
function numero(c) { return parseInt(c, 10) }
function palo(c) { return c.charAt(c.length - 1) }
function nombreCarta(c) { return numero(c) + " de " + NOMBRE_PALO[palo(c)] }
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
// Ordena por palo y número
function ordenar(L) {
    var orden = { e: 0, b: 1, o: 2, c: 3 }
    return L.slice().sort(function (a, b) { return orden[palo(a)] - orden[palo(b)] || numero(a) - numero(b) })
}
// "a, b y c"
function lista(L, y) {
    if (L.length <= 1) return L.join("")
    return L.slice(0, -1).join(", ") + (y || " y ") + L[L.length - 1]
}
function nombresCartas(L) { return lista(L.map(nombreCarta)) }
function quitar(L, c) { var k = L.indexOf(c); if (k >= 0) L.splice(k, 1); return k >= 0 }
function cuantas(n, uno, varias) { return n === 1 ? "1 " + uno : n + " " + (varias || uno + "s") }

// ---------- Estado ----------
function nuevaPartida(juego, limite) {
    return {
        juego: juego,
        partida: Math.floor(Math.random() * 1000000000),
        version: 0,
        fase: "esperando",          // esperando | jugando | finMano | finPartida | abandonada
        limite: limite > 0 ? limite : 0,
        jugadores: [],              // [{uid, nombre, cpu}]
        puntos: [],
        turno: 0,
        numeroMano: 0,
        repartidor: -1,
        ganador: -1,
        abandono: -1,
        mensaje: "Esperando jugadores…",
        resumen: "",
        aviso: { n: 0, texto: "" },
        historial: []
    }
}

function nombre(e, i) { return e.jugadores[i] ? e.jugadores[i].nombre : ("Jugador " + (i + 1)) }
function vosONombre(e, i, yo) { return i === yo ? "vos" : nombre(e, i) }
function indiceDe(e, uid) {
    for (var i = 0; i < e.jugadores.length; i++)
        if (e.jugadores[i].uid === uid) return i
    return -1
}
function esCpu(e, i) { return !!(e.jugadores[i] && e.jugadores[i].cpu) }
function siguiente(e, i) { var n = e.jugadores.length; return ((i + 1) % n + n) % n }

function avisar(e, t) {
    if (!t) return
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
function agregarJugador(R, e, uid, nom, cpu) {
    var i = indiceDe(e, uid)
    if (i >= 0) {
        if (e.jugadores[i].nombre !== nom) { e.jugadores[i].nombre = nom; e.version++ }
        return i
    }
    if (e.fase !== "esperando" || e.jugadores.length >= R.MAX_JUGADORES) return -1
    empezarCambio(e)
    e.jugadores.push({ uid: uid, nombre: nom, cpu: cpu === true })
    e.puntos.push(0)
    avisar(e, nom + " se sentó a la mesa")
    terminarCambio(e)
    return e.jugadores.length - 1
}
var NOMBRES_CPU = ["Compu Pepe", "Compu Lola", "Compu Tito", "Compu Mora", "Compu Beto"]
function agregarCpu(R, e) {
    if (e.fase !== "esperando" || e.jugadores.length >= R.MAX_JUGADORES) return "La mesa está llena"
    var usados = e.jugadores.map(function (j) { return j.nombre })
    var nom = NOMBRES_CPU.filter(function (n) { return usados.indexOf(n) < 0 })[0] || ("Compu " + e.jugadores.length)
    agregarJugador(R, e, "cpu-" + Math.random().toString(36).slice(2, 9), nom, true)
    return ""
}
function quitarCpu(R, e) {
    if (e.fase !== "esperando") return "Ya empezó la partida"
    for (var i = e.jugadores.length - 1; i >= 0; i--)
        if (e.jugadores[i].cpu) {
            empezarCambio(e)
            avisar(e, e.jugadores[i].nombre + " se levantó de la mesa")
            e.jugadores.splice(i, 1)
            e.puntos.splice(i, 1)
            terminarCambio(e)
            return ""
        }
    return "No hay compus en la mesa"
}

function aplicar(R, e, i, a) {
    if (!a || typeof a !== "object") return "Acción inválida"
    empezarCambio(e)
    var err = aplicarSinAviso(R, e, i, a)
    terminarCambio(e)
    return err
}
function aplicarSinAviso(R, e, i, a) {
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
        if (e.jugadores.length < R.MIN_JUGADORES) return "Hacen falta por lo menos " + R.MIN_JUGADORES + " jugadores"
        for (var k = 0; k < e.puntos.length; k++) e.puntos[k] = 0
        R.empezar(e)
        R.repartir(e)
        return ""
    }
    if (a.accion === "siguiente") {
        if (e.fase !== "finMano") return "Todavía no terminó la mano"
        R.repartir(e)
        return ""
    }
    if (e.fase !== "jugando") return "No se está jugando"
    if (i < 0) return "No estás sentado en la mesa"
    return R.accion(e, i, a)
}

// Texto de puntos: "Juan 12, vos 30"
function textoPuntos(e, yo) {
    var L = []
    for (var i = 0; i < e.jugadores.length; i++)
        L.push((i === yo ? "Vos" : nombre(e, i)) + " " + (e.puntos[i] || 0))
    return L.join(", ")
}
