param([switch]$RestoreOnly,[switch]$DiagnoseOnly)
$ErrorActionPreference = 'Stop'
$Root = Join-Path $env:LOCALAPPDATA 'LaPlumaCursorStudio'
$Backup = Join-Path $Root 'previous.json'
$StateFile = Join-Path $Root 'state.json'
$LegacyBackup = Join-Path $env:LOCALAPPDATA 'LaPlumaCursor\previous.json'
$RegPath = 'Control Panel\Cursors'
$Sizes = @(32,48,64,128,256)
$Themes = @('normal','summer')
$Map = [ordered]@{
 Arrow='arrow.cur'; IBeam='text.cur'; Hand='link.cur'; AppStarting='progress.cur'
 SizeNS='ns.cur'; SizeWE='we.cur'; SizeNWSE='nwse.cur'; SizeNESW='nesw.cur'
 SizeAll='move.cur'; Help='help.cur'; No='no.cur'; Wait='wait.cur'
 UpArrow='alternate.cur'; Crosshair='cross.cur'; NWPen='pen.cur'; Pin='pin.cur'; Person='person.cur'
}
$Names = @($Map.Keys) + @('CursorBaseSize')
New-Item -Path $Root -ItemType Directory -Force | Out-Null
$LogFile=Join-Path $PSScriptRoot 'CursorStudio-log.txt'
function Write-Diagnostic([string]$Message) {
    $line=('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date),$Message)
    try {Add-Content -LiteralPath $LogFile -Value $line -Encoding UTF8} catch {
        try {Add-Content -LiteralPath (Join-Path $Root 'CursorStudio-log.txt') -Value $line -Encoding UTF8} catch {}
    }
}
try {
    $win=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    Write-Diagnostic ("V2.2 Windows build {0}.{1}; PS {2}" -f $win.CurrentBuildNumber,$win.UBR,$PSVersionTable.PSVersion)
} catch {Write-Diagnostic 'V2.2 startup'}
# The first 13 roles are documented SetSystemCursor IDs. The remaining four
# use documented Windows cursor resource IDs and are treated as optional.
$NativeIds=[ordered]@{
 Arrow=32512; IBeam=32513; Hand=32649; AppStarting=32650
 SizeNS=32645; SizeWE=32644; SizeNWSE=32642; SizeNESW=32643
 SizeAll=32646; No=32648; Wait=32514; UpArrow=32516; Crosshair=32515
 Help=32651; NWPen=32631; Pin=32671; Person=32672
}
Add-Type -Path (Join-Path $PSScriptRoot 'CursorProbe.cs')
try {
    $null=[CursorProbe]::SetThreadDpiAwarenessContext(-4)
    $a=Get-ItemProperty 'HKCU:\Software\Microsoft\Accessibility' -ErrorAction SilentlyContinue
    Write-Diagnostic "DPI=$([CursorProbe]::GetDpiForSystem()) SM_CXCURSOR=$([CursorProbe]::GetSystemMetrics(13)) CursorSize=$($a.CursorSize) CursorType=$($a.CursorType)"
} catch {Write-Diagnostic "DPI query failed: $_"}
function Try-Refresh {
    # SPI_SETCURSORS is a reload, not a persistence operation; registry has
    # already been updated. Some Windows builds reject notification flags.
    $errors=@()
    foreach($flag in @(0,2,3)){
        $code=[CursorProbe]::Reload([uint32]$flag)
        Write-Diagnostic ("SPI_SETCURSORS flags={0}, result={1}" -f $flag,$code)
        if($code -eq 0){return @{ok=$true;mode='reload';errors=@($errors)}}
        $errors+=("flags{0}={1}" -f $flag,$code)
    }
    return @{ok=$false;mode='none';errors=@($errors)}
}

function Restore-NativePaths($snapshot) {
    # Restoration of registry values is independent. Direct replacement is
    # only attempted when a backed-up original cursor file exists; do not guess
    # the old default if the value was empty or absent.
    $success=@();$pending=@();$errors=@()
    $size=0
    foreach($entry in $snapshot){if($entry.name -eq 'CursorBaseSize' -and $entry.present){$size=[int]$entry.value}}
    foreach($name in $NativeIds.Keys){
        $v=@($snapshot | Where-Object {$_.name -eq $name})
        $file=''
        if($v.Count -eq 1 -and $v[0].present){$file=[Environment]::ExpandEnvironmentVariables([string]$v[0].value)}
        if([string]::IsNullOrWhiteSpace($file) -or -not (Test-Path -LiteralPath $file -PathType Leaf)){
            $pending+=([string]$name);continue
        }
        $code=[CursorProbe]::ApplyFile($file,$size,[uint32]$NativeIds[$name])
        Write-Diagnostic ("Restore SetSystemCursor {0}, result={1}" -f $name,$code)
        if($code -eq 0){$success+=([string]$name)}
        else{$pending+=([string]$name);$errors+=("{0}={1}" -f $name,$code)}
    }
    return @{success=@($success);pending=@($pending);errors=@($errors)}
}
function Open-CursorKey { return ([Microsoft.Win32.Registry]::CurrentUser).CreateSubKey($RegPath) }
function Get-Snapshot {
    $key = Open-CursorKey
    try {
        $values = @($key.GetValueNames())
        $result = @(
            foreach($name in $Names) {
                if($values -contains $name) {
                    [pscustomobject]@{name=$name;present=$true;kind=[string]$key.GetValueKind($name);value=$key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)}
                } else { [pscustomobject]@{name=$name;present=$false;kind='String';value=$null} }
            }
        )
        return $result
    } finally {$key.Dispose()}
}
function Restore-Snapshot($snapshot) {
    $key=Open-CursorKey
    try {
        foreach($entry in $snapshot) {
            if($Names -notcontains [string]$entry.name){continue}
            if($entry.present) {
                $kind=[Microsoft.Win32.RegistryValueKind]([Enum]::Parse([Microsoft.Win32.RegistryValueKind],[string]$entry.kind))
                $value=$entry.value
                if($kind -eq [Microsoft.Win32.RegistryValueKind]::DWord){$value=[int]$value}
                elseif($kind -eq [Microsoft.Win32.RegistryValueKind]::QWord){$value=[long]$value}
                elseif($kind -eq [Microsoft.Win32.RegistryValueKind]::Binary){$value=[byte[]]$value}
                elseif($kind -eq [Microsoft.Win32.RegistryValueKind]::MultiString){$value=[string[]]$value}
                else{$value=[string]$value}
                $key.SetValue([string]$entry.name,$value,$kind)
            } else {$key.DeleteValue([string]$entry.name,$false)}
        }
    } finally {$key.Dispose()}
    Write-Diagnostic 'Original registry snapshot restored.'
}
function Ensure-Backup($snapshot) {
    if(Test-Path -LiteralPath $Backup){return}
    $snapshot=@((ConvertTo-Json -InputObject @($snapshot) -Depth 5 | ConvertFrom-Json))
    # If the old v1 switcher was used, preserve its original 17 cursor values too.
    if(Test-Path -LiteralPath $LegacyBackup){
        try {
            $legacy=Get-Content -LiteralPath $LegacyBackup -Raw | ConvertFrom-Json
            foreach($r in $snapshot) {
                if($r.name -eq 'CursorBaseSize'){continue}
                $older=@($legacy | Where-Object {$_.name -eq $r.name})
                if($older.Count -eq 1) {
                    $r.present=[bool]$older[0].present
                    $r.value=$older[0].value
                    if([string]$r.value -match '%[^%]+%'){$r.kind='ExpandString'} else {$r.kind='String'}
                }
            }
        } catch {Write-Warning 'Previous v1 backup could not be read; preserving current settings.'}
    }
    # Publish atomically, without replacing a backup created by another instance.
    $tmp=Join-Path $Root ([guid]::NewGuid().ToString()+'.tmp')
    try {
        ConvertTo-Json -InputObject @($snapshot) -Depth 5 | Set-Content -LiteralPath $tmp -Encoding UTF8
        [IO.File]::Move($tmp,$Backup)
    } finally {if(Test-Path -LiteralPath $tmp){[IO.File]::Delete($tmp)}}
}
function Read-Backup {
    $entries=Get-Content -LiteralPath $Backup -Encoding UTF8 -Raw | ConvertFrom-Json
    if($entries.Count -ne $Names.Count){throw 'Incomplete previous.json. Backup retained.'}
    foreach($name in $Names){
        $entry=@($entries | Where-Object {$_.name -ceq $name})
        if($entry.Count -ne 1 -or $entry[0].present -isnot [bool] -or
           ($entry[0].present -and ($null -eq $entry[0].value -or $entry[0].kind -notin @('DWord','QWord','String','ExpandString','MultiString','Binary')))){
            throw "Invalid backup entry: $name"
        }
    }
    return $entries
}
function Assert-Registry($entries) {
    $current=@{}
    foreach($v in Get-Snapshot){$current[$v.name]=$v}
    foreach($v in $entries){
        $r=$current[$v.name]
        if($v.present -ne $r.present -or ($v.present -and
            ($v.kind -ne $r.kind -or (ConvertTo-Json -InputObject $v.value -Compress) -cne (ConvertTo-Json -InputObject $r.value -Compress)))){
            throw "Registry readback mismatch: $($v.name)"
        }
    }
    Write-Diagnostic 'Registry readback verified (presence, kind, unexpanded value) 18/18.'
}
function Read-Pack([string]$Folder,[int]$Size) {
    $manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'web\assets\manifest.json') -Encoding UTF8 -Raw | ConvertFrom-Json
    $expected=@{}
    foreach($role in $manifest.roles){
        $name=[string]$role.registry
        if(-not $Map.Contains($name) -or $Map[$name] -cne ($role.id+'.cur') -or $expected.ContainsKey($name)){throw "Invalid manifest role: $name"}
        $path=Join-Path $Folder $Map[$name]
        $hot=$role.hotspots."$Size"
        if($hot.Count -ne 2){throw "Missing hotspot: $name"}
        $s=[CursorProbe]::VerifyFile($path,$Size,$hot[0],$hot[1])
        Write-Diagnostic "LoadImageW $path HCURSOR=$($s.Handle) $s"
        $expected[$name]=$s
    }
    if($expected.Count -ne $Map.Count){throw 'Incomplete cursor manifest.'}
    return $expected
}
function Measure-Roles($expected){
    $pending=@();$width=0
    foreach($name in $NativeIds.Keys){
        try {
            $actual=[CursorProbe]::SystemRole($NativeIds[$name])
            if($name -eq 'Arrow'){$width=$actual.Width}
            $match=$expected.ContainsKey($name) -and $actual.ToString() -ceq $expected[$name].ToString()
            Write-Diagnostic "System $name HCURSOR=$($actual.Handle) $actual match=$match"
            if(-not $match){$pending+=$name}
        } catch {Write-Diagnostic "Read $name failed: $_";$pending+=$name}
    }
    try {Write-Diagnostic "GetCursorInfo $([CursorProbe]::Active())"} catch {Write-Diagnostic "Active cursor unavailable: $_"}
    return @{pending=$pending;liveCount=($Map.Count-$pending.Count);arrowWidth=$width}
}
function Apply-Theme([string]$Theme,[int]$Size) {
    if($Themes -cnotcontains $Theme -or $Sizes -notcontains $Size){throw 'Unsupported theme or size.'}
    $relative="cursors\$Theme\$Size"
    $src=Join-Path $PSScriptRoot $relative
    $dest=Join-Path $Root $relative
    Write-Diagnostic "Apply theme=$Theme size=$Size source=$src"
    $expected=Read-Pack $src $Size
    $snapshot=@(Get-Snapshot)
    Ensure-Backup $snapshot
    $null=Read-Backup
    New-Item -Path $dest -ItemType Directory -Force | Out-Null
    foreach($file in $Map.Values){
        $from=Join-Path $src $file
        $to=Join-Path $dest $file
        if($from -ne $to){Copy-Item -LiteralPath $from -Destination $to -Force}
        if(-not [System.Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes($from),[IO.File]::ReadAllBytes($to))){throw "Installed file mismatch: $file"}
    }
    $saved=@{}
    $changed=$false
    try {
        foreach($name in $NativeIds.Keys){
            try {$saved[$name]=[CursorProbe+Saved]::new($NativeIds[$name])}
            catch {if($name -eq 'Arrow'){throw}; Write-Diagnostic "Cannot snapshot $name. Skipping live change: $_"}
        }
        $key=Open-CursorKey
        try {
            $changed=$true
            foreach($e in $Map.GetEnumerator()){
                $key.SetValue([string]$e.Key,(Join-Path $dest $e.Value),[Microsoft.Win32.RegistryValueKind]::String)
            }
            $key.SetValue('CursorBaseSize',$Size,[Microsoft.Win32.RegistryValueKind]::DWord)
            $key.Flush()
        } finally {$key.Dispose()}
        foreach($item in Get-Snapshot){
            if($item.name -eq 'CursorBaseSize'){
                if($item.kind -ne 'DWord' -or $item.value -ne $Size){throw 'Size readback failed'}
            } elseif($item.kind -ne 'String' -or $item.value -cne (Join-Path $dest $Map[$item.name])){
                throw "Cursor path readback failed: $($item.name)"
            }
        }
        # SPI_SETCURSORS can return TRUE yet shrink every cursor to the Windows
        # default. Never reload over the explicitly sized session handles.
        foreach($name in $NativeIds.Keys){
            if(-not $saved.ContainsKey($name)){continue}
            $code=[CursorProbe]::ApplyFile((Join-Path $dest $Map[$name]),$Size,$NativeIds[$name])
            Write-Diagnostic "SetSystemCursor $name $Size result=$code"
        }
        $live=Measure-Roles $expected
        if($live.pending -contains 'Arrow'){throw "Arrow mismatch: requested $Size px, read $($live.arrowWidth) px."}
        $result=@{ok=$true;applied=$true;theme=$Theme;size=$Size;canRestore=$true;mode='direct';
            liveCount=$live.liveCount;pending=$live.pending;arrowWidth=$live.arrowWidth}
        $result | ConvertTo-Json -Compress | Set-Content -LiteralPath $StateFile -Encoding UTF8
        Write-Diagnostic "Applied $Theme $Size verified=$($live.liveCount)/17 pending=$($live.pending -join ',')"
        return $result
    } catch {
        $problem=$_.Exception.Message
        if($changed){
            try {Restore-Snapshot $snapshot; Assert-Registry $snapshot}
            catch {$problem+=" Registry rollback failed: $_"}
            foreach($name in $saved.Keys){
                try {$saved[$name].Restore($NativeIds[$name])}
                catch {$problem+=" Session rollback failed: $name"; Write-Diagnostic "Rollback $name failed: $_"}
            }
        }
        throw $problem
    } finally {foreach($copy in $saved.Values){$copy.Dispose()}}
}
function Restore-Previous {
    if(-not (Test-Path -LiteralPath $Backup)){throw 'No previous.json backup found.'}
    $entries=@(Read-Backup)
    Restore-Snapshot $entries
    Assert-Registry $entries
    $reload=Try-Refresh
    if(-not $reload.ok){$null=Restore-NativePaths $entries}
    Assert-Registry $entries
    # For static CUR files compare the reloaded system handles with the native
    # decode at the Windows default size. Defaults/animations remain unverified.
    $expected=@{}
    $size=[CursorProbe]::GetSystemMetrics(13)
    if(-not $reload.ok){
        $originalSize=$entries | Where-Object {$_.name -eq 'CursorBaseSize' -and $_.present}
        if($originalSize){$size=[int]$originalSize.value}
    }
    foreach($entry in $entries){
        if(-not $Map.Contains($entry.name) -or -not $entry.present){continue}
        $file=[Environment]::ExpandEnvironmentVariables([string]$entry.value)
        if($file -match '^[A-Za-z]:\\.*\.cur$' -and (Test-Path -LiteralPath $file -PathType Leaf)){
            try {$expected[$entry.name]=[CursorProbe]::FileSample($file,$size)}
            catch {Write-Diagnostic "Restore reference unavailable: $_"}
        }
    }
    $live=Measure-Roles $expected
    # SPI may silently skip individual roles (Person on build 26300).
    # Only retry known static files. Do not invent a cursor for empty defaults.
    foreach($name in $live.pending){
        if(-not $expected.ContainsKey($name)){continue}
        $item=$entries | Where-Object {$_.name -eq $name}
        $path=[Environment]::ExpandEnvironmentVariables([string]$item.value)
        $code=[CursorProbe]::ApplyFile($path,$size,$NativeIds[$name])
        Write-Diagnostic "Restore retry $name result=$code"
    }
    if($live.pending.Count){$live=Measure-Roles $expected}
    if(Test-Path -LiteralPath $StateFile){Remove-Item -LiteralPath $StateFile -Force}
    Write-Diagnostic "Restored registry. Live verified=$($live.liveCount)/17 pending=$($live.pending -join ',')"
    return @{ok=$true;applied=$false;canRestore=$true;registryRestored=$true;liveRestored=($live.pending.Count -eq 0);
        liveCount=$live.liveCount;pending=$live.pending;message="Original registry verified. Live roles verified $($live.liveCount)/17. Backup kept."}
}

function Get-State {
    $rest=(Test-Path -LiteralPath $Backup)
    if(Test-Path -LiteralPath $StateFile){
        try {
            $state=Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json
            if($Themes -contains $state.theme -and $Sizes -contains [int]$state.size) {
                $dest=Join-Path $Root ("cursors\"+$state.theme+"\"+$state.size)
                $key=Open-CursorKey
                try {
                    $matches=$true
                    foreach($e in $Map.GetEnumerator()){
                        if($key.GetValue([string]$e.Key) -ne (Join-Path $dest $e.Value)){$matches=$false}
                    }
                    if([int]$key.GetValue('CursorBaseSize',32) -ne [int]$state.size){$matches=$false}
                } finally {$key.Dispose()}
                if($matches){
                    $expected=Read-Pack $dest $state.size
                    $live=Measure-Roles $expected
                    return @{ok=$true;applied=$true;theme=[string]$state.theme;size=[int]$state.size;canRestore=$rest;
                        liveCount=$live.liveCount;pending=$live.pending;arrowWidth=$live.arrowWidth}
                }
            }
        } catch {Write-Diagnostic "Status failed: $_"}
    }
    return @{ok=$true;applied=$false;canRestore=$rest}
}
if($RestoreOnly){
    $result=Restore-Previous
    Write-Host $result.message
    if(-not $result.liveRestored){Write-Host "Unverified roles: $($result.pending -join ', ')";exit 2}
    exit 0
}
if($DiagnoseOnly){
    $failed=0
    foreach($t in $Themes){
        foreach($n in $Sizes){
            try {
                $null=Read-Pack (Join-Path $PSScriptRoot "cursors\$t\$n") $n
                Write-Host "$t $n px - 17/17 OK"
            } catch {$failed++;Write-Diagnostic "Validation failed: $_"; Write-Host "$t $n px - $_"}
        }
    }
    if($failed){exit 1}
    Write-Host '170/170 CUR files verified. See CursorStudio-log.txt. No cursor settings changed.'
    exit 0
}
# Only this computer can access the local UI. No internet connection, CORS or admin privileges.
# Random port + per-launch secret in URL fragment; mutation requests use a custom header.
$Web=Join-Path $PSScriptRoot 'web'
if(-not (Test-Path -LiteralPath (Join-Path $Web 'index.html'))){throw 'Web assets missing; extract the complete ZIP first.'}
$listener=[System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback,0)
$listener.Start()
$port=([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
$origin="http://127.0.0.1:$port"
$token=[Guid]::NewGuid().ToString('N')+[Guid]::NewGuid().ToString('N')
$running=$true
function Send-HTTP($stream,[int]$status,[string]$mime,[byte[]]$body) {
    $reason=@{200='OK';400='Bad Request';403='Forbidden';404='Not Found';405='Method Not Allowed';500='Internal Server Error'}[$status]
    $headers="HTTP/1.1 $status $reason`r`nContent-Type: $mime`r`nContent-Length: $($body.Length)`r`nConnection: close`r`nCache-Control: no-store`r`nX-Content-Type-Options: nosniff`r`nX-Frame-Options: DENY`r`nContent-Security-Policy: default-src 'self'; img-src 'self' data:; style-src 'self'; script-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'`r`n`r`n"
    $h=[Text.Encoding]::ASCII.GetBytes($headers)
    $stream.Write($h,0,$h.Length)
    if($body.Length -gt 0){$stream.Write($body,0,$body.Length)}
    $stream.Flush()
}
function Send-JSON($stream,[int]$status,$obj) {
    $data=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $obj -Compress -Depth 5))
    Send-HTTP $stream $status 'application/json; charset=utf-8' $data
}
try {
    Write-Host 'Cursor Studio is running locally. Keep this window open while switching themes.'
    Write-Host 'Close this window or use the Stop button on the page when finished.'
    Start-Process "$origin/index.html#$token"
    while($running){
        $client=$listener.AcceptTcpClient()
        $stream=$null;$reader=$null
        try {
            $client.ReceiveTimeout=5000;$client.SendTimeout=5000
            $stream=$client.GetStream()
            $reader=[System.IO.StreamReader]::new($stream,[Text.Encoding]::ASCII,$false,1024,$true)
            $line=$reader.ReadLine()
            if($null -eq $line -or $line.Length -gt 2048){continue}
            if($line -notmatch '^(GET|POST) ([^ ]+) HTTP/1\.[01]$'){Send-JSON $stream 405 @{ok=$false;message='Invalid request.'};continue}
            $method=$Matches[1];$target=$Matches[2];$headers=@{}
            for($j=0;$j -lt 60;$j++){
                $hline=$reader.ReadLine()
                if([string]::IsNullOrEmpty($hline)){break}
                if($hline.Length -gt 8192){throw 'Header too long'}
                if($hline -match '^([^:]+):\s*(.*)$'){$headers[$Matches[1].Trim().ToLowerInvariant()]=$Matches[2].Trim()}
            }
            if($headers['host'] -ne "127.0.0.1:$port"){Send-JSON $stream 403 @{ok=$false;message='Invalid host.'};continue}
            $path=$target.Split('?')[0]
            if($path.StartsWith('/api/')){
                if($headers['x-cursor-token'] -cne $token -or ($headers['origin'] -and $headers['origin'] -cne $origin)){
                    Send-JSON $stream 403 @{ok=$false;message='Local authorization required. Reopen the launcher.'};continue
                }
                if($method -eq 'GET' -and $path -eq '/api/status'){Send-JSON $stream 200 (Get-State);continue}
                if($method -ne 'POST'){Send-JSON $stream 405 @{ok=$false;message='POST required.'};continue}
                if($target -cmatch '^/api/apply\?theme=(normal|summer)&size=(32|48|64|128|256)$'){
                    $t=$Matches[1];$size=[int]$Matches[2]
                    Send-JSON $stream 200 (Apply-Theme $t $size);continue
                }
                if($path -eq '/api/restore'){Send-JSON $stream 200 (Restore-Previous);continue}
                if($path -eq '/api/stop'){Send-JSON $stream 200 @{ok=$true};$running=$false;continue}
                Send-JSON $stream 400 @{ok=$false;message='Unsupported command.'};continue
            }
            if($method -ne 'GET'){Send-JSON $stream 405 @{ok=$false};continue}
            if($path -eq '/'){$path='/index.html'}
            # Explicit allowlist, never use an arbitrary path received from a browser.
            if($path -notmatch '^/(index\.html|style\.css|app\.js|assets/manifest\.json|assets/(normal|summer)/[a-z0-9-]+\.png)$'){
                Send-JSON $stream 404 @{ok=$false;message='Not found.'};continue
            }
            $file=Join-Path $Web ($path.TrimStart('/').Replace('/','\'))
            if(-not (Test-Path -LiteralPath $file -PathType Leaf)){Send-JSON $stream 404 @{ok=$false};continue}
            $mime=switch([IO.Path]::GetExtension($file)){'.html'{'text/html; charset=utf-8'} '.css'{'text/css; charset=utf-8'} '.js'{'application/javascript; charset=utf-8'} '.json'{'application/json; charset=utf-8'} '.png'{'image/png'} default{'application/octet-stream'}}
            Send-HTTP $stream 200 $mime ([IO.File]::ReadAllBytes($file))
        } catch {
            Write-Diagnostic ('API error: '+$_.Exception.Message)
            if($stream){try{Send-JSON $stream 500 @{ok=$false;message=$_.Exception.Message}}catch{}}
        } finally {
            if($reader){$reader.Dispose()}
            if($stream){$stream.Dispose()}
            $client.Close()
        }
    }
} finally {$listener.Stop()}
