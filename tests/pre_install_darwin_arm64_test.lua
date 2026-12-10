local test = require("vfox.test")

local plugin = test.load({
    os = "darwin",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request for exact semver: " .. req.url)
    end,
})

assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-darwin-arm64.tar.gz"
)
assert(
    plugin:PreInstall({ version = "11.0.0-rc.1" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-rc.1/pnpm-macos-arm64.tar.gz"
)
assert(
    plugin:PreInstall({ version = "10.30.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v10.30.0/pnpm-macos-arm64#/pnpm.bin"
)
