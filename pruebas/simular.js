// Uso: node pruebas/simular.js escoba/Escoba.js [partidas] [jugadores]
// Simula partidas entre compus para cada juego
const cargar = require('./cargar')
const M = cargar(''+__dirname+'/../comun/Mesa.js')
const juego = process.argv[2], veces = +process.argv[3] || 50, nj = +process.argv[4] || 0
const R = cargar(__dirname + '/../' + juego).reglas()
let pasos = 0, fins = 0
for (let v = 0; v < veces; v++) {
  const n = nj || (R.MIN_JUGADORES + v % (R.MAX_JUGADORES - R.MIN_JUGADORES + 1))
  let e = M.nuevaPartida(R.JUEGO, R.LIMITES.length ? R.LIMITES[0] : 0)
  for (let k = 0; k < n; k++) M.agregarCpu(R, e)
  let err = M.aplicar(R, e, 0, { accion: 'empezar' }); if (err) throw err
  let manos = 0
  for (let s = 0; s < 20000; s++) {
    e = JSON.parse(JSON.stringify(e))       // como viaja por la red
    if (e.fase === 'finMano') { manos++; M.aplicar(R, e, 0, { accion: 'siguiente' }); continue }
    if (e.fase === 'finPartida') { fins++; break }
    for (let y = 0; y < n; y++) R.vista(e, y)
    R.vista(e, -1)
    const a = R.cpu(e, e.turno)
    if (!a) throw new Error('cpu sin jugada ' + JSON.stringify(e).slice(0, 500))
    const err = M.aplicar(R, e, e.turno, a)
    if (err) throw new Error('error ' + err + ' ' + JSON.stringify(a) + '\n' + e.historial.slice(-5).join('\n'))
    pasos++
    if (process.env.V) console.log(e.aviso.texto)
  }
  if (e.fase !== 'finPartida' && !R.SIN_FIN) console.log('no terminó', n, e.fase, manos, e.puntos)
}
console.log(juego, 'ok, partidas terminadas', fins, 'pasos', pasos)
