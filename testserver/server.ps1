# Local test server (127.0.0.1 only). ASCII-only on purpose (Windows PowerShell 5.1 reads files as ANSI).
#  - serves the project folder as static files
#  - serves a TEST version of /config.js (AI on, endpoint = this server) without touching the real config.js
#  - POST /api/recommend: saves the request to .testai/inbox/<id>.json and waits for
#    .testai/outbox/<id>.json (written by the helper agent), then returns it
param([int]$Port = 8787, [int]$WaitSeconds = 150)

$root   = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$inbox  = Join-Path $root '.testai\inbox'
$outbox = Join-Path $root '.testai\outbox'
New-Item -ItemType Directory -Force $inbox, $outbox | Out-Null

$handler = {
  param($ctx, $root, $inbox, $outbox, $WaitSeconds)
  $utf8 = New-Object System.Text.UTF8Encoding $false
  $types = @{ '.html'='text/html'; '.js'='text/javascript'; '.json'='application/json'; '.md'='text/plain'; '.css'='text/css'; '.txt'='text/plain' }
  function Send($ctx, [int]$code, [string]$type, [byte[]]$bytes) {
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = "$type; charset=utf-8"
    $ctx.Response.Headers.Add('Cache-Control', 'no-store')
    $ctx.Response.ContentLength64 = $bytes.Length
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $ctx.Response.OutputStream.Close()
  }
  try {
    $path = [uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath)
    if ($ctx.Request.HttpMethod -eq 'POST' -and ($path -eq '/api/recommend' -or $path -eq '/api/chat')) {
      $body = (New-Object System.IO.StreamReader($ctx.Request.InputStream, $utf8)).ReadToEnd()
      if ($path -eq '/api/chat') {
        # chatbot: wrap the request and attach the oreums.json stored on this server
        $data = [System.IO.File]::ReadAllText((Join-Path $root 'oreums.json'), $utf8).TrimStart([char]0xFEFF)
        $body = '{"type":"chat","request":' + $body + ',"oreums":' + $data + '}'
      }
      $id = [guid]::NewGuid().ToString('N')
      [System.IO.File]::WriteAllText((Join-Path $inbox "$id.json"), $body, $utf8)
      $out = Join-Path $outbox "$id.json"
      $until = (Get-Date).AddSeconds($WaitSeconds)
      while (-not (Test-Path $out) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 300 }
      if (-not (Test-Path $out)) {
        Remove-Item (Join-Path $inbox "$id.json") -ErrorAction SilentlyContinue
        Send $ctx 504 'application/json' ($utf8.GetBytes('{"error":"helper agent did not answer in time"}'))
        return
      }
      Start-Sleep -Milliseconds 400
      Send $ctx 200 'application/json' ([System.IO.File]::ReadAllBytes($out))
      return
    }
    if ($ctx.Request.HttpMethod -ne 'GET') { Send $ctx 405 'text/plain' ($utf8.GetBytes('method not allowed')); return }
    if ($path -eq '/') { $path = '/taste.html' }
    if ($path -eq '/config.js') {
      $js = 'const AI_CONFIG={enabled:true,endpoint:"/api/recommend",model:"local-test-agent",timeoutMs:' + ($WaitSeconds * 1000) + ',systemPromptUrl:"prompts/system-prompt.md"};' + 'const CHAT_CONFIG={enabled:true,endpoint:"/api/chat",timeoutMs:' + ($WaitSeconds * 1000) + ',systemPromptUrl:"prompts/system-prompt.md"};'
      Send $ctx 200 'text/javascript' ($utf8.GetBytes($js))
      return
    }
    $full = [System.IO.Path]::GetFullPath((Join-Path $root $path.TrimStart('/').Replace('/', '\')))
    $rel = $full.Substring([Math]::Min($root.Length, $full.Length)).TrimStart('\')
    $blocked = (-not $full.StartsWith($root)) -or ($rel -match '^(\.git|\.testai|\.claude|testserver)(\\|$)') -or ($rel -match '^\.env') -or ($rel -match '\.(key|pem)$')
    if ($blocked -or -not (Test-Path $full -PathType Leaf)) { Send $ctx 404 'text/plain' ($utf8.GetBytes('not found')); return }
    $ext = [System.IO.Path]::GetExtension($full).ToLower()
    $type = $types[$ext]; if (-not $type) { $type = 'application/octet-stream' }
    Send $ctx 200 $type ([System.IO.File]::ReadAllBytes($full))
  } catch {
    try { Send $ctx 500 'text/plain' ($utf8.GetBytes('server error')) } catch {}
  }
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()
Write-Host "TEST SERVER READY http://127.0.0.1:$Port/ (root: $root)"
$pool = [runspacefactory]::CreateRunspacePool(1, 8); $pool.Open()
while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  $ps = [powershell]::Create(); $ps.RunspacePool = $pool
  [void]$ps.AddScript($handler).AddArgument($ctx).AddArgument($root).AddArgument($inbox).AddArgument($outbox).AddArgument($WaitSeconds)
  [void]$ps.BeginInvoke()
}
