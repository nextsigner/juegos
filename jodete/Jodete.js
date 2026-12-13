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
// REGLAS (como se juega en casa)
//  - Se reparten 7 cartas (5 si son 4 jugadores) y se da vuelta una para empezar el pozo.
//    La primera carta del pozo no tiene efecto.
//  - Se tira una carta del mismo NÚMERO o del mismo PALO que la de arriba del pozo.
//  - Cartas especiales:
//      10 : COMODÍN. Va sobre cualquier carta y el que lo tira elige el palo.
//      12 : el siguiente levanta 2 (y pierde el turno), salvo que tire otro 12 (se suman: 4, 6…).
//      11 : salta al siguiente.
//      7  : cambia el sentido de la ronda.
//           Jugando de a 2: el 7 salta al rival y OBLIGA A TAPAR: el que lo tiró tiene que
//           tirar otra carta encima (si no tiene, levanta hasta poder). Por eso, de a 2,
//           no se puede cortar con un 7 (no puede ser la última carta).
//      1  : no hace nada, pero vale 21 en el conteo.
//  - Si no podés o no querés tirar, levantás una carta. Si esa se puede tirar,
//    la podés tirar; si no, pasás.
//  - Con dos cartas en la mano, antes de tirar la anteúltima hay que decir ¡ÚLTIMA!
//    Si te olvidás, levantás 2 de castigo.
//  - CORTAR: el primero que se queda sin cartas gana la mano. Los demás se anotan los
//    tantos que les quedaron en la mano (el 1 vale 21, las demás su número).
//    Si se cortó con el comodín (10), esos tantos valen DOBLE.
//  - La partida termina cuando alguien llega al límite (100 puntos por defecto).
//    Gana el que tiene MENOS puntos.

var PALOS = ["e", "b", "o", "c"]
var NOMBRE_PALO = { e: "espada", b: "basto", o: "oro", c: "copa" }
var NOMBRE_PALO_PL = { e: "espadas", b: "bastos", o: "oros", c: "copas" }
var NUMEROS = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12]
var MAX_JUGADORES = 4
var COMODIN = 10

// ---------- Cartas ----------
function numero(c) { return parseInt(c, 10) }
function palo(c) { return c.charAt(c.length - 1) }
function nombreCarta(c) { return numero(c) + " de " + NOMBRE_PALO[palo(c)] }
function valor(c) { return numero(c) === 1 ? 21 : numero(c) }
function valorMano(L) { var s = 0; for (var i = 0; i < L.length; i++) s += valor(L[i]); return s }
function efecto(c, nJugadores) {
    switch (numero(c)) {
    case 10: return "comodín"
    case 12: return "el siguiente levanta 2"
    case 11: return "salta"
    case 7: return nJugadores === 2 ? "salta y obliga a tapar" : "cambia el sentido"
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
function nuevaPartida(limite) {
    return {
        partida: Math.floor(Math.random() * 1000000000),
        version: 0,
        fase: "esperando",          // esperando | jugando | finMano | finPartida | abandonada
        limite: limite > 0 ? limite : 100,
        jugadores: [],              // [{uid, nombre, cpu}]
        manos: [],                  // cartas de cada jugador
        puntos: [],                 // tantos anotados (menos es mejor)
        ganadas: [],                // manos ganadas (cortes)
        dijoUltima: [],
        mazo: [],
        pozo: [],                   // la de arriba es la última
        tiradas: [],                // lo jugado en esta mano: [{j, c, palo}] (las últimas 12)
        palo: "",                   // palo que manda (cambia con el comodín)
        turno: 0,
        sentido: 1,                 // 1 o -1
        acumulado: 0,               // cartas a levantar por los 12
        levantada: "",              // carta que levantó el del turno (solo esa puede tirar)
        tapar: false,               // de a 2: el del turno tiene que tapar su 7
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
    e.puntos.push(0)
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
            e.puntos.splice(i, 1)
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
    e.tiradas = []
    e.palo = palo(e.pozo[0])
    e.sentido = 1
    e.acumulado = 0
    e.levantada = ""
    e.tapar = false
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
    if (e.acumulado > 0) return numero(c) === 12
    if (numero(c) === COMODIN) return true
    return palo(c) === e.palo || numero(c) === numero(t)
}
function puedeTirar(e, i, c) {
    if (e.fase !== "jugando" || e.turno !== i) return false
    if (e.manos[i].indexOf(c) < 0) return false
    if (e.levantada !== "" && !e.tapar && c !== e.levantada) return false
    // De a 2 no se corta con un 7 (hay que taparlo)
    if (e.jugadores.length === 2 && numero(c) === 7 && e.manos[i].length === 1) return false
    return sePuedeTirar(e, c)
}
function cartasTirables(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return []
    return e.manos[i].filter(function (c) { return puedeTirar(e, i, c) })
}
function puedeDecirUltima(e, i) {
    return e.fase === "jugando" && e.turno === i && e.manos[i].length === 2 && !e.dijoUltima[i]
}

// Lo que puede hacer el jugador i ahora (además de tirar cartas): [{accion, texto}]
function accionesPosibles(e, i) {
    var L = []
    if (i < 0) return L
    if (e.fase === "finMano") { L.push({ accion: "siguiente", texto: "Repartir otra mano" }); return L }
    if (e.fase !== "jugando" || e.turno !== i) return L
    if (puedeDecirUltima(e, i)) L.push({ accion: "ultima", texto: "¡Última!" })
    if (e.tapar) L.push({ accion: "levantar", texto: "Levantar una carta para tapar" })
    else if (e.levantada !== "") L.push({ accion: "pasar", texto: "Paso" })
    else if (e.acumulado > 0) L.push({ accion: "levantar", texto: "Levantar " + e.acumulado })
    else L.push({ accion: "levantar", texto: "Levantar una carta" })
    return L
}

function textoTurno(e, yo) {
    if (e.fase === "esperando") return "Esperando que empiece la partida"
    if (e.fase !== "jugando") return e.resumen
    var vos = e.turno === yo
    var quien = vos ? "Te toca" : "Le toca a " + nombre(e, e.turno)
    if (e.acumulado > 0) quien += (vos ? ": tirá un 12 o levantá " : ": tira un 12 o levanta ") + e.acumulado
    else if (e.tapar) quien += vos ? ": tenés que tapar el 7" : " tapar el 7"
    else if (e.levantada !== "" && vos) quien += ": podés tirar el " + nombreCarta(e.levantada) + " o pasar"
    return quien
}

// Texto de los puntos: "Juan 12, Ana 30. Partida a 100"
function textoPuntos(e, yo) {
    var L = []
    for (var i = 0; i < e.jugadores.length; i++)
        L.push((i === yo ? "Vos" : nombre(e, i)) + " " + (e.puntos[i] || 0))
    return "Puntos: " + L.join(", ") + ". Partida a " + e.limite + ", gana el que tiene menos"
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
    var nj = e.jugadores.length

    if (a.accion === "ultima") {
        if (!puedeDecirUltima(e, i)) return "Solo se dice ¡Última! con dos cartas en la mano"
        e.dijoUltima[i] = true
        avisar(e, yo + ": ¡Última!")
        return ""
    }
    if (a.accion === "levantar") {
        if (e.tapar) {
            var ct = sacar(e)
            if (ct === "") {          // no hay más cartas: se libera
                e.tapar = false
                e.turno = siguiente(e, i)
                avisar(e, "No quedan cartas para levantar. " + yo + " pasa")
                return ""
            }
            e.manos[i].push(ct)
            e.dijoUltima[i] = false
            avisar(e, yo + " levanta una carta para tapar")
            return ""
        }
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
            e.turno = siguiente(e, i)
            avisar(e, "No quedan cartas para levantar. " + yo + " pasa")
            return ""
        }
        e.manos[i].push(c)
        e.dijoUltima[i] = false
        if (sePuedeTirar(e, c) && puedeTirarSinCortarCon7(e, i, c)) {
            e.levantada = c
            avisar(e, yo + " levanta una carta")
        } else {
            e.turno = siguiente(e, i)
            avisar(e, yo + " levanta una carta y pasa. Le toca a " + nombre(e, e.turno))
        }
        return ""
    }
    if (a.accion === "pasar") {
        if (e.tapar) return "Tenés que tapar el 7: tirá una carta o levantá"
        if (e.levantada === "") return "Para pasar primero tenés que levantar"
        e.levantada = ""
        e.turno = siguiente(e, i)
        avisar(e, yo + " pasa. Le toca a " + nombre(e, e.turno))
        return ""
    }
    if (a.accion === "jugar") {
        var k = String(a.carta || "")
        if (e.manos[i].indexOf(k) < 0) return "No tenés esa carta"
        if (e.levantada !== "" && !e.tapar && k !== e.levantada) return "Solo podés tirar la carta que levantaste, el " + nombreCarta(e.levantada)
        if (!puedeTirarSinCortarCon7(e, i, k)) return "De a dos no se puede cortar con un 7"
        if (!sePuedeTirar(e, k)) {
            if (e.acumulado > 0) return "Te tiraron un 12: tirá otro 12 o levantá " + e.acumulado
            return "No va: tiene que ser " + NOMBRE_PALO_PL[e.palo] + ", un " + numero(arriba(e)) + " o el comodín"
        }
        var quedanAntes = e.manos[i].length
        e.manos[i].splice(e.manos[i].indexOf(k), 1)
        e.pozo.push(k)
        e.levantada = ""
        e.tapar = false
        var num = numero(k)
        e.palo = palo(k)
        var t = yo + " tira el " + nombreCarta(k)
        if (num === COMODIN) {
            var p = PALOS.indexOf(a.palo) >= 0 ? a.palo : palo(k)
            e.palo = p
            t += ", comodín, y pide " + NOMBRE_PALO_PL[p]
        }
        e.tiradas.push({ j: i, c: k, palo: e.palo })
        if (e.tiradas.length > 12) e.tiradas.splice(0, e.tiradas.length - 12)
        avisar(e, t)
        // ¿Cortó?
        if (e.manos[i].length === 0) { cortar(e, i, num === COMODIN); return "" }
        // ¡Última! olvidada
        if (quedanAntes === 2 && !e.dijoUltima[i]) {
            var n2 = levantarN(e, i, 2)
            avisar(e, yo + " no dijo ¡Última! y levanta " + n2 + " de castigo")
        }
        // Efectos
        if (num === 11) {
            var salta = siguiente(e, i)
            e.turno = siguiente(e, i, 2)
            avisar(e, "Salta a " + nombre(e, salta) + ". Le toca a " + nombre(e, e.turno))
        } else if (num === 12) {
            e.acumulado += 2
            e.turno = siguiente(e, i)
            avisar(e, nombre(e, e.turno) + " levanta " + e.acumulado + " o tira otro 12")
        } else if (num === 7) {
            if (nj === 2) {
                e.turno = i
                e.tapar = true
                avisar(e, "Salta a " + nombre(e, siguiente(e, i)) + ". " + yo + " tiene que tapar el 7")
            } else {
                e.sentido = -e.sentido
                e.turno = siguiente(e, i)
                avisar(e, "Cambia el sentido. Le toca a " + nombre(e, e.turno))
            }
        } else {
            e.turno = siguiente(e, i)
            avisar(e, "Le toca a " + nombre(e, e.turno))
        }
        return ""
    }
    return "Acción desconocida"
}
function puedeTirarSinCortarCon7(e, i, c) {
    return !(e.jugadores.length === 2 && numero(c) === 7 && e.manos[i].length === 1)
}

// El jugador i se quedó sin cartas: los demás se anotan lo que les quedó (doble con comodín)
function cortar(e, i, conComodin) {
    var mult = conComodin ? 2 : 1
    e.ganadas[i]++
    e.ganador = i
    var partes = []
    for (var j = 0; j < e.jugadores.length; j++) {
        if (j === i) continue
        var v = valorMano(e.manos[j]) * mult
        e.puntos[j] = (e.puntos[j] || 0) + v
        partes.push(nombre(e, j) + " suma " + v)
    }
    e.resumen = nombre(e, i) + " cortó" + (conComodin ? " con el comodín: los tantos valen doble" : "")
              + ". " + partes.join(", ")
    avisar(e, e.resumen)
    // ¿Alguien llegó al límite?
    var llego = e.puntos.some(function (p) { return p >= e.limite })
    if (llego) {
        var mejor = 0
        for (var k = 1; k < e.puntos.length; k++) if (e.puntos[k] < e.puntos[mejor]) mejor = k
        e.fase = "finPartida"
        e.ganador = mejor
        var fin = "Fin de la partida. Ganó " + nombre(e, mejor) + " con " + e.puntos[mejor] + " puntos"
        e.resumen += ". " + fin
        avisar(e, fin)
    } else {
        e.fase = "finMano"
    }
}

// ---------- La compu ----------
function jugadaCpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    if (puedeDecirUltima(e, i) && cartasTirables(e, i).length) return { accion: "ultima" }
    var T = cartasTirables(e, i)
    if (e.levantada !== "" && !e.tapar) {
        if (T.length) return conPalo(e, i, { accion: "jugar", carta: e.levantada })
        return { accion: "pasar" }
    }
    if (!T.length) return { accion: "levantar" }
    var sig = siguiente(e, i)
    var apurado = e.manos[sig].length <= 2
    var nj = e.jugadores.length
    var peso = function (c) {
        var n = numero(c)
        if (n === COMODIN) return T.length === 1 ? 10 : 0     // el comodín se guarda para cortar (vale doble)
        if (n === 1) return 8                                 // sacarse el 1 de encima (vale 21)
        if (apurado && (n === 12 || n === 11)) return 9
        if (n === 7 && nj === 2) return T.length > 1 ? 6 : 1  // tiene con qué tapar
        if (n === 12 || n === 11 || n === 7) return 5
        return 3 + n / 20
    }
    T.sort(function (a, b) { return peso(b) - peso(a) })
    return conPalo(e, i, { accion: "jugar", carta: T[0] })
}
function conPalo(e, i, a) {
    if (numero(a.carta) !== COMODIN) return a
    var cuenta = { e: 0, b: 0, o: 0, c: 0 }
    for (var k = 0; k < e.manos[i].length; k++)
        if (e.manos[i][k] !== a.carta) cuenta[palo(e.manos[i][k])]++
    var mejor = palo(a.carta)
    for (var p in cuenta) if (cuenta[p] > cuenta[mejor]) mejor = p
    a.palo = mejor
    return a
}
