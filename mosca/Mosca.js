.pragma library
.import "../comun/Mesa.js" as M
// LA MOSCA, mazo español de 40 cartas, de 2 a 4 jugadores.
//
//  - Todos arrancan con los puntos de la partida (15 por defecto). Gana el primero que llega a 0.
//  - Se reparten 5 cartas a cada uno y se da vuelta la siguiente: su palo es el TRIUNFO.
//  - Empezando por el que está después del que reparte, cada uno dice si JUEGA o PASA.
//    El que juega puede cambiar las cartas que quiera por otras del mazo.
//    Se puede pasar siempre que queden por lo menos 2 jugando.
//  - Se juegan 5 bazas. Las cartas valen, de mayor a menor: 1, 3, 12, 11, 10, 7, 6, 5, 4, 2.
//    Hay que seguir el palo que salió. Si tenés del palo y podés ganar la baza, estás
//    obligado a ganarla. Si no tenés del palo, tenés que tirar triunfo (y superar al
//    triunfo que haya, si podés). Si no tenés ni del palo ni triunfo, tirás cualquiera.
//  - La baza la gana el triunfo más alto o, si no hay triunfo, la más alta del palo que salió.
//    El que gana la baza sale en la siguiente.
//  - Cada baza ganada resta 1 punto. El que jugó y no ganó ninguna se come LA MOSCA: suma 5.
//    El que pasó no suma ni resta.

var FUERZA = [1, 3, 12, 11, 10, 7, 6, 5, 4, 2]
function fuerza(c) { return 10 - FUERZA.indexOf(M.numero(c)) }      // más alto = más fuerte

function empezar(e) {
    e.limite = e.limite > 0 ? e.limite : 15
    for (var i = 0; i < e.puntos.length; i++) e.puntos[i] = e.limite
    e.repartidor = Math.floor(Math.random() * e.jugadores.length)
}
function repartir(e) {
    var n = e.jugadores.length
    e.numeroMano++
    e.repartidor = M.siguiente(e, e.repartidor)
    var m = M.mezclar(M.mazo())
    e.manos = []
    e.decision = []
    e.bazas = []
    for (var i = 0; i < n; i++) { e.manos.push([]); e.decision.push(""); e.bazas.push(0) }
    for (var k = 0; k < 5; k++) for (var j = 0; j < n; j++) e.manos[j].push(m.pop())
    e.triunfo = m.pop()
    e.mazo = m
    e.etapa = "decidir"
    e.baza = []
    e.ultimaBaza = null
    e.numeroBaza = 0
    e.resumen = ""
    e.ganador = -1
    e.fase = "jugando"
    e.turno = M.siguiente(e, e.repartidor)
    M.avisar(e, "Mano " + e.numeroMano + ". Reparte " + M.nombre(e, e.repartidor) + ". Triunfo: " + M.NOMBRE_PALO_PL[M.palo(e.triunfo)]
             + ", salió el " + M.nombreCarta(e.triunfo) + ". " + M.nombre(e, e.turno) + " dice si juega")
}
function paloTriunfo(e) { return M.palo(e.triunfo) }
function cuantosJuegan(e) { return e.decision.filter(function (d) { return d === "juego" }).length }
function sinDecidir(e) { return e.decision.filter(function (d) { return d === "" }).length }
function puedePasar(e, i) { return cuantosJuegan(e) + sinDecidir(e) - 1 >= 2 }
function siguienteQueJuega(e, i) {
    var n = e.jugadores.length
    for (var s = 1; s <= n; s++) { var k = (i + s) % n; if (e.decision[k] === "juego") return k }
    return i
}
// La carta que va ganando la baza
function ganadoraBaza(e) {
    if (!e.baza.length) return -1
    var tri = paloTriunfo(e), sale = M.palo(e.baza[0].c)
    var g = 0
    for (var k = 1; k < e.baza.length; k++) {
        var a = e.baza[g].c, b = e.baza[k].c
        var at = M.palo(a) === tri, bt = M.palo(b) === tri
        if (bt && !at) g = k
        else if (bt === at && M.palo(b) === M.palo(a) && fuerza(b) > fuerza(a)) g = k
        else if (!at && !bt && M.palo(b) === sale && M.palo(a) !== sale) g = k
    }
    return g
}
// Las cartas que puede tirar el jugador i
function legales(e, i) {
    var H = e.manos[i]
    if (!e.baza.length) return H.slice()
    var tri = paloTriunfo(e), sale = M.palo(e.baza[0].c)
    var w = e.baza[ganadoraBaza(e)].c
    var wTri = M.palo(w) === tri
    var del = H.filter(function (c) { return M.palo(c) === sale })
    if (del.length) {
        if (M.palo(w) === sale) {
            var mayores = del.filter(function (c) { return fuerza(c) > fuerza(w) })
            return mayores.length ? mayores : del
        }
        return del                   // ya fallaron con triunfo: se sigue el palo con cualquiera
    }
    var tr = H.filter(function (c) { return M.palo(c) === tri })
    if (tr.length) {
        if (!wTri) return tr
        var sup = tr.filter(function (c) { return fuerza(c) > fuerza(w) })
        return sup.length ? sup : H.slice()
    }
    return H.slice()
}

function accion(e, i, a) {
    if (e.turno !== i) return "No es tu turno, le toca a " + M.nombre(e, e.turno)
    var yo = M.nombre(e, i)
    if (e.etapa === "decidir") {
        if (a.accion === "paso") {
            if (!puedePasar(e, i)) return "No podés pasar: tienen que jugar por lo menos 2"
            e.decision[i] = "paso"
            M.avisar(e, yo + " pasa")
        } else if (a.accion === "juego") {
            var cam = Array.isArray(a.cartas) ? a.cartas.map(String) : []
            for (var k = 0; k < cam.length; k++)
                if (e.manos[i].indexOf(cam[k]) < 0 || cam.indexOf(cam[k]) !== k) return "Elegiste una carta que no tenés"
            if (cam.length > e.mazo.length) return "En el mazo quedan " + e.mazo.length + ": no podés cambiar " + cam.length
            for (k = 0; k < cam.length; k++) { M.quitar(e.manos[i], cam[k]); e.manos[i].push(e.mazo.pop()) }
            e.decision[i] = "juego"
            M.avisar(e, yo + " juega" + (cam.length ? " y cambia " + M.cuantas(cam.length, "carta") : " sin cambiar"))
        } else return "Decí si jugás o pasás"
        if (sinDecidir(e) > 0) {
            e.turno = M.siguiente(e, i)
            M.avisar(e, M.nombre(e, e.turno) + " dice si juega")
        } else {
            e.etapa = "bazas"
            e.numeroBaza = 1
            e.turno = siguienteQueJuega(e, e.repartidor)
            M.avisar(e, "Juegan " + M.lista(e.jugadores.map(function (j, x) { return x }).filter(function (x) { return e.decision[x] === "juego" })
                                            .map(function (x) { return M.nombre(e, x) })) + ". Sale " + M.nombre(e, e.turno))
        }
        return ""
    }
    // Bazas
    if (a.accion !== "tirar") return "Tirá una carta"
    var c = String(a.carta || "")
    if (e.manos[i].indexOf(c) < 0) return "No tenés esa carta"
    if (legales(e, i).indexOf(c) < 0) return motivo(e, i)
    M.quitar(e.manos[i], c)
    e.baza.push({ j: i, c: c })
    M.avisar(e, yo + " tira el " + M.nombreCarta(c))
    if (e.baza.length < cuantosJuegan(e)) {
        e.turno = siguienteQueJuega(e, i)
        return ""
    }
    var g = e.baza[ganadoraBaza(e)].j
    e.bazas[g]++
    e.ultimaBaza = { cartas: e.baza, ganador: g, numero: e.numeroBaza }
    e.baza = []
    M.avisar(e, M.nombre(e, g) + " gana la baza " + e.numeroBaza)
    if (e.numeroBaza >= 5) { terminarMano(e); return "" }
    e.numeroBaza++
    e.turno = g
    M.avisar(e, "Sale " + M.nombre(e, g))
    return ""
}
function motivo(e, i) {
    var tri = paloTriunfo(e), sale = M.palo(e.baza[0].c)
    var H = e.manos[i]
    if (H.some(function (c) { return M.palo(c) === sale }))
        return "Tenés que seguir " + M.NOMBRE_PALO_PL[sale] + (M.palo(e.baza[ganadoraBaza(e)].c) === sale ? " y ganar la baza si podés" : "")
    return "No tenés " + M.NOMBRE_PALO_PL[sale] + ": tenés que tirar triunfo (" + M.NOMBRE_PALO_PL[tri] + ") y superar si podés"
}
function terminarMano(e) {
    var partes = []
    for (var i = 0; i < e.jugadores.length; i++) {
        if (e.decision[i] !== "juego") { partes.push(M.nombre(e, i) + " pasó"); continue }
        if (e.bazas[i] === 0) { e.puntos[i] += 5; partes.push(M.nombre(e, i) + " se come la mosca: suma 5") }
        else { e.puntos[i] -= e.bazas[i]; partes.push(M.nombre(e, i) + " resta " + e.bazas[i]) }
    }
    e.resumen = "Terminó la mano. " + partes.join(", ")
    M.avisar(e, e.resumen)
    var mn = Math.min.apply(null, e.puntos)
    if (mn <= 0) {
        e.ganador = e.puntos.indexOf(mn)
        e.fase = "finPartida"
        var fin = "Fin de la partida. Ganó " + M.nombre(e, e.ganador) + " al llegar a " + mn
        e.resumen += ". " + fin
        M.avisar(e, fin)
    } else e.fase = "finMano"
}

// ---------- La compu ----------
function valorMano(e, H) {
    var tri = paloTriunfo(e), v = 0
    for (var k = 0; k < H.length; k++) {
        var c = H[k], f = fuerza(H[k])
        if (M.palo(c) === tri) v += 1 + f / 10
        else if (f >= 9) v += 1
        else if (f >= 8) v += 0.4
    }
    return v
}
function cpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    var tri = paloTriunfo(e)
    var H = e.manos[i]
    if (e.etapa === "decidir") {
        var v = valorMano(e, H)
        if (v < 1.2 && puedePasar(e, i) && e.puntos[i] > 3) return { accion: "paso" }
        var cam = H.filter(function (c) { return M.palo(c) !== tri && fuerza(c) < 9 }).slice(0, e.mazo.length)
        return { accion: "juego", cartas: cam }
    }
    var L = legales(e, i)
    var debil = function (A) { return A.slice().sort(function (a, b) { return (M.palo(a) === tri) - (M.palo(b) === tri) || fuerza(a) - fuerza(b) })[0] }
    if (!e.baza.length) {
        var buenas = L.filter(function (c) { return M.palo(c) !== tri && fuerza(c) >= 9 })
        if (buenas.length) return { accion: "tirar", carta: buenas[0] }
        return { accion: "tirar", carta: debil(L) }
    }
    var ganan = L.filter(function (c) {
        e.baza.push({ j: i, c: c })
        var g = e.baza[ganadoraBaza(e)].j === i
        e.baza.pop()
        return g
    })
    if (ganan.length) return { accion: "tirar", carta: ganan.sort(function (a, b) { return (M.palo(a) === tri) - (M.palo(b) === tri) || fuerza(a) - fuerza(b) })[0] }
    return { accion: "tirar", carta: debil(L) }
}

// ---------- Lo que ve cada jugador ----------
function vista(e, yo) {
    var v = { titulo: "", turno: "", zonas: [], rivales: [], mano: [], marcadas: [], multiple: false,
              acciones: [], manoTexto: "", estadoVoz: "", mesaVoz: "", puntos: "" }
    var n = e.jugadores.length
    v.puntos = "Puntos: " + M.textoPuntos(e, yo) + ". Gana el primero que llega a 0"
    if (e.fase === "esperando") return v
    var miTurno = e.fase === "jugando" && e.turno === yo
    var tri = paloTriunfo(e)
    v.titulo = "Triunfo: " + M.NOMBRE_PALO_PL[tri].toUpperCase() + " (" + M.nombreCarta(e.triunfo) + ")"
    if (e.fase !== "jugando") v.turno = e.resumen
    else if (e.etapa === "decidir") v.turno = miTurno ? "Te toca: ¿jugás o pasás? Si jugás, podés elegir cartas para cambiar" : M.nombre(e, e.turno) + " está decidiendo si juega"
    else v.turno = miTurno ? (e.baza.length ? "Te toca tirar" : "Salís vos: tirá una carta") : "Le toca a " + M.nombre(e, e.turno)
    var zt = { nombre: "Triunfo", cartas: [e.triunfo], ocultas: 0 }
    var zb
    if (e.etapa !== "bazas") zb = { nombre: "Mazo: " + e.mazo.length, cartas: [], ocultas: 0 }
    else if (e.baza.length || !e.ultimaBaza) zb = { nombre: "Baza " + e.numeroBaza, cartas: e.baza.map(function (x) { return x.c }), ocultas: 0 }
    else zb = { nombre: "Baza " + e.ultimaBaza.numero + ": la ganó " + M.vosONombre(e, e.ultimaBaza.ganador, yo),
                cartas: e.ultimaBaza.cartas.map(function (x) { return x.c }), ocultas: 0 }
    v.zonas.push(zt)
    v.zonas.push(zb)
    var tb = e.baza.map(function (x) { return M.vosONombre(e, x.j, yo) + " el " + M.nombreCarta(x.c) })
    v.mesaVoz = "Triunfo " + M.NOMBRE_PALO_PL[tri] + ". "
    if (e.etapa === "bazas") {
        v.mesaVoz += "Baza " + e.numeroBaza + ": " + (tb.length ? "tiraron " + tb.join(", ") : "todavía nadie tiró")
        if (e.baza.length) v.mesaVoz += ". Va ganando " + M.vosONombre(e, e.baza[ganadoraBaza(e)].j, yo)
        if (e.ultimaBaza) v.mesaVoz += ". La baza anterior la ganó " + M.vosONombre(e, e.ultimaBaza.ganador, yo)
    } else v.mesaVoz += "Se está decidiendo quién juega. En el mazo quedan " + e.mazo.length
    for (var i = 0; i < n; i++) {
        if (i === yo) continue
        var d = e.decision[i]
        v.rivales.push({ i: i, nombre: M.nombre(e, i), leToca: e.fase === "jugando" && e.turno === i,
                         texto: (d === "paso" ? "pasó" : (d === "juego" ? e.manos[i].length + " cartas · " + M.cuantas(e.bazas[i], "baza") : "decidiendo"))
                                + " · " + e.puntos[i] + " pts" })
    }
    if (yo >= 0 && e.manos) {
        var orden = { e: 0, b: 1, o: 2, c: 3 }
        v.mano = e.manos[yo].slice().sort(function (a, b) { return (M.palo(b) === tri) - (M.palo(a) === tri) || orden[M.palo(a)] - orden[M.palo(b)] || fuerza(b) - fuerza(a) })
        v.manoTexto = e.decision[yo] === "paso" ? "Pasaste esta mano" : (e.etapa === "bazas" ? "Ganaste " + M.cuantas(e.bazas[yo], "baza") : "")
        if (miTurno && e.etapa === "decidir") {
            v.multiple = true
            v.acciones.push({ id: "juego0", texto: "Juego sin cambiar", voz: "Juego sin cambiar ninguna carta", carta: "", accion: { accion: "juego", cartas: [] } })
            v.acciones.push({ id: "juegoC", texto: "Juego y cambio las elegidas", voz: "Juego y cambio las cartas elegidas", carta: "", conSeleccion: true, minimo: 1,
                              maximo: Math.min(5, e.mazo.length), accion: { accion: "juego" } })
            if (puedePasar(e, yo)) v.acciones.push({ id: "paso", texto: "Paso", voz: "Paso, no juego esta mano", carta: "", accion: { accion: "paso" } })
        } else if (miTurno && e.etapa === "bazas") {
            v.marcadas = legales(e, yo)
            for (var k = 0; k < v.mano.length; k++) {
                var c = v.mano[k]
                if (v.marcadas.indexOf(c) < 0) continue
                v.acciones.push({ id: "t" + c, texto: "Tirar el " + M.nombreCarta(c), voz: "Tirar el " + M.nombreCarta(c), carta: c, accion: { accion: "tirar", carta: c } })
            }
            v.porQueNo = e.baza.length ? motivo(e, yo) : ""
        }
    }
    var tus = yo >= 0 && v.mano.length ? "Tenés " + M.nombresCartas(v.mano) + (v.manoTexto ? ". " + v.manoTexto : "") : ""
    v.estadoVoz = v.turno + ". " + v.mesaVoz + ". " + tus + ". "
                + v.rivales.map(function (r) { return r.nombre + ": " + r.texto.replace(" pts", " puntos") }).join(". ") + ". " + v.puntos
    return v
}

var REGLAS = "Todos arrancan con los puntos de la partida y gana el primero que llega a cero. Se reparten 5 cartas y se da vuelta "
    + "la siguiente: su palo es el triunfo. Cada uno dice si juega o pasa; el que juega puede cambiar las cartas que quiera. "
    + "Tienen que jugar por lo menos 2. Se juegan 5 bazas. De mayor a menor: 1, 3, 12, 11, 10, 7, 6, 5, 4, 2. "
    + "Hay que seguir el palo que salió, y si podés ganar la baza estás obligado. Si no tenés del palo, tenés que tirar triunfo "
    + "y superar al que haya si podés. La baza la gana el triunfo más alto o la más alta del palo que salió. "
    + "Cada baza ganada resta un punto. El que jugó y no ganó ninguna se come la mosca: suma 5."

function reglas() {
    return {
        JUEGO: "mosca", NOMBRE: "La Mosca", MIN_JUGADORES: 2, MAX_JUGADORES: 4,
        LIMITES: [10, 15, 20], textoLimite: function (n) { return "Arrancan con " + n + " puntos" },
        REGLAS: REGLAS, MULTIPLE: true,
        empezar: empezar, repartir: repartir, accion: accion, cpu: cpu, vista: vista
    }
}
