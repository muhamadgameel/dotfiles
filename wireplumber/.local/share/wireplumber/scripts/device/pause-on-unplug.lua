-- Pauses the media players when a plug is pulled from a sound card that plays: headphones,
-- or a screen with sound. linking/mpris-pause.lua, WirePlumber's own, does it for a device
-- that goes as a whole; here the card stays, and only one of its routes does.

local cutils = require("common-utils")
local mpris = Plugin.find("mpris")

local plugged = {} -- by card: the names of its outputs that had something in them

local function plays(card)
  for node in
    cutils.get_object_manager("node"):iterate({
      Constraint({ "media.class", "matches", "Audio/Sink", type = "pw-global" }),
      Constraint({ "device.id", "=", card, type = "pw-global" }),
    })
  do
    if node["state"] == "running" then
      return true
    end
  end
  return false
end

SimpleEventHook({
  name = "device/pause-on-unplug",
  interests = {
    EventInterest({
      Constraint({ "event.type", "=", "device-params-changed" }),
      Constraint({ "event.subject.param-id", "=", "EnumRoute" }),
    }),
  },
  execute = function(event)
    local device = event:get_subject()
    local card = device["bound-id"]
    local before, now, pulled = plugged[card] or {}, {}, false

    for param in device:iterate_params("EnumRoute") do
      local route = cutils.parseParam(param, "EnumRoute")
      if route and route.direction == "Output" then
        now[route.name] = route.available == "yes"
        pulled = pulled or (before[route.name] and route.available == "no")
      end
    end
    plugged[card] = now

    if pulled and plays(card) then
      for _, player in ipairs(mpris:call("get-players")) do
        mpris:call("pause", player["name"])
      end
    end
  end,
}):register()
