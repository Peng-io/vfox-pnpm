local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_v10, err_v10 = pcall(function()
    plugin:PreInstall({ version = "10.34.10" })
end)
assert(not ok_v10 and tostring(err_v10):find("11.0.0", 1, true) ~= nil, "expected win32-arm64 >= 11.0.0 error")

assert(
    plugin:PreInstall({ version = "11.0.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0/pnpm-win32-arm64.zip"
)
assert(
    plugin:PreInstall({ version = "12.29.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.29.0/pnpm-win32-arm64.zip"
)
