// Carga un .js de QML (.pragma library / .import) en node
const fs = require('fs'), path = require('path'), vm = require('vm')
const cache = {}
function cargar(f) {
  f = path.resolve(f)
  if (cache[f]) return cache[f]
  let src = fs.readFileSync(f, 'utf8')
  const ctx = { console, Math, JSON }
  vm.createContext(ctx)
  src = src.replace(/^\.pragma.*$/m, '').replace(/^\.import\s+"([^"]+)"\s+as\s+(\w+).*$/mg, (m, p, n) => {
    ctx[n] = cargar(path.join(path.dirname(f), p)); return ''
  })
  vm.runInContext(src, ctx, { filename: f })
  cache[f] = ctx
  return ctx
}
module.exports = cargar
