local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "arm64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_v94, err_v94 = pcall(function()
    plugin:PreInstall({ version = "9.4.0" })
end)
assert(not ok_v94 and tostring(err_v94):find("9.5.0", 1, true) ~= nil, "expected win32-arm64 >= 9.5.0 error")

assert(
    plugin:PreInstall({ version = "9.5.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v9.5.0/pnpm-win-arm64.exe"
)
assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-win32-arm64.zip"
)
assert(
    plugin:PreInstall({ version = "10.30.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v10.30.0/pnpm-win-arm64.exe"
)
