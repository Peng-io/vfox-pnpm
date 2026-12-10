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

local r11_rc3 = plugin:PreInstall({ version = "11.0.0-rc.3" })
assert(r11_rc3.url == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-rc.3/pnpm-win32-x64.zip")

local r11_rc2 = plugin:PreInstall({ version = "11.0.0-rc.2" })
assert(r11_rc2.url == "https://github.com/pnpm/pnpm/releases/download/v11.0.0-rc.2/pnpm-win-x64.zip")

local r10 = plugin:PreInstall({ version = "10.30.0" })
assert(r10.url == "https://github.com/pnpm/pnpm/releases/download/v10.30.0/pnpm-win-x64.exe")

local ok_v6, err_v6 = pcall(function()
    plugin:PreInstall({ version = "6.35.1" })
end)
assert(not ok_v6 and tostring(err_v6):find("v7 or newer", 1, true) ~= nil, "expected v7+ error")
