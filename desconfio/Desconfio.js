.pragma library
.import "../comun/Mesa.js" as M
// DESCONFÍO, mazo español de 40 cartas, de 2 a 5 jugadores.
//
//  - Se reparten todas las cartas. Gana la mano el primero que se queda sin cartas.
//  - El que empieza la ronda tira de 1 a 4 cartas boca abajo a la pila y dice qué número son
//    (por ejemplo "dos sietes"). Puede decir la verdad o mentir.
//  - Los siguientes, en orden, tiran de 1 a 4 cartas diciendo el MISMO número
//    (también pueden mentir), o dicen ¡DESCONFÍO! de la última jugada.
//  - Al desconfiar se dan vuelta las cartas de la última jugada:
//      · si alguna no era del número dicho, mintió: el mentiroso se lleva toda la pila
//        y el que desconfió empieza una ronda nueva;
//      · si eran todas del número, el que desconfió se lleva toda la pila
//        y el que dijo la verdad empieza una ronda nueva.
//  - Cuando alguien tira sus últimas cartas, el siguiente decide: le cree (y el otro gana la mano)
//    o desconfía (si mintió, se lleva la pila y sigue el juego; si no, gana).
//  - Cada mano ganada suma 1 punto.

function empezar(e) {
    e.repartidor = Math.floor(Math.random() * e.jugadores.length)
}
function ordenarPorNumero(L) {
    var orden = { e: 0, b: 1, o: 2, c: 3 }
    return L.slice().sort(function (a, b) { return M.numero(a) - M.numero(b) || orden[M.palo(a)] - orden[M.palo(b)] })
}
function repartir(e) {
    var n = e.jugadores.length
    e.numeroMano++
    e.repartidor = M.siguiente(e, e.repartidor)
    var m = M.mezclar(M.mazo())
    e.manos = []
    for (var i = 0; i < n; i++) e.manos.push([])
    var j = M.siguiente(e, e.repartidor)
    while (m.length) { e.manos[j].push(m.pop()); j = M.siguiente(e, j) }
    e.pila = []
    e.valorRonda = 0
    e.pendiente = -1
    e.revelada = null
    e.resumen = ""
    e.ganador = -1
    e.fase = "jugando"
    e.turno = M.siguiente(e, e.repartidor)
    M.avisar(e, "Mano " + e.numeroMano + ". Se repartieron todas las cartas. Empieza " + M.nombre(e, e.turno))
}
function enPila(e) { var s = 0; for (var k = 0; k < e.pila.length; k++) s += e.pila[k].cartas.length; return s }
function textoDice(n, valor) { return n === 1 ? "un " + valor : n + " " + M.NOMBRE_NUMERO_PL[valor] }

function accion(e, i, a) {
    if (e.turno !== i) return "No es tu turno, le toca a " + M.nombre(e, e.turno)
    var yo = M.nombre(e, i)
    if (a.accion === "creer") {
        if (e.pendiente < 0) return "No hay nada que creer"
        M.avisar(e, yo + " le cree a " + M.nombre(e, e.pendiente))
        ganar(e, e.pendiente)
        return ""
    }
    if (a.accion === "desconfio") {
        if (!e.pila.length) return "Todavía no hay nada para desconfiar"
        var u = e.pila[e.pila.length - 1]
        var mintio = u.cartas.some(function (c) { return M.numero(c) !== u.dice })
        var todas = []
        for (var k = 0; k < e.pila.length; k++) todas = todas.concat(e.pila[k].cartas)
        var pierde = mintio ? u.j : i
        e.revelada = { j: u.j, cartas: u.cartas, dice: u.dice, mintio: mintio, desconfio: i, pierde: pierde, cuantas: todas.length }
        M.avisar(e, "¡" + yo + " desconfía! " + M.nombre(e, u.j) + " había tirado " + M.nombresCartas(u.cartas)
                 + (mintio ? ". ¡Mintió! " : ". ¡Era verdad! ") + M.nombre(e, pierde) + " se lleva " + M.cuantas(todas.length, "carta"))
        e.manos[pierde] = e.manos[pierde].concat(todas)
        e.pila = []
        e.valorRonda = 0
        var pend = e.pendiente
        e.pendiente = -1
        if (pend >= 0 && !mintio) { ganar(e, pend); return "" }
        e.turno = mintio ? i : u.j
        M.avisar(e, "Ronda nueva. Empieza " + M.nombre(e, e.turno))
        return ""
    }
    if (a.accion !== "tirar") return "Acción desconocida"
    if (e.pendiente >= 0) return M.nombre(e, e.pendiente) + " se quedó sin cartas: creele o desconfiá"
    var cs = Array.isArray(a.cartas) ? a.cartas.map(String) : []
    if (cs.length < 1 || cs.length > 4) return "Tirá de 1 a 4 cartas"
    for (k = 0; k < cs.length; k++)
        if (e.manos[i].indexOf(cs[k]) < 0 || cs.indexOf(cs[k]) !== k) return "Elegiste una carta que no tenés"
    var dice = parseInt(a.dice, 10)
    if (M.NUMEROS.indexOf(dice) < 0) return "Decí qué número tirás"
    if (e.valorRonda && dice !== e.valorRonda) return "En esta ronda se juega a los " + M.NOMBRE_NUMERO_PL[e.valorRonda]
    for (k = 0; k < cs.length; k++) M.quitar(e.manos[i], cs[k])
    e.pila.push({ j: i, cartas: cs, dice: dice })
    e.valorRonda = dice
    e.revelada = null
    M.avisar(e, yo + " tira " + textoDice(cs.length, dice))
    e.turno = M.siguiente(e, i)
    if (!e.manos[i].length) {
        e.pendiente = i
        M.avisar(e, yo + " se quedó sin cartas. " + M.nombre(e, e.turno) + ": ¿le creés o desconfiás?")
    } else M.avisar(e, "Le toca a " + M.nombre(e, e.turno))
    return ""
}
function ganar(e, g) {
    e.ganador = g
    e.puntos[g]++
    e.pendiente = -1
    e.fase = "finMano"
    e.resumen = M.nombre(e, g) + " se quedó sin cartas y gana la mano. " + "Manos ganadas: " + M.textoPuntos(e, -1)
    M.avisar(e, e.resumen)
}

// ---------- La compu ----------
function tengoDe(H, v) { return H.filter(function (c) { return M.numero(c) === v }) }
function cpu(e, i) {
    if (e.fase !== "jugando" || e.turno !== i) return null
    var H = e.manos[i]
    if (e.pila.length) {
        var u = e.pila[e.pila.length - 1]
        var seguro = tengoDe(H, u.dice).length + u.cartas.length > 4
        if (seguro) return { accion: "desconfio" }
        if (e.pendiente >= 0) return Math.random() < 0.6 ? { accion: "desconfio" } : { accion: "creer" }
        var mias = tengoDe(H, e.valorRonda)
        if (mias.length) {
            if (Math.random() < 0.1 + 0.06 * (u.cartas.length - 1)) return { accion: "desconfio" }
            return { accion: "tirar", cartas: mias.slice(0, 4), dice: e.valorRonda }
        }
        if (Math.random() < 0.35 + 0.05 * (u.cartas.length - 1)) return { accion: "desconfio" }
        return { accion: "tirar", cartas: [H[Math.floor(Math.random() * H.length)]], dice: e.valorRonda }
    }
    // Empieza la ronda: el número del que más tiene
    var mejor = M.numero(H[0]), cant = 0
    for (var k = 0; k < M.NUMEROS.length; k++) {
        var t = tengoDe(H, M.NUMEROS[k]).length
        if (t > cant) { cant = t; mejor = M.NUMEROS[k] }
    }
    var cs = tengoDe(H, mejor).slice(0, 4)
    var otras = H.filter(function (c) { return M.numero(c) !== mejor })
    if (cs.length < 4 && otras.length > 1 && Math.random() < 0.25) cs.push(otras[0])
    return { accion: "tirar", cartas: cs, dice: mejor }
}

// ---------- Lo que ve cada jugador ----------
function contarPorNumero(H) {
    var L = []
    for (var k = 0; k < M.NUMEROS.length; k++) {
        var t = tengoDe(H, M.NUMEROS[k]).length
        if (t) L.push(textoDice(t, M.NUMEROS[k]))
    }
    return M.lista(L)
}
function vista(e, yo) {
    var v = { titulo: "", turno: "", zonas: [], rivales: [], mano: [], marcadas: [], multiple: false,
              acciones: [], manoTexto: "", estadoVoz: "", mesaVoz: "", puntos: "" }
    var n = e.jugadores.length
    v.puntos = "Manos ganadas: " + M.textoPuntos(e, yo)
    if (e.fase === "esperando") return v
    var miTurno = e.fase === "jugando" && e.turno === yo
    var u = e.pila && e.pila.length ? e.pila[e.pila.length - 1] : null
    v.titulo = e.valorRonda ? "Se juega a los " + M.NOMBRE_NUMERO_PL[e.valorRonda].toUpperCase() : "Ronda nueva"
    if (e.fase !== "jugando") v.turno = e.resumen
    else if (e.pendiente >= 0) v.turno = miTurno ? M.nombre(e, e.pendiente) + " se quedó sin cartas: ¿le creés o desconfiás?"
                                                 : M.nombre(e, e.turno) + " decide si le cree a " + M.vosONombre(e, e.pendiente, yo)
    else if (miTurno) v.turno = e.valorRonda ? "Te toca: elegí cartas y tiralas como " + M.NOMBRE_NUMERO_PL[e.valorRonda] + ", o desconfiá"
                                             : "Empezás la ronda: elegí cartas y decí qué número son"
    else v.turno = "Le toca a " + M.nombre(e, e.turno)
    var total = e.pila ? enPila(e) : 0
    v.zonas.push({ nombre: "Pila: " + total + (u ? " · última: " + M.nombre(e, u.j) + " dijo " + textoDice(u.cartas.length, u.dice) : ""), cartas: [], ocultas: total })
    if (e.revelada && !total) {
        var r = e.revelada
        v.zonas.push({ nombre: "Se dio vuelta: " + (r.mintio ? "¡mintió " + M.nombre(e, r.j) + "!" : "era verdad"), cartas: r.cartas, ocultas: 0 })
    }
    v.mesaVoz = total ? "En la pila hay " + M.cuantas(total, "carta") + " boca abajo. Se juega a los " + M.NOMBRE_NUMERO_PL[e.valorRonda]
                        + ". Lo último: " + M.vosONombre(e, u.j, yo) + " tiró " + textoDice(u.cartas.length, u.dice)
                      : "La pila está vacía"
    if (e.revelada) {
        var rv = e.revelada
        v.mesaVoz += ". Lo último que se dio vuelta: " + M.vosONombre(e, rv.j, yo) + " había tirado " + M.nombresCartas(rv.cartas)
                   + (rv.mintio ? ", mintió" : ", era verdad") + ", y " + M.vosONombre(e, rv.pierde, yo) + " se llevó " + M.cuantas(rv.cuantas, "carta")
    }
    for (var i = 0; i < n; i++) {
        if (i === yo) continue
        v.rivales.push({ i: i, nombre: M.nombre(e, i), leToca: e.fase === "jugando" && e.turno === i,
                         texto: M.cuantas(e.manos ? e.manos[i].length : 0, "carta") + " · " + e.puntos[i] + " ganadas" })
    }
    if (yo >= 0 && e.manos) {
        v.mano = ordenarPorNumero(e.manos[yo])
        v.manoTexto = v.mano.length ? "Tenés " + contarPorNumero(v.mano) : "No tenés cartas"
        if (miTurno && e.fase === "jugando") {
            if (e.pendiente >= 0) {
                v.acciones.push({ id: "desc", texto: "¡Desconfío!", voz: "Desconfío de " + M.nombre(e, e.pendiente), carta: "", accion: { accion: "desconfio" } })
                v.acciones.push({ id: "creer", texto: "Le creo", voz: "Le creo a " + M.nombre(e, e.pendiente) + ", y gana la mano", carta: "", accion: { accion: "creer" } })
            } else {
                v.multiple = true
                if (u) v.acciones.push({ id: "desc", texto: "¡Desconfío!", voz: "Desconfío de " + M.nombre(e, u.j) + ", que tiró " + textoDice(u.cartas.length, u.dice),
                                         carta: "", accion: { accion: "desconfio" } })
                var valores = e.valorRonda ? [e.valorRonda] : M.NUMEROS
                for (var k = 0; k < valores.length; k++) {
                    var val = valores[k]
                    var pl = M.NOMBRE_NUMERO_PL[val]
                    v.acciones.push({ id: "t" + val, texto: e.valorRonda ? "Tirar las elegidas como " + pl : "Tirar diciendo " + pl.toUpperCase(),
                                      voz: "Tirar las elegidas diciendo que son " + pl + (tengoDe(v.mano, val).length ? ". Tenés " + tengoDe(v.mano, val).length : ". No tenés ninguno"),
                                      carta: "", conSeleccion: true, minimo: 1, maximo: 4, accion: { accion: "tirar", dice: val } })
                }
                if (e.valorRonda) v.marcadas = tengoDe(v.mano, e.valorRonda)
            }
        }
    }
    var tus = yo >= 0 && e.manos ? v.manoTexto + ": " + M.nombresCartas(v.mano) : ""
    v.estadoVoz = v.turno + ". " + v.mesaVoz + ". " + tus + ". "
                + v.rivales.map(function (r) { return r.nombre + ": " + r.texto }).join(". ") + ". " + v.puntos
    return v
}

var REGLAS = "Se reparten todas las cartas, y gana la mano el primero que se queda sin cartas. El que empieza la ronda tira "
    + "de 1 a 4 cartas boca abajo y dice qué número son. Puede mentir. Los siguientes tiran de 1 a 4 diciendo el mismo número, "
    + "o dicen desconfío de la última jugada. Se dan vuelta esas cartas: si alguna no era del número, el que mintió se lleva toda "
    + "la pila; si eran todas, se la lleva el que desconfió. El que gana el desconfío empieza una ronda nueva. "
    + "Cuando alguien tira sus últimas cartas, el siguiente le cree y el otro gana, o desconfía."

function reglas() {
    return {
        JUEGO: "desconfio", NOMBRE: "Desconfío", MIN_JUGADORES: 2, MAX_JUGADORES: 5,
        LIMITES: [], textoLimite: function (n) { return "" },
        REGLAS: REGLAS, MULTIPLE: true, SIN_FIN: true,
        empezar: empezar, repartir: repartir, accion: accion, cpu: cpu, vista: vista
    }
}
