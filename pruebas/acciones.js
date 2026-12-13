// Juega eligiendo al azar entre las acciones que ofrece vista() (lo que ve la pantalla)
// y verifica que las reglas las acepten. Uso: node pruebas/acciones.js escoba/Escoba.js
const cargar = require('./cargar')
const M = cargar(__dirname + '/../comun/Mesa.js')
const R = cargar(__dirname + '/../' + process.argv[2]).reglas()
let hechas = 0, rechazos = 0
for (let p = 0; p < 40; p++) {
  const n = R.MIN_JUGADORES + p % (R.MAX_JUGADORES - R.MIN_JUGADORES + 1)
  let e = M.nuevaPartida(R.JUEGO, R.LIMITES[0] || 0)
  for (let k = 0; k < n; k++) M.agregarJugador(R, e, 'h' + k, 'Humano' + k, false)
  M.aplicar(R, e, 0, { accion: 'empezar' })
  for (let s = 0; s < 3000 && e.fase !== 'finPartida'; s++) {
    if (e.fase === 'finMano') { if (R.SIN_FIN && s > 1500) break; M.aplicar(R, e, 0, { accion: 'siguiente' }); continue }
    const v = R.vista(e, e.turno)
    if (!v.acciones.length) throw new Error('sin acciones: ' + v.turno)
    const a = v.acciones[Math.floor(Math.random() * v.acciones.length)]
    const x = JSON.parse(JSON.stringify(a.accion))
    if (a.conSeleccion) {
      const mx = Math.min(a.maximo || 4, v.mano.length), cant = 1 + Math.floor(Math.random() * mx)
      x.cartas = v.mano.slice().sort(() => Math.random() - 0.5).slice(0, cant)
    }
    const err = M.aplicar(R, e, e.turno, x)
    if (err) { rechazos++; if (rechazos < 4) console.log('rechazo:', err, JSON.stringify(x)) }
    hechas++
  }
}
console.log(process.argv[2], 'acciones', hechas, 'rechazadas', rechazos)
