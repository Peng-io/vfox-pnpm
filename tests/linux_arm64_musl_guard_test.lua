local test = require("vfox.test")

local SAMPLE_DIST_TAGS = [[{"latest":"12.28.0","latest-11":"11.29.0","latest-10":"10.34.9","latest-7":"7.33.5"}]]

local plugin = test.load({
    os = "linux",
    arch = "arm64",
    env = {
        VFOX_PNPM_LIBC = "musl",
    },
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        return { status_code = 200, body = "[]", headers = {} }
    end,
})

local versions = plugin:Available({})
assert(#versions == 3, "expected v12, v10, v7 on linux-arm64-musl, got " .. #versions)
for _, item in ipairs(versions) do
    assert(not item.version:match("^11%."), "v11 must be filtered out on linux-arm64-musl")
end

local ok, err = pcall(function()
    plugin:PreInstall({ version = "11.29.0" })
end)
assert(not ok and tostring(err):find("linux-arm64-musl", 1, true) ~= nil, "expected linux-arm64-musl guard error")

local ok_old, err_old = pcall(function()
    plugin:PreInstall({ version = "7.13.5" })
end)
assert(not ok_old and tostring(err_old):find("7.13.6", 1, true) ~= nil, "expected linux-arm64-musl >= 7.13.6 error")

assert(
    plugin:PreInstall({ version = "7.13.6" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v7.13.6/pnpm-linuxstatic-arm64#/pnpm.bin"
)
assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-linux-arm64-musl.tar.gz"
)
assert(
    plugin:PreInstall({ version = "10.30.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v10.30.0/pnpm-linuxstatic-arm64#/pnpm.bin"
)
