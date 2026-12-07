param([Parameter(Mandatory)][ValidatePattern('^rust-v[0-9]+\.[0-9]+\.[0-9]+$')][string]$Tag,[switch]$Interactive,
    [string]$InstallerPath,[string]$InstallerSha256,[long]$InstallerBytes=0)
$ErrorActionPreference='Stop'
function Get-InstallerContract([version]$Version,[bool]$Interactive) {
    # 228 uses the currentUser Tauri NSIS C.A.L.E contract. Older tags retain their checks.
    $modern=$Version -ge [version]'0.24.228'
    $themed=$Version -ge [version]'0.24.76'
    $manual=$themed -and $Interactive
    @{
        Modern=$modern; Manual=$manual
        Product=if($modern){'C.A.L.E'}else{'Cale Workbench Preview'}
        Asset=if($modern){'C.A.L.E_'+$Version.ToString()+'_x64-setup.exe'}else{'Cale-AI-Workbench-light-Setup.exe'}
        Arguments='/P'
        PanelTitle=if($modern){'C.A.L.E installation progress'}else{'C.A.L.E. installation progress'}
        InstallLabel=if($modern){'Install C.A.L.E'}else{'Install Workbench'}
        FinishLabel=if($modern){'Open C.A.L.E'}else{'Finish'}
        Shortcut=if($modern){'*C.A.L.E*.lnk'}else{'*Cale*lnk'}
        ProjectionExpected=$themed
    }
}
function Write-FirstLaunchEvidence([hashtable]$State) {
    $json=$State.Evidence|ConvertTo-Json -Depth 4 -Compress
    [IO.File]::WriteAllText($State.ReceiptPath,$json,[Text.UTF8Encoding]::new($false))
    # This workflow has no artifact upload: retain the same bounded receipt in its log.
    Write-Host "FIRST_LAUNCH_EVIDENCE $json"
}
function Update-FirstLaunchState([hashtable]$State,[string]$Exe) {
    if(!$State.Process){
        $matches=@(Get-Process -Name 'cale-workbench-next' -ErrorAction SilentlyContinue |Where-Object Path -eq $Exe)
        if($matches.Count -gt 1){throw 'More than one installed application process appeared on first launch'}
        if($matches.Count -eq 1){$State.Process=$matches[0]}
        elseif(!$State.InstallerLaunchExpected -and !$State.ExplicitStartAttempted){
            # /P without /R deliberately does not launch. This is its first start, not recovery.
            $State.ExplicitStartAttempted=$true
            $State.Evidence.explicit_start_attempted=$true
            Write-FirstLaunchEvidence $State
            $State.Process=Start-Process -FilePath $Exe -PassThru
        }
    }
    if($State.Process){
        $State.Evidence.process_observed=$true
        $State.Evidence.process_id=$State.Process.Id
        $State.Evidence.process_start_utc=$State.Process.StartTime.ToUniversalTime().ToString('o')
        $State.Process.Refresh()
        if($State.Process.HasExited){throw 'The first application process exited; recovery launch is forbidden'}
    }
}
$version=$Tag.Substring(6)
$contract=Get-InstallerContract ([version]$version) ([bool]$Interactive)
$base=Join-Path $env:LOCALAPPDATA $contract.Product
$key='HKCU:/Software/Microsoft/Windows/CurrentVersion/Uninstall/'+$contract.Product
if((Test-Path $base) -or (Test-Path $key) -or (Test-Path "$env:APPDATA/com.calemedia.workbench.next")){throw 'A fresh profile is required'}
if($InstallerPath){
    # Only the isolated authenticated fetch job handles draft credentials/assets.
    if($InstallerSha256 -cnotmatch '^[a-f0-9]{64}$' -or $InstallerBytes -le 0 -or ![IO.Path]::IsPathFullyQualified($InstallerPath) -or !(Test-Path -LiteralPath $InstallerPath -PathType Leaf)){throw 'Exact transferred installer path/bytes/SHA required'}
    $package=$InstallerPath
    if((Get-Item -LiteralPath $package).Length -ne $InstallerBytes -or (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InstallerSha256){throw 'Transferred candidate installer bytes differ'}
    $asset=@([pscustomobject]@{size=$InstallerBytes;digest=('sha256:'+$InstallerSha256)})
}else{
    if($InstallerSha256 -or $InstallerBytes){throw 'Transferred installer metadata requires a local installer path'}
    $release=Invoke-RestMethod "https://api.github.com/repos/CaleMediaDev/cale-ai-workbench-downloads/releases/tags/$Tag"
    $asset=@($release.assets|Where-Object name -eq $contract.Asset)
    if($asset.Count -ne 1 -or $asset[0].digest -notmatch '^sha256:[0-9a-f]{64}$'){throw 'Expected one verified installer'}
    $package=Join-Path $env:RUNNER_TEMP 'CaleSetup.exe'
    Invoke-WebRequest $asset[0].browser_download_url -OutFile $package
    if("sha256:$((Get-FileHash $package).Hash.ToLowerInvariant())" -cne $asset[0].digest){throw 'Release payload differs'}
}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class InstallerWindow {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string className, string title);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, IntPtr wparam, IntPtr lparam);
}
'@
# Modern GUI Finish runs RunMainBinary. Passive /P has no /R and does not auto-open.
# Older installer contracts retain their previous explicit-if-absent behavior.
$firstLaunch=@{
    InstallerLaunchExpected=($contract.Modern -and $contract.Manual)
    ExplicitStartAttempted=$false; Process=$null
    ReceiptPath=(Join-Path $env:RUNNER_TEMP 'Cale-first-launch.json')
    Evidence=[ordered]@{
        schema='cale.fresh-install.first-launch.v1'; tag=$Tag
        installer_launch_expected=($contract.Modern -and $contract.Manual)
        finish_click_posted=$false; explicit_start_attempted=$false
        process_observed=$false; process_id=$null; process_start_utc=$null
        window_and_webview_ready=$false; passed=$false; failure=$null
    }
}
Write-FirstLaunchEvidence $firstLaunch
$timer=[Diagnostics.Stopwatch]::StartNew()
$manual=$contract.Manual
$setup=if($manual){Start-Process -PassThru -FilePath $package}else{Start-Process -PassThru -FilePath $package -ArgumentList $contract.Arguments}
$seen=$false
$clickedInstall=$false
$clickedFinish=$false
while(!$setup.HasExited -and $timer.Elapsed.TotalMinutes -lt 7){
    $setup.Refresh()
    if($setup.MainWindowHandle -ne [IntPtr]::Zero){
        $panel=[InstallerWindow]::FindWindowEx($setup.MainWindowHandle,[IntPtr]::Zero,'CaleProjectionProgress',$contract.PanelTitle)
        if($panel -ne [IntPtr]::Zero -and [InstallerWindow]::IsWindowVisible($panel)){
            $details=[InstallerWindow]::FindWindowEx($panel,[IntPtr]::Zero,'Button','Show details')
            if($details -ne [IntPtr]::Zero -and [InstallerWindow]::IsWindowVisible($details)){$seen=$true}
            if($manual){
                $caption=if(!$clickedInstall){$contract.InstallLabel}else{$contract.FinishLabel}
                $action=[InstallerWindow]::FindWindowEx($panel,[IntPtr]::Zero,'Button',$caption)
                if(!$clickedFinish -and $action -ne [IntPtr]::Zero -and [InstallerWindow]::IsWindowVisible($action)){
                    if(![InstallerWindow]::PostMessage($action,245,[IntPtr]::Zero,[IntPtr]::Zero)){throw "Could not click $caption"}
                    if($clickedInstall){
                        $clickedFinish=$true
                        $firstLaunch.Evidence.finish_click_posted=$true
                        Write-FirstLaunchEvidence $firstLaunch
                    }else{$clickedInstall=$true}
                }
            }
        }
    }
    Start-Sleep -Milliseconds 150
}
if(!$setup.HasExited -or $setup.ExitCode -ne 0){throw 'Setup failed or timed out'}
if($manual -and (!$clickedInstall -or !$clickedFinish)){throw 'Interactive installation did not complete all three pages'}
$timer.Stop()
$base=(Get-ItemPropertyValue -Path $key -Name InstallLocation).Trim('"')
$exe=Join-Path $base 'cale-workbench-next.exe'
if($contract.Modern){
    $registration=Get-ItemProperty -LiteralPath $key
    if($registration.DisplayName -cne $contract.Product -or $registration.DisplayVersion -cne $version -or -not [string]::Equals([IO.Path]::GetFullPath($base),[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA $contract.Product)),[StringComparison]::OrdinalIgnoreCase)){throw 'Current per-user C.A.L.E registration or default install location differs'}
}
$installedVersion=(Get-Item $exe).VersionInfo
if($contract.Modern){
    $expectedVersion=[version]$version
    if($installedVersion.FileMajorPart -ne $expectedVersion.Major -or $installedVersion.FileMinorPart -ne $expectedVersion.Minor -or $installedVersion.FileBuildPart -ne $expectedVersion.Build -or $installedVersion.FilePrivatePart -ne 0){throw 'Installed PE version differs from the requested stable release'}
}elseif($installedVersion.ProductVersion -ne $version){throw 'Missing installed version or registration'}
if(!(Test-Path $key)){throw 'Missing installed version or registration'}
try{
    $deadline=(Get-Date).AddSeconds(70)
    do{
        Update-FirstLaunchState $firstLaunch $exe
        $app=$firstLaunch.Process
        $view=$null
        if($app){$view=Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe' AND ParentProcessId=$($app.Id)"}
        if($app -and $app.MainWindowHandle -ne [IntPtr]::Zero -and $view){break};Start-Sleep -Seconds 1
    }while((Get-Date) -lt $deadline)
    if(!$app -or $app.MainWindowHandle -eq [IntPtr]::Zero -or !$view){throw 'The first application window and WebView2 did not start; no recovery launch was attempted'}
    $firstLaunch.Evidence.window_and_webview_ready=$true
    $node=Join-Path $base 'runtime/node.exe'
    $env:PLAYWRIGHT_BROWSERS_PATH=Join-Path $base 'runtime/browsers'
    $playwright=Join-Path $base 'runtime/node_modules/playwright'
    $env:CHECK_PLAYWRIGHT=$playwright
    $source=@'
const {chromium}=require(process.env.CHECK_PLAYWRIGHT);
(async()=>{const b=await chromium.launch({channel:'chromium',headless:true,chromiumSandbox:true});try{const page=await b.newPage();await page.setContent('<title>Local project</title>');if(await page.title()!=='Local project')throw Error('Bundled browser could not render');}finally{await b.close()}})().catch(e=>{console.error(e);process.exitCode=1});
'@
    & $node -e $source
    if($LASTEXITCODE){throw 'Installed browser failed'}

    $shortcuts=@(Get-ChildItem ([Environment]::GetFolderPath('DesktopDirectory')),([Environment]::GetFolderPath('Programs')) -Filter $contract.Shortcut -Recurse -File)
    if(!$shortcuts.Count){throw 'Workbench shortcut missing'}
    if($contract.Modern){
        $shell=New-Object -ComObject WScript.Shell
        $matching=@($shortcuts|Where-Object {[string]::Equals($shell.CreateShortcut($_.FullName).TargetPath,$exe,[StringComparison]::OrdinalIgnoreCase)})
        if(!$matching.Count){throw 'C.A.L.E shortcut does not target the installed application'}
    }
    if($contract.ProjectionExpected -and !$seen){throw 'Projection Room did not appear'}
    if([version]$version -ge [version]'0.24.76' -and (Test-Path "$env:PLAYWRIGHT_BROWSERS_PATH/chromium_headless_shell-1252")){throw 'Redundant browser shipped'}
    $bytes=(Get-ChildItem $base -Recurse -File|Measure-Object Length -Sum).Sum
    $app.Refresh()
    if($app.HasExited){throw 'The first application process exited during installed checks; recovery launch is forbidden'}
    $firstLaunch.Evidence.passed=$true
    $receipt="Windows $([Environment]::OSVersion.Version), Workbench $version, setup $($timer.Elapsed.TotalSeconds.ToString('0.0')) seconds, download $($asset[0].size) bytes, installed $bytes bytes, projection expected $($contract.ProjectionExpected) and visible $seen, interactive welcome and finish $clickedFinish, first launch and offline bundled Chromium passed."
    $receipt
    if($env:GITHUB_STEP_SUMMARY){Add-Content $env:GITHUB_STEP_SUMMARY $receipt}
}catch{
    $firstLaunch.Evidence.passed=$false
    $firstLaunch.Evidence.failure=$_.Exception.Message
    throw
}finally{
    Write-FirstLaunchEvidence $firstLaunch
    $app=$firstLaunch.Process
    if($app -and !$app.HasExited){[void]$app.CloseMainWindow()}
}
