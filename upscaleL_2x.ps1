param (
    [Parameter(Mandatory = $true)]
    [Alias("i")]
    [string]$InputVideo,

    [Parameter(Mandatory = $false)]
    [Alias("o")]
    [string]$OutputDir,

    [Parameter(Mandatory = $false)]
    [Alias("t")]
    [int]$TileSize = 512,

    [Parameter(Mandatory = $false)]
    [Alias("m")]
    [string]$Model = "realesr-animevideov3-x2"
)

# -----------------------------
# Portable tool paths
# -----------------------------

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$FFmpeg = Join-Path $ScriptRoot "ffmpeg.exe"
$FFprobe = Join-Path $ScriptRoot "ffprobe.exe"
$ESRGAN = Join-Path $ScriptRoot "realesrgan-ncnn-vulkan.exe"
$Models = Join-Path $ScriptRoot "models"

# -----------------------------
# Hard requirement: NVIDIA GPU
# -----------------------------

Write-Host "Checking for NVIDIA GPU..."

$NvidiaCheck = & $FFmpeg -hide_banner -encoders 2>$null | Select-String "hevc_nvenc"

if (-not $NvidiaCheck) {
    Write-Error "No NVIDIA NVENC-capable GPU detected. NVIDIA GPU (>=4GB VRAM) is required."
    exit 1
}

# -----------------------------
# Validate input
# -----------------------------

if (!(Test-Path $InputVideo -PathType Leaf)) {
    Write-Error "Input must be a valid video file:`n$InputVideo"
    exit 1
}

$InputVideo = (Resolve-Path $InputVideo).Path
$InputBaseDir = Split-Path $InputVideo
$Base = [IO.Path]::GetFileNameWithoutExtension($InputVideo)

# Output directory
if ($OutputDir) {
    if (!(Test-Path $OutputDir -PathType Container)) {
        Write-Error "Output directory does not exist: $OutputDir"
        exit 1
    }
    $OutputDir = (Resolve-Path $OutputDir).Path
}
else {
    $OutputDir = $InputBaseDir
}

# -----------------------------
# Working directories
# -----------------------------

$WorkRoot = Join-Path $InputBaseDir $Base
$BlocksDir = Join-Path $WorkRoot "blocks"
$FramesDir = Join-Path $WorkRoot "blockNframes"
$UpscaledDir = Join-Path $WorkRoot "blockN2x"
$ProcessedDir = Join-Path $WorkRoot "processedBlocks"
$ConcatList = Join-Path $ProcessedDir "concat_list.txt"

# In this lossy variant, blocks + the concatenated intermediate are HEVC (NVENC) to reduce disk usage.
$FinalIntermediate = Join-Path $ProcessedDir "${Base}_intermediate.mkv"
$OutputVid = Join-Path $OutputDir "${Base}_2x.mkv"

# -----------------------------
# Probe video
# -----------------------------

$FPS = & $FFprobe -v error `
    -select_streams v:0 `
    -show_entries stream=r_frame_rate `
    -of default=nw=1:nk=1 `
    "$InputVideo"

$Duration = [double](& $FFprobe -v error `
        -show_entries format=duration `
        -of default=nw=1:nk=1 `
        "$InputVideo")

# Block size logic
if ($Duration -le 120) { $BlockTime = [math]::Ceiling($Duration) }
elseif ($Duration -le 600) { $BlockTime = 60 }
elseif ($Duration -le 1800) { $BlockTime = 120 }
else { $BlockTime = 180 }

Write-Host "Input        : $InputVideo"
Write-Host "FPS          : $FPS"
Write-Host "Duration     : $([math]::Round($Duration,1)) sec"
Write-Host "Block size   : $BlockTime sec"
Write-Host "Tile size    : $TileSize"
Write-Host "Model        : $Model"
Write-Host "Work folder  : $WorkRoot"
Write-Host "Final output : $OutputVid"
Write-Host "--------------------------------"

# -----------------------------
# Prepare folders
# -----------------------------

New-Item -ItemType Directory -Force `
    -Path $BlocksDir, $FramesDir, $UpscaledDir, $ProcessedDir | Out-Null

Remove-Item -Force -ErrorAction Ignore $ConcatList

# -----------------------------
# 1. Split into blocks (SAFE)
# -----------------------------

Write-Host "Splitting video into blocks..."

& $FFmpeg -y `
    -i "$InputVideo" `
    -map 0 `
    -c copy `
    -f segment `
    -segment_time $BlockTime `
    -reset_timestamps 1 `
    "$BlocksDir/block_%03d.mkv"

$Blocks = Get-ChildItem "$BlocksDir\block_*.mkv"
if ($Blocks.Count -eq 0) {
    Write-Error "No blocks were created. Aborting."
    exit 1
}

# -----------------------------
# 2. Process each block
# -----------------------------

$Total = $Blocks.Count
$Index = 0
$StartTime = Get-Date

foreach ($B in $Blocks) {

    $Index++
    $Name = $B.BaseName
    $OutBlock = Join-Path $ProcessedDir "${Name}_upscaled.mkv"

    if (Test-Path $OutBlock) {
        Write-Host "[SKIP] $Name ($Index/$Total)"
        Add-Content $ConcatList "file '$OutBlock'"
        continue
    }

    $Elapsed = (Get-Date) - $StartTime
    $Avg = $Elapsed.TotalSeconds / [math]::Max($Index - 1, 1)
    $ETA = [TimeSpan]::FromSeconds($Avg * ($Total - $Index))

    Write-Host "[$Index/$Total] $Name | ETA: $($ETA.ToString('hh\:mm\:ss'))"

    Get-ChildItem $FramesDir -File -ErrorAction Ignore | Remove-Item -Force
    Get-ChildItem $UpscaledDir -File -ErrorAction Ignore | Remove-Item -Force

    # Extract frames
    & $FFmpeg -y `
        -i "$($B.FullName)" `
        "$FramesDir/frame_%06d.bmp"

    # Upscale
    & $ESRGAN `
        -i "$FramesDir" `
        -o "$UpscaledDir" `
        -n $Model `
        -s 2 `
        -t $TileSize 

    # Repack to a high-quality *lossy* intermediate to reduce disk usage.
    # Note: using NVENC to match the final output pipeline and enable concat/mux with stream copy.
    & $FFmpeg -y `
        -framerate $FPS `
        -i "$UpscaledDir/frame_%06d.png" `
        -c:v hevc_nvenc `
        -preset p6 `
        -tune hq `
        -cq 20 `
        -b:v 0 `
        -spatial-aq 1 `
        -aq-strength 8 `
        "$OutBlock"

    Add-Content $ConcatList "file '$OutBlock'"
}

# -----------------------------
# 3. Concatenate
# -----------------------------

Write-Host "Concatenating blocks..."

& $FFmpeg -y `
    -f concat `
    -safe 0 `
    -i "$ConcatList" `
    -c copy `
    "$FinalIntermediate"

# -----------------------------
# 4. Mux original audio (no re-encode)
# -----------------------------

Write-Host "Final mux (copy video + original audio)..."

& $FFmpeg -y `
    -i "$FinalIntermediate" `
    -i "$InputVideo" `
    -map 0:v `
    -map 1:a? `
    -c:v copy `
    -c:a copy `
    "$OutputVid"

Write-Host "DONE"
Write-Host "Work directory preserved at: $WorkRoot"
Write-Host "You may delete it manually after verifying output."
