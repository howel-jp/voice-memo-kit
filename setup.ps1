# voice-memo-kit venv setup.
# Creates the Python venv the launcher (transcribe.ps1) uses.
#
#   .\setup.ps1 -DataDir <dir>                       # build a new venv at <dir>\.venv (~7GB download)
#   .\setup.ps1 -DataDir <dir> -Python <python.exe>  # same, with that Python 3.13 (when "py -3.13" is not available)
#   .\setup.ps1 -DataDir <dir> -LinkTo <existing venv> # junction <dir>\.venv -> existing venv (no download)
#   .\setup.ps1                                        # same, at <kit-root>\.venv
#
# Requirements for a new build: Python 3.13 ("py -3.13", -Python <python.exe>, or python on PATH),
# NVIDIA GPU with a CUDA 12.x driver (requirements.txt pins torch cu126 wheels), ffmpeg on PATH.
# The Python version is checked before anything is created: whisperx 3.8.5 needs < 3.14, and the
# pinned pillow / filelock need >= 3.11. requirements.txt is a pip freeze made on Python 3.13 (#22).
#
# To rebuild an existing venv (e.g. one made with Python 3.10 before 0.11.0), move it aside first
# (README.md, the setup section: rebuilding the venv). This script never deletes or overwrites an existing venv.
#
# (Comments kept ASCII-only for Windows PowerShell 5.1.)

param(
    [string]$DataDir = "",
    [string]$LinkTo = "",
    [string]$Python = ""
)

$want = "3.13"

$kitRoot = $PSScriptRoot
$item = Get-Item -LiteralPath $kitRoot -Force
if ($item.LinkType) { $t = @($item.Target)[0]; if ($t) { $kitRoot = $t } }

$base = if ($DataDir) { $DataDir } else { $kitRoot }
if (-not (Test-Path $base)) { New-Item -ItemType Directory -Force $base | Out-Null }
$venv = Join-Path $base ".venv"
$venvPy = Join-Path $venv "Scripts\python.exe"

if (Test-Path $venvPy) {
    Write-Host "venv already exists: $venv"
} elseif ($LinkTo) {
    $targetPy = Join-Path $LinkTo "Scripts\python.exe"
    if (-not (Test-Path $targetPy)) { Write-Host "LinkTo is not a venv: $LinkTo" -ForegroundColor Red; exit 1 }
    New-Item -ItemType Junction -Path $venv -Target (Resolve-Path $LinkTo).Path | Out-Null
    Write-Host "linked: $venv -> $LinkTo"
} else {
    # $pyExe + $pyArgs, so that a -Python path with spaces works
    if ($Python) { $pyExe = $Python; $pyArgs = @() }
    elseif (Get-Command py -ErrorAction SilentlyContinue) { $pyExe = "py"; $pyArgs = @("-$want") }
    elseif (Get-Command python -ErrorAction SilentlyContinue) { $pyExe = "python"; $pyArgs = @() }
    else { Write-Host "Python $want not found. Install it or pass -Python <path to python.exe>." -ForegroundColor Red; exit 1 }
    $shown = (@($pyExe) + $pyArgs) -join " "
    $have = & $pyExe @pyArgs -c "import sys; print('%d.%d' % sys.version_info[:2])"
    if ($have -ne $want) {
        Write-Host "'$shown' is not Python $want (got: '$have'). Install Python $want or pass -Python <path to python.exe>. Nothing was created." -ForegroundColor Red
        exit 1
    }
    Write-Host "creating venv with '$shown' (Python $have) at $venv (this downloads ~7GB)..."
    & $pyExe @pyArgs -m venv "$venv"
    if (-not (Test-Path $venvPy)) { Write-Host "venv creation failed" -ForegroundColor Red; exit 1 }
    & $venvPy -m pip install --upgrade pip
    & $venvPy -m pip install -r (Join-Path $kitRoot "requirements.txt")
    if ($LASTEXITCODE -ne 0) { Write-Host "pip install failed" -ForegroundColor Red; exit 1 }
}

# Verify. An existing or linked venv of another Python is used as is, with a warning.
$have = & $venvPy -c "import sys; print('%d.%d' % sys.version_info[:2])"
if ($have -ne $want) {
    Write-Host "WARNING: this venv is Python $have, not $want. Its packages are not the ones in requirements.txt." -ForegroundColor Yellow
    Write-Host "  To rebuild it, see README.md (setup section, rebuilding the venv): move it aside, then run setup.ps1 again." -ForegroundColor Yellow
}
& $venvPy -c "import torch, whisperx; print('torch', torch.__version__, '| cuda available:', torch.cuda.is_available())"
if ($LASTEXITCODE -ne 0) { Write-Host "verification failed: torch/whisperx not importable" -ForegroundColor Red; exit 1 }
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    Write-Host "WARNING: ffmpeg not found on PATH (needed for audio decoding)" -ForegroundColor Yellow
}
Write-Host "setup OK: $venvPy"
exit 0
