local http = require("http")
local json = require("json")

local util = {}

util.GITHUB_RELEASES_URL = "https://api.github.com/repos/pnpm/pnpm/releases?per_page=100"
util.NPM_DIST_TAGS_URL = "https://registry.npmjs.org/-/package/pnpm/dist-tags"
util.GITHUB_DOWNLOAD_BASE = "https://github.com/pnpm/pnpm/releases/download"
util.MIN_SUPPORTED_MAJOR = 7

local TARGET_MIN_VERSION = {
    ["darwin-x64"] = "7.0.0",
    ["darwin-arm64"] = "7.0.0",
    ["linux-x64"] = "7.0.0",
    ["linux-arm64"] = "7.0.0",
    ["linux-x64-musl"] = "7.0.0",
    ["linux-arm64-musl"] = "7.13.6",
    ["win32-x64"] = "7.0.0",
    ["win32-arm64"] = "9.5.0",
    ["android-arm64"] = "12.4.0",
    ["android-x64"] = "12.4.0",
    ["freebsd-x64"] = "12.4.0",
    ["linux-ppc64"] = "12.4.0",
    ["linux-riscv64"] = "12.4.0",
    ["linux-s390x"] = "12.4.0",
    ["netbsd-x64"] = "12.19.0",
    ["linux-loong64"] = "12.23.0",
}

local function trim(value)
    if type(value) ~= "string" then
        return ""
    end
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function file_exists(path)
    if type(path) ~= "string" or path == "" then
        return false
    end
    local f = io.open(path, "r")
    if f == nil then
        return false
    end
    f:close()
    return true
end

util.file_exists = file_exists

function util.normalize_version(version)
    local v = trim(version)
    -- Only strip leading "v" before a digit so dist-tags like "vnext" are untouched.
    if v:match("^v%d") then
        v = v:sub(2)
    end
    return v
end

function util.parse_semver(version)
    if type(version) ~= "string" or version == "" then
        return nil
    end
    local v = util.normalize_version(version)
    if not v:match("^[0-9A-Za-z.%+%-]+$") then
        return nil
    end
    local core = v:match("^([^%+]+)") or v
    local base, prerelease = core:match("^(%d+%.%d+%.%d+)%-(.+)$")
    if not base then
        base = core:match("^(%d+%.%d+%.%d+)$")
    end
    if not base then
        return nil
    end
    local major, minor, patch = base:match("^(%d+)%.(%d+)%.(%d+)$")
    return {
        major = tonumber(major),
        minor = tonumber(minor),
        patch = tonumber(patch),
        prerelease = prerelease,
        raw = v,
    }
end

local function split_identifiers(str)
    local parts = {}
    for part in string.gmatch(str, "[^.]+") do
        table.insert(parts, part)
    end
    return parts
end

-- Returns >0 if a > b, <0 if a < b, 0 if equal.
function util.compare_semver(a_str, b_str)
    local a = util.parse_semver(a_str)
    local b = util.parse_semver(b_str)
    if not a and not b then
        if a_str == b_str then
            return 0
        end
        return a_str > b_str and 1 or -1
    end
    if not a then
        return -1
    end
    if not b then
        return 1
    end

    if a.major ~= b.major then
        return a.major - b.major
    end
    if a.minor ~= b.minor then
        return a.minor - b.minor
    end
    if a.patch ~= b.patch then
        return a.patch - b.patch
    end

    if a.prerelease == b.prerelease then
        return 0
    end
    if a.prerelease == nil then
        return 1
    end
    if b.prerelease == nil then
        return -1
    end

    local a_parts = split_identifiers(a.prerelease)
    local b_parts = split_identifiers(b.prerelease)
    local count = math.max(#a_parts, #b_parts)
    for i = 1, count do
        local ap = a_parts[i]
        local bp = b_parts[i]
        if ap == nil then
            return -1
        end
        if bp == nil then
            return 1
        end
        if ap ~= bp then
            local a_num = ap:match("^%d+$") ~= nil
            local b_num = bp:match("^%d+$") ~= nil
            if a_num and b_num then
                local diff = tonumber(ap) - tonumber(bp)
                if diff ~= 0 then
                    return diff
                end
            elseif a_num then
                return -1
            elseif b_num then
                return 1
            else
                return ap > bp and 1 or -1
            end
        end
    end
    return 0
end

function util.compare_version_entries(a, b)
    -- vfox resolves `pnpm@latest` from Available()[1], so pin npm's `latest` tag first
    -- and keep prereleases below stable releases.
    local a_latest = a.note == "latest"
    local b_latest = b.note == "latest"
    if a_latest ~= b_latest then
        return a_latest
    end

    local a_parsed = util.parse_semver(a.version)
    local b_parsed = util.parse_semver(b.version)
    local a_pre = a_parsed ~= nil and a_parsed.prerelease ~= nil
    local b_pre = b_parsed ~= nil and b_parsed.prerelease ~= nil
    if a_pre ~= b_pre then
        return not a_pre
    end

    return util.compare_semver(a.version, b.version) > 0
end

function util.version_at_least(version, minimum)
    return util.compare_semver(version, minimum) >= 0
end

local MUSL_LOADERS = {
    "/lib/ld-musl-x86_64.so.1",
    "/lib/ld-musl-aarch64.so.1",
}

local GLIBC_LOADERS = {
    "/lib64/ld-linux-x86-64.so.2",
    "/lib/ld-linux-aarch64.so.1",
    "/lib/x86_64-linux-gnu/libc.so.6",
    "/lib/aarch64-linux-gnu/libc.so.6",
}

function util.is_glibc_compatible()
    local override = os.getenv("VFOX_PNPM_LIBC")
    if override ~= nil and override ~= "" then
        return string.lower(override) ~= "musl"
    end

    -- Avoid invoking Unix shell tools when simulating Linux on a Windows host.
    if package.config:sub(1, 1) == "\\" then
        return true
    end

    local ok_getconf, handle_getconf = pcall(io.popen, "getconf GNU_LIBC_VERSION 2>/dev/null")
    if ok_getconf and handle_getconf ~= nil then
        local out = handle_getconf:read("*a") or ""
        handle_getconf:close()
        if trim(out) ~= "" then
            return true
        end
    end

    local ok_ldd, handle_ldd = pcall(io.popen, "ldd --version 2>&1")
    if ok_ldd and handle_ldd ~= nil then
        local out = string.lower(handle_ldd:read("*a") or "")
        handle_ldd:close()
        if out:find("glibc", 1, true) ~= nil or out:find("gnu libc", 1, true) ~= nil then
            return true
        end
        if out:find("musl", 1, true) ~= nil then
            return false
        end
    end

    for _, path in ipairs(MUSL_LOADERS) do
        if file_exists(path) then
            return false
        end
    end
    for _, path in ipairs(GLIBC_LOADERS) do
        if file_exists(path) then
            return true
        end
    end

    -- Default to glibc when helper binaries are absent (e.g. minimal glibc containers).
    return true
end

function util.resolve_target()
    local raw_os = string.lower(RUNTIME.osType or "")
    local raw_arch = string.lower(RUNTIME.archType or "")

    local platform = nil
    if raw_os == "windows" then
        platform = "win32"
    elseif raw_os == "darwin" then
        platform = "darwin"
    elseif raw_os == "android" then
        platform = "android"
    elseif raw_os == "linux" then
        -- Android reports Linux on non-GOOS=android builds; its 64-bit linker identifies it.
        if file_exists("/system/bin/linker64") then
            platform = "android"
        else
            platform = "linux"
        end
    elseif raw_os == "freebsd" or raw_os == "netbsd" then
        platform = raw_os
    else
        error("Unsupported operating system: " .. tostring(RUNTIME.osType))
    end

    local arch_map = {
        amd64 = "x64",
        x86_64 = "x64",
        x64 = "x64",
        arm64 = "arm64",
        aarch64 = "arm64",
        loong64 = "loong64",
        ppc64le = "ppc64",
        riscv64 = "riscv64",
        s390x = "s390x",
    }
    local arch = arch_map[raw_arch]
    if not arch then
        error("Unsupported architecture: " .. tostring(RUNTIME.archType))
    end

    local libc_suffix = ""
    if platform == "linux" then
        if arch == "x64" or arch == "arm64" then
            if not util.is_glibc_compatible() then
                libc_suffix = "-musl"
            end
        elseif not util.is_glibc_compatible() then
            error("pnpm does not provide a pre-built binary for " .. platform .. "-" .. arch .. " on musl.")
        end
    end

    return platform, arch, libc_suffix
end

-- pnpm switched from single executables to archives in v11.0.0-alpha.10
-- and renamed assets in v11.0.0-rc.3 (macos/win/linuxstatic -> darwin/win32/linux-*-musl).
function util.is_archive_version(version)
    return util.compare_semver(version, "11.0.0-alpha.10") >= 0
end

function util.use_legacy_assets(version)
    return util.compare_semver(version, "11.0.0-rc.3") < 0
end

function util.get_asset_basename(version, platform, arch, libc_suffix)
    if util.use_legacy_assets(version) then
        if platform == "darwin" and libc_suffix == "" then
            return "pnpm-macos-" .. arch
        end
        if platform == "win32" and libc_suffix == "" then
            return "pnpm-win-" .. arch
        end
        if platform == "linux" and libc_suffix == "-musl" then
            return "pnpm-linuxstatic-" .. arch
        end
    end
    return "pnpm-" .. platform .. "-" .. arch .. libc_suffix
end

function util.check_target_support(platform, arch, libc_suffix, version, parsed)
    local target = platform .. "-" .. arch .. libc_suffix
    local min_version = TARGET_MIN_VERSION[target]
    if min_version == nil then
        return false, "pnpm does not provide a pre-built binary for " .. target .. "."
    end

    if not util.version_at_least(version, min_version) then
        local msg = string.format(
            "pnpm v%s does not provide a pre-built binary for %s (requires >= %s).",
            version,
            target,
            min_version
        )
        return false, msg
    end

    -- Upstream Node.js SEA segfaults on Intel macOS and arm64 musl Linux in pnpm v11.
    if target == "darwin-x64" and parsed.major == 11 then
        return false, "pnpm v11 has no working standalone binary for Intel macOS (darwin-x64). Use pnpm v12+ or v10.x."
    end
    if target == "linux-arm64-musl" and parsed.major == 11 then
        return false, "pnpm v11 has no working standalone binary for linux-arm64-musl. Use pnpm v12+ or v10.x."
    end

    return true, nil
end

function util.build_download_info(version, platform, arch, libc_suffix)
    local normalized = util.normalize_version(version)
    local parsed = util.parse_semver(normalized)
    if not parsed then
        error("Invalid pnpm version: " .. tostring(version))
    end

    local ok, reason = util.check_target_support(platform, arch, libc_suffix, normalized, parsed)
    if not ok then
        error(reason)
    end

    local asset_base = util.get_asset_basename(normalized, platform, arch, libc_suffix)
    local is_archive = util.is_archive_version(normalized)
    local filename
    if is_archive then
        if platform == "win32" then
            filename = asset_base .. ".zip"
        else
            filename = asset_base .. ".tar.gz"
        end
    else
        if platform == "win32" then
            filename = asset_base .. ".exe"
        else
            filename = asset_base
        end
    end

    local url = util.GITHUB_DOWNLOAD_BASE .. "/v" .. normalized .. "/" .. filename
    -- vfox falls back to the post-redirect URL basename (a GitHub asset UUID) when a URL
    -- filename has no dot; `#/pnpm.bin` pins a deterministic non-archive filename on Unix.
    if not is_archive and platform ~= "win32" then
        url = url .. "#/pnpm.bin"
    end

    return {
        version = normalized,
        url = url,
    }
end

local function get_github_token()
    local token = os.getenv("GITHUB_TOKEN")
    if token ~= nil and token ~= "" then
        return token
    end
    token = os.getenv("GH_TOKEN")
    if token ~= nil and token ~= "" then
        return token
    end
    return nil
end

local function github_headers()
    local headers = {
        ["Accept"] = "application/vnd.github+json",
    }
    local token = get_github_token()
    if token ~= nil then
        headers["Authorization"] = "Bearer " .. token
    end
    return headers
end

function util.fetch_dist_tags()
    local resp, err = http.get({
        url = util.NPM_DIST_TAGS_URL,
    })
    if err ~= nil or resp == nil or resp.status_code ~= 200 then
        return nil, err or ("HTTP " .. tostring(resp and resp.status_code or "unknown"))
    end
    local ok, decoded = pcall(json.decode, resp.body)
    if not ok or type(decoded) ~= "table" then
        return nil, "failed to decode npm dist-tags"
    end
    return decoded, nil
end

function util.fetch_github_releases()
    local resp, err = http.get({
        url = util.GITHUB_RELEASES_URL,
        headers = github_headers(),
    })
    if err ~= nil or resp == nil or resp.status_code ~= 200 then
        return nil, err or ("HTTP " .. tostring(resp and resp.status_code or "unknown"))
    end
    local ok, decoded = pcall(json.decode, resp.body)
    if not ok or type(decoded) ~= "table" then
        return nil, "failed to decode GitHub releases"
    end
    return decoded, nil
end

function util.fetch_available(prefetched_dist_tags)
    local platform, arch, libc_suffix = util.resolve_target()
    local dist_tags, tags_err
    if type(prefetched_dist_tags) == "table" then
        dist_tags = prefetched_dist_tags
    else
        dist_tags, tags_err = util.fetch_dist_tags()
    end
    local releases, gh_err = util.fetch_github_releases()

    if dist_tags == nil and releases == nil then
        error("Failed to fetch pnpm versions (npm: " .. tostring(tags_err) .. "; github: " .. tostring(gh_err) .. ")")
    end

    local entries_by_version = {}

    local function upsert(ver, note)
        local normalized = util.normalize_version(ver)
        local parsed = util.parse_semver(normalized)
        if not parsed then
            return
        end
        local supported = util.check_target_support(platform, arch, libc_suffix, normalized, parsed)
        if not supported then
            return
        end

        local existing = entries_by_version[normalized]
        if existing == nil then
            entries_by_version[normalized] = {
                version = normalized,
                note = note or "",
            }
        elseif note == "latest" then
            existing.note = "latest"
        elseif existing.note == "" and note ~= nil and note ~= "" then
            existing.note = note
        end
    end

    if type(dist_tags) == "table" then
        local latest_ver = dist_tags["latest"]
        if type(latest_ver) == "string" then
            upsert(latest_ver, "latest")
        end

        for tag, ver in pairs(dist_tags) do
            if type(ver) == "string" then
                local major_str = tag:match("^latest%-(%d+)$")
                if major_str ~= nil and tonumber(major_str) >= util.MIN_SUPPORTED_MAJOR then
                    local note = (ver == latest_ver) and "latest" or tag
                    upsert(ver, note)
                end
            end
        end
    end

    if type(releases) == "table" then
        for _, rel in ipairs(releases) do
            if type(rel) == "table" and not rel.draft and type(rel.tag_name) == "string" then
                local ver = rel.tag_name:match("^v(%d+%.%d+%.%d+.*)$")
                if ver ~= nil then
                    local note = rel.prerelease and "prerelease" or ""
                    upsert(ver, note)
                end
            end
        end
    end

    local result = {}
    for _, entry in pairs(entries_by_version) do
        table.insert(result, entry)
    end
    table.sort(result, util.compare_version_entries)
    return result
end

function util.extract_versions(available)
    local versions = {}
    for _, item in ipairs(available) do
        table.insert(versions, item.version)
    end
    return versions
end

function util.match_prefix_version(query, versions)
    local escaped = query:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    local exact = nil
    local matched = {}
    for _, ver in ipairs(versions) do
        if ver == query then
            exact = ver
            break
        end
        if ver:match("^" .. escaped .. "%.") ~= nil then
            table.insert(matched, ver)
        end
    end
    if exact ~= nil then
        return exact
    end
    if #matched == 0 then
        return nil
    end
    table.sort(matched, function(a, b)
        return util.compare_semver(a, b) > 0
    end)
    -- Prefer a stable release over a prerelease when matching a shorthand like "12".
    for _, ver in ipairs(matched) do
        local parsed = util.parse_semver(ver)
        if parsed ~= nil and parsed.prerelease == nil then
            return ver
        end
    end
    return matched[1]
end

return util
