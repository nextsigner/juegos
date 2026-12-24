.pragma library
.import "Truco.js" as T
// La computadora del truco. Está aparte de Truco.js, que es igual en los repos truco y truco-vision.
//
// Juega limpio: solo mira sus cartas y lo que ya se vio en la mesa. Las cartas del rival las
// imagina: reparte muchas veces las que no vio y se fija cuántas manos ganaría.

var UID = "cpu"
var NOMBRE = "Compu Pepe"
var REPARTOS = 60

function esCpu(e) { return T.indiceDe(e, UID) >= 0 }

// Le toca hacer algo a la computadora (repartir otra mano lo decide la persona)
function leToca(e) {
    var i = T.indiceDe(e, UID)
    if (i < 0) return false
    if (e.fase === "finMano") return T.debeMostrar(e, i)
    if (e.fase !== "jugando") return false
    return e.pendiente ? e.pendiente.a === i : e.turno === i
}

// Recién se repartió y empieza la computadora: conviene esperar a que se escuchen las cartas
function abreLaMano(e) {
    return e.fase === "jugando" && !e.pendiente && e.envido.estado === "libre"
           && e.jugadas[0].length === 0 && e.jugadas[1].length === 0
}

function azar(p) { return Math.random() < p }

// ---------- Lo que puede tener el rival ----------
function repartos(e, i) {
    var riv = 1 - i, vistas = e.iniciales[i].concat(e.jugadas[riv])
    var resto = T.mazo().filter(function (c) { return vistas.indexOf(c) < 0 })
    var n = 3 - e.jugadas[riv].length, dicho = e.envido.dicho[riv], L = []
    for (var k = 0; k < REPARTOS; k++) {
        var mano = []
        for (var v = 0; v < 12; v++) {      // si cantó sus tantos, se buscan manos que los tengan
            for (var j = 0; j < n; j++) {
                var x = j + Math.floor(Math.random() * (resto.length - j))
                var t = resto[j]; resto[j] = resto[x]; resto[x] = t
            }
            mano = resto.slice(0, n)
            if (dicho < 0 || T.envidoDe(e.jugadas[riv].concat(mano)) === dicho) break
        }
        L.push(mano)
    }
    return L
}

// ¿Gana la mano, viendo las cartas de los dos y jugando bien los dos? mias/suyas: valor de cada carta.
// mesa: la carta que ya está tirada en esta baza (0 = ninguna), del que no tiene el turno.
function gana(mias, suyas, miTurno, mesa, bazas, soyMano, lidero) {
    var L = miTurno ? mias : suyas
    for (var k = 0; k < L.length; k++) {
        var r = tirar(mias, suyas, miTurno, mesa, bazas, soyMano, lidero, k)
        if (r === miTurno) return r         // al que le toca le alcanza con una que le sirva
    }
    return !miTurno
}
function tirar(mias, suyas, miTurno, mesa, bazas, soyMano, lidero, k) {
    var L = (miTurno ? mias : suyas).slice(), c = L.splice(k, 1)[0]
    var m = miTurno ? L : mias, s = miTurno ? suyas : L
    if (!mesa) return gana(m, s, !miTurno, c, bazas, soyMano, miTurno)
    var a = miTurno ? c : mesa, b = miTurno ? mesa : c
    var g = a > b ? 1 : (b > a ? 0 : -1)                    // 1 = yo, 0 = el rival, -1 = parda
    var B = bazas.concat([g]), fin = T.ganadorMano(B, soyMano ? 1 : 0)
    if (fin !== null) return fin === 1
    var sigo = g === -1 ? lidero : g === 1
    return gana(m, s, sigo, 0, B, soyMano, sigo)
}

// Probabilidad de ganar la mano (de 0 a 1) y la mejor carta para tirar
function evaluar(e, i) {
    var riv = 1 - i, n = e.bazas.length
    var bazas = e.bazas.map(function (g) { return g === -1 ? -1 : (g === i ? 1 : 0) })
    var mias = e.cartas[i].map(T.jerarquia), miTurno = e.turno === i
    var mesa = miTurno ? (e.jugadas[riv].length > n ? T.jerarquia(e.jugadas[riv][n]) : 0)
                       : (e.jugadas[i].length > n ? T.jerarquia(e.jugadas[i][n]) : 0)
    var lidero = e.lideres[n] === i, soyMano = e.manoDe === i
    var R = repartos(e, i), bien = 0, votos = mias.map(function () { return 0 })
    for (var k = 0; k < R.length; k++) {
        var suyas = R[k].map(T.jerarquia), alguna = false
        if (miTurno) {
            for (var c = 0; c < mias.length; c++)
                if (tirar(mias, suyas, true, mesa, bazas, soyMano, lidero, c)) { votos[c]++; alguna = true }
        } else alguna = gana(mias, suyas, false, mesa, bazas, soyMano, lidero)
        if (alguna) bien++
    }
    var mejor = 0
    for (var j = 1; j < mias.length; j++)       // a igualdad, la más baja: se guarda la buena
        if (votos[j] > votos[mejor] || (votos[j] === votos[mejor] && mias[j] < mias[mejor])) mejor = j
    // Con "bien" solo se sería optimista: supone que después acierta siempre
    var p = miTurno && mias.length ? (bien + votos[mejor]) / 2 / R.length : bien / R.length
    return { p: p, carta: e.cartas[i][mejor] }
}

// Probabilidad de ganar el envido. canto: el rival lo cantó, así que algo tiene
function ganaEnvido(e, i, canto) {
    var mio = T.envidoDe(e.iniciales[i]), riv = 1 - i, si = 0, n = 0
    var R = repartos(e, i)
    for (var k = 0; k < R.length; k++) {
        var suyo = T.envidoDe(e.jugadas[riv].concat(R[k]))
        var peso = canto && suyo < 24 ? 0.25 : 1
        n += peso
        if (mio > suyo || (mio === suyo && e.manoDe === i)) si += peso
    }
    return si / n
}

// ---------- Qué hace ----------
function jugada(e) {
    var i = T.indiceDe(e, UID)
    if (!leToca(e)) return null
    if (e.fase === "finMano") return { accion: T.mintio(e, i) ? "nomostrar" : "mostrar" }
    var p = e.pendiente
    if (T.puedeCantarFlor(e, i)) return { accion: "flor" }
    if (p && p.tipo === "tantos") {
        if (i === e.manoDe || T.envidoDe(e.iniciales[i]) > e.envido.dicho[e.manoDe]) return { accion: "tantos" }
        return { accion: "sonbuenas" }
    }
    if (p && p.tipo === "flor") return responderFlor(e, i)
    if (p && p.tipo === "envido") return responderEnvido(e, i)
    var canto = cantarEnvido(e, i)              // también contra el truco: el envido está primero
    if (canto) return { accion: "envido", canto: canto }
    var ev = evaluar(e, i)
    if (p) return responderTruco(e, i, ev.p)
    var t = T.proximoTruco(e, i)
    if (t && e.puntos[i] + e.truco.valor < e.meta) {     // si ya le alcanza, no arriesga
        var fuerte = t === 2 ? 0.68 : (t === 3 ? 0.8 : 0.9)
        if (ev.p >= fuerte && azar(ev.p > 0.92 ? 0.85 : 0.55)) return { accion: "truco" }
        if (t === 2 && ev.p < 0.35 && azar(0.07)) return { accion: "truco" }      // de mentiroso
    }
    return { accion: "jugar", carta: ev.carta }
}

function responderFlor(e, i) {
    var v = T.valorFlor(e.iniciales[i]), n = e.pendiente.nivel
    if (n === "flor") {
        if (v >= 36) return { accion: "contraflor", canto: "resto" }
        return v >= 32 ? { accion: "contraflor", canto: "contraflor" } : { accion: "achico" }
    }
    return { accion: v >= (n === "resto" ? 34 : 31) ? "quiero" : "noquiero" }
}

function cantarEnvido(e, i) {
    var C = T.cantosEnvido(e, i)
    if (!C.length) return ""
    var g = ganaEnvido(e, i, false)
    if (g > 0.93 && azar(0.15)) return "falta"
    if (g > 0.88 && azar(0.4)) return "real"
    if (g > 0.72 ? azar(0.85) : (g > 0.55 ? azar(0.3) : azar(0.06))) return "envido"
    return ""
}

function responderEnvido(e, i) {
    var c = e.envido.cantos, riv = 1 - i
    var deja = c.length > 1 ? c.slice(0, -1).reduce(function (s, x) { return s + T.PUNTOS_CANTO[x] }, 0) : 1
    var vale = Math.max(1, T.puntosEnvido(e, riv)), g = ganaEnvido(e, i, true)
    var C = T.cantosEnvido(e, i)
    if (g > 0.85 && C.length && azar(0.5)) return { accion: "envido", canto: C.indexOf("real") >= 0 ? "real" : "falta" }
    if (e.puntos[riv] + deja >= e.meta) return { accion: "quiero" }        // si no quiere, pierde igual
    return { accion: g > Math.max(0.2, 0.5 * (1 - deja / vale)) + 0.08 ? "quiero" : "noquiero" }
}

function responderTruco(e, i, prob) {
    var v = e.pendiente.valor, riv = 1 - i
    if (v < 4 && prob > (v === 2 ? 0.8 : 0.9) && azar(0.6)) return { accion: "truco" }
    if (e.puntos[riv] + e.truco.valor >= e.meta) return { accion: "quiero" }
    // Si cantó, algo tiene: se pide más de lo que haría falta. A veces quiere igual, para que no le mientan siempre
    var pide = v === 2 ? 0.4 : (v === 3 ? 0.48 : 0.55)
    return { accion: prob > pide || (v === 2 && azar(0.1)) ? "quiero" : "noquiero" }
}
