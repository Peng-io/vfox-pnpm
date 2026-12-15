local test = require("vfox.test")

local plugin = test.load({
    os = "netbsd",
    arch = "amd64",
    http = function(req)
        error("unexpected HTTP request: " .. req.url)
    end,
})

local ok_old, err_old = pcall(function()
    plugin:PreInstall({ version = "12.18.0" })
end)
assert(not ok_old and tostring(err_old):find("12.19.0", 1, true) ~= nil, "expected netbsd >= 12.19.0 error")

assert(
    plugin:PreInstall({ version = "12.19.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.19.0/pnpm-netbsd-x64.tar.gz#/pnpm.archive"
)
