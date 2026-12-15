local util = require("util")

-- POSIX single-quoting prevents $, backticks, and backslashes from expanding in /bin/sh.
local function shell_quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

--- Extract Unix tarballs preserving `dist/`, verify the binary, and ensure executable permission.
--- @param ctx table
function PLUGIN:PostInstall(ctx)
    local sdk_info = ctx.sdkInfo and ctx.sdkInfo["pnpm"]
    local sdk_path = (sdk_info and sdk_info.path) or ctx.rootPath
    if type(sdk_path) ~= "string" or sdk_path == "" then
        error("Could not determine pnpm installation directory.")
    end

    local is_windows = string.lower(RUNTIME.osType or "") == "windows"
    if not is_windows then
        local archive = sdk_path .. "/pnpm.archive"
        if util.file_exists(archive) then
            local cmd = "tar -xzf " .. shell_quote(archive) .. " -C " .. shell_quote(sdk_path)
            local res = os.execute(cmd)
            if res ~= 0 and res ~= true then
                error("Failed to extract pnpm archive: " .. archive)
            end
            os.remove(archive)
        end
    end

    local bin_name = is_windows and "pnpm.exe" or "pnpm"
    local target = sdk_path .. "/" .. bin_name

    if not util.file_exists(target) then
        error("pnpm binary not found in " .. sdk_path)
    end

    if not is_windows then
        local res = os.execute("chmod +x " .. shell_quote(target))
        if res ~= 0 and res ~= true then
            error("Failed to mark pnpm binary executable: " .. target)
        end
    end
end
