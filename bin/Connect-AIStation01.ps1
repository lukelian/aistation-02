[CmdletBinding()]
param([ValidateSet('Auto','LAN','Cloud')] [string]$Route='Auto', [switch]$Check)
$ErrorActionPreference='Stop'
$config = Join-Path $HOME '.ssh\rdp02.conf'
$profilePath = Join-Path $HOME '.ssh\rdp02.rdp'
if (!(Test-Path -LiteralPath $config) -or !(Test-Path -LiteralPath $profilePath)) { throw 'Missing local RDP configuration. See README.' }
if (Get-NetTCPConnection -LocalPort 13390 -State Listen -ErrorAction SilentlyContinue) { throw 'Local port 13390 is busy. Check the existing session.' }
$routes = if ($Route -eq 'Auto') { 'LAN','Cloud' } else { $Route }
foreach ($name in $routes) {
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo.FileName = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
    $proc.StartInfo.Arguments = "-F `"$config`" -T -L 127.0.0.1:13390:127.0.0.1:13390 rdp02-$name ~/Software/rdp02/connect"
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.RedirectStandardInput = $true
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $proc.StartInfo.CreateNoWindow = $true
    try {
        [void]$proc.Start()
        $errors = $proc.StandardError.ReadToEndAsync()
        $reply = $proc.StandardOutput.ReadLineAsync()
        if (!$reply.Wait(29000)) { throw 'Remote startup timed out.' }
        if ($reply.Result -eq 'BUSY') { throw 'Another remote desktop tunnel is active.' }
        if ($reply.Result -ne 'READY') {
            if ($name -eq 'LAN' -and $Route -eq 'Auto' -and $errors.Wait(2000) -and $errors.Result -match 'timed out|refused|resolve hostname|unreachable|No route') { continue }
            throw "SSH or remote desktop startup failed ($name). See docs."
        }
        $owner = Get-NetTCPConnection -State Listen -LocalPort 13390 -LocalAddress 127.0.0.1
        if ($proc.HasExited -or $owner.OwningProcess -ne $proc.Id) { throw 'Tunnel ownership mismatch.' }
        Write-Host "Ready ($name). Keep this window open."
        if (!$Check) { Start-Process -FilePath "$env:SystemRoot\System32\mstsc.exe" -ArgumentList ('"{0}" /prompt' -f $profilePath) -Wait }
        return
    } finally {
        if (!$proc.HasExited) {
            $proc.StandardInput.Close()
            if (!$proc.WaitForExit(4500)) { $proc.Kill() }
        }
        $proc.Dispose()
    }
}
