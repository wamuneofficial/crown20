# Запускает crown20.exe и нажимает кнопки мышью и клавишами, как игрок-хост.
# Вторым игроком входит test/client_test.gd через сетевой адрес компьютера.
param(
    [Parameter(Mandatory)] [string] $Exe,
    [Parameter(Mandatory)] [string] $Godot,
    [Parameter(Mandatory)] [string] $Output
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public struct Point { public int X, Y; }
public struct Area { public int Left, Top, Right, Bottom; }
public static class Win {
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr window, ref Point point);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr window, out Area area);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
}
'@

$KeyD = @(0x44, 0x20)
$KeyEsc = @(0x1B, 0x01)

function Get-GameArea {
    $corner = New-Object Point
    $area = New-Object Area
    [void][Win]::ClientToScreen($window, [ref]$corner)
    [void][Win]::GetClientRect($window, [ref]$area)
    return @{ X = $corner.X; Y = $corner.Y; Width = $area.Right; Height = $area.Bottom }
}

# Координаты - для окна 1280x720. На раннере экран меньше, поэтому пересчитываем.
function Move-Mouse([int] $x, [int] $y) {
    $area = Get-GameArea
    $scale = $area.Width / 1280
    [void][Win]::SetCursorPos($area.X + $x * $scale, $area.Y + $y * $scale)
    Start-Sleep -Milliseconds 200
}

function Send-Click([int] $x, [int] $y) {
    Move-Mouse $x $y
    [Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 100
    [Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 300
}

function Send-Key($key, [int] $milliseconds) {
    [Win]::keybd_event($key[0], $key[1], 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds $milliseconds
    [Win]::keybd_event($key[0], $key[1], 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 300
}

function Save-Picture([string] $name) {
    $area = Get-GameArea
    $picture = New-Object System.Drawing.Bitmap $area.Width, $area.Height
    $graphics = [System.Drawing.Graphics]::FromImage($picture)
    $graphics.CopyFromScreen($area.X, $area.Y, 0, 0, $picture.Size)
    $picture.Save("$Output\$name.png")
    $graphics.Dispose()
    $picture.Dispose()
}

function Wait-Client([string] $text) {
    for ($i = 0; $i -lt 200; $i++) {
        if ((Get-Content $clientLog -Raw -Encoding utf8) -match $text) {
            Write-Host "Второй игрок: $text"
            return
        }
        if ($client.HasExited) { break }
        Start-Sleep -Milliseconds 200
    }
    Save-Picture 'error'
    throw "Не дождался от второго игрока: $text"
}

New-Item -ItemType Directory -Force $Output | Out-Null
$gameLog = "$Output\game.log"
$clientLog = "$Output\client.log"
$clientErrors = "$Output\client_errors.log"
$address = (Get-NetIPConfiguration | Where-Object IPv4DefaultGateway | Select-Object -First 1).IPv4Address.IPAddress
Write-Host "Адрес компьютера в сети: $address"

$game = Start-Process $Exe -PassThru -ArgumentList "--resolution 960x540 --position 10,40 --log-file `"$gameLog`""
$client = $null
try {
    for ($i = 0; $i -lt 100 -and $game.MainWindowHandle -eq 0; $i++) {
        Start-Sleep -Milliseconds 200
        $game.Refresh()
    }
    $window = $game.MainWindowHandle
    if ($window -eq 0) { throw 'Окно игры не открылось' }
    [void][Win]::SetForegroundWindow($window)
    Start-Sleep 4
    Save-Picture '1_menu'

    Send-Click 640 233
    $client = Start-Process $Godot -PassThru -NoNewWindow -RedirectStandardOutput $clientLog `
        -RedirectStandardError $clientErrors `
        -ArgumentList "--headless --path . --script res://test/client_test.gd -- $address"
    [void]$client.Handle
    Wait-Client 'ВОШЕЛ В ЛОББИ'
    Start-Sleep 1
    Save-Picture '2_lobby'

    Send-Click 640 393
    Wait-Client 'МАТЧ НАЧАЛСЯ'
    Start-Sleep 1
    Send-Click 860 117
    Save-Picture '3_build'
    Send-Click 640 568
    Wait-Client 'ВИЖУ ДВУХ ПЕРСОНАЖЕЙ'
    Send-Key $KeyD 700
    Wait-Client 'ХОСТ ИДЕТ'
    Send-Click 900 360
    Wait-Client 'ХОСТ БЬЕТ'
    Save-Picture '4_battle'

    Send-Key $KeyEsc 100
    Save-Picture '5_esc'
    Send-Click 640 350
    Wait-Client 'ВСЕ ПРОШЛО'
    Save-Picture '6_menu_again'
    if (-not $client.WaitForExit(10000) -or $client.ExitCode -ne 0) { throw 'Второй игрок завершился с ошибкой' }

    # Кнопка "Выход" должна закрыть игру.
    Send-Click 640 470
    if (-not $game.WaitForExit(10000)) { throw 'Кнопка "Выход" не закрыла игру' }
    Write-Host "Игра закрылась, код $($game.ExitCode)"
}
finally {
    if (-not $game.HasExited) { $game.Kill() }
    if ($client -and -not $client.HasExited) { $client.Kill() }
    Start-Sleep 1
    foreach ($log in $gameLog, $clientLog, $clientErrors) {
        if (Test-Path $log) { Write-Host "--- $log"; Get-Content $log -Encoding utf8 | Write-Host }
    }
}
if (Select-String -Path $gameLog, $clientErrors -Pattern 'SCRIPT ERROR' -Quiet) { throw 'В игре есть ошибки скриптов' }
Write-Host 'crown20.exe работает на Windows'
