// node pruebas/ruleta.js: reglas de la Ruleta
const assert = require("assert"), cargar = require("./cargar")
const M = cargar(__dirname + "/../comun/Mesa.js"), T = cargar(__dirname + "/../ruleta/Ruleta.js"), R = T.reglas()
let reloj = 1e12; T.Date = { now: () => reloj }
// Rueda y apuestas
assert.equal(new Set(T.RUEDA).size, 37); assert.equal(T.ROJOS.length, 18)
for (let k = 1; k < 36; k++) assert.notEqual(T.color(T.RUEDA[k]), T.color(T.RUEDA[k + 1]))      // rojo y negro alternados
const ids = ["rojo", "negro", "par", "impar", "menor", "mayor", "d1", "d2", "d3", "k1", "k2", "k3"]
for (let n = 0; n <= 36; n++) { ids.push("n" + n); for (const p of "lqx") if (T.cubre(p + n)) ids.push(p + n); for (let b = n + 1; b <= 36; b++) if (T.cubre("s" + n + "-" + b)) ids.push("s" + n + "-" + b) }
const cuantas = p => ids.filter(x => new RegExp("^" + p + "\\d").test(x)).length
assert.deepEqual(["n", "s", "l", "q", "x"].map(cuantas), [37, 60, 12, 22, 11])
for (const id of ids) {
    const c = T.cubre(id); assert(Number.isInteger(T.paga(id))); assert(T.nombreApuesta(id), id)
    let neto = 0; for (let n = 0; n <= 36; n++) neto += c.includes(n) ? T.paga(id) : -1
    assert.equal(neto, -1, id)       // todas tienen la misma ventaja para la banca
    for (const h of [true, false]) { const m = T.medidas(h), p = T.centro(id, h); assert(p.x > 0 && p.x < m.w && p.y > 0 && p.y < m.h, id + JSON.stringify(p)) }
}
for (const x of ["n37", "s1-5", "s3-4", "s5-2", "s36-39", "l2", "q3", "q34", "x34", "d4", "k0", "n01", "hola", "constructor", "s1", "n1-2", ""]) assert.equal(T.cubre(x), null, x)
assert.deepEqual([T.paga("n0"), T.paga("s0-1"), T.paga("l1"), T.paga("q1"), T.paga("x1"), T.paga("d1"), T.paga("rojo")], [35, 17, 11, 8, 5, 2, 1])
for (const h of [true, false]) {       // el paño: sin huecos encimados
    const C = T.casilleros(h); assert.equal(C.length, 49)
    for (const a of C) for (const b of C) if (a !== b) assert(a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y, a.id + b.id)
    for (const id of ids.filter(x => /^[sq]/.test(x) && !x.startsWith("s0"))) {    // la ficha queda entre sus números
        const L = T.cubre(id).map(n => T.centro("n" + n, h)), p = T.centro(id, h)
        assert(Math.abs(p.x - L.reduce((s, q) => s + q.x, 0) / L.length) < 1e-9 && Math.abs(p.y - L.reduce((s, q) => s + q.y, 0) / L.length) < 1e-9, id)
    }
}
for (const m of "nlqx") for (let n = 1; n <= 36; n++) { const x = T.alTocar(m, n, -1); assert(T.cubre(x.id).includes(n), m + n + " " + x.id) }
assert.equal(T.alTocar("s", 8, 5).id, "s5-8"); assert(T.alTocar("s", 8, -1).falta); assert(T.alTocar("s", 9, 5).error); assert(T.alTocar("l", 0, -1).error)
for (let s = 0; s <= 40000; s += 5) { const f = T.fichas(s); assert.equal(Object.keys(f).reduce((q, v) => q + v * f[v], 0), s) }
assert(T.VALORES.slice(0, 5).every(v => T.fichas(1000)[v] > 0))
// Una partida a mano
const nueva = (n, cpus) => { const e = M.nuevaPartida("ruleta", 10); for (let k = 0; k < n; k++) k < n - (cpus || 0) ? M.agregarJugador(R, e, "u" + k, "J" + k, false) : M.agregarCpu(R, e); assert.equal(M.aplicar(R, e, 0, { accion: "empezar" }), ""); return e }
const ha = (e, i, a) => M.aplicar(R, e, i, a)
let e = nueva(3)
assert.match(ha(e, 0, { accion: "girar" }), /no apostó nadie/)
assert.equal(ha(e, 1, { accion: "apostar", id: "n17", monto: 100 }), ""); assert.equal(ha(e, 1, { accion: "apostar", id: "rojo", monto: 50 }), ""); assert.equal(e.saldos[1], 850)
assert.match(ha(e, 1, { accion: "apostar", id: "n1", monto: 900 }), /alcanzan/); for (const m of [-5, 0, 3, "5", NaN]) assert.notEqual(ha(e, 1, { accion: "apostar", id: "n1", monto: m }), "")
assert.equal(ha(e, 2, { accion: "apostar", id: "negro", monto: 1000 }), ""); assert.match(ha(e, 1, { accion: "girar" }), /creó la mesa/)
assert.equal(ha(e, 0, { accion: "girar" }), ""); assert.match(ha(e, 1, { accion: "sacarTodo" }), /No va más/); e.giro.numero = 17
assert.equal(ha(e, 0, { accion: "pagar" }), ""); assert.deepEqual([...e.saldos], [1000, 4450, 2000]); assert.deepEqual([...e.netos], [0, 3450, 1000])
ha(e, 1, { accion: "repetir" }); assert.equal(T.apostado(e, 1), 150); ha(e, 1, { accion: "sacar", id: "n17" }); assert.equal(T.apostado(e, 1), 50)
ha(e, 2, { accion: "apostar", id: "rojo", monto: 2000 }); ha(e, 0, { accion: "girar" }); e.giro.numero = 0; ha(e, 0, { accion: "pagar" })
assert(e.fuera[2]); assert.equal(e.fase, "jugando"); assert.match(ha(e, 2, { accion: "apostar", id: "n1", monto: 5 }), /afuera/)
R.antesDePublicar(e); assert.equal(e.quedan, 600000); assert.match(ha(e, 0, { accion: "tiempo" }), /queda tiempo/)
reloj += 600001; ha(e, 1, { accion: "apostar", id: "n5", monto: 5 }); assert.equal(ha(e, 0, { accion: "tiempo" }), ""); assert(e.ultima); assert.equal(e.fase, "jugando")
ha(e, 0, { accion: "girar" }); ha(e, 0, { accion: "pagar" }); assert.equal(e.fase, "finPartida"); assert.equal(e.ganador, 1)
e = nueva(2); ha(e, 1, { accion: "retirarse" }); assert.equal(e.fase, "finPartida"); assert.equal(e.ganador, 0)
e = nueva(2); reloj += 600001; ha(e, 0, { accion: "tiempo" }); assert.match(e.resumen, /Empate/)
// Partidas entre compus: las fichas cierran siempre
let bolas = 0, fuera = 0
for (let v = 0; v < 300; v++) {
    e = nueva(2 + v % 7, 1 + v % 7)
    while (e.fase === "jugando") {
        const antes = e.saldos.map((s, i) => T.total(e, i)); assert.equal(ha(e, 0, { accion: "girar" }) || "", e.girando ? "" : "x"); assert.equal(ha(e, 0, { accion: "pagar" }), ""); bolas++; reloj += 40000
        if (e.fase === "jugando") e.saldos.forEach((s, i) => { assert.equal(T.total(e, i), antes[i] + e.netos[i]); assert(T.total(e, i) % 5 === 0 && s >= 0) })
    }
    fuera += e.fuera.filter(Boolean).length; assert(e.resumen)
}
console.log("Bien. Bolas:", bolas, "quedaron afuera:", fuera)
