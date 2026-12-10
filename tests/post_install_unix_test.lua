local commands = {}
os.execute = function(command)
    table.insert(commands, command)
    return 0
end

local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "amd64",
})

local dir = RUNTIME.pluginDirPath .. "/tests/fixtures/post_unix"
local legacy = dir .. "/pnpm-linuxstatic-x64"
local target = dir .. "/pnpm"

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
    assert(check ~= nil, "expected pnpm binary after PostInstall")
    check:close()
    assert(io.open(legacy, "rb") == nil, "legacy filename should be renamed away")
    assert(#commands == 1, "expected 1 chmod command, got " .. #commands)
    assert(commands[1]:find("chmod +x", 1, true) ~= nil, "expected chmod +x command, got: " .. tostring(commands[1]))
end)

os.remove(legacy)
os.remove(target)

if not ok then
    error(err)
end
