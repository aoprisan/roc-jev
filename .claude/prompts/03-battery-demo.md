# Phase 03 — roc-battery-demo

Read `CLAUDE.md` and `.claude/prompts/RECON.md`. Depends on roc-jev and roc-modbus releases (use their release URLs; if unreleased, ask me before using local paths).

## Story
A battery site controller, in miniature: **Modbus reads the inverter → a pure dispatch function decides → Jev gates the decision**. Everything runs against a bundled simulator. Never real hardware.

## Parts
1. **Simulator** (`sim/`): a small Modbus TCP server on localhost exposing the fictional inverter map from roc-modbus v0.2 — SoC, power, setpoint, status bits, with simple battery physics (capacity, efficiency, power limits). Write it in whatever RECON says is easiest to run (a Roc app if the platform supports a TCP server; otherwise a ~150-line Rust or Python script). Add a price/schedule feed from a CSV of synthetic hourly prices.
2. **Dispatch core** (`Dispatch.roc`, pure): inputs = decoded state + price window + constraints; output = setpoint + reason. Simple, readable rules (charge cheap hours, discharge expensive ones, keep SoC reserve). No I/O.
3. **Jev gate** (`Gate.roc`): before applying a setpoint, ask Jev typed questions over the current state — regime (Choice: normal / price-spike / grid-stress / data-suspect), plausibility (bool), risk (Score). Gate the setpoint on calibrated confidence; fall back to a safe hold on `Unsure`. Mock mode by default, live with `--live` and `TYPESAFE_API_KEY`.
4. **Main loop** (`main.roc`): poll → decode → dispatch → gate → write setpoint → log one line per tick.
5. **Replay**: record the decoded state stream to a file; `just replay` reruns dispatch + gate deterministically (mocked Jev) and diffs decisions. This is the "pure logic pays off" moment.

## Done when
`just demo` starts the simulator and runs 48 simulated hours in under a minute, printing a summary (energy shifted, revenue vs. no-battery baseline, number of gated/held ticks). `just replay` is byte-identical across runs. README has an architecture sketch (ASCII is fine) and a short "what Roc's types caught" section with real compiler errors hit during development.
