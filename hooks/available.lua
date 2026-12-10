local util = require("util")

local cached_versions = nil

--- Return all available versions provided by this plugin.
--- @param ctx table
--- @return table
function PLUGIN:Available(ctx)
    if cached_versions ~= nil then
        return cached_versions
    end
    local versions = util.fetch_available()
    cached_versions = versions
    return versions
end
