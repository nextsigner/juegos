// El dato para entrar a una mesa: un enlace de Juegos en una sola línea.
//   https://github.com/nextsigner/juegos?param=git&juego=truco&servidor=192.168.1.50:8765&mesa=1
// Lo manda PushOver.qml al crear un servidor y lo lee main.qml del portapapeles.
// Es el mismo enlace que entiende Runik al compartirlo. Si el celular que es servidor
// tiene varias IPs van todas en "servidor", separadas por comas, y el que se une elige.
// Si se definió un invitado lleva además "nombre" y "novidente" (1 o 0): el que entra con ese
// enlace juega con ese nombre y ve esa versión del juego, sin importar lo que tenga guardado.

// Versión de Juegos: se ve en el menú y viaja en los mensajes. Cambiarla en cada subida a main.
var VERSION = "28/12/2026 - 1"

// Servidor para jugar por internet: el jsonwss de juegos de la PC, publicado con ngrok.
// Lo usa "Invitar a alguien que está fuera de casa" en todos los juegos. Si cambia la dirección, se cambia solo acá.
var SERVIDOR_INTERNET = "wss://unwatched-playset-appraiser.ngrok-free.dev"

// Nota temporal de ese mismo jsonwss, por HTTP: ahí queda el enlace de la última mesa por internet
// mientras espera al invitado. La escribe PushOver.qml y la lee main.qml al empezar.
var URL_INVITACION = SERVIDOR_INTERNET.replace(/^ws/, "http") + "/nota/juegos"

// Ese servidor lo comparten todos los que tienen Juegos: a la mesa se le agrega un código propio de
// cada celular ("x" y 5 letras o números), así dos mesas "1" de distintas personas no se mezclan.
function nuevoCodigo() { let c = ""; while (c.length < 5) c += Math.random().toString(36).slice(2); return "x" + c.slice(0, 5) }
function mesaInternet(mesa, codigo) { return (mesa.replace(/(-x[a-z0-9]{5})+$/, "") || "1") + "-" + codigo }

// ¿La mesa por internet la creó este celular? codigos: los de cada juego en este celular
function esMia(mesa, codigos) { return codigos.some(c => c !== "" && String(mesa).endsWith("-" + c)) }

// Lo que contestó URL_INVITACION -> {clave, datos} o null. Solo vale si la mesa está en el
// servidor de internet de Juegos: un enlace a otro servidor no se abre solo.
function leerInvitacion(respuesta) {
    let o
    try { o = JSON.parse(respuesta) } catch (e) { return null }
    if (!o || typeof o.texto !== "string") return null
    let d = leer(o.texto)
    if (!d || d.servidor !== SERVIDOR_INTERNET) return null
    return { clave: o.creada + " " + o.texto, datos: d }
}

// La invitación que viene en instrucciones.json de Runik: {"de": "Ricardo", "enlace": "https://...", "id": "1"}
// -> {clave, de, datos} o null. clave: para no volver a preguntar por la misma. Con otro "id" es otra invitación.
// El servidor puede ser cualquiera, porque siempre se pregunta antes de entrar.
function leerInstruccion(inv) {
    if (!inv || typeof inv !== "object") return null
    let d = leer(inv.enlace)
    if (!d) return null
    return { clave: String(inv.id === undefined ? "" : inv.id) + " " + String(inv.enlace).trim(),
             de: limpiarNombre(inv.de) || "Alguien", datos: d }
}

// Qué pasó con URL_INVITACION, para mostrarlo. "" si contestó bien
function explicar(estado, respuesta) {
    if (estado === 200) return ""
    if (estado === 0) return "No hay conexión con el servidor de internet"
    if (estado === 426) return "El jsonwss de la PC tiene una versión vieja: hay que actualizarlo y reiniciarlo"
    if (estado === 404 && String(respuesta).indexOf("no hay nota") >= 0) return "No hay ninguna invitación por ahora"
    if (estado === 404) return "ngrok está apagado en la PC"
    if (estado === 502) return "ngrok está prendido, pero el jsonwss de juegos está apagado en la PC"
    return "El servidor contestó con el error " + estado
}

var BASE = "https://github.com/nextsigner/juegos"

// Primero las IPs de Wi-Fi (192.168.x.x), al final las demás (datos móviles, etc.).
// 192.0.0.x es interna de los datos móviles y se repite en todos los celulares: no sirve.
function ordenarIps(ips) {
    function peso(ip) { return ip.indexOf("192.168.") === 0 ? 0 : /^172\.(1[6-9]|2\d|3[01])\./.test(ip) ? 1 : ip.indexOf("10.") === 0 ? 2 : 3 }
    return ips.filter(ip => /^\d+\.\d+\.\d+\.\d+$/.test(ip) && ip.indexOf("127.") !== 0 && ip.indexOf("192.0.0.") !== 0)
              .sort((a, b) => peso(a) - peso(b))
}

// Hasta 20 letras, sin espacios de más (ni un emoji cortado por la mitad)
function limpiarNombre(t) { return String(t || "").replace(/\s+/g, " ").trim().slice(0, 20).replace(/[\uD800-\uDBFF]$/, "").trim() }

// El enlace, o "" si no hay ninguna IP. invitado: {nombre, noVidente} o null.
// servidor: dirección completa (por internet); si no está, se arma con las IPs del celular
function crear(juego, ips, puerto, mesa, invitado, servidor) {
    let L = servidor ? [servidor] : ordenarIps(ips).map(ip => ip + ":" + puerto)
    if (!L.length) return ""
    return BASE + "?param=git&juego=" + juego + "&servidor=" + L.join(",")
         + "&mesa=" + encodeURIComponent(mesa)
         + (invitado ? "&nombre=" + encodeURIComponent(invitado.nombre) + "&novidente=" + (invitado.noVidente ? "1" : "0") : "")
}

// "1" -> true, "0" -> false, otra cosa -> null (no se definió: se usa el modo de cada celular)
function modo(v) {
    v = String(v === undefined || v === null ? "" : v).trim().toLowerCase()
    return v === "1" || v === "true" ? true : v === "0" || v === "false" ? false : null
}

// Busca el enlace en cualquier parte del texto. Devuelve {juego, servidor, mesa, nombre, noVidente} o null
function leer(texto) {
    let m = /https?:\/\/github\.com\/nextsigner\/juegos\/?\?(\S+)/i.exec(String(texto || ""))
    if (!m) return null
    let p = {}
    for (let par of m[1].split("&")) {
        let k = par.indexOf("=")
        if (k <= 0) continue
        try { p[par.slice(0, k).toLowerCase()] = decodeURIComponent(par.slice(k + 1)).trim() } catch (e) {}
    }
    if (!p.juego || !p.servidor) return null
    for (let s of p.servidor.split(",")) if (!/^(wss?:\/\/)?[\w.-]+(:\d+)?$/i.test(s)) return null
    return { juego: p.juego.toLowerCase(), servidor: p.servidor, mesa: p.mesa || "1",
             nombre: limpiarNombre(p.nombre), noVidente: modo(p.novidente) }
}

function ipDe(servidor) { return servidor.trim().replace(/^wss?:\/\//i, "").replace(/:\d+$/, "") }

// ¿El servidor es este mismo celular? Se mira la primera IP, la de la red Wi-Fi
function esPropio(servidor, misIps) { return misIps.indexOf(ipDe(servidor.split(",")[0])) >= 0 }

// De varias direcciones, la que está en la misma red que este celular; si no, la primera
function elegir(servidor, misIps) {
    let L = servidor.split(",").map(s => s.trim()).filter(s => s !== "")
    let red = ip => ip.split(".").slice(0, 3).join(".")
    for (let s of L) if (misIps.some(ip => red(ip) === red(ipDe(s)))) return s
    return L.length ? L[0] : ""
}

// Pantalla de inicio de un juego cuando se eligió jugar con otra persona: primero unirse e invitar,
// y contra la computadora al final
function primeroPersonas(L) {
    var arriba = ["unirme", "propio", "json"]
    return L.filter(function (x) { return arriba.indexOf(x.clave) >= 0 })
        .concat(L.filter(function (x) { return arriba.indexOf(x.clave) < 0 && x.clave !== "solo" }))
        .concat(L.filter(function (x) { return x.clave === "solo" }))
}

// ---------- Audios de la mesa (comun/AudioMesa.qml) ----------
// Dónde puede estar wsrun: en la misma PC que el jsonwss de la mesa (puerto 8766), o por internet, con ngrok
var PUERTO_WSRUN = 8766
function basesAudio(servidor) {
    let L = [], s = String(servidor || "").trim().replace(/\/+$/, "")
    if (/^wss:\/\//.test(s)) L.push("https://" + s.slice(6).split("/")[0])
    else if (s !== "") L.push("http://" + s.replace(/^ws:\/\//, "").split("/")[0].replace(/:\d+$/, "") + ":" + PUERTO_WSRUN)
    let internet = SERVIDOR_INTERNET.replace(/^ws/, "http")
    if (L.indexOf(internet) < 0) L.push(internet)
    return L
}
// El nombre lo pone wsrun. Llega de otro celular: solo se acepta con esta forma
function audioValido(n) { return typeof n === "string" && /^\d{8}-\d{6}_[a-z]{1,20}_[0-9a-f]{12}\.(mp3|wav)$/.test(n) }
