param([string]$EvidenceDirectory=(Join-Path ([IO.Path]::GetTempPath()) ('cale-first-launch-check-'+[guid]::NewGuid().ToString('N'))))
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
if(Test-Path -LiteralPath $EvidenceDirectory){throw 'Regression evidence directory must be fresh'}
[void](New-Item -ItemType Directory -Path $EvidenceDirectory)
$baselineBlob='3fd011ce198cfc8befed3257bb66236fc061b17f'
function Read-Ast([string]$Path){
    $tokens=$null;$errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile($Path,[ref]$tokens,[ref]$errors)
    if($errors.Count){throw ($errors|Out-String)}
    return $ast
}
$candidate=Read-Ast (Join-Path $root 'fresh-install.ps1')
foreach($name in 'Get-InstallerContract','Update-FirstLaunchState'){
    $definition=$candidate.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq $name
    . ([scriptblock]::Create($definition.Extent.Text))
}
$script:starts=0;$script:matches=@();$script:receipts=0
function Get-Process {param($Name,$ErrorAction) $script:matches}
function Start-Process {param($FilePath,[switch]$PassThru) $script:starts++; New-FakeProcess 102}
function Write-FirstLaunchEvidence {param($State) $script:receipts++}
function New-FakeProcess([int]$Id){
    $p=[pscustomobject]@{Id=$Id;Path='C:\fixture\cale-workbench-next.exe';StartTime=[datetime]'2026-12-07T01:00:00Z';HasExited=$false}
    $p|Add-Member -MemberType ScriptMethod -Name Refresh -Value {}
    return $p
}
function New-State([bool]$Expected){
    $script:starts=0;$script:matches=@();$script:receipts=0
    return @{InstallerLaunchExpected=$Expected;ExplicitStartAttempted=$false;Process=$null;Evidence=[ordered]@{process_observed=$false;explicit_start_attempted=$false}}
}
function Assert([bool]$Condition,[string]$Message){if(!$Condition){throw $Message}}
function Assert-Throws([scriptblock]$Action,[string]$Pattern){
    try{&$Action}catch{if($_.Exception.Message -like $Pattern){return};throw}
    throw "Expected failure: $Pattern"
}
$results=[Collections.Generic.List[object]]::new()
function Passed([string]$Name){$results.Add(@{name=$Name;passed=$true})}

# Reproduce the actual old masking seam, with an absent/previously-exited installer launch.
# Exact archived control flow from the baseline Git blob above. Never runs the old installer.
$archivedMaskingControlFlow=@'
$app=Get-Process -Name 'cale-workbench-next' -ErrorAction SilentlyContinue |Where-Object Path -eq $exe |Select-Object -First 1
if(!$app){$app=Start-Process -FilePath $exe -PassThru}
'@
$exe='C:\fixture\cale-workbench-next.exe'
$state=New-State $true
. ([scriptblock]::Create($archivedMaskingControlFlow))
Assert ($script:starts -eq 1) 'Original control flow did not reproduce its recovery launch'
Passed 'original_auto_open_absent_reproduces_silent_relaunch'

$state=New-State $true
1..3|ForEach-Object {Update-FirstLaunchState $state $exe}
Assert ($script:starts -eq 0 -and !$state.Process -and !$state.ExplicitStartAttempted) 'Auto-open absence triggered a recovery launch'
Passed 'auto_open_absent_never_starts_even_across_polling'

$state=New-State $true
$first=New-FakeProcess 100;$script:matches=@($first)
Update-FirstLaunchState $state $exe
Assert ($state.Process -eq $first -and $state.Evidence.process_id -eq 100 -and $state.Evidence.process_start_utc) 'First observed identity not retained'
Passed 'auto_open_retains_observed_process_identity'
$first.HasExited=$true;$script:matches=@(New-FakeProcess 101)
Assert-Throws {Update-FirstLaunchState $state $exe} '*first application process exited*'
Assert ($state.Process.Id -eq 100 -and $script:starts -eq 0) 'Exited first process was replaced'
Passed 'exited_first_process_rejects_replacement_without_relaunch'

$state=New-State $false
Update-FirstLaunchState $state $exe
Update-FirstLaunchState $state $exe
Assert ($script:starts -eq 1 -and $state.ExplicitStartAttempted -and $state.Evidence.explicit_start_attempted -and $script:receipts -eq 1) 'Passive first start was missing or repeated'
Passed 'passive_no_R_permits_exactly_one_explicit_first_start'
$state.Process.HasExited=$true
Assert-Throws {Update-FirstLaunchState $state $exe} '*first application process exited*'
Assert ($script:starts -eq 1) 'Failed explicit first start was retried'
Passed 'failed_explicit_first_start_is_never_retried'

$state=New-State $true;$script:matches=@((New-FakeProcess 100),(New-FakeProcess 101))
Assert-Throws {Update-FirstLaunchState $state $exe} '*More than one*'
Assert ($script:starts -eq 0) 'Ambiguous processes triggered launch'
Passed 'ambiguous_installed_processes_fail_without_launch'

foreach($case in @(
    @('0.24.228',$true,$true,$true),@('0.24.228',$false,$true,$false),
    @('0.24.221',$true,$false,$true),@('0.24.221',$false,$false,$false),
    @('0.24.75',$true,$false,$false)
)){
    $contract=Get-InstallerContract ([version]$case[0]) $case[1]
    Assert ($contract.Modern -eq $case[2] -and $contract.Manual -eq $case[3] -and $contract.Arguments -ceq '/P') 'Installer contract changed'
    Passed "preserved_contract_$($case[0])_interactive_$($case[1])"
}
$startCalls=@($candidate.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Start-Process'},$true))
Assert ($startCalls.Count -eq 3) 'Unexpected Start-Process site outside setup branches and controlled explicit first start'
Passed 'no_uncontrolled_recovery_Start_Process_site'

# Test the production writer itself, independently of the mocked process path.
$writer=$candidate.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$true)|Where-Object Name -eq 'Write-FirstLaunchEvidence'
. ([scriptblock]::Create($writer.Extent.Text))
$evidencePath=Join-Path $EvidenceDirectory 'controlled-failure-evidence.json'
Write-FirstLaunchEvidence @{ReceiptPath=$evidencePath;Evidence=[ordered]@{passed=$false;failure='The first application process exited; recovery launch is forbidden';process_id=100;process_start_utc='2026-12-07T01:00:00.0000000Z';explicit_start_attempted=$false}}
$saved=Get-Content $evidencePath -Raw|ConvertFrom-Json
Assert (!$saved.passed -and $saved.process_id -eq 100 -and !$saved.explicit_start_attempted -and $saved.failure -like '*first application process exited*') 'Failure and exact observed candidate evidence were not retained'
Passed 'production_writer_retains_failed_first_process_receipt'

$report=@{baseline_blob_sha1=$baselineBlob;passed=$true;model_or_app_or_installer_executed=$false;cases=$results;count=$results.Count}
$report|ConvertTo-Json -Depth 8|Set-Content (Join-Path $EvidenceDirectory 'test-result.json') -Encoding utf8NoBOM
"PASS $($results.Count) controlled PowerShell regressions; no app or installer execution"
