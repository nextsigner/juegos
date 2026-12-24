// Uso: node pruebas/truco_compu.js [partidas]
// La computadora del truco: partidas enteras contra uno que hace cualquier cosa permitida, y que no espíe
const cargar = require('./cargar')
const T = cargar(__dirname + '/../truco/Truco.js'), C = cargar(__dirname + '/../truco/Compu.js')
const N = +process.argv[2] || 200
const al = L => L[Math.floor(Math.random() * L.length)]
function cualquiera(e, i) {
  let L = T.accionesPosibles(e, i).filter(a => a.accion !== 'mazo' || Math.random() < 0.1)
  if (T.puedeJugar(e, i)) for (let k = 0; k < 2; k++) L = L.concat(e.cartas[i].map(c => ({ accion: 'jugar', carta: c })))
  const a = al(L)
  return a.accion === 'mentir' ? { accion: 'tantos', valor: al(a.valores) } : a
}
// Una persona prudente: juega la más alta que gana o la más baja, y canta y quiere con cartas
function prudente(e, i) {
  const A = T.accionesPosibles(e, i), hay = x => A.find(a => a.accion === x), t = T.envidoDe(e.iniciales[i])
  const f = Math.max(0, ...e.iniciales[i].map(T.jerarquia)), p = e.pendiente
  if (hay('mostrar')) return hay('mostrar')
  if (hay('siguiente')) return hay('siguiente')
  if (hay('flor')) return hay('flor')
  if (p && p.tipo === 'tantos') return hay('tantos') || hay('sonbuenas')
  if (p && p.tipo === 'flor') return hay('achico') || hay('noquiero')
  if (p && p.tipo === 'envido') return hay(t >= 27 ? 'quiero' : 'noquiero')
  if (hay('envido') && t >= 27) return { accion: 'envido', canto: 'envido' }
  if (p) return hay(f >= 10 ? 'quiero' : 'noquiero')
  if (hay('truco') && f >= 12 && e.truco.valor === 1) return hay('truco')
  const n = e.bazas.length, suya = e.jugadas[1 - i][n], L = e.cartas[i].slice().sort((a, b) => T.jerarquia(a) - T.jerarquia(b))
  return { accion: 'jugar', carta: suya ? (L.find(c => T.jerarquia(c) > T.jerarquia(suya)) || L[0]) : L[L.length - 1] }
}
let peor = 0
function partida(rival, meta, flor, faltas) {
  let e = T.nuevaPartida(meta, flor, faltas)
  T.agregarJugador(e, 'yo', 'Ana'); T.agregarJugador(e, C.UID, C.NOMBRE)
  for (let s = 0; s < 5000; s++) {
    e = JSON.parse(JSON.stringify(e))
    if (e.fase === 'finPartida') return e.ganador
    let i = 0, a
    if (C.leToca(e)) { const t0 = Date.now(); i = 1; a = C.jugada(e); peor = Math.max(peor, Date.now() - t0) }
    else if (T.accionesPosibles(e, 0).length || T.puedeJugar(e, 0)) a = rival(e, 0)
    else throw new Error('nadie puede seguir: ' + JSON.stringify(e))
    const err = T.aplicar(e, i, a)
    if (err) throw new Error((i ? 'compu: ' : 'rival: ') + err + ' ' + JSON.stringify(a) + '\n' + e.historial.slice(-6).join('\n'))
    if (process.env.V) console.log(e.aviso.texto)
  }
  throw new Error('no termina')
}
for (const [n, f] of [['cualquiera', cualquiera], ['prudente', prudente]]) {
  let g = 0
  for (let k = 0; k < N; k++) g += partida(f, k % 2 ? 15 : 30, k % 4 > 1, k % 3 ? 2 : 1)
  console.log('contra ' + n + ': la compu ganó ' + g + ' de ' + N)
}
// Que no espíe: con otras cartas tapadas del rival y el mismo azar, hace lo mismo
const vm = require('vm'), M = C.Math, real = M.random
let distintas = 0, vistas = 0
for (let k = 0; k < N * 5; k++) {
  const e = T.nuevaPartida(30, k % 2 === 0, 2)
  T.agregarJugador(e, 'yo', 'Ana'); T.agregarJugador(e, C.UID, C.NOMBRE)
  for (let s = 0; s < k % 6 && e.fase === 'jugando'; s++) T.aplicar(e, C.leToca(e) ? 1 : 0, C.leToca(e) ? C.jugada(e) : cualquiera(e, 0))
  if (e.fase !== 'jugando' || !C.leToca(e)) continue
  const o = JSON.parse(JSON.stringify(e)), usadas = e.iniciales[1].concat(e.jugadas[0])
  o.cartas[0] = T.mezclar(T.mazo().filter(c => usadas.indexOf(c) < 0)).slice(0, o.cartas[0].length)
  o.iniciales[0] = o.jugadas[0].concat(o.cartas[0])
  const con = x => { let z = k + 1; M.random = T.Math.random = () => (z = (z * 16807) % 2147483647) / 2147483647; const a = JSON.stringify(C.jugada(x)); M.random = T.Math.random = real; return a }
  vistas++; if (con(e) !== con(o)) distintas++
}
if (distintas) throw new Error('la compu mira las cartas del rival: ' + distintas + ' de ' + vistas)
console.log('no espía (' + vistas + ' situaciones). Jugada más lenta: ' + peor + ' ms')
