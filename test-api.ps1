$ErrorActionPreference = "Stop"
$body = @{
    text = "I took a pail of water that stood near the rail, and, leaning far out, poured it over my head and shoulders. As I turned, dripping, Jones touched me on the arm. This is a short API smoke test for the locally hosted Smaug AI text detector."
} | ConvertTo-Json -Depth 5

Write-Host "Checking health..."
Invoke-RestMethod -Uri "http://127.0.0.1:8000/health" | ConvertTo-Json -Depth 8
Write-Host "Submitting analysis..."
$result = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/analyze" -Method Post -ContentType "application/json" -Body $body
$result | ConvertTo-Json -Depth 15
