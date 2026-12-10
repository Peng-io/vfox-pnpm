local json = require("json")
local util = require("util")

local function extract_package_manager_version(filepath)
    local file = io.open(filepath, "r")
    if file == nil then
        return nil
    end
    local content = file:read("*a")
    file:close()
    if type(content) ~= "string" or content == "" then
        return nil
    end

    local ok, pkg = pcall(json.decode, content)
    if not ok or type(pkg) ~= "table" then
        return nil
    end

    local pm = pkg.packageManager
    if type(pm) ~= "string" then
        return nil
    end

    local raw_spec = pm:match("^pnpm@([^%s]+)$")
    if raw_spec == nil then
        return nil
    end

    -- Strip optional Corepack integrity hash suffix (e.g. "10.30.0+sha512...").
    local spec = raw_spec:match("^([^%+]+)") or raw_spec
    spec = spec:gsub("^[%^~=%s]+", "")
    spec = util.normalize_version(spec)

    if util.parse_semver(spec) ~= nil or spec:match("^%d+%.%d+$") ~= nil or spec:match("^%d+$") ~= nil then
        return spec
    end
    return nil
end

local function resolve_with_strategy(plugin, ctx, query)
    if util.parse_semver(query) ~= nil then
        return query
    end

    local strategy = ctx.strategy
    if strategy == "latest_installed" and type(ctx.getInstalledVersions) == "function" then
        local installed = ctx.getInstalledVersions()
        if type(installed) == "table" then
            local matched = util.match_prefix_version(query, installed)
            if matched ~= nil then
                return matched
            end
        end
    end

    if strategy == "latest_available" or strategy == "latest_installed" then
        local available = plugin:Available({})
        local versions = {}
        for _, item in ipairs(available) do
            table.insert(versions, item.version)
        end
        local matched = util.match_prefix_version(query, versions)
        if matched ~= nil then
            return matched
        end
    end

    return query
end

--- Parse pnpm version from package.json's `packageManager` field.
--- @param ctx table
--- @return table
function PLUGIN:ParseLegacyFile(ctx)
    if ctx.filename ~= "package.json" or type(ctx.filepath) ~= "string" then
        return {}
    end

    local query = extract_package_manager_version(ctx.filepath)
    if query == nil then
        return {}
    end

    local version = resolve_with_strategy(self, ctx, query)
    return {
        version = version,
    }
end
