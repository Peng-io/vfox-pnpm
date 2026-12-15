local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "amd64",
})

local dir = RUNTIME.pluginDirPath .. "/tests/fixtures/post_win"
local target = dir .. "/pnpm.exe"

os.remove(target)

local ok, err = pcall(function()
    local ok_missing, err_missing = pcall(function()
        plugin:PostInstall({
            rootPath = dir,
            sdkInfo = {
                pnpm = { name = "pnpm", version = "12.29.0", path = dir },
            },
        })
    end)
    assert(not ok_missing and tostring(err_missing):find("not found", 1, true) ~= nil, "expected missing binary error")

    local f = assert(io.open(target, "wb"))
    f:write("stub")
    f:close()

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "12.29.0", path = dir },
        },
    })
end)

os.remove(target)

if not ok then
    error(err)
end
