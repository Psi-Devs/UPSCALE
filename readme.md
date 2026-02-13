# Real-ESRGAN Video Upscaling (Windows • NCNN Binary • No Python)

A simple, portable workflow for **video upscaling using the official Real-ESRGAN NCNN Vulkan build**.

This project does **not modify Real-ESRGAN** — it provides a reliable PowerShell wrapper that makes the official binaries practical for video processing on Windows without requiring Python, CUDA setup, or environment management.

---

## Features

* Works directly with the official `realesrgan-ncnn-vulkan` executable
* No Python or ML environment required
* Processes long videos safely using block-based segmentation
* Resume-safe (already processed blocks are skipped)
* Portable — runs from a single folder
* Scales with your GPU capability (no artificial limits)

---

## Requirements

* Windows 10 / 11
* NVIDIA GPU with Vulkan + NVENC support
* Updated GPU drivers
* ~4 GB VRAM minimum (6 GB recommended)

---

## Dependencies (You Download Separately)

This repository intentionally does **not** include third-party binaries or models.

Download them from official sources and place them next to the script.

---

### 1️⃣ Real-ESRGAN NCNN Vulkan

Download from:
https://github.com/xinntao/Real-ESRGAN/releases

Look for:

```
realesrgan-ncnn-vulkan-<version>-windows.zip
```

Extract:

```
realesrgan-ncnn-vulkan.exe
models/
```

---

### 2️⃣ FFmpeg (Static Build)

Download from:
https://www.gyan.dev/ffmpeg/builds/

Choose:

```
ffmpeg-release-essentials.zip
```

Extract these files:

```
ffmpeg.exe
ffprobe.exe
```

---

### 3️⃣ Place Files Together

Your working directory should look like:

```
Real-ESRGAN/
│
├── upscaleL_2x.ps1
├── realesrgan-ncnn-vulkan.exe
├── ffmpeg.exe
├── ffprobe.exe
│
└── models/
    ├── realesr-animevideov3-x2.bin
    ├── realesr-animevideov3-x2.param
    ├── realesrgan-x4plus.bin
    ├── realesrgan-x4plus.param
    └── ...
```

No installation or PATH configuration is required.

---

## Quick Start

Run from PowerShell:

```
.\upscaleL_2x.ps1 -i input_video.mkv
```

Output:

```
input_video.mkv → input_video_2x.mkv
```

---

## Optional Parameters

### Choose Model

```
-Model realesrgan-x4plus
```

### Adjust Tile Size (VRAM Control)

```
-TileSize 384
```

Lower tile size reduces GPU memory usage but may slow processing.

---

## Default Settings

| Setting   | Value                   |
| --------- | ----------------------- |
| Model     | realesr-animevideov3-x2 |
| Tile Size | 512                     |
| Scale     | 2×                      |

These defaults are tuned for stable performance on mid-range GPUs.

---

## Model Selection Guide

| Model                   | Best Use                                                   |
| ----------------------- | ---------------------------------------------------------- |
| realesr-animevideov3-x2 | Fast enhancement (default, great for animation)            |
| realesrgan-x4plus       | Stronger restoration for real footage (requires more VRAM) |
| realesrgan-x4plus-anime | Hybrid content                                             |

---

## Hardware Scaling Behavior

The workflow scales naturally with GPU strength:

| GPU Class     | Expected Behavior                        |
| ------------- | ---------------------------------------- |
| 4–6 GB VRAM   | Fast enhancement workflows (recommended) |
| 8 GB+ VRAM    | Can run heavier models with tuning       |
| High-end GPUs | Full Real-ESRGAN capability available    |

---

## How It Works

1. Video is segmented into time blocks (prevents VRAM exhaustion)
2. Frames extracted as BMP (fast disk I/O)
3. Real-ESRGAN processes frames
4. Frames encoded back into video using NVENC
5. Blocks concatenated and original audio restored

This allows long videos to process reliably even on constrained GPUs.

---

## Notes

* Very low-resolution sources contain limited recoverable detail.
* Heavier models require smaller tile sizes and longer runtime.
* Temporary disk usage is high due to frame-based processing.
* Work directories are preserved so interrupted jobs can resume.

---

## License

This repository contains only automation code.

Real-ESRGAN, its binaries, and models remain under their respective upstream licenses:
https://github.com/xinntao/Real-ESRGAN

---

## Acknowledgment

All upscaling functionality is provided by the original **Real-ESRGAN** project.
This repository provides a Windows-focused workflow layer for applying those binaries to video processing tasks.
