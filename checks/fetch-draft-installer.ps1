#requires -Version 7.4
$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue'
$repo='CaleMediaDev/cale-ai-workbench-downloads'
function ShaBytes([byte[]]$Raw){[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Raw)).ToLowerInvariant()}
function Read-DraftBinding([string]$Raw,[string]$Digest,[string]$Tag,[string]$Head){
    $bytes=[Text.UTF8Encoding]::new($false).GetBytes($Raw)
    if($bytes.Length -lt 1 -or $bytes.Length -gt 16384 -or $Digest -cnotmatch '^[a-f0-9]{64}$' -or (ShaBytes $bytes) -cne $Digest){throw 'Exact reviewed candidate binding bytes/SHA required'}
    $b=$Raw|ConvertFrom-Json -AsHashtable
    $keys=@('format','version','source_commit','harness_commit','draft_release_id','draft_release_tag','installer','public_latest','public_updater_sha256')
    if(@(Compare-Object @($b.Keys|Sort-Object) @($keys|Sort-Object)).Count){throw 'Candidate binding fields differ'}
    if($b.format -cne 'cale-fresh-draft-installer-v1' -or $b.version -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+$' -or $Tag -cne ('rust-v'+$b.version) -or $b.source_commit -cnotmatch '^(?!0{40})[a-f0-9]{40}$' -or $b.harness_commit -cne $Head -or $Head -cnotmatch '^[a-f0-9]{40}$'){throw 'Actual candidate version/source/reviewed workflow required'}
    if($b.draft_release_id -isnot [long] -and $b.draft_release_id -isnot [int]){throw 'Numeric draft release ID required'}
    if($b.draft_release_id -le 0 -or $b.draft_release_tag -cnotmatch ('^qa-installer-'+[regex]::Escape($b.version)+'-r[1-9][0-9]*$')){throw 'Reviewed unpublished candidate tuple differs'}
    $asset=$b.installer
    if(@(Compare-Object @($asset.Keys|Sort-Object) @('id','name','bytes','sha256'|Sort-Object)).Count){throw 'Installer binding fields differ'}
    if(($asset.id -isnot [long] -and $asset.id -isnot [int]) -or ($asset.bytes -isnot [long] -and $asset.bytes -isnot [int]) -or $asset.id -le 0 -or $asset.bytes -le 0 -or $asset.bytes -gt 1GB -or $asset.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $asset.name -cne ('C.A.L.E_'+$b.version+'_x64-setup.exe')){throw 'Exact installer ID/name/bytes/SHA required'}
    if($b.public_latest.id -le 0 -or $b.public_latest.tag_name -cnotmatch '^rust-v[0-9]+\.[0-9]+\.[0-9]+$' -or @($b.public_latest.assets).Count -lt 1 -or @($b.public_latest.assets).Count -gt 8 -or $b.public_updater_sha256 -cnotmatch '^[a-f0-9]{64}$'){throw 'Reviewed unchanged public pointers required'}
    return $b
}
if($env:GITHUB_REPOSITORY -cne $repo -or $env:GITHUB_EVENT_NAME -cne 'workflow_dispatch' -or $env:GITHUB_RUN_ATTEMPT -cne '1'){throw 'Only one reviewed new manual candidate run is allowed'}
$b=Read-DraftBinding $env:CALE_CANDIDATE_JSON $env:CALE_CANDIDATE_SHA256 $env:RELEASE_TAG $env:GITHUB_SHA
if([string]::IsNullOrWhiteSpace($env:GH_TOKEN)){throw 'Authenticated isolated draft fetch requires its explicit job token'}
$run=Join-Path $env:RUNNER_TEMP 'cale-draft-candidate';if(Test-Path -LiteralPath $run){throw 'Fresh fetch root required'};[void][IO.Directory]::CreateDirectory($run)
function Save([string]$Name,$Value){$p=Join-Path $run $Name;$f=[IO.File]::Open($p,'CreateNew','Write','Read');try{$raw=[Text.UTF8Encoding]::new($false).GetBytes(($Value|ConvertTo-Json -Depth 12)+"`n");$f.Write($raw);$f.Flush($true)}finally{$f.Dispose()}}
$headers=@{Accept='application/vnd.github+json';Authorization=('Bearer '+$env:GH_TOKEN);'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='cale-fresh-draft-fetch'}
function Api([string]$Path){Invoke-RestMethod -Uri ('https://api.github.com/repos/'+$repo+'/'+$Path) -Headers $headers}
function PublicState{
    $latest=Api 'releases/latest';$client=[Net.Http.HttpClient]::new()
    try{$raw=$client.GetByteArrayAsync('https://raw.githubusercontent.com/'+$repo+'/main/windows-x64.json').GetAwaiter().GetResult()}finally{$client.Dispose()}
    @{id=$latest.id;tag_name=$latest.tag_name;assets=@($latest.assets|Sort-Object id|ForEach-Object {@{id=$_.id;name=$_.name;size=$_.size;digest=$_.digest}});updater_sha256=(ShaBytes $raw)}
}
function Stable($State){
    if($State.id -ne $b.public_latest.id -or $State.tag_name -cne $b.public_latest.tag_name -or $State.updater_sha256 -cne $b.public_updater_sha256 -or @($State.assets).Count -ne @($b.public_latest.assets).Count){throw 'Public latest/updater changed from reviewed baseline'}
    foreach($asset in $State.assets){$match=@($b.public_latest.assets|Where-Object {$_.id -eq $asset.id});if($match.Count -ne 1 -or $match[0].name -cne $asset.name -or $match[0].size -ne $asset.size -or $match[0].digest -cne $asset.digest){throw 'Public latest asset tuple changed'}}
}
function Download($Asset,[string]$Destination){
    $handler=[Net.Http.HttpClientHandler]::new();$handler.AllowAutoRedirect=$false;$client=[Net.Http.HttpClient]::new($handler);$client.Timeout=[TimeSpan]::FromMinutes(10)
    $uri=[Uri]('https://api.github.com/repos/'+$repo+'/releases/assets/'+$Asset.id)
    try{
        for($n=0;$n -lt 4;$n++){
            if($uri.Scheme -cne 'https' -or $uri.Host -notin @('api.github.com','release-assets.githubusercontent.com')){throw 'Asset redirect host rejected'}
            $request=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get,$uri);$request.Headers.Add('User-Agent','cale-fresh-draft-fetch');$request.Headers.Add('Accept','application/octet-stream')
            if($uri.Host -ceq 'api.github.com'){$request.Headers.Authorization=[Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$env:GH_TOKEN)}
            $response=$client.SendAsync($request,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
            try{
                if([int]$response.StatusCode -in @(301,302,303,307,308)){$uri=[Uri]::new($uri,$response.Headers.Location);continue}
                if([int]$response.StatusCode -ne 200){throw 'Draft asset HTTP failure'}
                $stream=$response.Content.ReadAsStream();$file=[IO.File]::Open($Destination,'CreateNew','Write','Read')
                try{$buffer=[byte[]]::new(65536);$total=0L;while(($read=$stream.Read($buffer,0,$buffer.Length)) -gt 0){$total+=$read;if($total -gt $Asset.bytes){throw 'Asset exceeds pinned size'};$file.Write($buffer,0,$read)};$file.Flush($true)}finally{$file.Dispose();$stream.Dispose()}
                if((Get-Item -LiteralPath $Destination).Length -ne $Asset.bytes -or (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash.ToLowerInvariant() -cne $Asset.sha256){throw 'Asset byte/hash mismatch'};return
            }finally{$response.Dispose();$request.Dispose()}
        };throw 'Too many asset redirects'
    }catch{throw 'Pinned draft transfer failed; no automatic retry; signed URLs omitted from logs'}finally{$client.Dispose();$handler.Dispose()}
}
$before=PublicState;Save 'public-before.json' $before;Stable $before
try{
    $release=Api ('releases/'+$b.draft_release_id)
    if($release.draft -cne $true -or $null -ne $release.published_at -or $release.tag_name -cne $b.draft_release_tag){throw 'Candidate must remain the exact unpublished draft'}
    $remote=@($release.assets|Where-Object {$_.id -eq $b.installer.id})
    if($remote.Count -ne 1 -or $remote[0].name -cne $b.installer.name -or $remote[0].size -ne $b.installer.bytes -or $remote[0].digest -cne ('sha256:'+$b.installer.sha256) -or $remote[0].state -cne 'uploaded'){throw 'Draft installer metadata differs'}
    [IO.File]::WriteAllText((Join-Path $run 'binding.json'),$env:CALE_CANDIDATE_JSON,[Text.UTF8Encoding]::new($false))
    Download $b.installer (Join-Path $run 'installer.exe')
    Save 'download-receipt.json' @{passed=$true;draft_release_id=$b.draft_release_id;draft=$true;version=$b.version;source_commit=$b.source_commit;installer=$b.installer;authenticated_fetch_only=$true;installer_executed=$false}
}finally{$after=PublicState;Save 'public-after.json' $after;Stable $after}
