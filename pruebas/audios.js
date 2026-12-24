// node pruebas/audios.js: comun/AudioMesa.qml con un micrófono, un parlante y un wsrun de mentira
const fs = require('fs'), path = require('path'), vm = require('vm'), assert = require('assert')
const Enlace = require('./cargar')(path.join(__dirname, '../comun/Enlace.js'))
assert.deepStrictEqual([...Enlace.basesAudio('192.168.1.12:8765')], ['http://192.168.1.12:8766', Enlace.SERVIDOR_INTERNET.replace('wss', 'https')])
assert.deepStrictEqual([...Enlace.basesAudio('ws://192.168.1.12')][0], 'http://192.168.1.12:8766')
assert.strictEqual(Enlace.basesAudio(Enlace.SERVIDOR_INTERNET).length, 1)
assert.strictEqual(Enlace.basesAudio('').length, 1)

const src = fs.readFileSync(path.join(__dirname, '../comun/AudioMesa.qml'), 'utf8')
const funciones = src.match(/^    function (?:.*\}$|[\s\S]*?^    \})/mg).join('\n')
const tSonar = src.match(/id: tSonar\s+onTriggered: (\{[\s\S]*?\n        \})\n/)[1]
const senal = () => { const L = []; const f = (...x) => L.forEach(g => g(...x)); f.connect = g => L.push(g); return f }
const servidor = new Map()
let serie = 0
function celular(uid, vision, op = {}) {
    const c = { console: { log() {} }, JSON, Math, Date, Number, String, RegExp, encodeURI, decodeURIComponent, Enlace,
        juego: 'truco', enRed: true, conectado: true, servidor: '', uid, nombre: 'Jugador ' + uid, vision, base: '', estado: '',
        sonando: false, restan: 30, maximo: 30, nombrePlugin: 'runik-audio-record-plugin', grabador: null, mezcla: null, red: null,
        problema: '', esperandoPlugin: [], pedidos: {}, pantallaAntes: false, cola: [], parlante: null, empezoASonar: false, ultimo: '',
        aSonar: '', anunciado: 0, pendientes: [], cartel: '', intento: 0, esperandoBase: [], voz: [], mandados: [], borrados: [], sono: [],
        Qt: { resolvedUrl: () => 'file:///sdcard/Documents/runik/juegos-main/comun/', createQmlObject: crear },
        unik: { deleteFile: f => c.borrados.push(f), cpFile: (a, b) => { c.copia = b } },
        dispositivo: { pantallaEncendida: false, vibrar() {} },
        plugins: { cargar: () => !op.sinPlugin, version: () => op.version || '1.12.0', instalar() { c.instalando = true } } }
    for (const t of ['tCartel', 'tBase', 'tIntro', 'tSonar', 'tTope']) c[t] = { running: false, interval: 0, restart() { this.running = true }, stop() { this.running = false } }
    Object.defineProperty(c, 'ocupado', { get: () => c.estado === 'preparando' || c.estado === 'grabando' })
    Object.defineProperty(c, 'disponible', { get: () => c.enRed && c.base !== '' })
    c.dijo = t => { if (!c.retener(t)) c.voz.push(t) }
    c.enviar = o => c.mandados.push(o)
    c.a = c
    function crear(q) {
        const o = {}
        if (/ AudioRecord \{/.test(q)) {
            Object.assign(o, { grabando: false, duracion: 0, grabandoChanged: senal(), duracionChanged: senal(), guardado: senal(), fallo: senal(),
                grabar(f) { o.f = f; if (op.sinPermiso) { o.fallo('Sin permiso'); return } o.grabando = true; o.grabandoChanged() },
                pasar(ms) { o.duracion = ms; o.duracionChanged() },
                detener() { if (!o.grabando) return; o.grabando = false; o.grabandoChanged(); o.guardado(o.f, o.duracion) } })
        } else if (/Multipista/.test(q)) {
            Object.assign(o, { cargada: senal(), noCargada: senal(), exportada: senal(), limpiar() {},
                agregar() { op.sinMp3 ? o.noCargada(1, 'x') : o.cargada(1, 1) }, exportar(f) { o.exportada(f, true) } })
        } else if (/Transferencia/.test(q)) {
            let n = 0
            Object.assign(o, { terminado: senal(), hechos: [], pedir(m, url, cab, subir, bajar) {
                const id = ++n; o.hechos.push([m, url, subir])
                c.despues = () => {
                    if (op.caido) { o.terminado(id, 0, '', 'x'); return }
                    if (m === 'PUT') {
                        const nom = '20261224-10441' + (serie % 10) + '_truco_' + (serie++).toString(16).padStart(12, '0') + url.slice(url.lastIndexOf('.'))
                        servidor.set(nom, 1); o.terminado(id, 200, JSON.stringify({ nombre: nom }), '')
                    } else o.terminado(id, servidor.has(url.slice(url.lastIndexOf('/') + 1)) ? 200 : 404, '', '')
                }
                return id } })
        } else Object.assign(o, { playing: false, playingChanged: senal(), errorOccurred: senal(), source: '',
            play() { c.sono.push(o.source); o.playing = true; o.playingChanged() }, stop() { if (o.playing) { o.playing = false; o.playingChanged() } } })
        return o
    }
    vm.createContext(c)
    vm.runInContext(funciones + '\nfunction suena() ' + tSonar, c)
    c.terminarBase('https://pc')
    return c
}
// No vidente graba y envía; mientras graba no se le habla encima
const ana = celular('ana', true), beto = celular('beto', true), caro = celular('caro', false)
assert(ana.red, 'el plugin se prepara antes de tocar el botón')
ana.tocar(); assert.strictEqual(ana.estado, 'preparando'); assert(/vibración/.test(ana.voz.at(-1)))
assert(ana.guardar('Te toca jugar'))
ana.terminar(); assert.strictEqual(ana.estado, 'preparando', 'todavía no graba: no se envía')
ana.grabar(); assert.strictEqual(ana.estado, 'grabando'); assert(ana.dispositivo.pantallaEncendida)
const antes = ana.voz.length; ana.dijo('Beto tiró el 4'); assert.strictEqual(ana.voz.length, antes)
ana.grabador.pasar(29900); assert.strictEqual(ana.estado, 'grabando'); assert.strictEqual(ana.restan, 1)
ana.grabador.pasar(30000); assert.strictEqual(ana.estado, 'enviando', 'a los 30 segundos se envía solo'); assert(!ana.dispositivo.pantallaEncendida)
assert(ana.voz.at(-1).startsWith('Enviando el audio') && /Te toca/.test(ana.voz.at(-1)) && /Beto tiró/.test(ana.voz.at(-1)))
assert(ana.red.hechos[0][1].endsWith('/juegos/audio/truco.mp3'))
ana.despues(); assert.strictEqual(ana.estado, ''); assert.strictEqual(ana.mandados.length, 1)
assert(ana.copia.startsWith('/sdcard/Documents/runik/juegos/audios/2026'))
// Los demás lo escuchan solos; el que lo mandó no
const m = JSON.parse(JSON.stringify(ana.mandados[0]))
ana.recibir(m); assert(!ana.sonando)
for (const o of [beto, caro]) {
    o.recibir(m); o.recibir(m); assert(o.sonando); assert.strictEqual(o.cola.length, 0)
    assert(o.guardar('Ana cantó truco'))
    o.despues(); assert(o.tSonar.running); o.suena()
    assert.strictEqual(o.sono.length, 1); assert(o.sono[0].startsWith('file:///sdcard/Documents/runik/juegos/audios/'))
    o.parlante.stop(); assert(!o.sonando); assert.strictEqual(o.voz.at(-1), 'Ana cantó truco')
}
assert.strictEqual(beto.voz[0], 'Audio de Jugador ana'); assert.strictEqual(caro.cartel, '')
// Nombres raros no se aceptan
for (const x of ['../../x.mp3', 'http://malo/x.mp3', null, '20261224-104400_truco_zz.mp3']) { beto.recibir({ uid: 'z', audio: x }); assert(!beto.sonando) }
// Cancelar borra lo grabado y no manda nada
caro.tocar(); assert.strictEqual(caro.estado, 'grabando', 'los videntes graban enseguida')
caro.recibir({ ...m, audio: m.audio.replace(/0\.mp3/, 'a.mp3') }); assert(!caro.sonando, 'no suena mientras graba')
caro.grabador.pasar(5000); caro.cancelar(); assert.strictEqual(caro.mandados.length, 0); assert.strictEqual(caro.borrados.length, 1)
assert(caro.sonando, 'y ahora sí'); caro.finSonido('')
// Muy corto, sin permiso, sin mp3, PC apagada, y salir de la mesa mientras se envía
caro.tocar(); caro.grabador.pasar(200); caro.terminar(); assert(/muy corto/.test(caro.cartel)); assert.strictEqual(caro.estado, '')
let d = celular('d', false, { sinPermiso: true }); d.tocar(); assert(/Sin permiso/.test(d.cartel)); assert.strictEqual(d.estado, '')
for (const op of [{ sinMp3: true }, { version: '1.3.0' }]) {
    d = celular('d', false, op); d.tocar(); d.grabador.pasar(3000); d.terminar(); assert(d.red.hechos[0][1].endsWith('.wav')); d.despues(); assert.strictEqual(d.mandados.length, 1)
}
d = celular('d', false, { caido: true }); d.tocar(); d.grabador.pasar(3000); d.terminar(); d.despues()
assert(/PC no contesta/.test(d.cartel)); assert.strictEqual(d.base, ''); assert(!d.disponible); assert.strictEqual(d.mandados.length, 0)
d = celular('d', false); d.tocar(); d.grabador.pasar(3000); d.terminar(); d.estado = ''; d.despues(); assert.strictEqual(d.mandados.length, 0)
// Runik viejo o plugin sin descargar: no graba, pero escucha igual
d = celular('d', false, { sinPlugin: true }); assert(d.instalando); d.recibir(m); d.suena(); assert(d.sono[0].startsWith('https://pc/juegos/audio/'))
console.log('audios: bien')
