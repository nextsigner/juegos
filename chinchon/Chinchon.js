.pragma library
.import "../comun/Mesa.js" as M
// CHINCHÓN, mazo español de 40 cartas (sin comodines), de 2 a 4 jugadores.
//
//  - Se reparten 7 cartas a cada uno y se da vuelta una para empezar el pozo.
//  - En tu turno: levantás una carta (del mazo o la de arriba del pozo) y tirás una al pozo.
//  - Se arman JUEGOS: 3 o 4 cartas del mismo número, o ESCALERAS de 3 o más del mismo palo
//    seguidas (…6, 7, 10, 11, 12: después del 7 sigue el 10). La app los arma sola de la mejor manera.
//  - CORTAR: al tirar, si las cartas que te quedan sueltas suman 5 o menos, podés cortar.
//    Ahí se termina la mano y cada uno se anota lo que suman sus cartas sueltas
//    (cada carta vale su número). El que corta sin ninguna suelta se resta 10.
//  - CHINCHÓN: escalera de las 7 cartas del mismo palo. Gana la partida en el acto.
//  - El que pasa los puntos de la partida (100 por defecto) queda afuera.
//    Gana el último que queda.
//  - Si el mazo se acaba tres veces en la misma mano sin que nadie corte, la mano se anula.

var ORDEN = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12]
function rango(c) { return ORDEN.indexOf(M.numero(c)) }
function puntosCarta(c) { return M.numero(c) }

// Todos los juegos posibles de la mano H (índices)
function juegosPosibles(H) {
    var R = []
    var porNumero = {}
    for (var i = 0; i < H.length; i++) {
        var n = M.numero(H[i])
        if (!porNumero[n]) porNumero[n] = []
        porNumero[n].push(i)
    }
    for (var k in porNumero) {
        var L = porNumero[k]
        if (L.length < 3) continue
        if (L.length === 3) R.push(L.slice())
        else {                                   // 4 iguales: el de 4 y los cuatro de 3
            R.push(L.slice())
            for (var s = 0; s < 4; s++) R.push(L.filter(function (x, j) { return j !== s }))
        }
    }
    for (var p = 0; p < M.PALOS.length; p++) {
        var idx = []
        for (i = 0; i < H.length; i++) if (M.palo(H[i]) === M.PALOS[p]) idx.push(i)
        idx.sort(function (a, b) { return rango(H[a]) - rango(H[b]) })
        for (var a = 0; a < idx.length; a++) {
            var run = [idx[a]]
            for (var b = a + 1; b < idx.length; b++) {
                if (rango(H[idx[b]]) !== rango(H[run[run.length - 1]]) + 1) break
                run.push(idx[b])
                if (run.length >= 3) R.push(run.slice())
            }
        }
    }
    return R
}
// La mejor forma de armar la mano: { juegos: [[cartas]], sueltas: [cartas], suma }
function mejor(H) {
    var J = juegosPosibles(H)
    var memo = {}
    function buscar(usadas) {
        if (memo[usadas] !== undefined) return memo[usadas]
        var i = 0
        while (i < H.length && (usadas & (1 << i))) i++
        if (i >= H.length) { memo[usadas] = { suma: 0, juegos: [] }; return memo[usadas] }
        // i suelta
        var r0 = buscar(usadas | (1 << i))
        var res = { suma: r0.suma + puntosCarta(H[i]), juegos: r0.juegos }
        for (var k = 0; k < J.length; k++) {
            var g = J[k]
            if (g.indexOf(i) < 0) continue
            var m = 0, ok = true
            for (var t = 0; t < g.length; t++) { if (usadas & (1 << g[t])) { ok = false; break } m |= (1 << g[t]) }
            if (!ok) continue
            var r = buscar(usadas | m)
            if (r.suma < res.suma) res = { suma: r.suma, juegos: [g].concat(r.juegos) }
        }
        memo[usadas] = res
        return res
    }
    var b = buscar(0)
    var enJuego = {}
    var juegos = b.juegos.map(function (g) {
        g.forEach(function (x) { enJuego[x] = true })
        return g.map(function (x) { return H[x] }).sort(function (a, c) { return rango(a) - rango(c) || M.palo(a).localeCompare(M.palo(c)) })
    })
    var sueltas = []
    for (var i = 0; i < H.length; i++) if (!enJuego[i]) sueltas.push(H[i])
    return { juegos: juegos, sueltas: M.ordenar(sueltas), suma: b.suma }
}
function esChinchon(H) {
    if (H.length !== 7) return false
    var p = M.palo(H[0])
    if (!H.every(function (c) { return M.palo(c) === p })) return false
    var r = H.map(rango).sort(function (a, b) { return a - b })
    for (var i = 1; i < r.length; i++) if (r[i] !== r[i - 1] + 1) return false
    return true
}
function sinCarta(H, c) { var L = H.slice(); M.quitar(L, c); return L }

function activos(e) { var L = []; for (var i = 0; i < e.jugadores.length; i++) if (!e.fuera[i]) L.push(i); return L }
function siguienteActivo(e, i) {
    var n = e.jugadores.length
    for (var s = 1; s <= n; s++) { var k = (i + s) % n; if (!e.fuera[k]) return k }
    return i
}

function empezar(e) {
    e.limite = e.limite > 0 ? e.limite : 100
    e.fuera = e.jugadores.map(function () { return false })
    e.repartidor = Math.floor(Math.random() * e.jugadores.length)
}
function repartir(e) {
    var n = e.jugadores.length
    e.numeroMano++
    e.repartidor = siguienteActivo(e, e.repartidor)
    var m = M.mezclar(M.mazo())
    e.manos = []
    for (var i = 0; i < n; i++) e.manos.push([])
    for (var k = 0; k < 7; k++)
        for (var j = 0; j < n; j++) if (!e.fuera[j]) e.manos[j].push(m.pop())
    e.pozo = [m.pop()]
    e.mazo = m
    e.etapa = "robar"
    e.mezclas = 0
    e.levantoDelPozo = ""
    e.ultimaJugada = null
    e.cierre = null
    e.resumen = ""
    e.ganador = -1
    e.fase = "jugando"
    e.turno = siguienteActivo(e, e.repartidor)
    M.avisar(e, "Mano " + e.numeroMano + ". Reparte " + M.nombre(e, e.repartidor) + ". En el pozo está el "
             + M.nombreCarta(e.pozo[0]) + ". Empieza " + M.nombre(e, e.turno))
}
function sacar(e) {
    if (!e.mazo.length && (e.mezclas || 0) >= 2) {
        e.fase = "finMano"
        e.resumen = "Se acabó el mazo por tercera vez y nadie cortó: la mano se anula y nadie suma"
        M.avisar(e, e.resumen)
        return ""
    }
    if (!e.mazo.length && e.pozo.length > 1) {
        e.mezclas = (e.mezclas || 0) + 1
        var top = e.pozo.pop()
        e.mazo = M.mezclar(e.pozo)
        e.pozo = [top]
        M.avisar(e, "Se acabó el mazo: se mezcla el pozo")
    }
    return e.mazo.length ? e.mazo.pop() : ""
}

function accion(e, i, a) {
    if (e.turno !== i) return "No es tu turno, le toca a " + M.nombre(e, e.turno)
    var yo = M.nombre(e, i)
    if (e.etapa === "robar") {
        if (a.accion === "mazo") {
            var c = sacar(e)
            if (c === "" && e.fase === "finMano") return ""
            if (c === "") return "No quedan cartas en el mazo"
            e.manos[i].push(c)
            e.etapa = "tirar"
            e.levantoDelPozo = ""
            M.avisar(e, yo + " levanta del mazo")
            return ""
        }
        if (a.accion === "pozo") {
            if (!e.pozo.length) return "El pozo está vacío"
            var p = e.pozo.pop()
            e.manos[i].push(p)
            e.etapa = "tirar"
            e.levantoDelPozo = p
            M.avisar(e, yo + " levanta del pozo el " + M.nombreCarta(p))
            return ""
        }
        return "Primero levantá una carta, del mazo o del pozo"
    }
    if (a.accion !== "tirar") return "Ahora tirá una carta al pozo"
    var k = String(a.carta || "")
    if (e.manos[i].indexOf(k) < 0) return "No tenés esa carta"
    var queda = sinCarta(e.manos[i], k)
    var b = mejor(queda)
    var chin = esChinchon(queda)
    if (a.cortar && !chin && b.suma > 5) return "Para cortar, las sueltas tienen que sumar 5 o menos (te quedarían " + b.suma + ")"
    e.manos[i] = queda
    e.pozo.push(k)
    e.ultimaJugada = { j: i, c: k }
    M.avisar(e, yo + " tira el " + M.nombreCarta(k))
    if (chin) { cerrar(e, i, true); return "" }
    if (a.cortar) { cerrar(e, i, false); return "" }
    e.etapa = "robar"
    e.turno = siguienteActivo(e, i)
    M.avisar(e, "Le toca a " + M.nombre(e, e.turno))
    return ""
}

function cerrar(e, i, chinchon) {
    var partes = []
    e.cierre = { j: i, juegos: [] }
    for (var j = 0; j < e.jugadores.length; j++) {
        if (e.fuera[j]) { e.cierre.juegos.push(null); continue }
        var b = mejor(e.manos[j])
        e.cierre.juegos.push({ juegos: b.juegos, sueltas: b.sueltas })
        var p = b.suma
        if (j === i && p === 0) p = -10
        if (chinchon) p = j === i ? 0 : p
        e.puntos[j] += p
        partes.push(M.nombre(e, j) + (p < 0 ? " se resta " + (-p) : " suma " + p))
    }
    if (chinchon) {
        e.ganador = i
        e.fase = "finPartida"
        e.resumen = "¡CHINCHÓN de " + M.nombre(e, i) + "! Gana la partida"
        M.avisar(e, e.resumen)
        return
    }
    e.resumen = M.nombre(e, i) + " cortó. " + partes.join(", ")
    var afuera = []
    for (j = 0; j < e.jugadores.length; j++)
        if (!e.fuera[j] && e.puntos[j] > e.limite) { e.fuera[j] = true; afuera.push(M.nombre(e, j)) }
    if (afuera.length) e.resumen += ". Pasaron los " + e.limite + " y quedan afuera: " + M.lista(afuera)
    M.avisar(e, e.resumen)
    var A = activos(e)
    if (A.length <= 1) {
        if (A.length === 1) e.ganador = A[0]
        else {          // todos afuera a la vez: gana el que tiene menos
            e.ganador = 0
            for (j = 1; j < e.puntos.length; j++) if (e.puntos[j] < e.puntos[e.ganador]) e.ganador = j
        }
        e.fase = "finPartida"
        var fin = "Fin de la partida. Ganó " + M.nombre(e, e.ganador)
        e.resumen += ". " + fin
        M.avisar(e, fin)
    } else {
        e.fase = "finMano"
    }
}

// ---------- La compu ----------
function mejorDescarte(H) {   // { carta, suma } tirando la que más baja la suma de sueltas
    var best = null
    for (var k = 0; k < H.length; k++) {
        var q = sinCarta(H, H[k])
        var s = esChinchon(q) ? -100 : mejor(q).suma
        if (!best || s < best.suma || (s === best.suma && puntosCarta(H[k]) > puntosCarta(best.carta))) best = { carta: H[k], suma: s }
    }
    return best
}
function cpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    var H = e.manos[i]
    if (e.etapa === "robar") {
        if (e.pozo.length) {
            var top = e.pozo[e.pozo.length - 1]
            var conPozo = mejorDescarte(H.concat([top]))
            var ahora = mejor(H).suma
            if (conPozo.carta !== top && conPozo.suma < ahora - 1) return { accion: "pozo" }
        }
        return { accion: "mazo" }
    }
    var d = mejorDescarte(H)
    var corta = d.suma <= 5 && (d.suma <= 2 || e.mazo.length < 8 || Math.random() < 0.7)
    return { accion: "tirar", carta: d.carta, cortar: corta }
}

// ---------- Lo que ve cada jugador ----------
function textoJuego(g) {
    var p = M.palo(g[0])
    if (g.every(function (c) { return M.palo(c) === p }) && M.numero(g[0]) !== M.numero(g[1]))
        return "escalera de " + M.NOMBRE_PALO_PL[p] + " " + g.map(M.numero).join(", ")
    return g.length + " " + M.NOMBRE_NUMERO_PL[M.numero(g[0])]
}
function vista(e, yo) {
    var v = { titulo: "", turno: "", zonas: [], rivales: [], mano: [], marcadas: [], multiple: false,
              acciones: [], manoTexto: "", estadoVoz: "", mesaVoz: "", puntos: "" }
    var n = e.jugadores.length
    v.puntos = "Puntos: " + M.textoPuntos(e, yo) + ". Queda afuera el que pasa " + e.limite
    if (e.fase === "esperando") return v
    var miTurno = e.fase === "jugando" && e.turno === yo
    var top = e.pozo && e.pozo.length ? e.pozo[e.pozo.length - 1] : ""
    if (e.fase === "jugando")
        v.turno = miTurno ? (e.etapa === "robar" ? "Te toca: levantá del mazo o del pozo" : "Tirá una carta al pozo (o cortá)")
                          : "Le toca a " + M.nombre(e, e.turno) + (e.etapa === "tirar" ? ", que ya levantó" : "")
    else v.turno = e.resumen
    v.titulo = "Mazo: " + (e.mazo ? e.mazo.length : 0) + " · Afuera al pasar " + e.limite
    v.zonas.push({ nombre: "Pozo", cartas: top ? [top] : [], ocultas: 0 })
    v.mesaVoz = top ? "Arriba del pozo está el " + M.nombreCarta(top) : "El pozo está vacío"
    if (e.ultimaJugada) v.mesaVoz += ". Lo tiró " + M.vosONombre(e, e.ultimaJugada.j, yo)
    v.mesaVoz += ". En el mazo quedan " + (e.mazo ? e.mazo.length : 0)
    for (var i = 0; i < n; i++) {
        if (i === yo) continue
        var t = e.fuera && e.fuera[i] ? "afuera · " + e.puntos[i] + " pts"
                : (e.manos ? e.manos[i].length : 0) + " cartas · " + e.puntos[i] + " pts"
        if (e.cierre && e.cierre.juegos[i] && e.fase !== "jugando") {
            var cj = e.cierre.juegos[i]
            t += " · sueltas: " + (cj.sueltas.length ? cj.sueltas.map(M.nombreCarta).join(", ") : "ninguna")
        }
        v.rivales.push({ i: i, nombre: M.nombre(e, i), leToca: e.fase === "jugando" && e.turno === i, texto: t })
    }
    if (yo >= 0 && e.manos && !(e.fuera && e.fuera[yo])) {
        var H = e.manos[yo]
        var b = mejor(H)
        var orden = []
        b.juegos.forEach(function (g) { orden = orden.concat(g) })
        v.mano = orden.concat(b.sueltas)
        v.manoTexto = (b.juegos.length ? "Juegos: " + b.juegos.map(textoJuego).join(" · ") + ". " : "Sin juegos. ")
                    + "Sueltas: " + (b.sueltas.length ? b.suma + " puntos" : "ninguna")
        if (miTurno && e.etapa === "robar") {
            v.acciones.push({ id: "mazo", texto: "Levantar del mazo", voz: "Levantar una carta del mazo", carta: "", accion: { accion: "mazo" } })
            if (top) v.acciones.push({ id: "pozo", texto: "Levantar del pozo: " + M.nombreCarta(top),
                                       voz: "Levantar del pozo el " + M.nombreCarta(top), carta: "", accion: { accion: "pozo" } })
        } else if (miTurno && e.etapa === "tirar") {
            for (var k = 0; k < v.mano.length; k++) {
                var c = v.mano[k]
                var q = sinCarta(H, c)
                var bq = mejor(q)
                var chin = esChinchon(q)
                var tt = "Tirar el " + M.nombreCarta(c) + (bq.suma ? " (quedan " + bq.suma + " sueltos)" : " (no queda nada suelto)")
                if (chin) {
                    v.marcadas.push(c)
                    v.acciones.push({ id: "ch" + c, texto: "¡CHINCHÓN! tirando el " + M.nombreCarta(c), voz: "Chinchón tirando el " + M.nombreCarta(c) + ". Ganás la partida",
                                      carta: c, accion: { accion: "tirar", carta: c, cortar: true } })
                } else if (bq.suma <= 5) {
                    v.marcadas.push(c)
                    var tc = "Cortar tirando el " + M.nombreCarta(c) + (bq.suma ? " (te anotás " + bq.suma + ")" : " (te restás 10)")
                    v.acciones.push({ id: "co" + c, texto: tc, voz: tc, carta: c, accion: { accion: "tirar", carta: c, cortar: true } })
                }
                v.acciones.push({ id: "ti" + c, texto: tt, voz: tt, carta: c, accion: { accion: "tirar", carta: c, cortar: false } })
            }
        }
    }
    var tus = yo >= 0 && v.mano.length ? "Tenés " + M.nombresCartas(v.mano) + ". " + v.manoTexto : ""
    v.estadoVoz = v.turno + ". " + v.mesaVoz + ". " + tus + ". "
                + v.rivales.map(function (r) { return r.nombre + ": " + r.texto.replace(" pts", " puntos") }).join(". ") + ". " + v.puntos
    return v
}

var REGLAS = "Se reparten 7 cartas a cada uno y se da vuelta una para el pozo. En tu turno levantás una carta, del mazo "
    + "o la de arriba del pozo, y tirás una al pozo. Se arman juegos: 3 o 4 cartas del mismo número, o escaleras de 3 o más "
    + "del mismo palo seguidas; después del 7 sigue el 10. La app arma tus juegos sola de la mejor manera. "
    + "Al tirar, si tus cartas sueltas suman 5 o menos, podés cortar: cada uno se anota lo que suman sus sueltas, "
    + "y el que corta sin ninguna suelta se resta 10. Chinchón es la escalera de las 7 cartas del mismo palo: gana la partida. "
    + "El que pasa los puntos de la partida queda afuera, y gana el último que queda. Si el mazo se acaba tres veces sin que nadie corte, la mano se anula."

function reglas() {
    return {
        JUEGO: "chinchon", NOMBRE: "Chinchón", MIN_JUGADORES: 2, MAX_JUGADORES: 4,
        LIMITES: [50, 100], textoLimite: function (n) { return "Afuera al pasar " + n },
        REGLAS: REGLAS, MULTIPLE: false,
        empezar: empezar, repartir: repartir, accion: accion, cpu: cpu, vista: vista
    }
}
