# Phase 04 — Benchmarks and write-up

## Benchmark roc-modbus (in roc-modbus/bench/)
- Compare against the codec layer of a Rust crate (`rmodbus` is codec-only — fair comparison; don't benchmark network I/O).
- Workloads: encode/decode FC03 request + 125-register response; MBAP stream decode of 10k concatenated frames; RTU CRC over 1 MB; RegisterMap decode of a 100-field block.
- Method: optimized builds (`--opt` equivalent from RECON), warmup, ≥30 runs, report median and IQR, machine/OS/compiler versions. Same inputs for both sides, generated once and saved. Script it as `just bench` producing a markdown table.
- Report honestly, including where Roc loses. No cherry-picking; if a gap has an obvious cause (allocation, bounds checks), note it and open an issue rather than tuning only the benchmark.

## Write-up (draft only, I publish)
1. `POST.md` (~1200 words): "Battery dispatch in Roc: Modbus, pure control logic, and a calibrated AI gate". Problem → architecture → the three packages → benchmark table → replay/determinism → what the type system caught → limitations and next steps (MQTT, IEC 104).
2. Zulip #show-and-tell message (≤150 words) with links.
3. Short PR texts for roc-awesome, roc-start-registry (`packages.csv` lines), and the awesome-jev lists.

Do not post anything anywhere. Leave drafts in `docs/drafts/`.
