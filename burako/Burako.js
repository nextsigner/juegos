.pragma library
.import "../comun/Mesa.js" as M
// Reglas del BURAKO. La partida, los jugadores y los avisos son los de comun/Mesa.js.
//
// Fichas: color + número + copia -> "r5a" (5 rojo), "n13b" (13 negro). Comodines: "ja" y "jb".
// Colores: r = rojo, a = azul, m = amarillo, n = negro. El 2 es ficha y también comodín.
// De a 2 o de a 3 juega cada uno por su lado; de a 4, en parejas: 1 y 3 contra 2 y 4.
//
// Estado propio del juego (además del de Mesa.js):
//   manos[i], mazo, pozo (la última es la de arriba), robo (el que juega ya tomó ficha),
//   primera (primer turno de la mano: puede cambiar la ficha), juegos[equipo] = [{id, fichas, ...acomodar()}],
//   muertos[equipo] (vacío si se tomó), muertoTomado[equipo], detalle (cuentas de la última mano)

var COLORES = ["r", "a", "m", "n"]
var NOMBRE_COLOR = { r: "rojo", a: "azul", m: "amarillo", n: "negro", j: "comodín" }

// ---------- Fichas ----------
function esComodin(f) { return f.charAt(0) === "j" }
function color(f) { return f.charAt(0) }
function numero(f) { return esComodin(f) ? 0 : parseInt(f.slice(1), 10) }
function nombreFicha(f) { return esComodin(f) ? "comodín" : numero(f) + " " + NOMBRE_COLOR[color(f)] }
function valor(f) {
    if (esComodin(f)) return 50
    var n = numero(f)
    return n === 1 ? 15 : n === 2 ? 20 : n <= 7 ? 5 : 10
}
function suma(L) { return L.reduce(function (s, f) { return s + valor(f) }, 0) }
function todas() {
    var L = ["ja", "jb"]
    COLORES.forEach(function (c) { for (var n = 1; n <= 13; n++) L.push(c + n + "a", c + n + "b") })
    return L
}
// Para el atril. por: "color" o "numero"
function ordenar(L, por) {
    function k(f) {
        if (esComodin(f)) return 9999
        var c = COLORES.indexOf(color(f)), n = numero(f)
        return por === "numero" ? n * 10 + c : c * 100 + n
    }
    return L.slice().sort(function (x, y) { return k(x) - k(y) || (x < y ? -1 : 1) })
}

// ---------- Juegos ----------
// Acomoda las fichas como escalera o pierna. null si no forman un juego.
// -> {fichas: en orden, tipo: "escalera" | "pierna", com: posición del comodín o -1, vale: a qué ficha reemplaza, pura}
// Como mucho un comodín (un comodín, o un 2 fuera de su lugar). El 1 va antes del 2 o después del 13.
function acomodar(L) {
    if (!L || L.length < 3) return null
    var r = probarSin(L, null)
    if (r) return r
    for (var pasada = 0; pasada < 2; pasada++)
        for (var i = 0; i < L.length; i++)
            if (pasada === 0 ? esComodin(L[i]) : numero(L[i]) === 2) {
                r = probarSin(L.slice(0, i).concat(L.slice(i + 1)), L[i])
                if (r) return r
            }
    return null
}
function probarSin(N, com) {
    if (N.length < 2 || N.some(esComodin)) return null
    var n0 = numero(N[0]), c0 = color(N[0])
    if (N.every(function (f) { return numero(f) === n0 })) {
        var P = ordenar(N, "color")
        if (com) P.push(com)
        return { fichas: P, tipo: "pierna", com: com ? P.length - 1 : -1, vale: com ? String(n0) : "", pura: !com }
    }
    if (!N.every(function (f) { return color(f) === c0 })) return null
    var unos = N.filter(function (f) { return numero(f) === 1 }), resto = N.filter(function (f) { return numero(f) !== 1 })
    if (unos.length > 2) return null
    var formas = unos.length === 0 ? [[]] : unos.length === 1 ? [[1], [14]] : [[1, 14]]
    for (var k = 0; k < formas.length; k++) {
        var L = resto.map(function (f) { return { f: f, p: numero(f) } })
        unos.forEach(function (f, i) { L.push({ f: f, p: formas[k][i] }) })
        L.sort(function (x, y) { return x.p - y.p })
        var hueco = -1, ok = true
        for (var i = 1; i < L.length && ok; i++) {
            var d = L[i].p - L[i - 1].p
            if (d === 1) continue
            if (d === 2 && com && hueco < 0) hueco = i
            else ok = false
        }
        if (!ok) continue
        var pos = -1, val = 0
        if (com) {
            if (hueco >= 0) { pos = hueco; val = L[hueco].p - 1 }
            else if (L[L.length - 1].p < 14) { pos = L.length; val = L[L.length - 1].p + 1 }
            else if (L[0].p > 1) { pos = 0; val = L[0].p - 1 }
            else continue
        }
        var F = L.map(function (x) { return x.f })
        if (com) F.splice(pos, 0, com)
        return { fichas: F, tipo: "escalera", com: pos, vale: com ? String(val === 14 ? 1 : val) : "", pura: !com }
    }
    return null
}
function esCanasta(j) { return j.fichas.length >= 7 }
function nombreJuego(j) {
    if (esCanasta(j)) return j.pura ? "canasta pura" : "canasta impura"
    return j.tipo + (j.pura ? "" : " con comodín")
}
function describir(j) {
    var F = j.fichas.filter(function (f, i) { return i !== j.com })
    return j.tipo === "pierna" ? "pierna de " + numero(F[0])
         : "escalera " + { r: "roja", a: "azul", m: "amarilla", n: "negra" }[color(F[0])]
}

// ---------- Equipos ----------
function cuantosEquipos(e) { return e.jugadores.length === 4 ? 2 : e.jugadores.length }
function equipo(e, i) { return e.jugadores.length === 4 ? i % 2 : i }
function delEquipo(e, t) { return e.jugadores.map(function (j, i) { return i }).filter(function (i) { return equipo(e, i) === t }) }
function nombreEquipo(e, t, yo) {
    var L = delEquipo(e, t), yoAca = L.indexOf(yo) >= 0
    if (yoAca) L.sort(function (x, y) { return (x === yo ? 1 : 0) - (y === yo ? 1 : 0) })
    return M.lista(L.map(function (i) { return i === yo ? (L.length > 1 ? "vos" : "Vos") : M.nombre(e, i) }))
}
function hayCanasta(J) { return J.some(esCanasta) }
function puntosBajados(e, t) {
    return e.juegos[t].reduce(function (s, j) { return s + suma(j.fichas) + (esCanasta(j) ? (j.pura ? 200 : 100) : 0) }, 0)
}

// ---------- Reparto ----------
function empezar(e) { e.repartidor = Math.floor(Math.random() * e.jugadores.length) }
function repartir(e) {
    var n = e.jugadores.length, t = cuantosEquipos(e), L = M.mezclar(todas())
    e.numeroMano++
    e.repartidor = M.siguiente(e, e.repartidor)
    e.manos = []; e.muertos = []; e.muertoTomado = []; e.juegos = []
    for (var i = 0; i < n; i++) e.manos.push(L.splice(0, 11))
    for (var k = 0; k < t; k++) { e.muertos.push(L.splice(0, 11)); e.muertoTomado.push(false); e.juegos.push([]) }
    e.mazo = L
    e.pozo = []
    e.detalle = []
    e.proximoJuego = 1
    e.turno = M.siguiente(e, e.repartidor)
    e.robo = false
    e.primera = true
    e.tomada = ""
    e.nuevas = []
    e.ganador = -1
    e.resumen = ""
    e.fase = "jugando"
    M.avisar(e, "Mano " + e.numeroMano + ". Empieza " + M.nombre(e, e.turno))
}

// ---------- Jugar ----------
// Qué falta para poder quedarse con tan pocas fichas. "" si se puede
function porQueNoQuedar(e, t, quedan, juegos) {
    if (quedan >= 2 || !e.muertoTomado[t] || hayCanasta(juegos)) return ""
    return "Todavía no podés cerrar: falta una canasta. Tenés que quedarte con 2 fichas por lo menos"
}
// Revisa bajar y agregar sin cambiar nada -> {error} o {juego: acomodado, k: cuál (-1 = nuevo)}
function revisar(e, i, a) {
    var t = equipo(e, i), F = a.fichas
    if (!Array.isArray(F) || !F.length) return { error: "Elegí las fichas" }
    for (var x = 0; x < F.length; x++)
        if (e.manos[i].indexOf(F[x]) < 0 || F.indexOf(F[x]) !== x) return { error: "No tenés esas fichas" }
    var k = -1, base = []
    if (a.accion === "agregar") {
        for (var j = 0; j < e.juegos[t].length; j++) if (e.juegos[t][j].id === a.juego) k = j
        if (k < 0) return { error: "Ese juego no es tuyo" }
        base = e.juegos[t][k].fichas
    }
    var r = acomodar(base.concat(F))
    if (!r) return { error: k >= 0 ? "Esas fichas no van en ese juego" : "Esas fichas no forman una escalera ni una pierna" }
    var despues = e.juegos[t].filter(function (y, z) { return z !== k }).concat([r])
    var err = porQueNoQuedar(e, t, e.manos[i].length - F.length, despues)
    return err ? { error: err } : { juego: r, k: k }
}
function tomarMuerto(e, i, directo) {
    var t = equipo(e, i)
    e.manos[i] = e.muertos[t]
    e.muertos[t] = []
    e.muertoTomado[t] = true
    e.nuevas = []
    M.avisar(e, M.nombre(e, i) + " tomó el muerto" + (directo ? " y sigue jugando" : ""))
}
function pasar(e) {
    e.primera = false
    e.robo = false
    e.tomada = ""
    e.nuevas = []
    if (!e.mazo.length) { terminarMano(e, -1); return }
    e.turno = M.siguiente(e, e.turno)
}
function accion(e, i, a) {
    if (i !== e.turno) return "Todavía no te toca"
    var t = equipo(e, i), nom = M.nombre(e, i), f
    switch (a.accion) {
    case "mazo":
        if (e.robo) return "Ya tomaste ficha"
        f = e.mazo.pop()
        e.manos[i].push(f)
        e.robo = true
        e.tomada = e.primera ? f : ""
        e.nuevas = [f]
        M.avisar(e, nom + " tomó del mazo")
        return ""
    case "cambiar":     // privilegio del que empieza la mano
        if (!e.primera || !e.robo || e.tomada === "" || e.manos[i].indexOf(e.tomada) < 0) return "Ya no se puede cambiar la ficha"
        M.quitar(e.manos[i], e.tomada)
        e.pozo.push(e.tomada)
        f = e.mazo.pop()
        e.manos[i].push(f)
        e.nuevas = [f]
        M.avisar(e, nom + " dejó " + nombreFicha(e.tomada) + " y tomó otra")
        e.tomada = ""
        return ""
    case "pozo":
        if (e.robo) return "Ya tomaste ficha"
        if (!e.pozo.length) return "El pozo está vacío"
        M.avisar(e, nom + " tomó el pozo: " + M.cuantas(e.pozo.length, "ficha"))
        e.nuevas = e.pozo.slice()
        e.manos[i] = e.manos[i].concat(e.pozo)
        e.pozo = []
        e.robo = true
        return ""
    case "bajar":
    case "agregar":
        if (!e.robo) return "Primero tomá una ficha del mazo, o el pozo"
        var r = revisar(e, i, a)
        if (r.error) return r.error
        var antes = r.k >= 0 ? e.juegos[t][r.k] : null
        a.fichas.forEach(function (x) { M.quitar(e.manos[i], x) })
        r.juego.id = antes ? antes.id : e.proximoJuego++
        if (antes) e.juegos[t][r.k] = r.juego
        else e.juegos[t].push(r.juego)
        e.tomada = ""
        e.ultimo = r.juego.id
        var nueva = esCanasta(r.juego) && (!antes || !esCanasta(antes) || antes.pura !== r.juego.pura)
        M.avisar(e, nom + (antes ? " agregó " + M.lista(a.fichas.map(nombreFicha)) + " a la " : " bajó una ") + describir(r.juego)
                    + (nueva ? ". ¡" + (r.juego.pura ? "Canasta pura" : "Canasta impura") + "!" : ""))
        if (!e.manos[i].length) {
            if (!e.muertoTomado[t]) tomarMuerto(e, i, true)
            else terminarMano(e, i)
        }
        return ""
    case "descartar":
        if (!e.robo) return "Primero tomá una ficha del mazo, o el pozo"
        f = a.ficha
        if (e.manos[i].indexOf(f) < 0) return "No tenés esa ficha"
        if (e.manos[i].length === 1) {
            var err = porQueNoQuedar(e, t, 0, e.juegos[t])
            if (err) return err
        }
        M.quitar(e.manos[i], f)
        e.pozo.push(f)
        M.avisar(e, nom + " dejó " + nombreFicha(f))
        if (!e.manos[i].length) {
            if (e.muertoTomado[t]) { terminarMano(e, i); return "" }
            tomarMuerto(e, i, false)
        }
        pasar(e)
        return ""
    }
    return "Acción desconocida"
}

// ---------- Cuentas ----------
// cerro: el jugador que cerró, o -1 si se terminó el mazo
function terminarMano(e, cerro) {
    var nt = cuantosEquipos(e), D = []
    for (var t = 0; t < nt; t++) {
        var J = e.juegos[t], d = { equipo: t }
        d.fichas = J.reduce(function (s, j) { return s + suma(j.fichas) }, 0)
        d.puras = J.filter(function (j) { return esCanasta(j) && j.pura }).length
        d.impuras = J.filter(function (j) { return esCanasta(j) && !j.pura }).length
        d.cierre = cerro >= 0 && equipo(e, cerro) === t ? 100 : 0
        d.muerto = e.muertoTomado[t] ? 0 : -100
        d.enMano = -delEquipo(e, t).reduce(function (s, i) { return s + suma(e.manos[i]) }, 0)
        d.total = d.fichas + d.puras * 200 + d.impuras * 100 + d.cierre + d.muerto + d.enMano
        delEquipo(e, t).forEach(function (i) { e.puntos[i] += d.total })
        d.acumulado = e.puntos[delEquipo(e, t)[0]]
        D.push(d)
    }
    e.detalle = D
    e.robo = false
    e.nuevas = []
    var como = cerro >= 0 ? M.nombre(e, cerro) + " cerró la mano" : "Se terminó el mazo"
    var orden = D.slice().sort(function (x, y) { return y.acumulado - x.acumulado })
    if (orden[0].acumulado >= e.limite && orden[0].acumulado > orden[1].acumulado) {
        e.fase = "finPartida"
        e.ganador = delEquipo(e, orden[0].equipo)[0]
        e.resumen = como + ". ¡" + (nt < e.jugadores.length ? "Ganaron " : "Ganó ") + nombreEquipo(e, orden[0].equipo, -1) + " con " + orden[0].acumulado + "!"
    } else {
        e.fase = "finMano"
        e.resumen = como + ". " + D.map(function (d) { return nombreEquipo(e, d.equipo, -1) + ": " + d.acumulado }).join(". ")
    }
    M.avisar(e, e.resumen)
}

// ---------- La compu ----------
// Juegos sin comodín que se pueden bajar con las fichas de H, del más largo al más corto
function juegosLimpios(H) {
    var R = [], g = {}
    H.forEach(function (f) { if (!esComodin(f)) { var n = numero(f); (g[n] = g[n] || []).push(f) } })
    for (var n in g) if (g[n].length >= 3) R.push(g[n])
    COLORES.forEach(function (c) {
        var p = {}
        H.forEach(function (f) { if (color(f) === c && !p[numero(f)]) p[numero(f)] = f })
        if (p[1]) p[14] = p[1]
        for (var a = 1; a <= 12; a++) {
            if (!p[a] || (a > 1 && p[a - 1])) continue
            var L = []
            for (var b = a; p[b] && b <= 14; b++) if (L.indexOf(p[b]) < 0) L.push(p[b])
            if (L.length >= 3) R.push(L)
        }
    })
    return R.filter(function (L) { var r = acomodar(L); return r && r.pura }).sort(function (x, y) { return y.length - x.length })
}
function jugadas(e, i) {
    var t = equipo(e, i), H = e.manos[i], J = e.juegos[t], R = []
    J.forEach(function (j) {
        H.forEach(function (f) {
            var r = esComodin(f) ? null : acomodar(j.fichas.concat([f]))
            if (r && (r.pura || !j.pura)) R.push({ accion: "agregar", juego: j.id, fichas: [f] })
        })
    })
    juegosLimpios(H).forEach(function (L) { R.push({ accion: "bajar", fichas: L }) })
    var C = H.filter(function (f) { return esComodin(f) || numero(f) === 2 })
    var apuro = H.length <= 7 || e.mazo.length < 12
    if (C.length && (apuro || !hayCanasta(J)))
        J.forEach(function (j) { if (j.pura && (j.fichas.length === 6 || (H.length <= 3 && j.fichas.length < 7))) R.push({ accion: "agregar", juego: j.id, fichas: [C[0]] }) })
    if (C.length && apuro) {
        var N = H.filter(function (f) { return C.indexOf(f) < 0 })
        for (var a = 0; a < N.length; a++)
            for (var b = a + 1; b < N.length; b++)
                if (acomodar([N[a], N[b], C[0]])) R.push({ accion: "bajar", fichas: [N[a], N[b], C[0]] })
    }
    return R.filter(function (x) { return !revisar(e, i, x).error })
}
function utilidad(e, i, f) {
    if (esComodin(f)) return 100
    var t = equipo(e, i), u = numero(f) === 2 ? 40 : -valor(f) / 20
    e.manos[i].forEach(function (g) {
        if (g === f || esComodin(g)) return
        var d = Math.abs(numero(f) - numero(g))
        if (d === 0) u += color(f) === color(g) ? 1 : 2.5
        else if (color(f) === color(g)) u += d === 1 ? 3 : d === 2 ? 1.5 : 0
    })
    e.juegos.forEach(function (J, q) {
        J.forEach(function (j) { if (acomodar(j.fichas.concat([f]))) u += q === t ? 6 : 4 })
    })
    return u
}
function sirve(e, i, f) {
    if (esComodin(f) || numero(f) === 2) return true
    var H = e.manos[i]
    if (juegosLimpios(H.concat([f])).some(function (L) { return L.indexOf(f) >= 0 })) return true
    return e.juegos[equipo(e, i)].some(function (j) { return acomodar(j.fichas.concat([f])) !== null })
}
function cpu(e, i) {
    if (!e.robo) {
        var n = e.pozo.length, utiles = e.pozo.filter(function (f) { return sirve(e, i, f) }).length
        var arriba = n > 0 && sirve(e, i, e.pozo[n - 1])
        var cerca = e.muertoTomado[equipo(e, i)] && hayCanasta(e.juegos[equipo(e, i)]) && e.manos[i].length <= 4
        if (cerca ? arriba && n <= 2 : (arriba && n <= 8) || utiles >= 3) return { accion: "pozo" }
        return { accion: "mazo" }
    }
    var J = jugadas(e, i)
    if (J.length) return J[0]
    var H = e.manos[i].slice().sort(function (x, y) { return utilidad(e, i, x) - utilidad(e, i, y) })
    return { accion: "descartar", ficha: H[0] }
}

// ---------- Lo que se ve ----------
function textoTurno(e, yo) {
    if (e.fase !== "jugando") return ""
    if (e.turno !== yo) return "Le toca a " + M.nombre(e, e.turno)
    return e.robo ? "Te toca: bajá juegos y dejá una ficha" : "Te toca: tomá del mazo o el pozo"
}
function vista(e, yo) {
    return { turno: textoTurno(e, yo),
             equipos: e.juegos ? e.juegos.map(function (J, t) {
                 return { t: t, nombre: nombreEquipo(e, t, yo), mio: yo >= 0 && equipo(e, yo) === t, juegos: J, puntos: e.puntos[delEquipo(e, t)[0]],
                          bajados: puntosBajados(e, t), muerto: e.muertoTomado[t],
                          jugadores: delEquipo(e, t).map(function (i) { return { i: i, nombre: M.nombre(e, i), fichas: e.manos[i].length, leToca: e.fase === "jugando" && e.turno === i } }) }
             }) : [] }
}
// El ancho de ficha más grande con el que todos los juegos entran en W x H, acomodados en renglones.
// alto: cuántas veces más alta que ancha. sep: separación. extra: alto fijo de cada juego (su título)
function tamanoQueEntra(largos, W, H, alto, sep, extra, minimo, maximo) {
    for (var t = maximo; t > minimo; t -= 1) {
        var x = 0, filas = 1, entra = true
        for (var k = 0; k < largos.length && entra; k++) {
            var w = largos[k] * t
            if (w > W) entra = false
            if (x > 0 && x + w > W) { filas++; x = 0 }
            x += w + sep
        }
        if (entra && filas * (t * alto + extra + sep) <= H) return t
    }
    return minimo
}

var REGLAS = "Juegan 2, 3 o 4 personas. De a 4 se juega en parejas, y las parejas comparten los juegos bajados.\n\n"
    + "FICHAS: del 1 al 13 en rojo, azul, amarillo y negro, dos veces, y 2 comodines. El 2 también sirve de comodín. "
    + "Cada uno recibe 11 fichas y cada equipo tiene un muerto de 11.\n\n"
    + "TU TURNO: tomá una ficha del mazo, o todo el pozo. Después podés bajar juegos y agregar fichas a los de tu equipo. Al final dejás una ficha en el pozo. "
    + "El que empieza la mano puede dejar la primera ficha que tomó y tomar otra.\n\n"
    + "ESCALERA: 3 fichas o más seguidas del mismo color. El 1 va antes del 2 o después del 13.\n"
    + "PIERNA: 3 fichas o más del mismo número, de cualquier color.\n"
    + "Cada juego puede tener un solo comodín. Si agregás la ficha que reemplazaba, el comodín se corre solo a una punta.\n"
    + "CANASTA: un juego de 7 fichas o más. Pura si no tiene comodín, impura si tiene. Un 2 en su lugar de la escalera no la ensucia.\n\n"
    + "MUERTO: el primero de cada equipo que se queda sin fichas toma el muerto. Si las bajó todas, sigue jugando. Si dejó la última en el pozo, lo juega en su próximo turno.\n\n"
    + "CERRAR: hay que haber tomado el muerto y tener una canasta. La mano también termina si se acaba el mazo.\n\n"
    + "PUNTOS: canasta pura 200, impura 100, cerrar 100, no tomar el muerto 100 en contra. "
    + "Las fichas bajadas suman y las que quedan en la mano restan: comodín 50, el 2 vale 20, el 1 vale 15, del 3 al 7 valen 5 y del 8 al 13 valen 10."

function reglas() {
    return { JUEGO: "burako", NOMBRE: "Burako", MIN_JUGADORES: 2, MAX_JUGADORES: 4, LIMITES: [3000, 1500, 1000],
             textoLimite: function (n) { return "A " + n }, REGLAS: REGLAS,
             empezar: empezar, repartir: repartir, accion: accion, cpu: cpu, vista: vista }
}
