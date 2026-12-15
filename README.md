# vfox-pnpm

A [vfox](https://vfox.dev) plugin for managing standalone [pnpm](https://pnpm.io) binaries, decoupled from Node.js version switching.

## Installation

Install from the global registry:

```shell
vfox add pnpm
```

Or install directly from a GitHub Release archive (once installed, `vfox update pnpm` updates automatically via `manifestUrl`):

```shell
vfox add --source https://github.com/Peng-io/vfox-pnpm/releases/download/v0.2.0/vfox-pnpm-0.2.0.zip
```

## Usage

```shell
# List available versions
vfox search pnpm
vfox search pnpm --no-cache

# Install an exact version, major shorthand, or latest
vfox install pnpm@12.29.0
vfox install pnpm@11
vfox install pnpm@latest

# Switch version (global / project / session)
vfox use -g pnpm@12.29.0
vfox use -p pnpm@11.29.1

# Run a one-off command without changing active versions
vfox exec pnpm@12.29.0 -- pnpm -v
```

Pin versions per project in `.vfox.toml`:

```toml
[tools]
nodejs = "24.16.0"
pnpm = "12.29.0"
```

## Supported Versions & Platforms

This plugin supports **pnpm v11+** (`>= 11.0.0`), using official standalone release archives from [pnpm/pnpm GitHub Releases](https://github.com/pnpm/pnpm/releases). Version discovery merges `dist-tags` from the npm registry with recent GitHub Releases; exact semver inputs (`vfox install pnpm@x.y.z`) construct the download URL directly without querying version lists.

| Version | Format | Platforms |
| --- | --- | --- |
| `v12+` | `.zip` / `.tar.gz` | Windows (`x64`, `arm64`), macOS (`x64`, `arm64`), Linux glibc (`x64`, `arm64`, `ppc64le`/`riscv64`/`s390x` >= 12.4.0, `loong64` >= 12.23.0), Linux musl (`x64`, `arm64`), FreeBSD (`x64` >= 12.4.0), NetBSD (`x64` >= 12.19.0), Android (`x64`/`arm64` >= 12.4.0) |
| `v11` | `.zip` / `.tar.gz` | Windows (`x64`, `arm64`), macOS (`arm64` only), Linux glibc (`x64`, `arm64`), Linux musl (`x64` only) |

> **Known upstream limitations in pnpm v11**: Intel macOS (`darwin-x64`) and `linux-arm64-musl` standalone builds are unsupported due to upstream Node.js SEA segfaults, and `linux-x64-musl` on Alpine requires `libstdc++` and `libatomic` (`apk add libstdc++ libatomic`). Use `v12+` for zero-dependency musl or those targets.

## Legacy Version Files

When `legacyVersionFile.enable` is enabled in vfox, this plugin reads the `packageManager` field from `package.json`:

```json
{
  "packageManager": "pnpm@12.29.0"
}
```

Optional Corepack hash suffixes (such as `+sha512...`) are stripped automatically, and non-pnpm entries (such as `yarn@...`) are ignored.

To avoid pnpm downloading a second copy of itself on top of vfox, disable pnpm's built-in version switcher:

```shell
pnpm config set -g pm-on-fail ignore
```

## Configuration & Notes

- **Do not run `pnpm self-update`**: upgrade pnpm via `vfox install pnpm@<version>` instead.
- **Do not run `pnpm env use`**: manage Node.js with `vfox-nodejs` so `PNPM_HOME` does not shadow vfox's Node.js shims.
- **Keep global packages across pnpm versions**: this plugin only injects the active version directory into `PATH` and leaves `PNPM_HOME` untouched. Set `PNPM_HOME` to a fixed directory outside vfox's SDK storage path if you use `pnpm add -g`.
- **Environment variables**:
  - `GITHUB_TOKEN` / `GH_TOKEN`: sent as a Bearer token to GitHub Releases API to avoid anonymous rate limits.
  - `VFOX_PNPM_LIBC`: set to `musl` or `glibc` on Linux to override automatic libc detection.

## Development & Testing

Run the offline Lua test suite with vfox 1.1.0+:

```shell
vfox plugin test .
```

Inspect individual hooks directly:

```shell
vfox plugin run . Available --json
vfox plugin run . PreInstall --input '{"version":"12.29.0"}' --os linux --arch amd64 --offline --json
```

Check Lua formatting with [StyLua](https://github.com/JohnnyMorganz/StyLua):

```shell
stylua --check .
```

## License

[Apache-2.0](LICENSE)
