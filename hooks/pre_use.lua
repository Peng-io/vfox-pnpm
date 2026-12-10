local util = require("util")

--- Resolve shorthand version queries (e.g. `12`, `10.30`) against installed pnpm versions.
--- @param ctx table
--- @return table
function PLUGIN:PreUse(ctx)
    local raw_version = ctx.version
    if type(raw_version) ~= "string" then
        return {
            version = raw_version,
        }
    end

    local normalized = util.normalize_version(raw_version)
    if type(ctx.installedSdks) == "table" then
        if ctx.installedSdks[raw_version] ~= nil then
            return {
                version = raw_version,
            }
        end
        if normalized ~= raw_version and ctx.installedSdks[normalized] ~= nil then
            return {
                version = normalized,
            }
        end

        -- Only prefix-match bare numeric shorthands so `vfox install --as v10-legacy` or
        -- `--as v12` copy names (which vfox omits from installedSdks) are preserved verbatim.
        if raw_version:match("^%d+$") ~= nil or raw_version:match("^%d+%.%d+$") ~= nil then
            local installed = {}
            for ver, _ in pairs(ctx.installedSdks) do
                table.insert(installed, ver)
            end
            local matched = util.match_prefix_version(raw_version, installed)
            if matched ~= nil then
                return {
                    version = matched,
                }
            end
        end
    end

    return {
        version = raw_version,
    }
end
