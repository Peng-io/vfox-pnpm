local removed_paths = {}
local orig_remove = os.remove
os.remove = function(path)
    table.insert(removed_paths, path)
    return true
end

local test = require("vfox.test")

local call_count = 0
local plugin = test.load({
    os = "windows",
    arch = "amd64",
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            call_count = call_count + 1
            local ver = (call_count == 1) and "12.28.0" or "12.29.0"
            return {
                status_code = 200,
                body = '{"latest":"' .. ver .. '"}',
                headers = {},
            }
        end
        return { status_code = 200, body = "[]", headers = {} }
    end,
})

local first = plugin:Available({})
assert(#first == 1 and first[1].version == "12.28.0", "first call should return 12.28.0")
assert(#removed_paths == 0, "plain Available must not remove .available.cache")

local second = plugin:Available({ args = { "--no-cache" } })
assert(#second == 1 and second[1].version == "12.29.0", "Available must not serve stale module-level cache")
assert(#removed_paths == 1, "expected --no-cache to remove .available.cache")
assert(
    removed_paths[1] == RUNTIME.pluginDirPath .. "/.available.cache",
    "unexpected removed cache path: " .. tostring(removed_paths[1])
)

os.remove = orig_remove
