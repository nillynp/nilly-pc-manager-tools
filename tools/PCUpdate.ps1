param(
    [ValidateSet('Check','Apply','Install')][string]$Mode,
    [string]$Target,[string]$Source,[string]$Tag,[string]$Cache,[int]$WaitFor,[string]$Current
)
$ErrorActionPreference='Stop'
# Verify the same signed release manifest as NillyHub, including the recovery key.
$NillyReleaseModulus = 'tCFC5S2Qb1NWbqGFjXYG7Tq1+WUk1LFpUOYj0tNLdBoQue99nkMlOW/Bec6XFyf05qw/RvV99W9QQ0Bdkvi15M/YtIDWMDEpw30VcToujA3EZibgcbPU4ucML2JdqGefo6pJurV3wz46k2hK7JnMjdzMhN0Sd3YS0a2cOCqwB8AOx51lkdbGkkqHpI7rfW011vuHGFHqhNCMHK+KFGcT8NvtTWfYUwcAdloXHIDoGSqAVBKcD/eNUOpm/5G9gidqbaH/mB+Z25fK3ox4NG7TTaqIqQrj47pJ5byeWwt4WzWV9aBBKVagAke7bKRlcbbWlC0LM0/AxKFIhJOzI3cluDGJl7WWXTwBG9RtbfCTvCoOElhSFnBC3WaaTMAiDJ8F1TF7+PrbnTTMupAgmTUL9meu8koETQs+DOq+kbMf569m2bH4ARvdGfsU+v3YsBCcozTclOGU8+lsq73edOCGditra8sTyo8tRWkZWXpOf5IwYt3/9hZN0yIwE9lHuoDB'
$NillyRecoveryReleaseModulus = 'yqm/5Lv1/I19cetaEQ6uDpwWPG9HjPh4AfWq4UIbO6aq502S6oHoRqIUcerAAoF6hVDkJu+cT06RX6tM5coI9SBmNEuzPSl/XANXJubhUS7R3ofO1B0S5Vre5jWBcfWb0cNJAV2HO9sbpHtwe6m5vRQKyNS8Bq8ax+STJIGnBwz8gQ2WQjbuud2gA2boXcwQsFQlhpw9eXhxDupIhOPczCbiZpTC359FpHbAfKQ/r9S5jREloBbVqlWCrUzPSKGGJHZwfBMHMt2Xv/6CeBNovzz6ozUbFga+qUAQ/9Q2icpO142LFQA1Iroa1avlvKpZUWD3nvHsK5So7j97b9M0tQXOh1SN0HvKug8hau3SV2AfwfWe55LdJHFteHe9SJR9BQw2gzz+71tHma3BFMIod2Wfk6WdP/CkQGHAUNCkGXSoNdZDXxIWGN26boMTbIioaABZYEOv3UKKhaMtuAgq5DmfLr3GAraq4T33+l6DxfMVD8rGZdCXJLRUf1QCTFtB'
function Get-NillyReleasePayload([string]$CatalogHash, [Collections.IDictionary]$Packages) {
    # Keep this ASCII format in sync with GitHubClient.VerifyReleaseSignature.
    $names = [string[]]@($Packages.Keys)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $data = [Text.StringBuilder]::new("NillyHub catalog v1`n$CatalogHash`n")
    foreach ($repo in $names) {
        $release = $Packages[$repo]
        $count = ([long]$release.bytes).ToString([Globalization.CultureInfo]::InvariantCulture)
        $null = $data.Append("$repo`t$($release.tag)`t$($release.sha256)`t$count`n")
    }
    return ,([Text.Encoding]::ASCII.GetBytes($data.ToString()))
}

function Read-NillySignedRows([string]$Json) {
    $data = $Json | ConvertFrom-Json
    if ($data.schema -ne 1 -or $data.catalogSha256 -cnotmatch '\A[0-9a-f]{64}\z' -or
        $data.signature -cnotmatch '\A[A-Za-z0-9+/]{512}\z') {
        throw 'The existing catalog is not a signed NillyHub catalog.'
    }
    $keyField = $data.PSObject.Properties | Where-Object { $_.Name -ceq 'keyId' }
    if ($null -eq $keyField) { $modulus = $NillyReleaseModulus }
    elseif ($keyField.Value -isnot [string]) { throw 'Unknown catalog signing key.' }
    elseif ($keyField.Value -ceq 'primary-v1') { $modulus = $NillyReleaseModulus }
    elseif ($keyField.Value -ceq 'recovery-v1') { $modulus = $NillyRecoveryReleaseModulus }
    else { throw 'Unknown catalog signing key.' }
    $packages = [ordered]@{}
    foreach ($entry in $data.releases.PSObject.Properties) {
        $row = $entry.Value
        if ($entry.Name -cnotmatch '\A[a-z0-9-]{3,40}\z' -or $row.tag -cnotmatch '\Av[0-9]{1,6}(\.[0-9]{1,6}){1,2}\z' -or
            $row.sha256 -cnotmatch '\A[0-9a-f]{64}\z' -or $row.bytes -le 0 -or $row.bytes -gt 32MB) {
            throw 'The existing signed catalog contains invalid package metadata.'
        }
        $packages[$entry.Name] = [ordered]@{ tag = $row.tag; sha256 = $row.sha256; bytes = [long]$row.bytes }
    }
    if (-not $packages.Contains('nillyhub')) { throw 'The signed catalog is missing the Hub.' }
    $rsa = [Security.Cryptography.RSA]::Create()
    try {
        $public = [Security.Cryptography.RSAParameters]::new()
        $public.Modulus = [Convert]::FromBase64String($modulus)
        $public.Exponent = [Convert]::FromBase64String('AQAB')
        $rsa.ImportParameters($public)
        if (-not $rsa.VerifyData((Get-NillyReleasePayload $data.catalogSha256 $packages), [Convert]::FromBase64String($data.signature),
            [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) {
            throw 'The existing catalog signature failed verification.'
        }
    } finally { $rsa.Dispose() }
    return $packages
}


function Install-PCFiles($source,$target,$tag) {
    $target=[IO.Path]::GetFullPath($target)
    if((Test-Path -LiteralPath (Join-Path $target '.git')) -or $tag -cnotmatch '^v\d+\.\d+\.\d+$'){throw 'Invalid target or release'}
    $main='PCManagerLite.ps1'
    $marker='.nilly_version'
    foreach($required in @($main,'Launch_PCManagerLite.vbs','PCAccount.dll','tools\PCUpdate.ps1')){
        if(!(Test-Path -LiteralPath (Join-Path $source $required) -PathType Leaf)){throw "Missing $required"}
    }
    function Read-Version($folder) {
        $path=Join-Path $folder $main
        if(!(Test-Path -LiteralPath $path)){return [version]'0.0.0'}
        if([IO.File]::ReadAllText($path) -notmatch '(?m)^\$AppVersion\s*=\s*"([\d.]+)"'){throw 'Invalid PC version'}
        return [version]$Matches[1]
    }
    $version=[version]$tag.Substring(1)
    if((Read-Version $source) -ne $version){throw 'Version mismatch'}
    $gate=[Threading.Mutex]::new($false,'Local\NillyPCManagerUpdate')
    $running=[Threading.Mutex]::new($false,'Local\NillyPCManagerLite_SingleInstance')
    $owned=$false
    $idle=$false
    try {
        try {$owned=$gate.WaitOne(12000)} catch [Threading.AbandonedMutexException] {$owned=$true}
        if(!$owned){throw 'Update already in progress'}
        try {$idle=$running.WaitOne(0)} catch [Threading.AbandonedMutexException] {$idle=$true}
        if(!$idle){throw 'PC Manager is open'}
        if((Read-Version $target) -gt $version){throw 'A newer build is already installed'}
        $null=[IO.Directory]::CreateDirectory($target)
        if(([IO.File]::GetAttributes($target) -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid target'}
        $work=Join-Path $target ('.update-'+[Guid]::NewGuid().ToString('N'))
        $null=[IO.Directory]::CreateDirectory($work)
        $changes=[Collections.Stack]::new()
        $cleanup=$true
        try {
            # Never move the installation directory. Preserve unrelated files and user data.
            $paths=@(Get-ChildItem -LiteralPath $source -File -Recurse -Force | ForEach-Object {
                $_.FullName.Substring($source.Length+1)
            } | Where-Object {$_ -ne $marker -and $_ -ne $main}) + @($main,$marker)
            foreach($name in $paths){
                $dst=Join-Path $target $name
                $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($dst))
                while($parent -and $parent.FullName.Length -gt $target.Length){
                    if($parent.Exists -and ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid directory'}
                    $parent=$parent.Parent
                }
                $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
                $new=Join-Path $work 'next'
                $old=Join-Path $work ([string]$changes.Count)
                if($name -eq $marker){[IO.File]::WriteAllText($new,$tag)}
                else {[IO.File]::Copy((Join-Path $source $name),$new)}
                if([IO.File]::Exists($dst)){
                    if([IO.File]::GetAttributes($dst) -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid file'}
                    if((Get-FileHash -LiteralPath $new).Hash -eq (Get-FileHash -LiteralPath $dst).Hash){
                        [IO.File]::Delete($new)
                        continue
                    }
                    [IO.File]::Replace($new,$dst,$old)
                } else {[IO.File]::Move($new,$dst)}
                $changes.Push(@($dst,$old))
            }
        } catch {
            $failure=$_
            while($changes.Count){
                $dst,$old=$changes.Pop()
                try {
                    if([IO.File]::Exists($old)){[IO.File]::Copy($old,$dst,$true)}
                    else {[IO.File]::Delete($dst)}
                } catch {$cleanup=$false}
            }
            throw $failure
        } finally {
            if($cleanup){Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue}
        }
    } finally {
        if($idle){$running.ReleaseMutex()}
        if($owned){$gate.ReleaseMutex()}
        $running.Dispose()
        $gate.Dispose()
    }
}

if($Mode -eq 'Install'){
    Install-PCFiles $Source $Target $Tag
    return
}
$repo='nilly-pc-manager-tools'
if($Mode -eq 'Check'){
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $ProgressPreference='SilentlyContinue'
    $index=(Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/nillynp/nillyhub/main/releases.json' -TimeoutSec 10).Content
    if($index -is [byte[]]){$index=[Text.Encoding]::UTF8.GetString($index)}
    $row=(Read-NillySignedRows $index)[$repo]
    if(!$row){throw 'Missing release'}
    if([version]$row.tag.Substring(1) -le [version]$Current){return 'current'}
    $Cache=Join-Path ([IO.Path]::GetTempPath()) ('NillyPCUpd-'+[Guid]::NewGuid().ToString('N'))
    $null=[IO.Directory]::CreateDirectory($Cache)
    try {
        [IO.File]::WriteAllText((Join-Path $Cache 'index.json'),$index)
        $url="https://github.com/nillynp/$repo/releases/download/$($row.tag)/Nilly-PC-Manager-Tools-$($row.tag)-Portable.zip"
        $zip=Join-Path $Cache 'release.zip'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip -TimeoutSec 35
        if((Get-Item -LiteralPath $zip).Length -ne $row.bytes -or (Get-FileHash -LiteralPath $zip).Hash -ne $row.sha256){throw 'Invalid ZIP'}
        return $Cache
    } catch {Remove-Item -LiteralPath $Cache -Recurse -Force; throw}
}
if($Mode -eq 'Apply'){
    if($Cache -notmatch '\\NillyPCUpd-[a-f0-9]{32}$' -or [IO.Path]::GetDirectoryName($Cache) -ne [IO.Path]::GetTempPath().TrimEnd('\')){throw 'Invalid update directory'}
    try {
        $app=Get-Process -Id $WaitFor -ErrorAction SilentlyContinue
        if($app -and !$app.WaitForExit(20000)){throw 'Application is still open'}
        $row=(Read-NillySignedRows ([IO.File]::ReadAllText((Join-Path $Cache 'index.json'))))[$repo]
        $zip=Join-Path $Cache 'release.zip'
        if(!$row -or (Get-Item -LiteralPath $zip).Length -ne $row.bytes -or (Get-FileHash -LiteralPath $zip).Hash -ne $row.sha256){throw 'Invalid ZIP'}
        $unpacked=Join-Path $Cache 'unpacked'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip,$unpacked)
        $items=@(Get-ChildItem -LiteralPath $unpacked -Force)
        if($items.Count -eq 1 -and $items[0].PSIsContainer){$unpacked=$items[0].FullName}
        Install-PCFiles $unpacked $Target $row.tag
    } finally {Remove-Item -LiteralPath $Cache -Recurse -Force -ErrorAction SilentlyContinue}
}
