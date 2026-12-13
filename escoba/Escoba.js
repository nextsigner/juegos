.pragma library
.import "../comun/Mesa.js" as M
// LA ESCOBA (escoba de 15), mazo español de 40 cartas, de 2 a 4 jugadores.
//
//  - Se reparten 3 cartas a cada uno y 4 a la mesa, boca arriba.
//  - Valores: del 1 al 7 lo que dicen; la sota (10) vale 8, el caballo (11) 9 y el rey (12) 10.
//  - En tu turno tirás una carta. Si con esa carta y una o varias de la mesa sumás 15,
//    te las llevás. Si no, la carta queda en la mesa.
//  - Si levantás todas las cartas de la mesa, es ESCOBA (1 punto).
//  - Si al repartir las 4 de la mesa suman 15 (o 30), se las lleva el que reparte y es escoba (o dos).
//  - Cuando todos se quedan sin cartas, se reparten 3 más. Al final del mazo, lo que quedó
//    en la mesa se lo lleva el último que levantó (no es escoba).
//  - Al terminar la mano se cuenta: cada escoba 1 punto; el que tiene más cartas 1; más oros 1;
//    el 7 de oro 1; más sietes 1. Si empatan en algo, nadie se lleva ese punto.
//  - Gana el primero que llega a los puntos de la partida (15 por defecto).

function valor(c) { var n = M.numero(c); return n <= 7 ? n : n - 2 }
function suma(L) { var s = 0; for (var i = 0; i < L.length; i++) s += valor(L[i]); return s }

function empezar(e) {
    e.limite = e.limite > 0 ? e.limite : 15
    e.repartidor = Math.floor(Math.random() * e.jugadores.length) - 1
}

function repartir(e) {
    var n = e.jugadores.length
    e.numeroMano++
    e.repartidor = ((e.repartidor + 1) % n + n) % n
    var m = M.mezclar(M.mazo())
    e.mesa = [m.pop(), m.pop(), m.pop(), m.pop()]
    e.manos = []
    e.levantadas = []
    e.escobas = []
    for (var i = 0; i < n; i++) { e.manos.push([]); e.levantadas.push([]); e.escobas.push(0) }
    e.mazo = m
    repartirTres(e)
    e.ultimoQueLevanto = -1
    e.ultimaJugada = null
    e.resumen = ""
    e.ganador = -1
    e.fase = "jugando"
    e.turno = M.siguiente(e, e.repartidor)
    var reparte = M.nombre(e, e.repartidor)
    M.avisar(e, "Mano " + e.numeroMano + ". Reparte " + reparte + ". En la mesa: " + M.nombresCartas(M.ordenar(e.mesa)))
    var s = suma(e.mesa)
    if (s === 15 || s === 30) {
        var esc = s === 15 ? 1 : 2
        e.levantadas[e.repartidor] = e.levantadas[e.repartidor].concat(e.mesa)
        e.escobas[e.repartidor] += esc
        e.mesa = []
        e.ultimoQueLevanto = e.repartidor
        M.avisar(e, "La mesa suma " + s + ": " + reparte + " se la lleva y hace " + (esc === 1 ? "escoba" : "dos escobas"))
    }
    M.avisar(e, "Empieza " + M.nombre(e, e.turno))
}
function repartirTres(e) {
    for (var k = 0; k < 3; k++)
        for (var j = 0; j < e.jugadores.length; j++)
            if (e.mazo.length) e.manos[j].push(e.mazo.pop())
}

// Combinaciones de la mesa que suman "falta"
function combinaciones(mesa, falta) {
    var R = []
    var n = mesa.length
    for (var mask = 1; mask < (1 << n); mask++) {
        var s = 0, L = []
        for (var b = 0; b < n; b++) if (mask & (1 << b)) { s += valor(mesa[b]); L.push(mesa[b]) }
        if (s === falta) R.push(L)
    }
    return R
}
function levantadasCon(e, c) {
    var f = 15 - valor(c)
    return f > 0 ? combinaciones(e.mesa, f) : []
}

function accion(e, i, a) {
    if (e.turno !== i) return "No es tu turno, le toca a " + M.nombre(e, e.turno)
    if (a.accion !== "jugar") return "Acción desconocida"
    var c = String(a.carta || "")
    if (e.manos[i].indexOf(c) < 0) return "No tenés esa carta"
    var lev = Array.isArray(a.levanta) ? a.levanta.map(String) : []
    for (var k = 0; k < lev.length; k++)
        if (e.mesa.indexOf(lev[k]) < 0 || lev.indexOf(lev[k]) !== k) return "Esa carta no está en la mesa"
    if (lev.length && suma(lev) + valor(c) !== 15) return "No suma 15"
    var yo = M.nombre(e, i)
    M.quitar(e.manos[i], c)
    if (lev.length) {
        for (k = 0; k < lev.length; k++) M.quitar(e.mesa, lev[k])
        e.levantadas[i] = e.levantadas[i].concat(lev, [c])
        e.ultimoQueLevanto = i
        var escoba = e.mesa.length === 0
        if (escoba) e.escobas[i]++
        e.ultimaJugada = { j: i, c: c, lev: lev, escoba: escoba }
        M.avisar(e, yo + " levanta con el " + M.nombreCarta(c) + " " + M.nombresCartas(lev) + (escoba ? " y hace ESCOBA" : ""))
    } else {
        e.mesa.push(c)
        e.ultimaJugada = { j: i, c: c, lev: [], escoba: false }
        M.avisar(e, yo + " tira el " + M.nombreCarta(c) + " a la mesa")
    }
    // ¿Se terminaron las cartas de todos?
    var vacias = e.manos.every(function (h) { return h.length === 0 })
    if (vacias) {
        if (e.mazo.length) {
            repartirTres(e)
            M.avisar(e, "Se reparten 3 cartas más. Quedan " + e.mazo.length + " en el mazo")
        } else {
            terminarMano(e)
            return ""
        }
    }
    e.turno = M.siguiente(e, i)
    M.avisar(e, "Le toca a " + M.nombre(e, e.turno))
    return ""
}

function mejorUnico(vals) {         // índice del único máximo, o -1 si hay empate
    var mx = -1, k = -1, emp = false
    for (var i = 0; i < vals.length; i++) {
        if (vals[i] > mx) { mx = vals[i]; k = i; emp = false }
        else if (vals[i] === mx) emp = true
    }
    return emp || mx <= 0 ? -1 : k
}
function terminarMano(e) {
    var n = e.jugadores.length
    if (e.mesa.length && e.ultimoQueLevanto >= 0) {
        M.avisar(e, "Lo que quedó en la mesa se lo lleva " + M.nombre(e, e.ultimoQueLevanto))
        e.levantadas[e.ultimoQueLevanto] = e.levantadas[e.ultimoQueLevanto].concat(e.mesa)
        e.mesa = []
    }
    var gan = []
    for (var i = 0; i < n; i++) gan.push(e.escobas[i])
    var detalle = []
    var cartas = e.levantadas.map(function (L) { return L.length })
    var oros = e.levantadas.map(function (L) { return L.filter(function (c) { return M.palo(c) === "o" }).length })
    var sietes = e.levantadas.map(function (L) { return L.filter(function (c) { return M.numero(c) === 7 }).length })
    var k = mejorUnico(cartas); if (k >= 0) { gan[k]++; detalle.push("más cartas: " + M.nombre(e, k)) }
    k = mejorUnico(oros); if (k >= 0) { gan[k]++; detalle.push("más oros: " + M.nombre(e, k)) }
    for (i = 0; i < n; i++) if (e.levantadas[i].indexOf("7o") >= 0) { gan[i]++; detalle.push("7 de oro: " + M.nombre(e, i)) }
    k = mejorUnico(sietes); if (k >= 0) { gan[k]++; detalle.push("más sietes: " + M.nombre(e, k)) }
    var partes = []
    for (i = 0; i < n; i++) {
        e.puntos[i] += gan[i]
        partes.push(M.nombre(e, i) + " suma " + gan[i] + (e.escobas[i] ? " (" + M.cuantas(e.escobas[i], "escoba") + ")" : ""))
    }
    e.resumen = "Terminó la mano. " + partes.join(", ") + (detalle.length ? ". " + detalle.join(", ") : "")
    M.avisar(e, e.resumen)
    // ¿Alguien llegó?
    var mx = Math.max.apply(null, e.puntos)
    var cuantosMax = e.puntos.filter(function (p) { return p === mx }).length
    if (mx >= e.limite && cuantosMax === 1) {
        e.ganador = e.puntos.indexOf(mx)
        e.fase = "finPartida"
        var fin = "Fin de la partida. Ganó " + M.nombre(e, e.ganador) + " con " + mx + " puntos"
        e.resumen += ". " + fin
        M.avisar(e, fin)
    } else {
        e.fase = "finMano"
        if (mx >= e.limite) M.avisar(e, "Hay empate arriba: se juega otra mano")
    }
}

// ---------- La compu ----------
function puntaje(e, c, lev) {
    var todas = lev.concat([c])
    var p = todas.length
    if (lev.length && lev.length === e.mesa.length) p += 20
    for (var k = 0; k < todas.length; k++) {
        if (M.palo(todas[k]) === "o") p += 1.5
        if (M.numero(todas[k]) === 7) p += 2
        if (todas[k] === "7o") p += 6
    }
    return p
}
function cpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    var mejor = null, mp = -1
    var mano = e.manos[i]
    for (var a = 0; a < mano.length; a++) {
        var C = levantadasCon(e, mano[a])
        for (var b = 0; b < C.length; b++) {
            var p = puntaje(e, mano[a], C[b])
            if (p > mp) { mp = p; mejor = { accion: "jugar", carta: mano[a], levanta: C[b] } }
        }
    }
    if (mejor) return mejor
    // No levanta: tirar la que menos le deje al siguiente (que la mesa no quede "a una carta" de 15)
    var resto = suma(e.mesa)
    var peor = null, pp = 1e9
    for (a = 0; a < mano.length; a++) {
        var c = mano[a]
        var s = resto + valor(c)
        var castigo = (s >= 5 && s <= 14) ? 10 : 0
        if (M.palo(c) === "o") castigo += 2
        if (M.numero(c) === 7) castigo += 3
        if (c === "7o") castigo += 8
        castigo += Math.random()
        if (castigo < pp) { pp = castigo; peor = c }
    }
    return { accion: "jugar", carta: peor, levanta: [] }
}

// ---------- Lo que ve cada jugador ----------
function textoJugada(e, c, lev) {
    if (!lev.length) return "Tirar el " + M.nombreCarta(c) + " a la mesa"
    return "Con el " + M.nombreCarta(c) + " levantar " + M.nombresCartas(lev) + (lev.length === e.mesa.length ? ": ¡ESCOBA!" : "")
}
function vista(e, yo) {
    var v = { titulo: "", turno: "", zonas: [], rivales: [], mano: [], marcadas: [], multiple: false,
              acciones: [], manoTexto: "", estadoVoz: "", mesaVoz: "", puntos: "" }
    var n = e.jugadores.length
    v.puntos = "Puntos: " + M.textoPuntos(e, yo) + ". Partida a " + e.limite
    if (e.fase === "esperando") return v
    var miTurno = e.fase === "jugando" && e.turno === yo
    v.turno = e.fase !== "jugando" ? e.resumen : (miTurno ? "Te toca: con tu carta y las de la mesa sumá 15" : "Le toca a " + M.nombre(e, e.turno))
    v.titulo = "Mazo: " + (e.mazo ? e.mazo.length : 0) + " · Partida a " + e.limite
    var mesa = M.ordenar(e.mesa || [])
    v.zonas.push({ nombre: "Mesa (suma " + suma(mesa) + ")", cartas: mesa, ocultas: 0 })
    v.mesaVoz = mesa.length ? "En la mesa hay " + M.cuantas(mesa.length, "carta") + ": " + M.nombresCartas(mesa) + ". Suman " + suma(mesa)
                            : "La mesa está vacía"
    if (e.ultimaJugada) {
        var u = e.ultimaJugada
        v.mesaVoz += ". Lo último: " + M.vosONombre(e, u.j, yo) + (u.lev.length ? " levantó con el " + M.nombreCarta(u.c) + (u.escoba ? ", escoba" : "")
                                                                         : " tiró el " + M.nombreCarta(u.c))
    }
    for (var i = 0; i < n; i++) {
        if (i === yo) continue
        v.rivales.push({ i: i, nombre: M.nombre(e, i), leToca: e.fase === "jugando" && e.turno === i,
                         texto: (e.manos ? e.manos[i].length : 0) + " en mano · " + (e.levantadas ? e.levantadas[i].length : 0)
                                + " levantadas · " + (e.escobas ? e.escobas[i] : 0) + " esc · " + e.puntos[i] + " pts" })
    }
    if (yo >= 0 && e.manos) {
        v.mano = M.ordenar(e.manos[yo])
        v.manoTexto = "Levantaste " + e.levantadas[yo].length + (e.escobas[yo] ? " · " + M.cuantas(e.escobas[yo], "escoba") : "")
        if (miTurno) {
            for (var a = 0; a < v.mano.length; a++) {
                var c = v.mano[a]
                var C = levantadasCon(e, c)
                if (C.length) v.marcadas.push(c)
                for (var b = 0; b < C.length; b++) {
                    var t = textoJugada(e, c, C[b])
                    v.acciones.push({ id: c + ":" + C[b].join("+"), texto: t, voz: t, carta: c, accion: { accion: "jugar", carta: c, levanta: C[b] } })
                }
                var t2 = textoJugada(e, c, [])
                v.acciones.push({ id: c + ":", texto: t2, voz: t2, carta: c, accion: { accion: "jugar", carta: c, levanta: [] } })
            }
        }
    }
    var tus = yo >= 0 && e.manos ? (v.mano.length ? "Tenés " + M.nombresCartas(v.mano) : "No tenés cartas") : ""
    v.estadoVoz = v.turno + ". " + v.mesaVoz + ". " + tus + ". " + (yo >= 0 && e.levantadas ? v.manoTexto + ". " : "")
                + v.rivales.map(function (r) { return r.nombre + ": " + r.texto.replace(" esc ", " escobas ").replace(" pts", " puntos") }).join(". ")
                + ". " + v.puntos
    return v
}

var REGLAS = "Se reparten 3 cartas a cada uno y 4 a la mesa. Del 1 al 7 valen lo que dicen; la sota, el 10, vale 8; "
    + "el caballo, el 11, vale 9; y el rey, el 12, vale 10. En tu turno tirás una carta: si con ella y una o varias de la mesa "
    + "sumás 15, te las llevás; si no, queda en la mesa. Si dejás la mesa vacía es escoba y vale 1 punto. "
    + "Cuando todos se quedan sin cartas se reparten 3 más. Al final, lo que quedó en la mesa se lo lleva el último que levantó. "
    + "Al terminar la mano se cuenta: cada escoba 1 punto, el que tiene más cartas 1, más oros 1, el 7 de oro 1 y más sietes 1. "
    + "Gana el primero que llega a los puntos de la partida."

function reglas() {
    return {
        JUEGO: "escoba", NOMBRE: "La Escoba", MIN_JUGADORES: 2, MAX_JUGADORES: 4,
        LIMITES: [15, 21, 30], textoLimite: function (n) { return "Partida a " + n + " puntos" },
        REGLAS: REGLAS, MULTIPLE: false,
        empezar: empezar, repartir: repartir, accion: accion, cpu: cpu, vista: vista
    }
}
