local commands = {}
local target_to_create = nil
os.execute = function(command)
    table.insert(commands, command)
    if command:find("^tar %-xzf ") and target_to_create ~= nil then
        local out = assert(io.open(target_to_create, "wb"))
        out:write("stub")
        out:close()
    end
    return 0
end

local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "amd64",
})

local dir = RUNTIME.pluginDirPath .. "/tests/fixtures/post_unix"
local archive = dir .. "/pnpm.archive"
local target = dir .. "/pnpm"

local function cleanup()
    os.remove(archive)
    os.remove(target)
end

cleanup()

local ok, err = pcall(function()
    -- 1. Missing archive and binary fails clearly.
    local ok_missing, err_missing = pcall(function()
        plugin:PostInstall({
            rootPath = dir,
            sdkInfo = {
                pnpm = { name = "pnpm", version = "12.29.0", path = dir },
            },
        })
    end)
    assert(not ok_missing and tostring(err_missing):find("not found", 1, true) ~= nil, "expected missing binary error")
    assert(#commands == 0, "no shell commands should run when archive and binary are missing")

    -- 2. Downloaded pnpm.archive is extracted via tar, removed, and pnpm is marked executable.
    local fa = assert(io.open(archive, "wb"))
    fa:write("archive-stub")
    fa:close()
    target_to_create = target

    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "12.29.0", path = dir },
        },
    })

    assert(io.open(archive, "rb") == nil, "pnpm.archive should be removed after extraction")
    assert(#commands == 2, "expected tar and chmod commands, got " .. #commands)
    assert(commands[1] == "tar -xzf '" .. archive .. "' -C '" .. dir .. "'", "unexpected tar cmd: " .. commands[1])
    assert(commands[2] == "chmod +x '" .. target .. "'", "unexpected chmod command: " .. tostring(commands[2]))

    -- 3. Pre-extracted pnpm binary skips tar and only runs chmod +x.
    target_to_create = nil
    plugin:PostInstall({
        rootPath = dir,
        sdkInfo = {
            pnpm = { name = "pnpm", version = "12.29.0", path = dir },
        },
    })

    assert(#commands == 3, "expected 3 commands total, got " .. #commands)
    assert(commands[3] == "chmod +x '" .. target .. "'", "unexpected chmod command: " .. tostring(commands[3]))
end)

cleanup()

if not ok then
    error(err)
end
