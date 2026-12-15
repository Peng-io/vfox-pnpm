local test = require("vfox.test")

local SAMPLE_DIST_TAGS = [[{
    "latest": "12.28.0",
    "latest-12": "12.28.0",
    "latest-11": "11.29.0",
    "latest-10": "10.34.9",
    "latest-9": "9.15.9",
    "latest-8": "8.15.9",
    "latest-7": "7.33.5",
    "latest-6": "6.35.1"
}]]

local plugin = test.load({
    os = "windows",
    arch = "amd64",
    http = function(req)
        if req.url:find("registry.npmjs.org", 1, true) then
            return { status_code = 200, body = SAMPLE_DIST_TAGS, headers = {} }
        end
        return { status_code = 403, body = "rate limited", headers = {} }
    end,
})

local versions = plugin:Available({})
assert(#versions == 2, "expected 2 dist-tag versions (v11-v12), got " .. #versions)
assert(versions[1].version == "12.28.0" and versions[1].note == "latest")
assert(versions[2].version == "11.29.0" and versions[2].note == "latest-11")
