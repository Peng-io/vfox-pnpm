local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_v8, err_v8 = pcall(function()
    plugin:PreInstall({ version = "8.15.9" })
end)
assert(not ok_v8 and tostring(err_v8):find("Windows arm64", 1, true) ~= nil, "expected win-arm64 v8 error")

assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-win32-arm64.zip"
)
assert(
    plugin:PreInstall({ version = "10.30.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v10.30.0/pnpm-win-arm64.exe"
)
