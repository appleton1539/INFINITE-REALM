# INFINITE REALM Local AI Relay (development)

This is the first, local-only inference bridge for testing the Ollama model. It is deliberately **not** the production game Relay yet.

## Requirements

- Windows 10/11
- Node.js 20+
- Ollama running at `http://127.0.0.1:11434`
- Model `hf.co/gguf/Qwen3.5-2B-GGUF:Q4_K_M` already pulled

## Setup (PowerShell)

From the repository root:

```powershell
Copy-Item ai-relay/.env.example ai-relay/.env
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($bytes)
$rng.Dispose()
$token = -join ($bytes | ForEach-Object { $_.ToString('x2') })
$path = 'ai-relay/.env'
Write-Host "Local Relay token (copy this for the second PowerShell window): $token"
$content = Get-Content $path -Raw
$content = $content.Replace('replace_with_64_hex_characters', $token)
[System.IO.File]::WriteAllText((Resolve-Path $path), $content, [System.Text.UTF8Encoding]::new($false))
node ai-relay/server.mjs
```

Keep this PowerShell window open while testing. The server reads `ai-relay/.env` automatically. The token is a local development secret; never commit it or put it in the website.

## Smoke test (a second PowerShell window)

```powershell
Invoke-RestMethod http://127.0.0.1:8787/health
```

Then test a chat request (replace the token with the value generated in the first window):

```powershell
$headers = @{ Authorization = "Bearer YOUR_64_HEX_TOKEN" }
$body = @{
  messages = @(
    @{ role = 'system'; content = '你是 INFINITE REALM 的繁體中文測試助理。不得替玩家決定行動。' },
    @{ role = 'user'; content = '請用三句話描寫一座廢棄研究所的入口。' }
  )
} | ConvertTo-Json -Depth 5
Invoke-RestMethod -Uri http://127.0.0.1:8787/v1/chat/completions -Method Post -Headers $headers -ContentType 'application/json' -Body $body
```

## Security and current scope

- Binds to `127.0.0.1` by default; it is not reachable by other computers.
- Requires a 64-character random bearer token and compares it in constant time.
- Allows only explicitly configured browser origins; no wildcard CORS.
- Limits request size, message count, message length and total prompt size.
- Does not accept a model name or upstream URL from the caller; the Ollama target and model are server configuration.
- Does not expose Supabase service-role credentials.
- Does not yet validate Supabase JWTs, load GM-only story context, execute game actions, or create AI check suggestions. Do not enter it as a production GM Relay endpoint in the live game page. Those features require a separate authenticated server-side integration phase.
