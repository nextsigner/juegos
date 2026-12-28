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
// Por internet
const E2 = new Function(fs.readFileSync(path.join(__dirname, "../comun/Enlace.js"), "utf8") + "\nreturn { SERVIDOR_INTERNET, nuevoCodigo, mesaInternet }")()
for (let i = 0; i < 200; i++) assert.match(E2.nuevoCodigo(), /^x[a-z0-9]{5}$/)
assert.equal(E2.mesaInternet("los-pibes", "x7k2p9"), "los-pibes-x7k2p9")
assert.equal(E2.mesaInternet("1-xaaaaa", "x7k2p9"), "1-x7k2p9")        // no se van sumando códigos
const ei = E.leer(E.crear("truco", [], 8765, "1-x7k2p9", { nombre: "Ana", noVidente: true }, E2.SERVIDOR_INTERNET))
assert.deepEqual(ei, { juego: "truco", servidor: E2.SERVIDOR_INTERNET, mesa: "1-x7k2p9", nombre: "Ana", noVidente: true })
assert.equal(E.elegir(ei.servidor, ["192.168.1.5"]), E2.SERVIDOR_INTERNET)
assert.ok(!E.esPropio(ei.servidor, ["192.168.1.5"]))
// Invitación publicada en el servidor de internet
const E3 = new Function(fs.readFileSync(path.join(__dirname, "../comun/Enlace.js"), "utf8") + "\nreturn { URL_INVITACION, esMia, leerInvitacion }")()
assert.match(E3.URL_INVITACION, /^https:\/\/[\w.-]+\/nota\/juegos$/)
assert.ok(E3.esMia("1-x7k2p9", ["", "x7k2p9"]))
assert.ok(!E3.esMia("1-x7k2p9", ["", "xaaaaa"]))
const nota = (texto, creada) => JSON.stringify({ texto, creada, segundos: 800 })
const enlaceInternet = E.crear("truco", [], 8765, "1-x7k2p9", { nombre: "Ana", noVidente: true }, E2.SERVIDOR_INTERNET)
assert.deepEqual(E3.leerInvitacion(nota(enlaceInternet, 5)).datos, ei)
assert.notEqual(E3.leerInvitacion(nota(enlaceInternet, 5)).clave, E3.leerInvitacion(nota(enlaceInternet, 6)).clave)
for (const t of ["", "<html>", "null", "{}", nota("hola", 1), nota(e, 1), nota(enlaceInternet.replace("unwatched", "otro"), 1)])
    assert.equal(E3.leerInvitacion(t), null, t)
// Invitación en las instrucciones de Runik: vale cualquier servidor
const E4 = new Function(fs.readFileSync(path.join(__dirname, "../comun/Enlace.js"), "utf8") + "\nreturn { leerInstruccion }")()
const li = "https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.3:8765&mesa=1&nombre=Pablin&novidente=1"
const i1 = E4.leerInstruccion({ id: "1", de: "Ricardo", enlace: li + " " })
assert.deepEqual([i1.de, i1.datos], ["Ricardo", { juego: "truco", servidor: "192.168.1.3:8765", mesa: "1", nombre: "Pablin", noVidente: true }])
assert.notEqual(i1.clave, E4.leerInstruccion({ id: "2", de: "Ricardo", enlace: li }).clave)
assert.equal(E4.leerInstruccion({ enlace: li }).de, "Alguien")
for (const x of [undefined, null, "x", {}, { de: "Ricardo" }, { enlace: "https://youtu.be/abc" }]) assert.equal(E4.leerInstruccion(x), null)
console.log("enlace: bien")
