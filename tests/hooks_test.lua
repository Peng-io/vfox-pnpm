local test = require("vfox.test")

local plugin = test.load({
    os = "windows",
    arch = "amd64",
})

local fixtures = RUNTIME.pluginDirPath .. "/tests/fixtures"

-- 1. EnvKeys only sets PATH and never overrides PNPM_HOME.
do
    local envs = plugin:EnvKeys({ path = "/fake/sdk/pnpm-12.28.0" })
    assert(#envs == 1, "expected exactly 1 env entry")
    assert(envs[1].key == "PATH")
    assert(envs[1].value == "/fake/sdk/pnpm-12.28.0")
end

-- 2. PreUse resolves shorthands/v-prefixed installed versions while preserving `--as` copy names.
do
    local installed = {
        ["12.29.0-rc.1"] = { version = "12.29.0-rc.1", path = "/p/12.29.0-rc.1", name = "pnpm" },
        ["12.28.0"] = { version = "12.28.0", path = "/p/12.28.0", name = "pnpm" },
        ["10.34.9"] = { version = "10.34.9", path = "/p/10.34.9", name = "pnpm" },
        ["custom-alias"] = { version = "custom-alias", path = "/p/custom", name = "pnpm" },
    }

    assert(plugin:PreUse({ version = "12", installedSdks = installed }).version == "12.28.0")
    assert(plugin:PreUse({ version = "10.34", installedSdks = installed }).version == "10.34.9")
    assert(plugin:PreUse({ version = "v10.34.9", installedSdks = installed }).version == "10.34.9")
    assert(plugin:PreUse({ version = "custom-alias", installedSdks = installed }).version == "custom-alias")
    assert(plugin:PreUse({ version = "v10-legacy", installedSdks = installed }).version == "v10-legacy")
    assert(plugin:PreUse({ version = "v12", installedSdks = installed }).version == "v12")
    assert(plugin:PreUse({ version = "9.15.9", installedSdks = installed }).version == "9.15.9")
end

-- 3. ParseLegacyFile reads package.json packageManager safely.
do
    local exact = plugin:ParseLegacyFile({
        filename = "package.json",
        filepath = fixtures .. "/pkg_exact.json",
        strategy = "specified",
    })
    assert(exact.version == "10.30.0", "expected 10.30.0, got " .. tostring(exact.version))

    local yarn = plugin:ParseLegacyFile({
        filename = "package.json",
        filepath = fixtures .. "/pkg_yarn.json",
        strategy = "specified",
    })
    assert(yarn == nil or yarn.version == nil or yarn.version == "", "yarn packageManager must be ignored")

    local missing = plugin:ParseLegacyFile({
        filename = "package.json",
        filepath = fixtures .. "/pkg_missing.json",
        strategy = "specified",
    })
    assert(missing == nil or missing.version == nil or missing.version == "", "missing packageManager must be ignored")

    local invalid = plugin:ParseLegacyFile({
        filename = "package.json",
        filepath = fixtures .. "/pkg_invalid.json",
        strategy = "specified",
    })
    assert(invalid == nil or invalid.version == nil or invalid.version == "", "invalid JSON must be ignored gracefully")

    local shorthand = plugin:ParseLegacyFile({
        filename = "package.json",
        filepath = fixtures .. "/pkg_shorthand.json",
        strategy = "latest_installed",
        installedVersions = { "10.30.0", "10.34.9", "12.28.0" },
    })
    assert(shorthand.version == "10.34.9", "expected 10.34.9, got " .. tostring(shorthand.version))
end
