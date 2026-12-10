--- Inject the selected pnpm version directory into PATH without overriding PNPM_HOME.
--- @param ctx table
--- @return table
function PLUGIN:EnvKeys(ctx)
    return {
        {
            key = "PATH",
            value = ctx.path,
        },
    }
end
