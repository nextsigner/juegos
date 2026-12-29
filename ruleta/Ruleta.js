.pragma library
.import "../comun/Mesa.js" as M
// Reglas de la RULETA (un solo cero). Se juega con fichas, sin dinero. La partida, los jugadores y los avisos
// son los de comun/Mesa.js, pero acá no hay turnos: apuestan todos a la vez y e.turno queda en -1.
//
// Todos empiezan con SALDO en fichas. Gana el que tiene más cuando se termina el tiempo (e.limite, en minutos).
// El que se queda sin fichas queda afuera. La rueda la hace girar el que creó la mesa (el jugador 0).
//
// Estado propio: saldos[i] (sin contar lo apostado), apuestas[i] = {id: monto}, anteriores[i], fuera[i], girando,
//   giro {id, numero}, salidos (los últimos números), netos[i] (lo que ganó o perdió cada uno en la última bola),
//   quedan (ms, lo pone antesDePublicar), finHost (reloj del celular que creó la mesa), ultima (última bola)
//
// Apuestas (id): "n17" pleno, "s17-20" caballo, "l16" calle, "q17" cuadro, "x16" línea, "d1" docena,
//   "k1" columna, "rojo", "negro", "par", "impar", "menor", "mayor". Todas pagan 36 / cuántos números cubren.

var SALDO = 1000
var VALORES = [5, 10, 25, 50, 100, 500]
var RUEDA = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
var ROJOS = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
var COLORES = ["#ffd400", "#2f7bff", "#ff7a1a", "#c04dff", "#19d3c5", "#ff5fb0", "#ffffff", "#9be22d"]    // el de cada jugador
var DURA_GIRO = 9000

function color(n) { return n === 0 ? "cero" : ROJOS.indexOf(n) >= 0 ? "rojo" : "negro" }
function nombreNumero(n) { return n === 0 ? "cero" : n + " " + color(n) }

// ---------- Apuestas ----------
function rango(a, b, paso) { var L = []; for (var n = a; n <= b; n += paso || 1) L.push(n); return L }
function vecinos(a, b) {
    if (a > b) { var t = a; a = b; b = t }
    if (a === 0) return b >= 1 && b <= 3
    return b <= 36 && (b - a === 3 || (b - a === 1 && a % 3 !== 0))
}
// Los números que cubre, o null si la apuesta no existe
function cubre(id) {
    var F = { rojo: ROJOS, negro: rango(1, 36).filter(function (n) { return ROJOS.indexOf(n) < 0 }), par: rango(2, 36, 2), impar: rango(1, 35, 2),
              menor: rango(1, 18), mayor: rango(19, 36) }
    if (F.hasOwnProperty(id)) return F[id]
    var m = /^([nslqxdk])(\d{1,2})(?:-(\d{1,2}))?$/.exec(String(id))
    if (!m || (m[1] === "s") !== (m[3] !== undefined)) return null
    var n = Number(m[2])
    if (String(n) !== m[2]) return null
    switch (m[1]) {
    case "n": return n <= 36 ? [n] : null
    case "s": var b = Number(m[3]); return String(b) === m[3] && n < b && vecinos(n, b) ? [n, b] : null
    case "l": return n >= 1 && n <= 34 && n % 3 === 1 ? rango(n, n + 2) : null
    case "x": return n >= 1 && n <= 31 && n % 3 === 1 ? rango(n, n + 5) : null
    case "q": return n >= 1 && n <= 32 && n % 3 !== 0 ? [n, n + 1, n + 3, n + 4] : null
    case "d": return n >= 1 && n <= 3 ? rango(n * 12 - 11, n * 12) : null
    case "k": return n >= 1 && n <= 3 ? rango(n, 36, 3) : null
    }
    return null
}
function paga(id) { var c = cubre(id); return c ? 36 / c.length - 1 : 0 }
function nombreApuesta(id) {
    var c = cubre(id), m = Number(String(id).slice(1))
    if (!c) return ""
    switch (id.charAt(0) + (c.length > 12 ? "!" : "")) {
    case "n": return "pleno al " + m
    case "s": return "caballo " + c.join(" y ")
    case "l": return "calle " + c[0] + " a " + c[2]
    case "q": return "cuadro " + c.join(", ")
    case "x": return "línea " + c[0] + " a " + c[5]
    case "d": return m + "ª docena"
    case "k": return "columna " + m
    }
    return { rojo: "rojo", negro: "negro", par: "par", impar: "impar", menor: "1 al 18", mayor: "19 al 36" }[id]
}
// Qué apuesta es tocar un número en cada modo. previo: el primero de un caballo. -> {id} o {error} o {falta: true}
var MODOS = [{ id: "n", nombre: "PLENO" }, { id: "s", nombre: "CABALLO" }, { id: "l", nombre: "CALLE" }, { id: "q", nombre: "CUADRO" }, { id: "x", nombre: "LÍNEA" }]
function alTocar(modo, n, previo) {
    if (modo === "n") return { id: "n" + n }
    if (modo === "s") {
        if (previo < 0) return { falta: true }
        var a = Math.min(n, previo), b = Math.max(n, previo)
        return a !== b && vecinos(a, b) ? { id: "s" + a + "-" + b } : { error: "Para el caballo, tocá dos números que estén pegados" }
    }
    if (n === 0) return { error: "Al cero se apuesta con pleno o caballo" }
    var fila = n - (n - 1) % 3
    if (modo === "l") return { id: "l" + fila }
    if (modo === "x") return { id: "x" + Math.min(fila, 31) }
    if (n % 3 === 0) n--
    if (n > 33) n -= 3
    return { id: "q" + n }
}

// ---------- El paño ----------
// Casilleros en unidades. Acostado (tele): 14 x 5. Parado (celular): 5 x 14
function medidas(acostado) { return acostado ? { w: 14, h: 5 } : { w: 5, h: 14 } }
function caja(acostado, u, v, du, dv) {     // u: a lo largo (0 = el cero), v: 0 a 2 las columnas, 3 docenas, 4 el resto
    if (!acostado) return { x: v, y: u, w: dv, h: du }
    return { x: u, y: v >= 3 ? v : 3 - v - dv, w: du, h: dv }
}
function casilleros(acostado) {
    var L = []
    function poner(id, texto, col, u, v, du, dv) { var c = caja(acostado, u, v, du, dv); c.id = id; c.texto = texto; c.color = col; L.push(c) }
    poner("n0", "0", "cero", 0, 0, 1, 3)
    for (var n = 1; n <= 36; n++) poner("n" + n, String(n), color(n), 1 + Math.floor((n - 1) / 3), (n - 1) % 3, 1, 1)
    for (var k = 0; k < 3; k++) poner("k" + (k + 1), "2 a 1", "", 13, k, 1, 1)
    for (var d = 0; d < 3; d++) poner("d" + (d + 1), (d + 1) + "ª 12", "", 1 + d * 4, 3, 4, 1)
    var R = [["menor", "1-18", ""], ["par", "PAR", ""], ["rojo", "ROJO", "rojo"], ["negro", "NEGRO", "negro"], ["impar", "IMPAR", ""], ["mayor", "19-36", ""]]
    for (var j = 0; j < 6; j++) poner(R[j][0], R[j][1], R[j][2], 1 + j * 2, 4, 2, 1)
    return L
}
// Dónde se apoya la ficha, en unidades
function centro(id, acostado) {
    var C = casilleros(acostado), t = id.charAt(0), c = cubre(id)
    for (var i = 0; i < C.length; i++) if (C[i].id === id) return { x: C[i].x + C[i].w / 2, y: C[i].y + C[i].h / 2 }
    function uv(n) { return n === 0 ? null : { u: 1.5 + Math.floor((n - 1) / 3), v: 0.5 + (n - 1) % 3 } }
    var p
    if (t === "s" && c[0] === 0) p = { u: 1, v: uv(c[1]).v }
    else {
        p = { u: 0, v: 0 }
        c.forEach(function (n) { p.u += uv(n).u / c.length; p.v += uv(n).v / c.length })
        if (t === "l" || t === "x") p.v = 0.12       // al costado de la calle
    }
    return acostado ? { x: p.u, y: 3 - p.v } : { x: p.v, y: p.u }
}

// ---------- Fichas ----------
// Un saldo repartido en fichas de todos los valores -> {5: 2, 10: 4, ...}. La banca cambia sola
function fichas(saldo) {
    var R = {}, queda = saldo, i
    VALORES.forEach(function (v) { R[v] = 0 })
    var base = { 5: 4, 10: 8, 25: 4, 50: 4, 100: 3 }     // primero, cambio chico
    for (i = 0; i < 5; i++) { var v = VALORES[i], n = Math.min(base[v], Math.floor(queda / v)); R[v] = n; queda -= n * v }
    for (i = VALORES.length - 1; i >= 0; i--) { var m = Math.floor(queda / VALORES[i]); R[VALORES[i]] += m; queda -= m * VALORES[i] }
    return R
}
function apostado(e, i) { var s = 0, A = e.apuestas[i]; for (var k in A) s += A[k]; return s }
function total(e, i) { return e.saldos[i] + apostado(e, i) }
function tabla(e) {
    return e.jugadores.map(function (j, i) { return { i: i, nombre: j.nombre, total: total(e, i), saldo: e.saldos[i], apostado: apostado(e, i), fuera: e.fuera[i] } })
        .sort(function (a, b) { return (a.fuera ? 1 : 0) - (b.fuera ? 1 : 0) || b.total - a.total || a.i - b.i })
}
function enJuego(e) { return e.jugadores.map(function (j, i) { return i }).filter(function (i) { return !e.fuera[i] }) }

// ---------- La partida ----------
function empezar(e) { e.salidos = []; e.numeroGiro = 0 }
function repartir(e) {
    e.numeroMano = 1
    e.turno = -1
    e.saldos = e.jugadores.map(function () { return SALDO })
    e.apuestas = e.jugadores.map(function () { return {} })
    e.anteriores = e.jugadores.map(function () { return {} })
    e.fuera = e.jugadores.map(function () { return false })
    e.netos = e.jugadores.map(function () { return 0 })
    e.girando = false
    e.giro = { id: 0, numero: -1 }
    e.ultima = false
    e.ganador = -1
    e.resumen = ""
    e.finHost = Date.now() + e.limite * 60000
    e.fase = "jugando"
    M.avisar(e, "Empieza la ruleta: " + e.limite + " minutos. Hagan sus apuestas")
    apostarCompus(e)
}
// Lo llama MotorMesa antes de mandar el estado: cada pantalla cuenta con su propio reloj desde ahí
function antesDePublicar(e) { if (e.finHost && e.fase === "jugando") e.quedan = Math.max(0, e.finHost - Date.now()) }

function apostar(e, i, id, monto) {
    if (!cubre(id)) return "Esa apuesta no existe"
    if (typeof monto !== "number" || monto < 5 || monto % 5 !== 0) return "Elegí una ficha"
    if (monto > e.saldos[i]) return "No te alcanzan las fichas"
    e.saldos[i] -= monto
    e.apuestas[i][id] = (e.apuestas[i][id] || 0) + monto
    return ""
}
function sacarTodo(e, i) { e.saldos[i] += apostado(e, i); e.apuestas[i] = {} }
function accion(e, i, a) {
    var err, k
    if (a.accion === "girar" || a.accion === "pagar" || a.accion === "tiempo") {
        if (i !== 0) return "La ruleta la hace girar el que creó la mesa"
        if (a.accion === "tiempo") return seAcaboElTiempo(e)
        if (a.accion === "pagar") return pagar(e)
        if (e.girando) return "La ruleta ya está girando"
        if (!enJuego(e).some(function (x) { return apostado(e, x) > 0 })) return "Todavía no apostó nadie"
        e.numeroGiro++
        e.girando = true
        e.giro = { id: e.numeroGiro, numero: Math.floor(Math.random() * 37) }
        M.avisar(e, "¡No va más!")
        return ""
    }
    if (e.fuera[i]) return "Te quedaste sin fichas: estás afuera"
    if (a.accion === "retirarse") {
        sacarTodo(e, i)
        e.fuera[i] = true
        M.avisar(e, M.nombre(e, i) + " se retiró")
        if (enJuego(e).length <= 1 && !e.girando) terminar(e)
        return ""
    }
    if (e.girando) return "No va más: la ruleta está girando"
    switch (a.accion) {
    case "apostar": return apostar(e, i, a.id, a.monto)
    case "sacar":
        if (!e.apuestas[i][a.id]) return "Ahí no tenés fichas"
        e.saldos[i] += e.apuestas[i][a.id]
        delete e.apuestas[i][a.id]
        return ""
    case "sacarTodo": sacarTodo(e, i); return ""
    case "repetir":
        var A = e.anteriores[i], s = 0
        for (k in A) s += A[k]
        if (!s) return "No hay una apuesta anterior"
        if (s > total(e, i)) return "No te alcanzan las fichas para repetir"
        sacarTodo(e, i)
        for (k in A) if ((err = apostar(e, i, k, A[k]))) return err
        return ""
    }
    return "Acción desconocida"
}
function pagar(e) {
    if (!e.girando) return "La ruleta no está girando"
    var n = e.giro.numero, ganaron = [], salieron = []
    e.jugadores.forEach(function (j, i) {
        var A = e.apuestas[i], puso = 0, cobra = 0
        for (var id in A) { puso += A[id]; if (cubre(id).indexOf(n) >= 0) cobra += A[id] * (paga(id) + 1) }
        e.netos[i] = cobra - puso
        if (puso) e.anteriores[i] = A
        e.apuestas[i] = {}
        e.saldos[i] += cobra
        if (cobra > puso) ganaron.push(M.nombre(e, i) + " gana " + (cobra - puso))
        if (!e.fuera[i] && e.saldos[i] === 0) { e.fuera[i] = true; salieron.push(M.nombre(e, i)) }
    })
    e.girando = false
    e.salidos.unshift(n)
    if (e.salidos.length > 14) e.salidos.pop()
    M.avisar(e, "Salió el " + nombreNumero(n))
    if (ganaron.length) M.avisar(e, M.lista(ganaron))
    if (salieron.length) M.avisar(e, M.lista(salieron) + (salieron.length > 1 ? " se quedaron sin fichas y quedan afuera" : " se quedó sin fichas y queda afuera"))
    if (enJuego(e).length <= 1 || e.ultima || Date.now() >= e.finHost) terminar(e)
    else apostarCompus(e)
    return ""
}
function seAcaboElTiempo(e) {
    if (Date.now() < e.finHost) return "Todavía queda tiempo"
    if (e.girando || e.ultima) return ""
    if (!enJuego(e).some(function (x) { return apostado(e, x) > 0 })) { terminar(e); return "" }
    e.ultima = true
    M.avisar(e, "Se terminó el tiempo. ¡Última bola!")
    return ""
}
function terminar(e) {
    e.jugadores.forEach(function (j, i) { sacarTodo(e, i); e.puntos[i] = e.saldos[i] })
    e.girando = false
    e.quedan = 0
    e.fase = "finPartida"
    var V = tabla(e).filter(function (x) { return !x.fuera })
    var P = V.filter(function (x) { return x.total === V[0].total })
    e.ganador = P.length === 1 ? P[0].i : -1
    e.resumen = !V.length ? "Todos se quedaron sin fichas. ¡Ganó la banca!"
              : P.length > 1 ? "¡Empate entre " + M.lista(P.map(function (x) { return x.nombre })) + " con " + P[0].total + "!"
              : "¡Ganó " + P[0].nombre + " con " + P[0].total + "!"
    M.avisar(e, e.resumen)
}

// ---------- Las compus ----------
function apostarCompus(e) {
    e.jugadores.forEach(function (j, i) {
        if (!j.cpu || e.fuera[i]) return
        var tope = Math.max(5, Math.floor(e.saldos[i] * (0.03 + Math.random() * 0.15) / 5) * 5), veces = 1 + Math.floor(Math.random() * 4)
        for (var v = 0; v < veces && tope > 0; v++) {
            var monto = v === veces - 1 ? tope : Math.min(tope, Math.max(5, Math.floor(tope * Math.random() / 5) * 5))
            var n = 1 + Math.floor(Math.random() * 36), k = Math.floor(Math.random() * 10)
            var id = k < 3 ? "n" + n : k < 6 ? ["rojo", "negro", "par", "impar", "menor", "mayor"][n % 6] : k < 8 ? (n % 2 ? "d" : "k") + (1 + n % 3) : alTocar(k === 8 ? "q" : "l", n, -1).id
            if (apostar(e, i, id, monto) === "") tope -= monto
        }
    })
}

var REGLAS = "Se juega con fichas, sin dinero. De 2 a 8 jugadores.\n\n"
    + "Todos empiezan con " + SALDO + " en fichas de 5, 10, 25, 50, 100 y 500. La banca da el cambio sola.\n\n"
    + "APOSTAR: elegí una ficha y tocá el paño, todas las veces que quieras. Cuando la ruleta gira, no va más.\n\n"
    + "GIRAR: la ruleta la hace girar el que creó la mesa.\n\n"
    + "CUÁNTO PAGA, además de devolver lo apostado:\n"
    + "Pleno (1 número): 35 a 1\nCaballo (2 números pegados): 17 a 1\nCalle (3 números de una fila): 11 a 1\nCuadro (4 números): 8 a 1\nLínea (6 números, dos filas): 5 a 1\n"
    + "Docena o columna: 2 a 1\nRojo, negro, par, impar, 1 al 18 y 19 al 36: 1 a 1\nSi sale el cero, solo cobra el que apostó al cero.\n\n"
    + "GANA el que tiene más fichas cuando se termina el tiempo. Si en ese momento hay apuestas en el paño, se juega una última bola. "
    + "El que se queda sin fichas queda afuera, y si queda uno solo, gana."

function reglas() {
    return { JUEGO: "ruleta", NOMBRE: "Ruleta", MIN_JUGADORES: 2, MAX_JUGADORES: 8, LIMITES: [10, 30, 60],
             textoLimite: function (n) { return n === 60 ? "1 hora" : n + " minutos" }, REGLAS: REGLAS, antesDePublicar: antesDePublicar,
             empezar: empezar, repartir: repartir, accion: accion, cpu: function () { return null }, vista: function () { return {} } }
}

// ---------- Para las pantallas ----------
// Las fichas del paño: [{i, id, monto, k, n}] (k de n: si hay varias en el mismo lugar). solo: un jugador, o -1 todos
function enPano(e, solo) {
    var L = [], cuenta = {}
    if (!e || !e.apuestas) return L
    e.apuestas.forEach(function (A, i) {
        if (solo >= 0 && i !== solo) return
        for (var id in A) { cuenta[id] = (cuenta[id] || 0) + 1; L.push({ i: i, id: id, monto: A[id], k: cuenta[id] - 1 }) }
    })
    L.forEach(function (x) { x.n = cuenta[x.id] })
    return L
}
function textoTiempo(ms) {
    var s = Math.ceil(Math.max(0, ms) / 1000), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, dos = function (x) { return (x < 10 ? "0" : "") + x }
    return (h ? h + ":" + dos(m) : m) + ":" + dos(s % 60)
}
