local util = require("util")

--- Return all available versions provided by this plugin.
--- @param ctx table
--- @return table
function PLUGIN:Available(ctx)
    if type(ctx) == "table" and type(ctx.args) == "table" then
        for _, arg in ipairs(ctx.args) do
            if arg == "--no-cache" and type(RUNTIME) == "table" and type(RUNTIME.pluginDirPath) == "string" then
                os.remove(RUNTIME.pluginDirPath .. "/.available.cache")
                break
            end
        end
    end
    return util.fetch_available()
end
