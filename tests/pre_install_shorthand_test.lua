local test = require("vfox.test")

local SAMPLE_DIST_TAGS = [[{
    "latest": "12.28.0",
    "latest-12": "12.28.0",
    "next-12": "12.29.0",
    "latest-11": "11.29.0",
    "latest-10": "10.34.9"
}]]

local SAMPLE_RELEASES = [[
[
    {"tag_name": "v10.34.9", "draft": false, "prerelease": false},
    {"tag_name": "v10.34.1", "draft": false, "prerelease": false}
]
]]

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        return {
            status_code = 200,
            body = SAMPLE_RELEASES,
            headers = {},
        }
    end,
})

assert(plugin:PreInstall({ version = "latest" }).version == "12.28.0")
assert(plugin:PreInstall({ version = "10" }).version == "10.34.9")
assert(plugin:PreInstall({ version = "next-12" }).version == "12.29.0")
assert(plugin:PreInstall({ version = "10.34" }).version == "10.34.9")

local ok_bad, err_bad = pcall(function()
    plugin:PreInstall({ version = "12.0.0/../../evil" })
end)
assert(not ok_bad and tostring(err_bad):find("not found", 1, true) ~= nil, "path traversal input must fail")
