# Makes invented tools in a temporary folder, runs the real window on them and saves the pictures for the README.
param([string]$Out = (Join-Path $PSScriptRoot 'docs'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'engine.ps1')
$out = $Out
foreach ($language in 'nl', 'en') {
    $base = Join-Path ([System.IO.Path]::GetTempPath()) ('demo-' + [guid]::NewGuid().ToString('N').Substring(0, 6)); $root = Join-Path $base 'Tools'; $far = Join-Path $base 'github'
    [void](New-Item -ItemType Directory $root, $far, (Join-Path $root $(if ($language -eq 'nl') { 'losse bestanden' } else { 'loose files' })))
    function G($Dir) { $r = Invoke-Git $Dir (@('-c', 'user.name=Demo', '-c', 'user.email=demo@example.invalid') + $args); if ($r.Code) { throw $r.Err } }
    function Save($Dir, $Name, $Message) { [System.IO.File]::WriteAllText((Join-Path $Dir $Name), $Message); G $Dir add -A; G $Dir commit -qm $Message }
    $news = @{ 'tide-table' = 'Show high water per harbour', 'Fix the time zone in winter'; 'seed-sorter' = , 'Read photos from newer phones'; 'recipe-scaler' = , 'Round eggs to whole numbers'; 'star-map' = , 'Add 200 stars'; 'bird-log' = , 'Export to a table' }
    foreach ($name in 'bird-log', 'book-shelf', 'colour-mixer', 'garden-plan', 'knot-guide', 'map-folder', 'plant-label', 'quiz-maker', 'recipe-scaler', 'seed-sorter', 'star-map', 'tea-timer', 'tide-table', 'word-game') {
        G $far init -q --bare -b main "$name.git"; G $far clone -q "$name.git" "$name-maker"; $maker = Join-Path $far "$name-maker"
        G $maker checkout -q -B main; Save $maker 'readme.txt' 'First version'; G $maker push -q origin main; G $root clone -q (Join-Path $far "$name.git") $name
        if ($news[$name]) { $i = 0; foreach ($m in $news[$name]) { $i++; Save $maker "part$i.txt" $m }; G $maker push -q origin main }
    }
    [System.IO.File]::WriteAllText((Join-Path $root 'star-map\readme.txt'), 'my own text'); [System.IO.File]::WriteAllText((Join-Path $root 'tea-timer\readme.txt'), 'my own text')
    Save (Join-Path $root 'bird-log') 'mine.txt' 'my own commit'
    $file = Join-Path $out "window-$language.png"
    $p = Start-Process powershell.exe -PassThru -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'app.ps1')`" -Root `"$root`" -Language $language -Shot `"$file`"" -RedirectStandardError (Join-Path $base 'err.txt') -NoNewWindow
    if (-not $p.WaitForExit(120000)) { $p.Kill(); throw 'the window did not finish' }
    $err = Get-Content (Join-Path $base 'err.txt') -Raw; if ($err) { throw $err }
    if (-not (Test-Path $file)) { throw 'no picture was made' }
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
}
