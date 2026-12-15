local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    http = function(req)
        error("unexpected HTTP request for exact semver: " .. req.url)
    end,
})

local r12 = plugin:PreInstall({ version = "v12.29.0" })
assert(r12.version == "12.29.0")
assert(r12.url == "https://github.com/pnpm/pnpm/releases/download/v12.29.0/pnpm-win32-x64.zip")

local r11 = plugin:PreInstall({ version = "11.0.0" })
assert(r11.url == "https://github.com/pnpm/pnpm/releases/download/v11.0.0/pnpm-win32-x64.zip")

local r13 = plugin:PreInstall({ version = "13.0.0-alpha.0" })
assert(r13.url == "https://github.com/pnpm/pnpm/releases/download/v13.0.0-alpha.0/pnpm-win32-x64.zip")

local ok_v10, err_v10 = pcall(function()
    plugin:PreInstall({ version = "10.34.10" })
end)
assert(not ok_v10 and tostring(err_v10):find("11.0.0", 1, true) ~= nil, "expected >= 11.0.0 error")

local ok_rc, err_rc = pcall(function()
    plugin:PreInstall({ version = "11.0.0-rc.5" })
end)
assert(not ok_rc and tostring(err_rc):find("11.0.0", 1, true) ~= nil, "expected >= 11.0.0 error for v11 prerelease")
