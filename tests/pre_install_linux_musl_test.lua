local test = require("vfox.test")

local plugin = test.load({
    os = "linux",
    arch = "amd64",
    env = {
        VFOX_PNPM_LIBC = "musl",
    },
    http = function(req)
        error("unexpected HTTP request for exact semver: " .. req.url)
    end,
})

assert(
    plugin:PreInstall({ version = "12.29.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.29.0/pnpm-linux-x64-musl.tar.gz#/pnpm.archive"
)
assert(
    plugin:PreInstall({ version = "11.0.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v11.0.0/pnpm-linux-x64-musl.tar.gz#/pnpm.archive"
)

local ok_v10, err_v10 = pcall(function()
    plugin:PreInstall({ version = "10.34.10" })
end)
assert(not ok_v10 and tostring(err_v10):find("11.0.0", 1, true) ~= nil, "expected linux-x64-musl >= 11.0.0 error")
