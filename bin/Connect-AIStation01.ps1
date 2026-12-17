[CmdletBinding()]
param([ValidateSet('Auto','LAN','Cloud')] [string]$Route='Auto', [switch]$Check, [switch]$Verify)
$ErrorActionPreference='Stop'
$config = Join-Path $HOME '.ssh\rdp02.conf'
$profilePath = Join-Path $HOME '.ssh\rdp02.rdp'
if (!(Test-Path -LiteralPath $config) -or !(Test-Path -LiteralPath $profilePath)) { throw 'Missing local RDP configuration. See README.' }
if (Get-NetTCPConnection -LocalPort 13390 -State Listen -ErrorAction SilentlyContinue) { throw 'Local port 13390 is busy. Check the existing session.' }
function Open-StationDesktop {
    param([System.Diagnostics.Process]$Tunnel)
    $account = @(Get-Content -LiteralPath $profilePath | Where-Object { $_ -like 'username:s:*' })
    if ($account.Count -ne 1 -or !$account[0].Substring(11).Trim()) { throw 'Missing RDP account.' }
    $user = $account[0].Substring(11).Trim()
    Write-Host '请输入 01 的 Ubuntu 登录密码，然后按回车。关闭远程窗口即可断开。'
    $secret = Read-Host -AsSecureString 'RDP'
    if (!$secret -or !$secret.Length) { throw '未输入密码。' }
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @"
using System.Windows.Forms;
public class StationRdpHost : AxHost {
    public StationRdpHost(string id) : base(id) {}
    public object Client() { return GetOcx(); }
}
"@
    $form = New-Object System.Windows.Forms.Form
    try {
        $form.Text = 'AIStation01 | 正在连接'
        $form.WindowState = 'Maximized'
        if ($Verify) { $form.Opacity = 0; $form.ShowInTaskbar = $false }
        $id = (Get-Item 'Registry::HKEY_CLASSES_ROOT\MsTscAx.MsTscAx.12\CLSID').GetValue('')
        $hostControl = [StationRdpHost]::new($id)
        $hostControl.Dock = 'Fill'
        $form.Controls.Add($hostControl)
        $form.Show()
        $client = $hostControl.Client()
        $client.Server = '127.0.0.1'
        $client.DesktopWidth = 1920
        $client.DesktopHeight = 1080
        $client.UserName = $user
        $settings = $client.AdvancedSettings9
        $settings.RDPPort = 13390
        $settings.SmartSizing = $true
        $settings.EnableCredSspSupport = $true
        $settings.AuthenticationLevel = 2
        $settings.RedirectClipboard = $false
        $settings.RedirectPrinters = $false
        $settings.RedirectDrives = $false
        $settings.EnableAutoReconnect = $false
        if ($Tunnel.HasExited) { throw 'SSH 隧道已关闭，请重新连接。' }
        $settings.ClearTextPassword = [Net.NetworkCredential]::new('', $secret).Password
        $secret.Dispose()
        $client.Connect()
        $elapsed = [Diagnostics.Stopwatch]::StartNew()
        $connectedAt = $null
        while ($form.Visible) {
            [Windows.Forms.Application]::DoEvents()
            if ($form.IsDisposed -or !$form.Visible) { break }
            if ($Tunnel.HasExited) { throw 'SSH 隧道已断开。' }
            $state = $client.Connected
            if ($state -eq 0) { throw "桌面连接已断开，请检查密码和服务状态。代码 $($client.ExtendedDisconnectReason)" }
            if ($state -eq 1 -and $null -eq $connectedAt) {
                $connectedAt = $elapsed.Elapsed.TotalSeconds
                $form.Text = 'AIStation01 | Ubuntu · 1920 × 1080'
                $hostControl.Focus() | Out-Null
            }
            if ($null -eq $connectedAt -and $elapsed.Elapsed.TotalSeconds -gt 50) { throw '连接超时。' }
            if ($Verify -and $state -eq 1 -and ($elapsed.Elapsed.TotalSeconds - $connectedAt) -ge 12) {
                Write-Host 'RDP verified (12s)'
                $client.Disconnect()
                break
            }
            Start-Sleep -Milliseconds 25
        }
    } finally {
        $secret.Dispose()
        $form.Dispose()
    }
}

trap {
    if (!$Check -and !$Verify) {
        Write-Host $_.Exception.Message -ForegroundColor Red
        [void](Read-Host '按回车退出')
    }
    break
}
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
        if (!$Check) { Open-StationDesktop -Tunnel $proc }
        return
    } finally {
        if (!$proc.HasExited) {
            $proc.StandardInput.Close()
            if (!$proc.WaitForExit(4500)) { $proc.Kill() }
        }
        $proc.Dispose()
    }
}
