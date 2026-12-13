// Prueba que en el jodete el 4 no salta a nadie: después de un 4 le toca al siguiente
const cargar=require('./cargar');const J=cargar(''+__dirname+'/../jodete/Jodete.js')
let fallas=0, probadas=0
for (const n of [2,3,4]) for (let t=0;t<3000;t++){
  let e=J.nuevaPartida(100); for(let k=0;k<n;k++) J.agregarJugador(e,'u'+k,'J'+k,true); J.aplicar(e,0,{accion:'empezar'})
  for(let s=0;s<200&&e.fase==='jugando';s++){
    const i=e.turno, a=J.jugadaCpu(e,i)
    const sentido=e.sentido, antes=e.manos[i].length
    J.aplicar(e,i,a)
    if(a.accion==='jugar'&&J.numero(a.carta)===4&&e.fase==='jugando'&&antes>1){ probadas++
      const esperado=((i+sentido)%n+n)%n
      if(e.turno!==esperado && !(antes===2)) {fallas++; if(fallas<3)console.log('FALLA',n,i,e.turno,esperado,e.historial.slice(-2))}
    }
  }
}
console.log('jugadas de 4 probadas',probadas,'fallas',fallas)
