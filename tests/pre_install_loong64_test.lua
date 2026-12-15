local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "loong64",
    env = {
        VFOX_PNPM_LIBC = "glibc",
    },
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_old, err_old = pcall(function()
    plugin:PreInstall({ version = "12.22.0" })
end)
assert(not ok_old and tostring(err_old):find("12.23.0", 1, true) ~= nil, "expected loong64 >= 12.23.0 error")

assert(
    plugin:PreInstall({ version = "12.23.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.23.0/pnpm-linux-loong64.tar.gz#/pnpm.archive"
)
