local test = require("vfox.test")

local plugin = test.load({
    os = "darwin",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

-- Pre-archive v11 alpha: legacy asset name + extensionless single binary with `#/pnpm.bin`.
assert(
    plugin:PreInstall({ version = "11.0.0-alpha.2" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-alpha.2/pnpm-macos-arm64#/pnpm.bin"
)
-- Archive transition (v11.0.0-alpha.10 .. v11.0.0-rc.2): legacy asset name + `.tar.gz`.
assert(
    plugin:PreInstall({ version = "11.0.0-alpha.10" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-alpha.10/pnpm-macos-arm64.tar.gz"
)
assert(
    plugin:PreInstall({ version = "11.0.0-beta.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-beta.0/pnpm-macos-arm64.tar.gz"
)
assert(
    plugin:PreInstall({ version = "11.0.0-rc.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-rc.0/pnpm-macos-arm64.tar.gz"
)
-- Renamed archive (v11.0.0-rc.3+): modern `darwin` asset name + `.tar.gz`.
assert(
    plugin:PreInstall({ version = "11.0.0-rc.3" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-rc.3/pnpm-darwin-arm64.tar.gz"
)
