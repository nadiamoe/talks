const { deflateSync } = require('zlib')

const krokiLangs = [
  'mermaid',
]

const entrypoint = process.env.KROKI_ENDPOINT || 'http://localhost:8081/'

const marpKrokiPlugin = (md) => {
  const { fence } = md.renderer.rules

  md.renderer.rules.fence = (tokens, idx, options, env, self) => {
    const info = md.utils.unescapeAll(tokens[idx].info).trim()

    if (info) {
      const [lang] = info.split(/(\s+)/g)

      if (krokiLangs.includes(lang)) {
        const data = deflateSync(tokens[idx].content).toString('base64url')

        return `<img src="${entrypoint}${lang}/svg/${data}?theme=dark&font-family=Fira+Sans">`
      }
    }

    return fence.call(self, tokens, idx, options, env, self)
  }
}

module.exports = marpKrokiPlugin
