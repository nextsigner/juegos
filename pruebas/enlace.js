// Prueba del enlace de la mesa (comun/Enlace.js): node pruebas/enlace.js
const fs = require("fs"), path = require("path"), assert = require("assert")
const E = new Function(fs.readFileSync(path.join(__dirname, "../comun/Enlace.js"), "utf8") + "\nreturn { crear, limpiarNombre, modo, leer, elegir, esPropio }")()

const e = E.crear("truco", ["127.0.0.1", "192.0.0.4", "10.20.30.40", "192.168.1.50"], 8765, "los-pibes")
assert.equal(e, "https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.50:8765,10.20.30.40:8765&mesa=los-pibes")
const esperado = { juego: "truco", servidor: "192.168.1.50:8765,10.20.30.40:8765", mesa: "los-pibes", nombre: "", noVidente: null }
assert.deepEqual(E.leer(e), esperado)
assert.deepEqual(E.leer("Ana creó un servidor de Truco. Mesa: los-pibes\n" + e + "\n"), esperado)   // mensaje entero
assert.equal(E.crear("truco", [], 8765, "1"), "")
for (const t of ["", null, "hola", "192.168.1.50", "https://github.com/nextsigner/juegos", "https://youtu.be/abc?juego=truco&servidor=1.1.1.1",
                 "https://github.com/nextsigner/juegos?juego=truco", "https://github.com/nextsigner/juegos?juego=truco&servidor=a/b"])
    assert.equal(E.leer(t), null, String(t))
assert.equal(E.elegir(esperado.servidor, ["192.168.1.77"]), "192.168.1.50:8765")
assert.equal(E.elegir(esperado.servidor, ["10.20.30.9"]), "10.20.30.40:8765")
assert.equal(E.elegir("ws://192.168.1.12:8765", []), "ws://192.168.1.12:8765")
assert.ok(E.esPropio(esperado.servidor, ["192.168.1.50"]))
assert.ok(!E.esPropio(esperado.servidor, ["192.168.1.5", "192.0.0.4"]))
// Con invitado
for (const [nombre, noVidente] of [["José & Ana", true], ["Nico", false], ["Ñandú 100%=?#", true]]) {
    const d = E.leer("Mensaje\n" + E.crear("jodete", ["192.168.1.50"], 8765, "1", { nombre, noVidente }))
    assert.deepEqual([d.juego, d.mesa, d.nombre, d.noVidente], ["jodete", "1", nombre, noVidente])
}
assert.equal(E.limpiarNombre("  Ana   María  "), "Ana María")
assert.equal(E.limpiarNombre(undefined), "")
encodeURIComponent(E.limpiarNombre("a".repeat(19) + "😀"))      // no tiene que fallar
assert.equal(E.modo(undefined), null)
console.log("enlace: bien")
