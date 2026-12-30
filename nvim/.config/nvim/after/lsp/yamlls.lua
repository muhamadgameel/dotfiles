return {
  settings = {
    yaml = {
      -- schemastore.nvim supplies the catalogue, so the server's own is off
      schemaStore = { enable = false, url = '' },
    },
  },
  before_init = function(_, config)
    config.settings.yaml.schemas = require('schemastore').yaml.schemas()
  end,
}
