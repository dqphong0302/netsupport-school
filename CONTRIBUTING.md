# Contributing to Classroom

Thank you for contributing to **Classroom**, a native low-latency classroom management and screen-broadcast system.

## Development setup

- **Rust**: stable toolchain (`rust-toolchain.toml`, MSRV 1.82+)
- **Flutter**: stable channel (`3.47+`) with Windows/macOS desktop enabled
- **Windows builds**: Visual Studio Build Tools (MSVC x64) + Windows SDK + WiX Toolset v4+ (for MSI installers)

## Verification before opening a PR

```bash
cargo fmt --all -- --check
cargo test --workspace
cd apps/classroom_console && flutter analyze && flutter test
```

## Rules

1. Keep the media hot path low-latency: latest-frame-wins, bounded queues, single encode for class broadcast.
2. Every release build must pair Teacher and Student from the same revision (`PROJECT_NOTES.md`).
3. Do not commit secrets, room keys, private lab IP addresses, or personal paths.
4. Keep UI assets original — do not reuse names, icons, images, or code from proprietary classroom products.
