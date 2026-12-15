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
    {"tag_name": "v11.29.1", "draft": false, "prerelease": false},
    {"tag_name": "v11.29.0", "draft": false, "prerelease": false},
    {"tag_name": "v10.34.9", "draft": false, "prerelease": false}
]
]]

local npm_calls = 0

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    env = {
        GITHUB_TOKEN = "",
        GH_TOKEN = "fallback-token",
    },
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            npm_calls = npm_calls + 1
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        assert(req.headers["Authorization"] == "Bearer fallback-token", "empty GITHUB_TOKEN must fall back to GH_TOKEN")
        return {
            status_code = 200,
            body = SAMPLE_RELEASES,
            headers = {},
        }
    end,
})

assert(plugin:PreInstall({ version = "latest" }).version == "12.28.0")
assert(plugin:PreInstall({ version = "11" }).version == "11.29.0")
assert(plugin:PreInstall({ version = "next-12" }).version == "12.29.0")

local before_minor = npm_calls
assert(plugin:PreInstall({ version = "11.29" }).version == "11.29.1")
assert(npm_calls - before_minor == 1, "major.minor shorthand should query dist-tags at most once")

local ok_v10, err_v10 = pcall(function()
    plugin:PreInstall({ version = "10" })
end)
assert(not ok_v10 and tostring(err_v10):find("11.0.0", 1, true) ~= nil, "v10 shorthand must fail with >= 11.0.0")

local ok_bad, err_bad = pcall(function()
    plugin:PreInstall({ version = "12.0.0/../../evil" })
end)
assert(not ok_bad and tostring(err_bad):find("not found", 1, true) ~= nil, "path traversal input must fail")
