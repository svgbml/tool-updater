# Runs the engine on invented repositories in a temporary folder:  powershell -File test.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'engine.ps1')
$base = Join-Path ([System.IO.Path]::GetTempPath()) ('tool-updater ' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$root = Join-Path $base 'mijn tools'; $far = Join-Path $base 'github'
[void](New-Item -ItemType Directory $root, $far)
$script:bad = 0; $script:count = 0
function Check($Name, $Got, $Want) {
    $script:count++
    if ([string]$Got -ceq [string]$Want) { Write-Host "ok   $Name" } else { $script:bad++; Write-Host "FAIL $Name`n     got:  $Got`n     want: $Want" }
}
function G($Dir) { $r = Invoke-Git $Dir (@('-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', '-c', 'commit.gpgsign=false') + $args); if ($r.Code) { throw "git $args in ${Dir}: $($r.Err)" }; $r.Out.Trim() }
function Put($Dir, $File, $Text) { [System.IO.File]::WriteAllText((Join-Path $Dir $File), $Text) }
function Read-File($Dir, $File) { [System.IO.File]::ReadAllText((Join-Path $Dir $File)).Trim() }
function Commit($Dir, $File, $Text, $Message) { Put $Dir $File $Text; [void](G $Dir add -f -A); [void](G $Dir commit -qm $Message) }
# A "GitHub" repository (bare), the maker's own clone, and the folder that gets updated.
function New-Tool($Name) {
    [void](G $far init -q --bare -b main "$Name.git")
    [void](G $far clone -q "$Name.git" "$Name-maker")
    $maker = Join-Path $far "$Name-maker"
    [void](G $maker checkout -q -B main)
    Commit $maker 'a.txt' 'one' 'first'
    [void](G $maker push -q origin main)
    [void](G $root clone -q (Join-Path $far "$Name.git") $Name)
    [pscustomobject]@{ Maker = $maker; Dir = (Join-Path $root $Name) }
}
function Send($Tool, $File, $Text, $Message) { Commit $Tool.Maker $File $Text $Message; [void](G $Tool.Maker push -q origin main) }

try {
    $t = New-Tool 'plain'
    Check 'nothing new' (Update-Repository $t.Dir).State 'current'
    Send $t 'a.txt' 'two' 'Tweede versie, met é'
    Check 'check only reports' (Update-Repository $t.Dir -CheckOnly).State 'waiting'
    Check 'check only changes nothing' (Read-File $t.Dir 'a.txt') 'one'
    $r = Update-Repository $t.Dir
    Check 'updated' "$($r.State) $($r.Behind) $($r.Subjects -join '|')" 'updated 1 Tweede versie, met é'
    Check 'new text is there' (Read-File $t.Dir 'a.txt') 'two'

    $t = New-Tool 'edited'
    Send $t 'b.txt' 'new' 'other file'
    Put $t.Dir 'a.txt' 'mine'
    $r = Update-Repository $t.Dir
    Check 'edited file: left alone' "$($r.State) $($r.Changed) $(Read-File $t.Dir 'a.txt') $(Test-Path (Join-Path $t.Dir 'b.txt'))" 'changed 1 mine False'
    [void](G $t.Dir add a.txt)
    Check 'staged file: left alone' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'a.txt')" 'changed mine'

    $t = New-Tool 'edited-current'
    Put $t.Dir 'a.txt' 'mine'
    $r = Update-Repository $t.Dir
    Check 'edited but nothing new' "$($r.State) $($r.Changed)" 'current 1'

    $t = New-Tool 'deleted'
    Send $t 'b.txt' 'new' 'other file'
    Remove-Item (Join-Path $t.Dir 'a.txt')
    Check 'deleted file: left alone' "$((Update-Repository $t.Dir).State) $(Test-Path (Join-Path $t.Dir 'a.txt'))" 'changed False'

    $t = New-Tool 'notes'
    Put $t.Dir 'notes.txt' 'my notes'
    Send $t 'a.txt' 'two' 'second'
    Check 'own extra file stays, rest updates' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'notes.txt') $(Read-File $t.Dir 'a.txt')" 'updated my notes two'

    $t = New-Tool 'collision'
    Put $t.Dir 'new.txt' 'my own'
    Send $t 'new.txt' 'theirs' 'adds new.txt'
    Check 'own extra file with the same name' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'new.txt')" 'blocked my own'

    $t = New-Tool 'ignored'
    Send $t '.gitignore' 'secret.txt' 'ignore secret.txt'
    [void](Update-Repository $t.Dir)
    Put $t.Dir 'secret.txt' 'my key'
    Send $t 'secret.txt' 'example' 'adds it anyway'
    Check 'ignored file with the same name' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'secret.txt')" 'blocked my key'

    $t = New-Tool 'hidden'
    [void](G $t.Dir update-index --assume-unchanged a.txt)
    Put $t.Dir 'a.txt' 'mine'
    Send $t 'a.txt' 'two' 'second'
    Check 'file hidden from git status' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'a.txt')" 'hidden mine'

    $t = New-Tool 'ahead'
    Commit $t.Dir 'mine.txt' 'x' 'my commit'
    $r = Update-Repository $t.Dir
    Check 'own commit, nothing new' "$($r.State) $($r.Ahead)" 'current 1'
    Send $t 'a.txt' 'two' 'second'
    $before = G $t.Dir rev-parse HEAD
    $r = Update-Repository $t.Dir
    Check 'both sides moved' "$($r.State) $($r.Ahead) $($r.Behind) $((G $t.Dir rev-parse HEAD) -eq $before)" 'split 1 1 True'

    $t = New-Tool 'rewritten'
    [void](G $t.Maker commit -q --amend -m 'rewritten'); [void](G $t.Maker push -qf origin main)
    $before = G $t.Dir rev-parse HEAD
    Check 'history on GitHub replaced' "$((Update-Repository $t.Dir).State) $((G $t.Dir rev-parse HEAD) -eq $before)" 'split True'

    $t = New-Tool 'autostash'
    [void](G $t.Dir config merge.autoStash true); [void](G $t.Dir config pull.rebase true)
    Put $t.Dir 'a.txt' 'mine'; Send $t 'a.txt' 'two' 'second'
    Check 'user set autostash' "$((Update-Repository $t.Dir).State) $(Read-File $t.Dir 'a.txt') $((G $t.Dir stash list))" 'changed mine '

    $t = New-Tool 'side'
    [void](G $t.Dir checkout -qb idea)
    Check 'branch that is not on GitHub' (Update-Repository $t.Dir).State 'unlinked'
    [void](G $t.Dir push -qu origin idea); [void](G $t.Maker push -q origin --delete idea)
    Check 'branch deleted on GitHub' (Update-Repository $t.Dir).State 'gone'
    [void](G $t.Dir checkout -q --detach)
    Check 'no branch' (Update-Repository $t.Dir).State 'detached'

    $t = New-Tool 'busy'
    Commit $t.Dir 'a.txt' 'mine' 'mine'; Send $t 'a.txt' 'two' 'second'
    [void](G $t.Dir fetch -q); [void](Invoke-Git $t.Dir @('-c', 'user.name=T', '-c', 'user.email=t@example.invalid', 'merge', 'origin/main'))
    Check 'halfway a merge' (Update-Repository $t.Dir).State 'busy'

    $t = New-Tool 'open'
    Send $t 'a.txt' 'two' 'second'
    $hold = [System.IO.File]::Open((Join-Path $t.Dir 'a.txt'), 'Open', 'Read', 'Read')
    try { $r = Update-Repository $t.Dir } finally { $hold.Dispose() }
    Check 'file open in another program' "$($r.State) $($r.Files) $(Read-File $t.Dir 'a.txt') $((G $t.Dir status --porcelain))" 'inuse a.txt one '
    Check 'and once it is closed' (Update-Repository $t.Dir).State 'updated'

    [void](G $far init -q --bare -b main fresh.git)
    [void](G $root clone -q (Join-Path $far 'fresh.git') fresh)
    $fresh = Join-Path $root 'fresh'
    Check 'empty on both sides' (Update-Repository $fresh).State 'empty'
    [void](G $far clone -q fresh.git fresh-maker)
    $f = [pscustomobject]@{ Maker = (Join-Path $far 'fresh-maker'); Dir = $fresh }
    [void](G $f.Maker checkout -q -B main)
    Send $f 'a.txt' 'one' 'first'
    Put $fresh 'a.txt' 'mine'
    Check 'cloned empty, own file in it' "$((Update-Repository $fresh).State) $(Read-File $fresh 'a.txt')" 'changed mine'
    Remove-Item (Join-Path $fresh 'a.txt')
    Check 'cloned empty, now filled' "$((Update-Repository $fresh).State) $(Read-File $fresh 'a.txt')" 'updated one'

    $t = New-Tool 'offline'
    [void](G $t.Dir remote set-url origin https://nowhere.invalid/x.git)
    $r = Invoke-Git $t.Dir @('-c', 'http.proxy=', 'fetch', 'origin')
    Check 'address cannot be reached' (Get-FetchProblem $r) 'offline'
    [void](G $t.Dir remote remove origin)
    Check 'not linked to GitHub' (Update-Repository $t.Dir).State 'noremote'
    foreach ($m in "fatal: Authentication failed for 'x'", "fatal: could not read Username for 'https://github.com': terminal prompts disabled", "fatal: unable to access 'x': The requested URL returned error: 403") {
        Check "sign-in problem: $($m.Substring(0, 24))" (Get-FetchProblem ([pscustomobject]@{ TimedOut = $false; Err = $m })) 'login'
    }

    Check 'repository does not exist' (Get-FetchProblem ([pscustomobject]@{ TimedOut = $false; Err = "remote: Repository not found.`nfatal: repository 'x' not found" })) 'missing'

    # Finding folders, worktrees that share a store, and the whole run at once
    $two = Join-Path $base 'tweede'; [void](New-Item -ItemType Directory $two, (Join-Path $two 'Groep'), (Join-Path $two 'losse map'))
    $t = New-Tool 'shared'
    [void](G $t.Maker push -q origin main:other)
    [void](G $two clone -q (Join-Path $far 'shared.git') shared)
    [void](G (Join-Path $two 'shared') worktree add -q -b other ../shared-other origin/other)
    [void](G (Join-Path $two 'shared') worktree add -q .claude/worktrees/x)
    [void](G $two clone -q (Join-Path $far 'plain.git') 'Groep/binnen')
    $found = Find-Repositories $two
    Check 'folders found' (@($found.Repositories | ForEach-Object { $_.Name }) -join ', ') 'Groep / binnen, shared, shared-other'
    Check 'folders without git' ($found.Plain -join ', ') 'losse map'
    Check 'worktree shares the store' ((Get-StoreKey (Join-Path $two 'shared')) -eq (Get-StoreKey (Join-Path $two 'shared-other'))) 'True'
    Send $t 'a.txt' 'two' 'second'; [void](G $t.Maker push -q origin main:other)
    $run = Start-Update $found.Repositories
    while (-not (Test-UpdateDone $run)) { Start-Sleep -Milliseconds 50 }
    Close-Update $run
    Check 'whole run' (@($run.Queue.ToArray() | Sort-Object Path | ForEach-Object { (Split-Path $_.Path -Leaf) + '=' + $_.State }) -join ', ') 'binnen=current, shared=updated, shared-other=updated'

    # Every word in both languages, every reason has a text, every word the window uses exists
    . (Join-Path $PSScriptRoot 'text.ps1')
    Check 'same words in both languages' (@(Compare-Object @($Text.nl.Keys) @($Text.en.Keys)).Count) 0
    $window = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'app.ps1')); $engine = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'engine.ps1'))
    $used = @([regex]::Matches($window, '\$w\.(\w+)|\]\.(made|failed|pick|looking|title)\b') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value })
    $used += @([regex]::Matches($engine, "& \`$done '(\w+)'|return '(\w+)'") | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value } | Where-Object { $_ -notin 'updated', 'current', 'waiting' })
    Check 'words the program uses' (@($used | Sort-Object -Unique | Where-Object { -not $Text.nl.ContainsKey($_) }) -join ', ') ''
    Check 'reason is filled in' (Get-Reason $Text.en ([pscustomobject]@{ State = 'split'; Ahead = 1; Behind = 2 })) 'This folder and GitHub each have commits of their own (1 here, 2 on GitHub). Merge them yourself.'
    foreach ($l in 'nl', 'en') {
        $body = [Uri]::UnescapeDataString((Get-FeedbackLink $Text[$l] $l).Split('=')[1])
        Check "feedback holds only name, version and language ($l)" ($body -split "---`n")[1] "tool-updater $([System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'version.txt')).Trim())`n$l`n"
    }
    Check 'quoting' ((ConvertTo-Argument 'a b\'), (ConvertTo-Argument 'a"b'), (ConvertTo-Argument 'ab') -join ' ') '"a b\\" "a\"b" ab'
}
finally { Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host "`n$($script:count - $script:bad) of $($script:count) passed"
if ($script:bad) { exit 1 }
