local util = require("util")

local function resolve_version_from_available(plugin, query, prefetched_dist_tags)
    local available
    if prefetched_dist_tags ~= nil then
        available = util.fetch_available(prefetched_dist_tags)
    else
        available = plugin:Available({})
    end
    local versions = util.extract_versions(available)
    if query == "latest" then
        return versions[1]
    end
    return util.match_prefix_version(query, versions)
end

--- Return download URL and metadata for the requested pnpm version.
--- @param ctx table
--- @return table
function PLUGIN:PreInstall(ctx)
    local platform, arch, libc_suffix = util.resolve_target()
    local raw_version = ctx.version
    local version = util.normalize_version(raw_version)

    if version == "" then
        error("Version is required.")
    end

    local resolved = nil
    if version == "latest" then
        local dist_tags = util.fetch_dist_tags()
        if type(dist_tags) == "table" and type(dist_tags["latest"]) == "string" then
            local candidate = util.normalize_version(dist_tags["latest"])
            local parsed = util.parse_semver(candidate)
            if parsed ~= nil and util.check_target_support(platform, arch, libc_suffix, candidate, parsed) then
                resolved = candidate
            end
        end
        if resolved == nil then
            resolved = resolve_version_from_available(self, "latest", dist_tags)
        end
    elseif util.parse_semver(version) ~= nil then
        resolved = version
    elseif version:match("^%d+%.%d+$") ~= nil then
        resolved = resolve_version_from_available(self, version, nil)
    else
        local dist_tags = util.fetch_dist_tags()
        if type(dist_tags) == "table" then
            if version:match("^%d+$") ~= nil then
                resolved = dist_tags["latest-" .. version] or dist_tags["next-" .. version]
            elseif type(dist_tags[version]) == "string" then
                resolved = dist_tags[version]
            end
        end
        if resolved == nil then
            resolved = resolve_version_from_available(self, version, dist_tags)
        end
    end

    if resolved == nil then
        error("pnpm version not found: " .. tostring(raw_version))
    end

    return util.build_download_info(resolved, platform, arch, libc_suffix)
end
