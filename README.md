# smaug-ai-text-detection
ai text detection using abacusai--Smaug-AI-Text-Detector-E4B

### Installation
## windows

requires Python.3.11


cd into the downloaded directory, for example...

```powershell
C:\AI\smaug-ai-text-detection
```



run the installation script

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install.ps1
```

This creates the Python virtual environment, installs CUDA-enabled PyTorch 12.8, installs the application dependencies and checks GPU availability.




start smaug-ai-text-detection

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\start.ps1
```

The first launch downloads and loads the model. Allow time for the approximately 15 GB download.




open and test the API

[localhost:8000/docs](localhost:8000/docs)
[localhost:8000/health](localhost:8000/health)




### Usage
