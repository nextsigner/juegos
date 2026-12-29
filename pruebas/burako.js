// node pruebas/burako.js: reglas del Burako
const assert = require("assert"), cargar = require("./cargar")
const M = cargar(__dirname + "/../comun/Mesa.js"), B = cargar(__dirname + "/../burako/Burako.js"), R = B.reglas()
const ac = t => { const r = B.acomodar(t.split(" ")); return r ? r.fichas.join(" ") + "|" + r.tipo + "|" + (r.pura ? "pura" : "con " + r.fichas[r.com] + "=" + r.vale) : null }
const casos = {
    "r5a r3a r4a": "r3a r4a r5a|escalera|pura", "r1a r2a r3a": "r1a r2a r3a|escalera|pura", "r12a r1a r13a": "r12a r13a r1a|escalera|pura",
    "r13a r1a r2a": "r2a r13a r1a|escalera|con r2a=12", "r5a a5a m5a": "r5a a5a m5a|pierna|pura", "r5a r5b n5a": "r5a r5b n5a|pierna|pura",
    "r5a r7a ja": "r5a ja r7a|escalera|con ja=6", "r5a r6a ja": "r5a r6a ja|escalera|con ja=7", "r13a r1a ja": "ja r13a r1a|escalera|con ja=12",
    "r5a r6a r7a ja": "r5a r6a r7a ja|escalera|con ja=8", "r2a r3a r4a": "r2a r3a r4a|escalera|pura", "a2a r3a r4a": "r3a r4a a2a|escalera|con a2a=5",
    "r2a r2b r3a": "r2b r3a r2a|escalera|con r2a=4", "r2a a2a n2a": "r2a a2a n2a|pierna|pura", "r2a a2a ja": "r2a a2a ja|pierna|con ja=2",
    "r5a a5a n2a": "r5a a5a n2a|pierna|con n2a=5", "r2a r4a r5a": "r4a r5a r2a|escalera|con r2a=6", "r5a r6a": null, "r5a ja jb": null, "r5a r8a ja": null,
    "r5a a6a r7a": null, "r5a r5b r6a": null, "ja jb r2a": null, "r5a r6a r7a ja jb": null, "r3a r4a r5a ja n2a": null, "r1a r1b r2a": "r1a r1b r2a|pierna|con r2a=1" }
for (const k in casos) assert.equal(ac(k), casos[k], k + " -> " + ac(k))
const larga = ["r1a", ...Array.from({ length: 12 }, (_, k) => "r" + (k + 2) + "a"), "r1b"]
assert.equal(B.acomodar(larga).fichas.length, 14); assert(B.acomodar(larga).pura); assert.equal(B.acomodar(larga.concat("ja")), null)
assert.equal(new Set(B.todas()).size, 106)
assert.equal(B.suma(["ja", "r2a", "r1a", "r7a", "r8a"]), 100)

// Una mesa armada a mano
function mesa(n) { const e = M.nuevaPartida("burako", 3000); for (let k = 0; k < n; k++) M.agregarJugador(R, e, "u" + k, "J" + k, false); M.aplicar(R, e, 0, { accion: "empezar" }); return e }
const ha = (e, i, a) => M.aplicar(R, e, i, a)
let e = mesa(2); e.turno = 0; e.primera = true
assert.match(ha(e, 0, { accion: "descartar", ficha: e.manos[0][0] }), /Primero/); assert.match(ha(e, 1, { accion: "mazo" }), /no te toca/); assert.match(ha(e, 0, { accion: "pozo" }), /vacío/)
assert.equal(ha(e, 0, { accion: "mazo" }), ""); const f1 = e.tomada; assert.equal(ha(e, 0, { accion: "cambiar" }), ""); assert.deepEqual([...e.pozo], [f1]); assert.equal(e.manos[0].length, 12); assert.notEqual(ha(e, 0, { accion: "cambiar" }), "")
// Muerto directo
e.manos[0] = ["r3a", "r4a", "r5a"]; assert.equal(ha(e, 0, { accion: "bajar", fichas: ["r3a", "r4a", "r5a"] }), ""); assert.equal(e.manos[0].length, 11); assert.equal(e.turno, 0); assert(e.muertoTomado[0])
// Sin canasta no se puede cerrar
e.manos[0] = ["a3a", "a4a", "a5a", "n9a"]; assert.match(ha(e, 0, { accion: "bajar", fichas: ["a3a", "a4a", "a5a"] }), /falta una canasta/)
assert.match(ha(e, 0, { accion: "bajar", fichas: ["a3a", "a3a", "a3a"] }), /No tenés/); assert.match(ha(e, 0, { accion: "agregar", juego: 99, fichas: ["n9a"] }), /no es tuyo/)
// Canasta y cierre
e.manos[0] = ["r6a", "r7a", "r8a", "r9a", "n9a"]; assert.equal(ha(e, 0, { accion: "agregar", juego: 1, fichas: ["r6a", "r7a", "r8a", "r9a"] }), ""); assert(B.hayCanasta(e.juegos[0]))
e.manos[1] = ["ja", "r1b"]; assert.equal(ha(e, 0, { accion: "descartar", ficha: "n9a" }), ""); assert.equal(e.fase, "finMano")
assert.deepEqual({ ...e.detalle[0] }, { equipo: 0, fichas: 45, puras: 1, impuras: 0, cierre: 100, muerto: 0, enMano: 0, total: 345, acumulado: 345 })
assert.equal(e.detalle[1].total, -165)
// Muerto indirecto, y comodín que se corre
e = mesa(4); e.turno = 1; ha(e, 1, { accion: "mazo" }); e.manos[1] = ["r5a", "ja", "r7a", "r6a", "n9a"]
ha(e, 1, { accion: "bajar", fichas: ["r5a", "ja", "r7a"] }); ha(e, 1, { accion: "agregar", juego: 1, fichas: ["r6a"] }); assert.deepEqual([...e.juegos[1][0].fichas], ["r5a", "r6a", "r7a", "ja"])
assert.equal(ha(e, 1, { accion: "descartar", ficha: "n9a" }), ""); assert.equal(e.manos[1].length, 11); assert.equal(e.turno, 2); assert.equal(B.nombreEquipo(e, 1, 3), "J1 y vos")

// Partidas enteras entre compus: siempre tienen que estar las 106 fichas
const est = {}
for (let v = 0; v < 45; v++) {
    const n = 2 + v % 3; e = M.nuevaPartida("burako", 1500); for (let k = 0; k < n; k++) M.agregarCpu(R, e)
    ha(e, 0, { accion: "empezar" })
    const s = est[n] = est[n] || { partidas: 0, manos: 0, cierres: 0, canastas: 0, turnos: 0 }
    for (let p = 0; ; p++) {
        assert(p < 60000, "no termina " + e.puntos)
        const L = [].concat(...e.manos, ...e.muertos, e.mazo, e.pozo, ...e.juegos.map(J => [].concat(...J.map(j => j.fichas))))
        assert.equal(L.length, 106); assert.equal(new Set(L).size, 106)
        e.juegos.forEach(J => J.forEach(j => assert(B.acomodar(j.fichas))))
        if (e.fase !== "jugando") {
            s.manos++; if (e.detalle.some(d => d.cierre)) s.cierres++; s.canastas += e.detalle.reduce((q, d) => q + d.puras + d.impuras, 0)
            if (e.fase === "finPartida") { s.partidas++; break }
            assert.equal(ha(e, 0, { accion: "siguiente" }), ""); continue
        }
        B.vista(e, v % n); const a = B.cpu(e, e.turno); if (a.accion === "descartar") s.turnos++
        assert.equal(ha(e, e.turno, a), "", JSON.stringify(a))
    }
}
console.log("Bien.", JSON.stringify(est))
