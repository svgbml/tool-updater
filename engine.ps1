# Finds the git folders and updates them. No window here, so it can be tested on its own.
# The one rule: only ever move a folder forward to what GitHub has (fast-forward), and only when nothing of the user is in the way.
# Must run in Windows PowerShell 5.1, which is part of Windows.

function ConvertTo-Argument([string]$Text) {
    # Windows programs get one command line. Quote the way the C runtime reads it back.
    if ($Text -ne '' -and $Text -notmatch '[\s"]') { return $Text }
    $t = [regex]::Replace($Text, '(\\*)"', '$1$1\"')
    $t = [regex]::Replace($t, '(\\+)$', '$1$1')
    return '"' + $t + '"'
}

function Invoke-Git([string]$Dir, [string[]]$Arguments, [int]$TimeoutSeconds = 0) {
    # No clean-up in the background, no stashing, no file watcher left running.
    $all = @('-c', 'gc.auto=0', '-c', 'maintenance.auto=false', '-c', 'merge.autoStash=false', '-c', 'core.fsmonitor=false', '-c', 'core.quotePath=false') + $Arguments
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = 'git'
    $info.Arguments = (@($all | ForEach-Object { ConvertTo-Argument $_ }) -join ' ')
    $info.WorkingDirectory = $Dir
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $info.StandardErrorEncoding = New-Object System.Text.UTF8Encoding($false)
    $settings = $info.EnvironmentVariables
    foreach ($name in 'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE') { if ($settings.ContainsKey($name)) { $settings.Remove($name) } }
    $settings['LC_ALL'] = 'C'                    # English messages, because Get-FetchProblem reads them
    $settings['GIT_TERMINAL_PROMPT'] = '0'       # never wait for a password nobody can see
    $settings['GCM_INTERACTIVE'] = 'never'       # saved sign-ins still work, but no pop-up per folder
    $settings['GIT_OPTIONAL_LOCKS'] = '0'        # looking at a folder leaves it alone
    try { $process = [System.Diagnostics.Process]::Start($info) }
    catch { return [pscustomobject]@{ Code = -1; Out = ''; Err = $_.Exception.Message; TimedOut = $false } }
    $process.StandardInput.Close()
    $out = $process.StandardOutput.ReadToEndAsync()
    $err = $process.StandardError.ReadToEndAsync()
    $timedOut = $false
    if ($TimeoutSeconds -gt 0) {
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $timedOut = $true
            if ($env:OS -eq 'Windows_NT') { & taskkill.exe /T /F /PID $process.Id 2>&1 | Out-Null } else { $process.Kill() }
            [void]$process.WaitForExit(5000)
        }
    }
    else { $process.WaitForExit() }
    $complete = $false
    try { $complete = [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($out, $err), 10000) } catch { }
    if ($timedOut -or -not $complete) { return [pscustomobject]@{ Code = -1; Out = ''; Err = 'timed out'; TimedOut = $true } }
    return [pscustomobject]@{ Code = $process.ExitCode; Out = $out.Result; Err = $err.Result.Trim(); TimedOut = $false }
}

function Find-Repositories([string]$Root) {
    # Direct subfolders, and one level deeper where the subfolder itself is no git folder (LabKit\labkit).
    # Never looks inside a git folder, so worktrees that other programs keep there stay out of it.
    $found = @(); $plain = @()
    $isRepo = { param($p) Test-Path -LiteralPath (Join-Path $p '.git') }
    $under = { param($p) @(Get-ChildItem -LiteralPath $p -Directory -ErrorAction SilentlyContinue | Sort-Object Name) }
    if (& $isRepo $Root) { $found += [pscustomobject]@{ Name = (Split-Path $Root -Leaf); Path = $Root } }
    else {
        foreach ($folder in (& $under $Root)) {
            if (& $isRepo $folder.FullName) { $found += [pscustomobject]@{ Name = $folder.Name; Path = $folder.FullName }; continue }
            $inside = @((& $under $folder.FullName) | Where-Object { & $isRepo $_.FullName })
            foreach ($i in $inside) { $found += [pscustomobject]@{ Name = $folder.Name + ' / ' + $i.Name; Path = $i.FullName } }
            if ($inside.Count -eq 0) { $plain += $folder.Name }
        }
    }
    return [pscustomobject]@{ Repositories = $found; Plain = $plain }
}

function Get-StoreKey([string]$Path) {
    # Worktrees share one store with their main folder. Those must not be fetched at the same moment.
    $git = Join-Path $Path '.git'
    if (Test-Path -LiteralPath $git -PathType Leaf) {
        $line = [string](Get-Content -LiteralPath $git -TotalCount 1)
        if ($line -match '^gitdir:\s*(.+?)[\\/]worktrees[\\/][^\\/]+\s*$') {
            $store = $Matches[1]
            if (-not [System.IO.Path]::IsPathRooted($store)) { $store = Join-Path $Path $store }
            $git = $store
        }
    }
    return [System.IO.Path]::GetFullPath($git).Replace('/', '\').TrimEnd('\').ToLowerInvariant()
}

function Get-FetchProblem($Fetch) {
    if ($Fetch.TimedOut) { return 'slow' }
    if ($Fetch.Err -match "couldn't find remote ref") { return 'gone' }
    if ($Fetch.Err -match '[Rr]epository .*not found|does not appear to be a git repository') { return 'missing' }
    if ($Fetch.Err -match 'Authentication failed|could not read (Username|Password)|terminal prompts disabled|Permission denied|error: 40[13]|interactivity has been disabled') { return 'login' }
    if ($Fetch.Err -match 'Could not resolve|Failed to connect|Couldn.t connect|Connection (refused|reset|timed out)|Network is unreachable|Recv failure|schannel|SSL') { return 'offline' }
    return 'error'
}

function Test-FileFree([string]$Path) {
    # A file that another program holds open would stop git halfway, so look first.
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $true }
    try { [System.IO.File]::Open($Path, 'Open', 'Read', 'None').Dispose(); return $true }
    catch [System.IO.IOException] { return $false }
    catch { return $true }
}

function Update-Repository([string]$Path, [switch]$CheckOnly, [int]$TimeoutSeconds = 90) {
    $r = [pscustomobject]@{ Path = $Path; State = ''; Branch = ''; Ahead = 0; Behind = 0; Changed = 0; New = 0; Subjects = @(); Detail = ''; Files = @() }
    $done = { param($state, $detail) $r.State = $state; if ($detail) { $r.Detail = [string]$detail }; $r }

    $g = Invoke-Git $Path @('rev-parse', '--absolute-git-dir')
    if ($g.Code -ne 0) { return (& $done 'error' $g.Err) }
    $gitDir = $g.Out.Trim()
    foreach ($sign in 'MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'BISECT_LOG', 'rebase-merge', 'rebase-apply', 'index.lock') {
        if (Test-Path -LiteralPath (Join-Path $gitDir $sign)) { return (& $done 'busy' $sign) }
    }

    $g = Invoke-Git $Path @('symbolic-ref', '-q', 'HEAD')
    if ($g.Code -ne 0) { return (& $done 'detached') }
    $ref = $g.Out.Trim()
    $r.Branch = $ref -replace '^refs/heads/', ''
    $remote = (Invoke-Git $Path @('config', '--get', "branch.$($r.Branch).remote")).Out.Trim()
    $target = (Invoke-Git $Path @('config', '--get', "branch.$($r.Branch).merge")).Out.Trim()
    if (-not $remote -or -not $target -or $remote -eq '.') {
        if ((Invoke-Git $Path @('remote')).Out.Trim()) { return (& $done 'unlinked') }
        return (& $done 'noremote')
    }

    $status = Invoke-Git $Path @('status', '--porcelain=v1', '-z', '--no-renames', '--untracked-files=normal')
    if ($status.Code -ne 0) { return (& $done 'error' $status.Err) }
    $lines = @($status.Out.Split([char]0) | Where-Object { $_ })
    $r.New = @($lines | Where-Object { $_.StartsWith('??') }).Count
    $r.Changed = $lines.Count - $r.New

    $head = (Invoke-Git $Path @('rev-parse', '-q', '--verify', 'HEAD')).Out.Trim()
    $fetch = Invoke-Git $Path @('fetch', '--quiet', '--no-prune', '--no-recurse-submodules', $remote, $target) $TimeoutSeconds
    if ($fetch.Code -ne 0) {
        $problem = Get-FetchProblem $fetch
        if ($problem -eq 'gone' -and -not $head) { $problem = 'empty' }
        return (& $done $problem $fetch.Err)
    }
    $g = Invoke-Git $Path @('rev-parse', '-q', '--verify', 'FETCH_HEAD^{commit}')
    if ($g.Code -ne 0) { return (& $done 'error' $g.Err) }
    $new = $g.Out.Trim()

    if ($head) {
        $g = Invoke-Git $Path @('rev-list', '--left-right', '--count', "$head...$new")
        if ($g.Code -ne 0 -or $g.Out -notmatch '^(\d+)\s+(\d+)') { return (& $done 'error' $g.Err) }
        $r.Ahead = [int]$Matches[1]; $r.Behind = [int]$Matches[2]
        if ($r.Behind -eq 0) { return (& $done 'current') }
        $range = "$head..$new"
    }
    else {
        # Cloned while the repository was still empty. Only fill it when the folder really is empty.
        $r.Behind = [int](Invoke-Git $Path @('rev-list', '--count', $new)).Out.Trim()
        $range = $new
        if ($lines.Count) { return (& $done 'changed') }
    }
    $r.Subjects = @((Invoke-Git $Path @('log', '--no-show-signature', '--format=%s', '-n', '4', $range)).Out.Split("`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    if ($r.Ahead) { return (& $done 'split') }
    if ($r.Changed) { return (& $done 'changed') }
    # Files marked "assume unchanged" or "skip worktree" do not show up as changed, so git could replace them unseen.
    if (@((Invoke-Git $Path @('ls-files', '-v')).Out.Split("`n") | Where-Object { $_ -cmatch '^[a-zS] ' }).Count) { return (& $done 'hidden') }
    if ($head) {
        $touched = @((Invoke-Git $Path @('diff', '--name-only', '--no-renames', '-z', $head, $new)).Out.Split([char]0) | Where-Object { $_ })
        $r.Files = @($touched | Where-Object { -not (Test-FileFree (Join-Path $Path $_)) } | Select-Object -First 3)
        if ($r.Files.Count) { return (& $done 'inuse') }
    }
    if ($CheckOnly) { return (& $done 'waiting') }

    # No time limit: stopping git here could leave a folder half updated.
    $merge = Invoke-Git $Path @('merge', '--ff-only', '--no-overwrite-ignore', '--quiet', $new)
    if ((Invoke-Git $Path @('rev-parse', '-q', '--verify', 'HEAD')).Out.Trim() -eq $new) { return (& $done 'updated') }
    if ($merge.Err -match 'would be (overwritten|removed)|Updating the following directories would lose') { return (& $done 'blocked' $merge.Err) }
    return (& $done 'error' $merge.Err)
}

function Start-Update($Repositories, [switch]$CheckOnly, [int]$Threads = 6) {
    # Several folders at once, each result in Queue as soon as it is there. Set Stop.Value to $true to finish early.
    $run = [pscustomobject]@{ Queue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'; Stop = [hashtable]::Synchronized(@{ Value = $false }); Pool = [runspacefactory]::CreateRunspacePool(1, $Threads); Jobs = @() }
    $run.Pool.Open()
    foreach ($group in @($Repositories | Group-Object { Get-StoreKey $_.Path })) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $run.Pool
        [void]$ps.AddScript({
            param($Engine, $Paths, $Check, $Queue, $Stop)
            . ([scriptblock]::Create($Engine))
            foreach ($p in $Paths) {
                if ($Stop.Value) { return }
                try { $result = Update-Repository -Path $p -CheckOnly:$Check }
                catch { $result = [pscustomobject]@{ Path = $p; State = 'error'; Branch = ''; Ahead = 0; Behind = 0; Changed = 0; New = 0; Subjects = @(); Detail = $_.Exception.Message; Files = @() } }
                $Queue.Enqueue($result)
            }
        }).AddArgument($script:EngineText).AddArgument(@($group.Group | ForEach-Object { $_.Path })).AddArgument([bool]$CheckOnly).AddArgument($run.Queue).AddArgument($run.Stop)
        $run.Jobs += [pscustomobject]@{ Shell = $ps; Handle = $ps.BeginInvoke() }
    }
    return $run
}

function Test-UpdateDone($Run) { return @($Run.Jobs | Where-Object { -not $_.Handle.IsCompleted }).Count -eq 0 }

function Close-Update($Run) {
    foreach ($job in $Run.Jobs) { try { [void]$job.Shell.EndInvoke($job.Handle) } catch { }; $job.Shell.Dispose() }
    $Run.Pool.Dispose()
}

# Read once at the start: the update may replace this file while it runs.
if ($PSCommandPath) { $script:EngineText = [System.IO.File]::ReadAllText($PSCommandPath) }
