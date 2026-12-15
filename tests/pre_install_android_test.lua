local test = require("vfox.test")

local plugin = test.load({
    os = "android",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_old, err_old = pcall(function()
    plugin:PreInstall({ version = "12.3.0" })
end)
assert(not ok_old and tostring(err_old):find("12.4.0", 1, true) ~= nil, "expected android >= 12.4.0 error")

assert(
    plugin:PreInstall({ version = "12.4.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.4.0/pnpm-android-arm64.tar.gz#/pnpm.archive"
)
