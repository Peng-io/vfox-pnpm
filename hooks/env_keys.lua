--- Inject the selected pnpm version directory into PATH without overriding PNPM_HOME.
--- @param ctx table
--- @return table
function PLUGIN:EnvKeys(ctx)
    local main_path = (ctx.main and ctx.main.path) or ctx.path
    return {
        {
            key = "PATH",
            value = main_path,
        },
    }
end
