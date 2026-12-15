local util = require("util")

--- Verify the extracted pnpm binary and ensure Unix executable permission.
--- @param ctx table
function PLUGIN:PostInstall(ctx)
    local sdk_info = ctx.sdkInfo and ctx.sdkInfo["pnpm"]
    local sdk_path = (sdk_info and sdk_info.path) or ctx.rootPath
    if type(sdk_path) ~= "string" or sdk_path == "" then
        error("Could not determine pnpm installation directory.")
    end

    local is_windows = string.lower(RUNTIME.osType or "") == "windows"
    local bin_name = is_windows and "pnpm.exe" or "pnpm"
    local target = sdk_path .. "/" .. bin_name

    if not util.file_exists(target) then
        error("pnpm binary not found in " .. sdk_path)
    end

    if not is_windows then
        -- Use POSIX single-quoting so $, backticks, and backslashes are never expanded by /bin/sh.
        local escaped = target:gsub("'", "'\\''")
        local res = os.execute("chmod +x '" .. escaped .. "'")
        if res ~= 0 and res ~= true then
            error("Failed to mark pnpm binary executable: " .. target)
        end
    end
end
