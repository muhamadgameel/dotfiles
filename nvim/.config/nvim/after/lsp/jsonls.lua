return {
  settings = { json = { validate = { enable = true } } },
  -- The catalogue is large, so it is read when the server starts.
  before_init = function(_, config)
    config.settings.json.schemas = require('schemastore').json.schemas()
  end,
}
