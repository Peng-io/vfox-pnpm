local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "amd64",
})

local dir = RUNTIME.pluginDirPath .. "/tests/fixtures/post_win"
local legacy = dir .. "/pnpm-win-x64.exe"
local target = dir .. "/pnpm.exe"

os.remove(legacy)
os.remove(target)

local ok, err = pcall(function()
    local f = assert(io.open(legacy, "wb"))
    f:write("stub")
    f:close()

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "10.30.0", path = dir },
        },
    })

    local check = io.open(target, "rb")
    assert(check ~= nil, "expected pnpm.exe after PostInstall")
    check:close()
    assert(io.open(legacy, "rb") == nil, "legacy filename should be renamed away")

    -- Re-running when pnpm.exe already exists (v11+/v12+ archive layout) succeeds.
    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "12.28.0", path = dir },
        },
    })
end)

os.remove(legacy)
os.remove(target)

if not ok then
    error(err)
end
