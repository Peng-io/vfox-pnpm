local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "amd64",
    env = {
        VFOX_PNPM_LIBC = "glibc",
    },
    http = function(req)
        error("unexpected HTTP request for exact semver: " .. req.url)
    end,
})

assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-linux-x64.tar.gz"
)
assert(
    plugin:PreInstall({ version = "9.15.9" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v9.15.9/pnpm-linux-x64#/pnpm.bin"
)
