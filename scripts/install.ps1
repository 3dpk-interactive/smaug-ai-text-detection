$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

Write-Host "=== Smaug local API installer ===" -ForegroundColor Cyan

# Find a supported 64-bit Python runtime. Python 3.11 is preferred;
# Python 3.12 is also supported by the current PyTorch Windows wheels.
$pythonLauncher = Get-Command py -ErrorAction SilentlyContinue
$basePython = $null
$pythonVersion = $null

if ($pythonLauncher) {
    foreach ($candidate in @("3.11", "3.12")) {
        & $pythonLauncher.Source -$candidate -c "import sys; print(sys.version)" *> $null
        if ($LASTEXITCODE -eq 0) {
            $basePython = @($pythonLauncher.Source, "-$candidate")
            $pythonVersion = $candidate
            break
        }
    }
}

# Fall back to a python.exe already on PATH, but only accept 3.11 or 3.12.
if (-not $basePython) {
    $pythonCommand = Get-Command python -ErrorAction SilentlyContinue
    if ($pythonCommand -and $pythonCommand.Source -notlike "*WindowsApps*") {
        $versionText = & $pythonCommand.Source -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>$null
        if ($LASTEXITCODE -eq 0 -and $versionText -in @("3.11", "3.12")) {
            $basePython = @($pythonCommand.Source)
            $pythonVersion = $versionText
        }
    }
}

if (-not $basePython) {
    Write-Host "No supported Python installation was found." -ForegroundColor Red
    Write-Host "Install 64-bit Python 3.11 with this command:" -ForegroundColor Yellow
    Write-Host "  winget install --id Python.Python.3.11 -e"
    Write-Host "Then close and reopen PowerShell and run .\scripts\install.ps1 again."
    Write-Host "Alternatively install Python 3.12 from https://www.python.org/downloads/windows/"
    throw "Python 3.11 or 3.12 is required. No virtual environment was created."
}

Write-Host "Using Python $pythonVersion" -ForegroundColor Green

Write-Host "Checking NVIDIA driver..." -ForegroundColor Cyan
$nvidia = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if (-not $nvidia) {
    throw "nvidia-smi was not found. Install/update the NVIDIA Windows driver, reboot, then run this installer again."
}
& $nvidia.Source
if ($LASTEXITCODE -ne 0) { throw "nvidia-smi failed. Check the NVIDIA driver installation." }

$venvPython = Join-Path (Get-Location) ".venv\Scripts\python.exe"
if (-not (Test-Path $venvPython)) {
    if (Test-Path ".venv") {
        Write-Host "Removing incomplete project virtual environment..." -ForegroundColor Yellow
        Remove-Item -Recurse -Force ".venv"
    }
    if ($basePython.Count -eq 2) {
        & $basePython[0] $basePython[1] -m venv .venv
    } else {
        & $basePython[0] -m venv .venv
    }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $venvPython)) {
        throw "Could not create .venv using Python $pythonVersion. Check the Python installation and permissions."
    }
}

$python = (Resolve-Path $venvPython).Path
& $python -m pip install --upgrade pip setuptools wheel
if ($LASTEXITCODE -ne 0) { throw "Failed to upgrade pip/build tools." }

Write-Host "Installing CUDA 12.8 PyTorch wheels..." -ForegroundColor Yellow
& $python -m pip install torch torchvision --index-url https://download.pytorch.org/whl/cu128
if ($LASTEXITCODE -ne 0) { throw "PyTorch installation failed. Check internet access and the pip output." }

Write-Host "Installing API and model dependencies..." -ForegroundColor Yellow
& $python -m pip install -r requirements.txt
if ($LASTEXITCODE -ne 0) { throw "Application dependency installation failed." }

Write-Host "Verifying PyTorch CUDA..." -ForegroundColor Cyan
& $python -c "import torch; print('PyTorch:', torch.__version__); print('CUDA available:', torch.cuda.is_available()); print('GPU:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'NOT FOUND'); print('BF16 supported:', torch.cuda.is_bf16_supported() if torch.cuda.is_available() else False)"
if ($LASTEXITCODE -ne 0) { throw "CUDA verification failed." }
& $python -c "import torch; assert torch.cuda.is_available(), 'CUDA is not available to PyTorch'"
if ($LASTEXITCODE -ne 0) { throw "PyTorch cannot access CUDA. Check the NVIDIA driver and install output." }

Write-Host "Installation complete. Run .\start.ps1 to download and launch Smaug." -ForegroundColor Green
