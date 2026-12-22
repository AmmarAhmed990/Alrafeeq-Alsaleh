# اختبار نسخة الكمبيوتر في CI: تثبيت، تشغيل، عدّ التنبيهات المجدولة في ويندوز، وصول تنبيه والتطبيق مغلق، ثم إزالة.
# (ASCII only output; Windows PowerShell 5.1 is needed for the WinRT types.)
$ErrorActionPreference = 'Stop'
$aumid = 'Alrafeeq.Alsaleh.Prayer'
$app = "$env:LOCALAPPDATA\Programs\Alrafeeq\alrafeeq_prayer.exe"
New-Item -ItemType Directory -Force shots | Out-Null
[void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function Scheduled { @([Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($aumid).GetScheduledToastNotifications()) }
function Shown { @([Windows.UI.Notifications.ToastNotificationManager]::History.GetHistory($aumid)).Count }
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen(0, 0, 0, 0, $bmp.Size)
  $bmp.Save("$PWD\shots\$name.png"); $g.Dispose(); $bmp.Dispose()
}

Start-Process -Wait "dist\AlrafeeqSetup.exe" '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'
if (-not (Test-Path $app)) { throw 'not installed' }

# 1) first run, no city: opens, nothing scheduled
$p = Start-Process $app -PassThru
Start-Sleep 12
if ($p.HasExited) { throw "app exited: $($p.ExitCode)" }
Shot '1_first_run'
$n = (Scheduled).Count; Write-Host "scheduled without a city: $n"
if ($n -ne 0) { throw 'expected 0' }
Stop-Process $p; $p.WaitForExit()

# 2) with a city: a month of alerts, and running again does not duplicate them
$prefs = "$env:APPDATA\com.alrafeeq\alrafeeq_prayer"
New-Item -ItemType Directory -Force $prefs | Out-Null
[IO.File]::WriteAllText("$prefs\shared_preferences.json", '{"flutter.pt_lat":21.4225,"flutter.pt_lng":39.8262}')
$counts = @()
foreach ($k in 1, 2) {
  $p = Start-Process $app -PassThru
  Start-Sleep 15
  if ($p.HasExited) { throw "app exited: $($p.ExitCode)" }
  if ($k -eq 1) { Shot '2_with_city' }
  Stop-Process $p; $p.WaitForExit()
  $counts += (Scheduled).Count
}
Write-Host "scheduled with a city: $($counts -join ', ')"
if ($counts[0] -lt 280 -or $counts[0] -gt 301) { throw 'unexpected count' }
if ([Math]::Abs($counts[0] - $counts[1]) -gt 1) { throw 'duplicates' }

# 3) app closed: Windows itself delivers the alert.
#    A longitude where Dhuhr begins about two minutes from now (4 minutes per degree), so the clock is not touched.
$now = [DateTime]::UtcNow
$lng = (720 - ($now.TimeOfDay.TotalMinutes + 2.5)) / 4
[IO.File]::WriteAllText("$prefs\shared_preferences.json", ('{"flutter.pt_lat":21.4225,"flutter.pt_lng":' + $lng.ToString('F4', [Globalization.CultureInfo]::InvariantCulture) + '}'))
$p = Start-Process $app -PassThru
Start-Sleep 12
Stop-Process $p; $p.WaitForExit()
$first = Scheduled | Sort-Object DeliveryTime | Select-Object -First 1
$wait = ($first.DeliveryTime.UtcDateTime - [DateTime]::UtcNow).TotalSeconds
Write-Host "app closed; next alert in $([int]$wait) s, in action center now: $(Shown)"
if ($wait -gt 300) { throw 'expected an alert within minutes' }
$before = (Scheduled).Count
Start-Sleep ([Math]::Max(1, [int]$wait + 4))
Shot '3_alert'
$shown = 0
for ($k = 0; $k -lt 10 -and -not $shown; $k++) { Start-Sleep 3; $shown = Shown }
Write-Host "scheduled $before -> $((Scheduled).Count), delivered in action center: $shown"

# does this runner show toasts at all? (a plain toast sent directly, same app id)
$notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($aumid)
$xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent('ToastText01')
$notifier.Show([Windows.UI.Notifications.ToastNotification]::new($xml))
Start-Sleep 3
Write-Host "notifier setting: $($notifier.Setting), direct toast in action center: $(Shown)"

# 4) uninstall removes the alerts
Start-Process -Wait "$env:LOCALAPPDATA\Programs\Alrafeeq\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES'
Start-Sleep 5
$left = (Scheduled).Count
Write-Host "scheduled after uninstall: $left, exe left: $(Test-Path $app)"
if ($left -ne 0) { throw 'alerts left after uninstall' }

# TEMP: screenshots in the log
foreach ($f in Get-ChildItem shots\*.png) {
  $img = [System.Drawing.Image]::FromFile($f.FullName)
  $ms = New-Object IO.MemoryStream
  $img.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg); $img.Dispose()
  $b64 = [Convert]::ToBase64String($ms.ToArray())
  for ($i = 0; $i -lt $b64.Length; $i += 3000) { Write-Host "SHOT|$($f.BaseName)|$($b64.Substring($i, [Math]::Min(3000, $b64.Length - $i)))" }
}
