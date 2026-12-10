local test = require("vfox.test")

local SAMPLE_DIST_TAGS = [[{
    "latest": "12.28.0",
    "latest-12": "12.28.0",
    "next-12": "12.29.0",
    "latest-11": "11.29.0",
    "latest-10": "10.34.9",
    "latest-9": "9.15.9",
    "latest-8": "8.15.9",
    "latest-7": "7.33.5",
    "latest-6": "6.35.1"
}]]

local SAMPLE_RELEASES = [[
[
    {"tag_name": "v13.0.0-alpha.0", "draft": false, "prerelease": true},
    {"tag_name": "v12.29.0", "draft": false, "prerelease": false},
    {"tag_name": "pnpr@0.1.0-alpha.23", "draft": false, "prerelease": true},
    {"tag_name": "v12.28.0", "draft": false, "prerelease": false},
    {"tag_name": "v12.28.0-rc.1", "draft": false, "prerelease": true},
    {"tag_name": "v12.27.0", "draft": true, "prerelease": false},
    {"tag_name": "v11.29.0", "draft": false, "prerelease": false},
    {"tag_name": "v10.34.9", "draft": false, "prerelease": false}
]
]]

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    env = {
        GITHUB_TOKEN = "test-token",
    },
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        if req.url:find("api.github.com", 1, true) then
            assert(req.headers["Authorization"] == "Bearer test-token", "expected Authorization header")
            return { status_code = 200, body = SAMPLE_RELEASES, headers = {} }
        end
        error("unexpected URL: " .. req.url)
    end,
})

local versions = plugin:Available({})
local expected = {
    { version = "12.28.0", note = "latest" },
    { version = "12.29.0", note = "" },
    { version = "11.29.0", note = "latest-11" },
    { version = "10.34.9", note = "latest-10" },
    { version = "9.15.9", note = "latest-9" },
    { version = "8.15.9", note = "latest-8" },
    { version = "7.33.5", note = "latest-7" },
    { version = "13.0.0-alpha.0", note = "prerelease" },
    { version = "12.28.0-rc.1", note = "prerelease" },
}

assert(#versions == #expected, "expected " .. #expected .. " versions, got " .. #versions)
for i, exp in ipairs(expected) do
    assert(
        versions[i].version == exp.version,
        "index " .. i .. ": expected " .. exp.version .. ", got " .. tostring(versions[i].version)
    )
    assert(
        versions[i].note == exp.note,
        "index " .. i .. " note: expected '" .. exp.note .. "', got '" .. tostring(versions[i].note) .. "'"
    )
end
