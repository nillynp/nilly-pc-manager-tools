<#
.SYNOPSIS


    100% portable: gracefully adapts on any Windows 10/11 PC (0 MB when unused)

.DESCRIPTION
    created by Nilly graphics
    https://nillygraphics.com/
#>

Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName PresentationFramework

$script:HubState = @{
    Initialized = $false
    MainWindow  = $null
    Ui          = $null
}






function Refresh-MyHubPage {
    $ui = $script:HubState.Ui

    # 1. RAM live status
    $mem = [NillyNative]::GetMemory()
    $availGB = [math]::Round($mem.ullAvailPhys / 1GB, 2)
    $totGB   = [math]::Round($mem.ullTotalPhys / 1GB, 1)
    $ui.TxtHubRamInfo.Text = "Ελεύθερη RAM τώρα: $availGB GB από $totGB GB ($($mem.dwMemoryLoad)% σε χρήση)"

    # 2. Firefox cache live size
    $ffRoot = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
    [long]$ffBytes = 0
    if (Test-Path $ffRoot) {
        Get-ChildItem $ffRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            foreach ($sub in @("cache2","startupCache")) {
                $p = Join-Path $_.FullName $sub
                if (Test-Path $p) { $ffBytes += [NillyNative]::GetDirSize($p) }
            }
        }
    }
    $ffMB = [math]::Round($ffBytes / 1MB, 1)
    $ffRunning = @(Get-Process -Name "firefox" -ErrorAction SilentlyContinue).Count
    $ui.TxtHubFFInfo.Text = "Firefox Cache (cache2 + startupCache): $ffMB MB  •  " + $(if ($ffRunning -gt 0) { "Ανοιχτό ($ffRunning διεργασίες — τα tabs επανέρχονται αυτόματα)" } else { "Κλειστό" })













































}

function Initialize-MyHubTool {
    param([System.Windows.Window]$MainWindow, [hashtable]$UiMap)
    if ($script:HubState.Initialized) { Refresh-MyHubPage; return }
    $script:HubState.Initialized = $true
    $script:HubState.MainWindow  = $MainWindow
    $script:HubState.Ui          = $UiMap

    $UiMap.BtnHubRefresh.Add_Click({ Refresh-MyHubPage })

    # 1. Clean RAM Now (exact Clean_RAM.bat working-set purge, safer & built-in!)
    $UiMap.BtnHubCleanRam.Add_Click({
        $ui = $script:HubState.Ui
        $ui.BtnHubCleanRam.IsEnabled = $false
        $ui.TxtHubStatus.Text = "Εκτέλεση αστραπιαίου καθαρισμού RAM (Working Set Purge)..."
        $script:HubState.MainWindow.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render)

        $before = [NillyNative]::GetMemory().ullAvailPhys
        Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
            try { if ($_.Handle) { [void][NillyNative]::EmptyWorkingSet($_.Handle) } } catch {}
        }
        Start-Sleep -Milliseconds 350
        $after = [NillyNative]::GetMemory().ullAvailPhys
        $freedMB = [math]::Max(0, [math]::Round(($after - $before) / 1MB, 1))
        $totalFreeGB = [math]::Round($after / 1GB, 2)

        Refresh-MyHubPage
        $ui.TxtHubStatus.Text = "[OK] Ελευθερώθηκαν ~$freedMB MB RAM! Συνολική ελεύθερη RAM τώρα: $totalFreeGB GB."
        $ui.BtnHubCleanRam.IsEnabled = $true
    })

    # 2. Clean Firefox Cache & Restart (exact Clean_Firefox_Cache.ps1 behavior!)
    $UiMap.BtnHubCleanFF.Add_Click({
        $ui = $script:HubState.Ui
        $ui.BtnHubCleanFF.IsEnabled = $false
        $ui.TxtHubStatus.Text = "Κλείσιμο Firefox (τα tabs θα επανέλθουν αυτόματα) & καθαρισμός cache2 + startupCache..."
        $script:HubState.MainWindow.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render)

        $wasRunning = $false
        $ff = Get-Process -Name "firefox" -ErrorAction SilentlyContinue
        if ($ff) {
            $wasRunning = $true
            $ff | ForEach-Object { try { [void]$_.CloseMainWindow() } catch {} }
            Start-Sleep -Seconds 3
            $still = Get-Process -Name "firefox" -ErrorAction SilentlyContinue
            if ($still) {
                $still | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Seconds 1
            }
        }

        $beforeFree = ([System.IO.DriveInfo]::new("C")).AvailableFreeSpace
        $ffLocal = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
        if (Test-Path $ffLocal) {
            Get-ChildItem $ffLocal -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                foreach ($sub in @("cache2","startupCache")) {
                    $p = Join-Path $_.FullName $sub
                    if (Test-Path $p) { Remove-Item "$p\*" -Recurse -Force -ErrorAction SilentlyContinue }
                }
            }
        }
        $freedMB = [math]::Max(0, [math]::Round((([System.IO.DriveInfo]::new("C")).AvailableFreeSpace - $beforeFree) / 1MB, 1))

        $ffExe = "C:\Program Files\Mozilla Firefox\firefox.exe"
        if ($wasRunning -and (Test-Path $ffExe)) {
            Start-Process -FilePath $ffExe
            Start-Sleep -Milliseconds 600
        }

        Refresh-MyHubPage
        $ui.TxtHubStatus.Text = "[OK] Καθαρίστηκε το Firefox Cache (~$freedMB MB ελεύθερα — cookies, κωδικοί & tabs ανέπαφα!)."
        $ui.BtnHubCleanFF.IsEnabled = $true
    })

































    Refresh-MyHubPage
}

Export-ModuleMember -Function Initialize-MyHubTool, Refresh-MyHubPage
