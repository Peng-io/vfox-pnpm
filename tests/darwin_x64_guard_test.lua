local test = require("vfox.test")

local SAMPLE_DIST_TAGS = [[{"latest":"12.28.0","latest-11":"11.29.0","latest-10":"10.34.9"}]]
local SAMPLE_RELEASES = [[{"tag_name":"v11.29.0"}]]

local plugin = test.load({
    os = "darwin",
    arch = "amd64",
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        return { status_code = 200, body = "[" .. SAMPLE_RELEASES .. "]", headers = {} }
    end,
})

local versions = plugin:Available({})
assert(#versions == 2, "expected v12 and v10 only on darwin-x64, got " .. #versions)
for _, item in ipairs(versions) do
    assert(not item.version:match("^11%."), "v11 must be filtered out on darwin-x64")
end

local ok, err = pcall(function()
    plugin:PreInstall({ version = "11.29.0" })
end)
assert(not ok and tostring(err):find("darwin-x64", 1, true) ~= nil, "expected darwin-x64 v11 guard error")
assert(
    plugin:PreInstall({ version = "12.28.0" }).url
        == "https://github.com/pnpm/pnpm/releases/download/v12.28.0/pnpm-darwin-x64.tar.gz"
)
