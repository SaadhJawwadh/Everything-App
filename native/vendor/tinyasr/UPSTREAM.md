# Vendored Upstream: TinyASR

- **Repository**: https://github.com/dkaraush/tinyasr
- **Pinned commit**: `c2e03f26442ab2e4b9e14c3919a85eede2f86d84`
- **License**: Apache License 2.0 (see `LICENSE`)
- **Vendored subset**: Only the zero-dependency Rust crate (`Cargo.toml`, `LICENSE`, `README.md`, `src/**`, `include/**`) — ~770 KB across 25 files. Model weights (`.tzf.gz`, `silero_vad.onnx.gz`, `tinypar.tpar.gz`, `tinylid.bin.gz`) are NOT bundled in the repo or APK; users download only the language packs they select on demand from `TelegramMessenger/TinyASR` (Hugging Face).
