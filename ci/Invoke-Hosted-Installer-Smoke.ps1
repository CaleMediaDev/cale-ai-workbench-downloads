#requires -Version 7.4
param([Parameter(Mandatory)][ValidateSet('Fetch','Install')][string]$Mode)
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
if($env:GITHUB_REPOSITORY -cne 'CaleMediaDev/cale-ai-workbench-downloads' -or $env:GITHUB_EVENT_NAME -cne 'workflow_dispatch' -or $env:GITHUB_RUN_ATTEMPT -cne '1'){throw 'Only one new reviewed manual run; automatic rerun refused'}
$repo='CaleMediaDev/cale-ai-workbench-downloads';$run=Join-Path $env:RUNNER_TEMP $(if($Mode -ceq 'Fetch'){'cale-hosted-228-r4-assets'}else{'cale-hosted-228-r4'})
if(Test-Path -LiteralPath $run){throw 'Fresh job root required; preserve previous attempt'};[void][IO.Directory]::CreateDirectory($run)
function Save($name,$value){$p=Join-Path $run $name;$f=[IO.File]::Open($p,'CreateNew','Write','Read');try{$raw=[Text.UTF8Encoding]::new($false).GetBytes(($value|ConvertTo-Json -Depth 20)+"`n");$f.Write($raw);$f.Flush($true)}finally{$f.Dispose()}}
function ShaBytes([byte[]]$bytes){[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()}
$bindingRaw=[Text.UTF8Encoding]::new($false).GetBytes($env:CALE_BINDING_JSON)
if($bindingRaw.Length -gt 65536 -or $env:CALE_BINDING_SHA256 -cnotmatch '^[a-f0-9]{64}$' -or (ShaBytes $bindingRaw) -cne $env:CALE_BINDING_SHA256){throw 'Exact reviewed binding UTF8 bytes/SHA are required'}
$b=$env:CALE_BINDING_JSON|ConvertFrom-Json
if($b.format -cne 'cale-hosted-installer-228-r4-v1' -or $b.version -cne '0.24.228' -or $b.source_commit -cnotmatch '^(?!0{40})[a-f0-9]{40}$' -or $b.harness_commit -cne $env:GITHUB_SHA -or $b.public_updater_sha256 -cnotmatch '^[a-f0-9]{64}$'){throw 'Actual final228 source and reviewed workflow identity required'}
foreach($row in @($b.installer,$b.signature,$b.harness)){if($row.id -isnot [long] -and $row.id -isnot [int]){throw 'Exact numeric assetIDs required'};if($row.id -le 0 -or $row.bytes -le 0 -or $row.sha256 -cnotmatch '^[a-f0-9]{64}$'){throw 'Actual asset IDs/bytes/SHA required'}}
if(@(@($b.installer.id,$b.signature.id,$b.harness.id)|Select-Object -Unique).Count -ne 3 -or $b.draft_release_id -le 0 -or $b.installer.name -cne 'C.A.L.E_0.24.228_x64-setup.exe' -or $b.signature.name -cne ($b.installer.name+'.sig') -or $b.harness.name -cne 'cale-hosted-installer-228-qa-r4-native.zip' -or $b.harness.bytes -gt 1MB){throw 'Reviewed asset tuple or tiny harness boundary differs'}
[IO.File]::WriteAllBytes((Join-Path $run 'binding.json'),$bindingRaw)
$token=if($Mode -ceq 'Fetch'){$env:GH_TOKEN}else{''};if($Mode -ceq 'Fetch' -and [string]::IsNullOrWhiteSpace($token)){throw 'Explicit fetch-controller token required for draft assets'}
$headers=@{Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='cale-hosted-installer-qualification'}
if($Mode -ceq 'Fetch'){$headers.Authorization='Bearer '+$token}
function Api($path){Invoke-RestMethod -Uri ('https://api.github.com/repos/'+$repo+'/'+$path) -Headers $headers}
function PublicState{
 $latest=Api 'releases/latest'
 $rawClient=[Net.Http.HttpClient]::new();try{$raw=$rawClient.GetByteArrayAsync('https://raw.githubusercontent.com/'+$repo+'/main/windows-x64.json').GetAwaiter().GetResult()}finally{$rawClient.Dispose()}
 [ordered]@{public_updater_sha256=(ShaBytes $raw);public_latest=[ordered]@{id=$latest.id;tag_name=$latest.tag_name;assets=@($latest.assets|Sort-Object id|ForEach-Object {[ordered]@{id=$_.id;name=$_.name;size=$_.size;digest=$_.digest}})}}
}
function Stable($state){
 $actual=$state.public_latest;$expected=$b.public_latest
 if($state.public_updater_sha256 -cne $b.public_updater_sha256 -or $actual.id -ne $expected.id -or $actual.tag_name -cne $expected.tag_name -or @($actual.assets).Count -ne @($expected.assets).Count){throw 'Latest public release or updater differs from reviewed unchanged baseline'}
 foreach($asset in $actual.assets){$match=@($expected.assets|Where-Object {$_.id -eq $asset.id});if($match.Count -ne 1 -or $match[0].name -cne $asset.name -or $match[0].size -ne $asset.size -or $match[0].digest -cne $asset.digest){throw 'Public latest release asset changed'}}
}
function Download($asset,$destination){
 $handler=[Net.Http.HttpClientHandler]::new();$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.Timeout=[TimeSpan]::FromMinutes(15);$uri=[Uri]('https://api.github.com/repos/'+$repo+'/releases/assets/'+$asset.id)
 try{
  for($n=0;$n -lt 4;$n++){
   if($uri.Scheme -cne 'https' -or $uri.Host -notin @('api.github.com','release-assets.githubusercontent.com')){throw 'Asset redirect host rejected'}
   $request=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get,$uri);$request.Headers.Add('User-Agent','cale-hosted-installer-qualification');$request.Headers.Add('Accept','application/octet-stream');if($uri.Host -ceq 'api.github.com'){$request.Headers.Authorization=[Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$token)}
   $response=$client.SendAsync($request,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
   try{
    if([int]$response.StatusCode -in @(301,302,303,307,308)){$uri=[Uri]::new($uri,$response.Headers.Location);continue}
    if([int]$response.StatusCode -ne 200){throw 'Asset HTTP failure'}
    $stream=$response.Content.ReadAsStream();$file=[IO.File]::Open($destination,'CreateNew','Write','Read');try{$stream.CopyTo($file);$file.Flush($true)}finally{$file.Dispose();$stream.Dispose()}
    if((Get-Item -LiteralPath $destination).Length -ne $asset.bytes -or (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant() -cne $asset.sha256){throw 'Asset byte/hash failure'};return
   }finally{$response.Dispose();$request.Dispose()}
  };throw 'Too many asset redirects'
 }catch{throw 'Pinned asset transfer failed; no automatic retry. Temporary signed URLs are intentionally excluded from logs.'}finally{$client.Dispose();$handler.Dispose()}
}
function Expand-CaleReviewedHarness([string]$Archive,[string]$Harness){
 $allowed=@('Run-Smoke.ps1','harness-manifest.json','native-preview-fixture/files/app.js','native-preview-fixture/files/index.html','native-preview-fixture/files/style.css','native-preview-fixture/fixture-guards.cjs','native-preview-fixture/fixture-support.py','native-preview-fixture/manifest.json','native-preview-fixture/native-preview-installed.cjs','native-preview-fixture/native-response-recorder.cjs','native-preview-fixture/outside-secret.js','read-runtime-evidence.py','smoke-installed.cjs','verify-signature.cjs','watch-process-tree.py')
 $root=[IO.Path]::GetFullPath($Harness);$prefix=$root+[IO.Path]::DirectorySeparatorChar
 if(-not [IO.Directory]::Exists($root) -or ([IO.File]::GetAttributes($root) -band [IO.FileAttributes]::ReparsePoint)){throw 'Fresh non-reparse harness directory required'}
 if(@([IO.Directory]::EnumerateFileSystemEntries($root)).Count){throw 'Empty harness directory required'}
 $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal);$zip=[IO.Compression.ZipFile]::OpenRead($Archive)
 try{
  if($zip.Entries.Count -ne $allowed.Count){throw 'Exact reviewed recursive tiny harness inventory required'}
  foreach($entry in $zip.Entries){
   $name=$entry.FullName
   if($allowed -cnotcontains $name -or -not $seen.Add($name) -or $entry.Length -gt 256KB -or (($entry.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000){throw 'Harness ZIP entry rejected'}
   $destination=[IO.Path]::GetFullPath([IO.Path]::Combine($root,$name));if(-not $destination.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){throw 'Harness path containment rejected'}
   $parent=[IO.Path]::GetDirectoryName($destination);[void][IO.Directory]::CreateDirectory($parent)
   for($walk=$parent;$walk.Length -ge $root.Length;$walk=[IO.Path]::GetDirectoryName($walk)){if([IO.File]::GetAttributes($walk) -band [IO.FileAttributes]::ReparsePoint){throw 'Harness reparse parent rejected'};if($walk -ceq $root){break}}
   [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$destination,$false)
  }
 }finally{$zip.Dispose()}
 $manifest=Get-Content -LiteralPath (Join-Path $root 'harness-manifest.json') -Raw|ConvertFrom-Json
 $expected=@($allowed|Where-Object {$_ -cne 'harness-manifest.json'});$pins=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
 if(@($manifest.files).Count -ne $expected.Count){throw 'Exact helper manifest required'}
 foreach($row in $manifest.files){
  if($expected -cnotcontains $row.file -or -not $pins.Add([string]$row.file) -or $row.bytes -lt 1 -or $row.bytes -gt 256KB -or $row.sha256 -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid helper manifest path or pin'}
  $file=Join-Path $root $row.file;if((Get-Item -LiteralPath $file).Length -ne $row.bytes -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() -cne $row.sha256){throw 'Harness helper raw pin differs'}
 }
}
$pre=PublicState;Save 'public-before.json' $pre;Stable $pre
try{
 if($Mode -ceq 'Fetch'){
 $release=Api ('releases/'+$b.draft_release_id);if($release.draft -cne $true){throw 'Reviewed draft must remain draft during this qualification'}
 foreach($asset in @($b.installer,$b.signature,$b.harness)){$remote=@($release.assets|Where-Object {$_.id -eq $asset.id});if($remote.Count -ne 1 -or $remote[0].name -cne $asset.name -or $remote[0].size -ne $asset.bytes -or $remote[0].state -cne 'uploaded'){throw 'Exact draft asset tuple differs'};Download $asset (Join-Path $run $asset.name)}
 Save 'download-receipt.json' @{release_id=$b.draft_release_id;draft=$true;source_commit=$b.source_commit;installer=$b.installer;signature=$b.signature;harness=$b.harness;public_unchanged_checked=$true}
 return
 }
 # Install job has contents:read and NO GH_TOKEN. Only exact Actionsartifact bytes may enter.
 $fetched=Join-Path $env:RUNNER_TEMP 'cale-hosted-228-r4-assets'
 if((Get-FileHash -LiteralPath (Join-Path $fetched 'binding.json') -Algorithm SHA256).Hash.ToLowerInvariant() -cne $env:CALE_BINDING_SHA256){throw 'Fetched artifact binding differs'}
 foreach($asset in @($b.installer,$b.signature,$b.harness)){$from=Join-Path $fetched $asset.name;if((Get-Item -LiteralPath $from).Length -ne $asset.bytes -or (Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash.ToLowerInvariant() -cne $asset.sha256){throw 'Actionsartifact exact asset pin differs'};Copy-Item -LiteralPath $from -Destination (Join-Path $run $asset.name) -ErrorAction Stop}
 Copy-Item -LiteralPath (Join-Path $fetched 'download-receipt.json') -Destination (Join-Path $run 'fetch-download-receipt.json') -ErrorAction Stop
 $harness=Join-Path $run 'harness';[void][IO.Directory]::CreateDirectory($harness)
 Expand-CaleReviewedHarness (Join-Path $run $b.harness.name) $harness
 & (Join-Path $harness 'Run-Smoke.ps1') -RunRoot $run
 if(-not (Test-Path -LiteralPath (Join-Path $run 'hosted-install-result.json'))){throw 'Actual successful smoke/drain receipt missing'}
}finally{$post=PublicState;Save 'public-after.json' $post;Stable $post;Save 'public-unchanged.json' @{passed=$true;scope='Same latest release identity/assets and exact updater bytes before and after; no publication or release update performed'}}
