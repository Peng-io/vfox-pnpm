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
local target = dir .. "/pnpm"

local function cleanup()
    os.remove(target)
end

cleanup()

local ok, err = pcall(function()
    -- 1. Missing binary fails clearly.
    local ok_missing, err_missing = pcall(function()
        plugin:PostInstall({
            rootPath = dir,
            sdkInfo = {
                pnpm = { name = "pnpm", version = "12.29.0", path = dir },
            },
        })
    end)
    assert(not ok_missing and tostring(err_missing):find("not found", 1, true) ~= nil, "expected missing binary error")
    assert(#commands == 0, "chmod must not run when binary is missing")

    -- 2. Extracted archive binary is marked executable with POSIX single-quoting.
    local f = assert(io.open(target, "wb"))
    f:write("stub")
    f:close()

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "12.29.0", path = dir },
        },
    })

    assert(#commands == 1, "expected 1 chmod command, got " .. #commands)
    assert(commands[1] == "chmod +x '" .. target .. "'", "unexpected chmod command: " .. tostring(commands[1]))
end)

cleanup()

if not ok then
    error(err)
end
