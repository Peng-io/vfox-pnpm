local test = require("vfox.test")

local plugin = test.load({
    os = "darwin",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

-- Versions below stable 11.0.0 (including v11 pre-releases) are rejected.
for _, rejected in ipairs({ "10.34.10", "11.0.0-alpha.2", "11.0.0-alpha.10", "11.0.0-rc.5" }) do
    local ok, err = pcall(function()
        plugin:PreInstall({ version = rejected })
    end)
    assert(
        not ok and tostring(err):find("11.0.0", 1, true) ~= nil,
        "expected >= 11.0.0 error for " .. rejected .. ", got: " .. tostring(err)
    )
end

-- Stable 11.0.0+ and future pre-releases (e.g. 13.0.0-alpha.0) use modern archives.
assert(
    plugin:PreInstall({ version = "11.0.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0/pnpm-darwin-arm64.tar.gz#/pnpm.archive"
)
assert(
    plugin:PreInstall({ version = "13.0.0-alpha.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v13.0.0-alpha.0/pnpm-darwin-arm64.tar.gz#/pnpm.archive"
)
