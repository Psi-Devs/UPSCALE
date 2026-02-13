# Real-ESRGAN Binary Upscaling (PowerShell Automation)

This repository provides a **brief, focused automation wrapper** around the **Real-ESRGAN Windows binary**, designed for fast and reproducible video upscaling on a fixed hardware setup.

The model and binary are used **as-is**. No internal modifications or forks are made.

---

## Purpose

- Automate Real-ESRGAN binary usage for videos
- Avoid Python environment setup
- Handle VRAM and disk constraints safely
- Enable restartable, block-based processing

This is a **systems wrapper**, not a reimplementation of Real-ESRGAN.

---

## Core Script

### `upscale_2x.ps1`

The PowerShell script performs **end-to-end video upscaling** with a single command.

### What it does

1. Accepts a mandatory input video path
2. Automatically determines safe block size based on duration
3. Splits the video into time-based blocks
4. For each block:
   - Extracts frames
   - Upscales frames using Real-ESRGAN binary
   - Packs frames into a lossless intermediate video
   - Cleans temporary data (block-scoped)
5. Concatenates all processed blocks
6. Re-attaches original audio
7. Produces a final `_2x` output video

---

## Usage

```powershell
./upscale_2x.ps1 input_video.mkv [optional_output_directory]
```

Output:

```text
input_video.mkv → input_video_2x.mkv
```

If no output directory is provided, the result is written next to the input file.

---

## Design Notes

- Uses **block-based processing** to avoid VRAM exhaustion
- Implements **resume support** (already-processed blocks are skipped)
- Keeps all intermediate data isolated per input
- Uses lossless intermediates to avoid cumulative quality loss
- Treats Real-ESRGAN as a black box (binary unchanged)

This approach prioritizes **reproducibility and stability** over deep integration.

---

## Current State

- Fully working on the target system
- Reproducible with a single command
- Binary-based Real-ESRGAN integration only
- Last processed block is intentionally left intact for inspection/debugging
- Temporary disk usage can be high due to frame-based processing
- Current state reached after ~2–3 days of testing and optimization

---

## Known Trade-offs

- Binary Real-ESRGAN is fast but fragile
- No automatic VRAM garbage collection
- Strict GPU memory limits
- High temporary disk usage during processing
- Tile size is a critical stability parameter (512 found stable on 6GB+ VRAM systems)

---

## Performance Notes

- Both Python and binary Real-ESRGAN pipelines were tested
- Python pipeline required ~30–40 minutes for a 20-second clip on the same system
- Binary pipeline reduced the same workload to ~4–5 minutes (including overhead)
- Binary approach tested on 5+ videos of varying lengths (up to ~20 minutes)
- Typical performance observed:
  - ~20 min input video → ~50–60 min total processing time (2× upscale, ≤1080p)

## Scaling Considerations

- 2× upscaling is the recommended default for face-containing footage
- 4× upscaling was tested and works well for animation
- 4× is not recommended for real faces due to hallucination artifacts
- Model switching is trivial and can be exposed as an option if needed

## Future Improvements (Optional)

- Optional cleanup flag for final block
- Optional per-block encoding to reduce peak disk usage
- Parameterized scale/model selection
- Dry-run / validation mode
- Logging to file

None of these are required for current functionality.

---

## Scope

This repository intentionally **does not**:
- Modify Real-ESRGAN internals
- Provide a unified ML environment
- Attempt cross-machine generalization

It is a **practical, hardware-aware automation layer** built around an existing binary.

---

End of README.

