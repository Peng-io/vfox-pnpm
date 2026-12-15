local commands = {}
local removed_paths = {}
local tricky_dir = "/tmp/a$b'c$(id)`pwd`\\x"
local tricky_archive = tricky_dir .. "/pnpm.archive"
local tricky_target = tricky_dir .. "/pnpm"
local extracted = false

os.execute = function(command)
    table.insert(commands, command)
    if command:find("^tar %-xzf ") then
        extracted = true
    end
    return 0
end

local orig_remove = os.remove
os.remove = function(path)
    table.insert(removed_paths, path)
    return true
end

local orig_open = io.open
io.open = function(path, mode)
    if path == tricky_archive or (extracted and path == tricky_target) then
        return {
            close = function() end,
        }
    end
    return orig_open(path, mode)
end

local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "amd64",
})

plugin:PostInstall({
    rootPath = tricky_dir,
    sdkInfo = {
        pnpm = { name = "pnpm", version = "12.29.0", path = tricky_dir },
    },
})

assert(#commands == 2, "expected tar and chmod commands, got " .. #commands)
assert(
    commands[1] == "tar -xzf '/tmp/a$b'\\''c$(id)`pwd`\\x/pnpm.archive' -C '/tmp/a$b'\\''c$(id)`pwd`\\x'",
    "expected POSIX single-quoted tar command, got: " .. tostring(commands[1])
)
assert(
    commands[2] == "chmod +x '/tmp/a$b'\\''c$(id)`pwd`\\x/pnpm'",
    "expected POSIX single-quoted chmod command, got: " .. tostring(commands[2])
)
assert(#removed_paths == 1 and removed_paths[1] == tricky_archive, "expected pnpm.archive cleanup")

os.remove = orig_remove
io.open = orig_open
