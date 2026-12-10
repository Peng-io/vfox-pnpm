local commands = {}
os.execute = function(command)
    table.insert(commands, command)
    return 0
end

local orig_open = io.open
local tricky_dir = "/tmp/a$b'c$(id)`pwd`\\x"
local tricky_target = tricky_dir .. "/pnpm"
io.open = function(path, mode)
    if path == tricky_target then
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
        pnpm = { name = "pnpm", version = "12.28.0", path = tricky_dir },
    },
})

assert(#commands == 1, "expected 1 chmod command")
assert(
    commands[1] == "chmod +x '/tmp/a$b'\\''c$(id)`pwd`\\x/pnpm'",
    "expected POSIX single-quoted chmod command, got: " .. tostring(commands[1])
)
