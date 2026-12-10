local test = require("vfox.test")

local SAMPLE_RELEASES = [[
[
    {"tag_name": "v12.29.0", "draft": false, "prerelease": false},
    {"tag_name": "pnpr@0.1.0-alpha.23", "draft": false, "prerelease": true},
    {"tag_name": "v12.28.0", "draft": false, "prerelease": false},
    {"tag_name": "v11.29.0", "draft": false, "prerelease": false}
]
]]

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    http = function(req)
        if req.url:find("api.github.com", 1, true) then
            return { status_code = 200, body = SAMPLE_RELEASES, headers = {} }
        end
        return { status_code = 502, body = "bad gateway", headers = {} }
    end,
})

local versions = plugin:Available({})
assert(#versions == 3, "expected 3 GitHub releases, got " .. #versions)
assert(versions[1].version == "12.29.0")
assert(versions[3].version == "11.29.0")
