local util = require("util")

--- Resolve shorthand version queries (e.g. `12`, `10.30`) against installed pnpm versions.
--- @param ctx table
--- @return table
function PLUGIN:PreUse(ctx)
    local raw_version = ctx.version
    local version = util.normalize_version(raw_version)

    if type(ctx.installedSdks) == "table" then
        if ctx.installedSdks[raw_version] ~= nil then
            return {
                version = raw_version,
            }
        end
        if ctx.installedSdks[version] ~= nil then
            return {
                version = version,
            }
        end

        local installed = {}
        for ver, _ in pairs(ctx.installedSdks) do
            table.insert(installed, ver)
        end

        local matched = util.match_prefix_version(version, installed)
        if matched ~= nil then
            return {
                version = matched,
            }
        end
    end

    return {
        version = version,
    }
end
