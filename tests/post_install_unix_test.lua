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
local pinned = dir .. "/pnpm.bin"
local legacy = dir .. "/pnpm-linuxstatic-x64"
local target = dir .. "/pnpm"

local function cleanup()
    os.remove(pinned)
    os.remove(legacy)
    os.remove(target)
end

cleanup()

local ok, err = pcall(function()
    -- 1. Rename pinned `#/pnpm.bin` download and verify single-quoted chmod command.
    local f1 = assert(io.open(pinned, "wb"))
    f1:write("stub")
    f1:close()

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "10.30.0", path = dir },
        },
    })

    local check1 = io.open(target, "rb")
    assert(check1 ~= nil, "expected pnpm binary after PostInstall")
    check1:close()
    assert(io.open(pinned, "rb") == nil, "pnpm.bin should be renamed away")
    assert(#commands == 1, "expected 1 chmod command, got " .. #commands)
    assert(commands[1] == "chmod +x '" .. target .. "'", "unexpected chmod command: " .. tostring(commands[1]))

    -- 2. Fallback candidate rename for legacy filename (`pnpm-linuxstatic-x64`).
    os.remove(target)
    local f2 = assert(io.open(legacy, "wb"))
    f2:write("stub")
    f2:close()

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "10.30.0", path = dir },
        },
    })

    local check2 = io.open(target, "rb")
    assert(check2 ~= nil, "expected pnpm binary after legacy fallback rename")
    check2:close()
    assert(io.open(legacy, "rb") == nil, "legacy filename should be renamed away")
    assert(#commands == 2, "expected 2 chmod commands total, got " .. #commands)
end)

cleanup()

if not ok then
    error(err)
end
