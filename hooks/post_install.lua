local util = require("util")

local function get_legacy_candidates(is_windows)
    if is_windows then
        return {
            "pnpm-win-x64.exe",
            "pnpm-win-arm64.exe",
        }
    end
    return {
        "pnpm.bin",
        "pnpm-macos-arm64",
        "pnpm-macos-x64",
        "pnpm-linux-x64",
        "pnpm-linux-arm64",
        "pnpm-linuxstatic-x64",
        "pnpm-linuxstatic-arm64",
    }
end

--- Normalize single-binary layouts (pnpm v10 and earlier) and ensure Unix executable permission.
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
        local renamed = false
        for _, candidate in ipairs(get_legacy_candidates(is_windows)) do
            local src = sdk_path .. "/" .. candidate
            if util.file_exists(src) then
                local ok, err = os.rename(src, target)
                if not ok then
                    error("Failed to rename " .. src .. " to " .. target .. ": " .. tostring(err))
                end
                renamed = true
                break
            end
        end
        if not renamed then
            error("pnpm binary not found in " .. sdk_path)
        end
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
