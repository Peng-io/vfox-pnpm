local http = require("http")
local json = require("json")

local util = {}

util.GITHUB_RELEASES_URL = "https://api.github.com/repos/pnpm/pnpm/releases?per_page=100"
util.NPM_DIST_TAGS_URL = "https://registry.npmjs.org/-/package/pnpm/dist-tags"
util.GITHUB_DOWNLOAD_BASE = "https://github.com/pnpm/pnpm/releases/download"
util.MIN_SUPPORTED_MAJOR = 7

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
            local an = tonumber(ap)
            local bn = tonumber(bp)
            if an ~= nil and bn ~= nil then
                return an - bn
            end
            if an ~= nil then
                return -1
            end
            if bn ~= nil then
                return 1
            end
            return ap > bp and 1 or -1
        end
    end
    return 0
end

function util.compare_version_entries(a, b)
    return util.compare_semver(a.version, b.version) > 0
end

function util.version_at_least(version, minimum)
    return util.compare_semver(version, minimum) >= 0
end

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
    end

    return false
end

function util.resolve_target()
    local raw_os = string.lower(RUNTIME.osType or "")
    local raw_arch = string.lower(RUNTIME.archType or "")

    local platform = nil
    if raw_os == "windows" then
        platform = "win32"
    elseif raw_os == "darwin" then
        platform = "darwin"
    elseif raw_os == "linux" then
        -- Android reports Linux; its 64-bit dynamic linker distinguishes it from glibc/musl Linux.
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

-- pnpm renamed release assets in v11.0.0-rc.3 from macos/win/linuxstatic to darwin/win32/linux-*-musl.
function util.use_legacy_assets(version, parsed)
    if parsed.major < 11 then
        return true
    end
    if version == "11.0.0-rc.1" or version == "11.0.0-rc.2" then
        return true
    end
    return false
end

function util.get_asset_basename(version, parsed, platform, arch, libc_suffix)
    if util.use_legacy_assets(version, parsed) then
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

local V12_ONLY_TARGETS = {
    ["android-arm64"] = true,
    ["android-x64"] = true,
    ["freebsd-x64"] = true,
    ["netbsd-x64"] = true,
    ["linux-loong64"] = true,
    ["linux-ppc64"] = true,
    ["linux-riscv64"] = true,
    ["linux-s390x"] = true,
}

local CORE_TARGETS = {
    ["darwin-x64"] = true,
    ["darwin-arm64"] = true,
    ["linux-x64"] = true,
    ["linux-arm64"] = true,
    ["win32-x64"] = true,
    ["win32-arm64"] = true,
}

function util.check_target_support(platform, arch, libc_suffix, version, parsed)
    local target = platform .. "-" .. arch
    if parsed.major < util.MIN_SUPPORTED_MAJOR then
        return false,
            "pnpm v"
                .. version
                .. " is not supported by standalone binaries. Use pnpm v"
                .. util.MIN_SUPPORTED_MAJOR
                .. " or newer."
    end

    if not CORE_TARGETS[target] and not V12_ONLY_TARGETS[target] then
        return false, "pnpm does not provide a pre-built binary for " .. target .. "."
    end

    if V12_ONLY_TARGETS[target] then
        if parsed.major < 12 then
            return false,
                "pnpm v"
                    .. parsed.major
                    .. " does not provide a pre-built binary for "
                    .. target
                    .. ". Use pnpm v12 or newer."
        end
        if target == "netbsd-x64" and not util.version_at_least(version, "12.19.0") then
            return false,
                "pnpm v" .. version .. " does not provide a pre-built binary for netbsd-x64 (requires >= 12.19.0)."
        end
        if target == "linux-loong64" and not util.version_at_least(version, "12.23.0") then
            return false,
                "pnpm v" .. version .. " does not provide a pre-built binary for linux-loong64 (requires >= 12.23.0)."
        end
    end

    -- Upstream Node.js SEA segfaults on Intel macOS and arm64 musl Linux in pnpm v11.
    if target == "darwin-x64" and parsed.major == 11 then
        return false, "pnpm v11 has no working standalone binary for Intel macOS (darwin-x64). Use pnpm v12+ or v10.x."
    end
    if target .. libc_suffix == "linux-arm64-musl" and parsed.major == 11 then
        return false,
            "pnpm v11 does not provide a working standalone binary for linux-arm64-musl. Use pnpm v12+ or v10.x."
    end

    if target == "win32-arm64" and parsed.major < 9 then
        return false,
            "pnpm v" .. parsed.major .. " does not provide a pre-built binary for Windows arm64. Use pnpm v9 or newer."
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

    local asset_base = util.get_asset_basename(normalized, parsed, platform, arch, libc_suffix)
    local is_archive = parsed.major >= 11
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
        filename = filename,
        is_archive = is_archive,
    }
end

local function github_headers()
    local headers = {
        ["Accept"] = "application/vnd.github+json",
    }
    local token = os.getenv("GITHUB_TOKEN") or os.getenv("GH_TOKEN")
    if token ~= nil and token ~= "" then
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

function util.fetch_available()
    local platform, arch, libc_suffix = util.resolve_target()
    local dist_tags, tags_err = util.fetch_dist_tags()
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
        elseif existing.note == "" and note ~= nil and note ~= "" then
            existing.note = note
        elseif note == "latest" then
            existing.note = "latest"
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
    return result, dist_tags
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
