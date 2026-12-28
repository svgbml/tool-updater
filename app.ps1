# The window. Starts updating as soon as it opens.
# -Root <folder>   use this folder this time      -Language nl|en
# -Shot <file>     save a picture of the finished window and close (for the README and the tests)
param([string]$Root, [string]$Language, [string]$Shot)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
. (Join-Path $PSScriptRoot 'engine.ps1')
. (Join-Path $PSScriptRoot 'text.ps1')

$settingsFile = Join-Path $env:LOCALAPPDATA 'Tool-updater\settings.json'
$settings = @{ root = ''; language = '' }
try { $saved = Get-Content -LiteralPath $settingsFile -Raw -Encoding UTF8 | ConvertFrom-Json; $settings.root = [string]$saved.root; $settings.language = [string]$saved.language } catch { }
function Save-Settings {
    if ($Shot) { return }
    try { [void](New-Item -ItemType Directory -Force (Split-Path $settingsFile)); $settings | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8 } catch { }
}
if (-not $Language) { $Language = $settings.language }
if ($Language -notin 'nl', 'en') { $Language = if ([cultureinfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'nl') { 'nl' } else { 'en' } }
if (-not $Root) { $Root = $settings.root }
if (-not $Root -or -not (Test-Path -LiteralPath $Root)) { $Root = Split-Path $PSScriptRoot }

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="860" Height="700" MinWidth="560" MinHeight="420" WindowStartupLocation="CenterScreen"
        Background="#F2F5F3" Foreground="#17231D" FontFamily="Segoe UI" FontSize="14" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#17231D"/>
      <Setter Property="BorderBrush" Value="#A9B8B0"/><Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="14,7"/><Setter Property="Margin" Value="0,0,8,0"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="4" Padding="{TemplateBinding Padding}">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#17231D"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#17231D"/><Setter TargetName="b" Property="BorderThickness" Value="2"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <DockPanel x:Name="Page" Background="#F2F5F3">
    <StackPanel DockPanel.Dock="Top" Margin="32,26,32,0">
      <TextBlock x:Name="Headline" FontFamily="Bahnschrift, Segoe UI" FontSize="34" TextWrapping="Wrap" AutomationProperties.LiveSetting="Polite"/>
      <TextBlock x:Name="Sub" Foreground="#4C5D54" Margin="0,4,0,0" TextWrapping="Wrap"/>
      <WrapPanel x:Name="Cells" Margin="0,18,0,16"/>
      <Border x:Name="SelfBar" Background="#DCEBE2" CornerRadius="4" Padding="14,8" Margin="0,0,0,14" Visibility="Collapsed">
        <DockPanel><Button x:Name="Restart" DockPanel.Dock="Right" Margin="12,0,0,0" Background="White"/><TextBlock x:Name="SelfText" VerticalAlignment="Center" TextWrapping="Wrap"/></DockPanel>
      </Border>
    </StackPanel>
    <Border DockPanel.Dock="Bottom" BorderBrush="#CBD6D0" BorderThickness="0,1,0,0" Padding="32,14">
      <DockPanel>
        <Button x:Name="Other" DockPanel.Dock="Right" Margin="0" BorderThickness="0"/>
        <WrapPanel><Button x:Name="Again" Background="#1C6B4A" BorderBrush="#1C6B4A" Foreground="White"/><Button x:Name="Folder"/><Button x:Name="Shortcut"/><Button x:Name="Feedback"/></WrapPanel>
      </DockPanel>
    </Border>
    <ScrollViewer VerticalScrollBarVisibility="Auto" Focusable="False"><StackPanel x:Name="List" Margin="32,0,32,24"/></ScrollViewer>
  </DockPanel>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($n in 'Page', 'Headline', 'Sub', 'Cells', 'SelfBar', 'Restart', 'SelfText', 'Other', 'Again', 'Folder', 'Shortcut', 'Feedback', 'List') { $ui[$n] = $window.FindName($n) }
$brush = @{}
foreach ($c in @{ wait = '#D5DED9'; current = '#8FA79B'; updated = '#1C6B4A'; skipped = '#C4641A'; soft = '#4C5D54'; line = '#CBD6D0' }.GetEnumerator()) { $brush[$c.Key] = [Windows.Media.BrushConverter]::new().ConvertFromString($c.Value) }

$app = @{ Run = $null; Results = @{}; Found = $null; Cells = @{}; Message = ''; Stopped = $false; Restart = $false }
function Get-Kind($Result) { if ($Result.State -in 'updated', 'current') { $Result.State } else { 'skipped' } }

function New-Text([string]$Value, [double]$Size = 14, $Colour = $null, [string]$Margin = '0') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Value; $t.FontSize = $Size; $t.TextWrapping = 'Wrap'; $t.Margin = $Margin
    if ($Colour) { $t.Foreground = $Colour }
    return $t
}
function Add-Part([string]$Title, [int]$Count, $Colour) {
    $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'; $row.Margin = '0,16,0,6'
    $dot = New-Object Windows.Shapes.Rectangle; $dot.Width = 11; $dot.Height = 11; $dot.Margin = '0,2,10,0'; $dot.VerticalAlignment = 'Center'; $dot.Fill = $Colour
    $head = New-Text "$Title ($Count)" 16; $head.FontWeight = 'SemiBold'
    [void]$row.Children.Add($dot); [void]$row.Children.Add($head); [void]$ui.List.Children.Add($row)
}
function Add-Row([string]$Name, [string]$Side, [string[]]$Lines, [string]$Path) {
    $w = $Text[$Language]
    $box = New-Object Windows.Controls.Border; $box.BorderBrush = $brush.line; $box.BorderThickness = '0,1,0,0'; $box.Padding = '21,9,0,10'
    $dock = New-Object Windows.Controls.DockPanel
    $button = New-Object Windows.Controls.Button; $button.Content = $w.open; $button.Tag = $Path; $button.Margin = '16,0,0,0'; $button.Padding = '10,4'; $button.VerticalAlignment = 'Top'
    [Windows.Automation.AutomationProperties]::SetName($button, "$($w.open): $Name")
    $button.Add_Click({ param($s, $e) Start-Process explorer.exe -ArgumentList ('"' + $s.Tag + '"') })
    [Windows.Controls.DockPanel]::SetDock($button, 'Right'); [void]$dock.Children.Add($button)
    $stack = New-Object Windows.Controls.StackPanel
    $head = New-Text ''; $bold = New-Object Windows.Documents.Run $Name; $bold.FontWeight = 'SemiBold'; $head.Inlines.Add($bold)
    if ($Side) { $soft = New-Object Windows.Documents.Run "   $Side"; $soft.Foreground = $brush.soft; $head.Inlines.Add($soft) }
    [void]$stack.Children.Add($head)
    foreach ($l in $Lines) { [void]$stack.Children.Add((New-Text $l 13 $brush.soft '0,2,0,0')) }
    [void]$dock.Children.Add($stack); $box.Child = $dock; [void]$ui.List.Children.Add($box)
}

function Show-State {
    $w = $Text[$Language]
    $repos = @(if ($app.Found) { $app.Found.Repositories }); $all = @($repos | Where-Object { $app.Results.ContainsKey($_.Path) })
    $by = @{ updated = @(); current = @(); skipped = @() }
    foreach ($r in $all) { $by[(Get-Kind $app.Results[$r.Path])] += $r }
    $busy = $null -ne $app.Run
    $window.Title = $w.title
    $ui.Again.Content = if ($busy) { $w.stop } else { $w.again }
    $ui.Again.IsEnabled = -not ($busy -and $app.Stopped)
    $ui.Folder.Content = $w.folder; $ui.Folder.IsEnabled = -not $busy
    $ui.Shortcut.Content = $w.shortcut; $ui.Feedback.Content = $w.feedback; $ui.Feedback.ToolTip = $w.feedbackTip; $ui.Other.Content = $w.other
    $ui.SelfText.Text = $w.restart; $ui.Restart.Content = $w.restartButton
    $self = $app.Results.Values | Where-Object { $_.Path -eq $PSScriptRoot -and $_.State -eq 'updated' }
    $ui.SelfBar.Visibility = if ($self -and -not $busy) { 'Visible' } else { 'Collapsed' }

    if ($app.Message) { $ui.Headline.Text = $w.title; $ui.Sub.Text = $w[$app.Message] }
    elseif ($busy) { $ui.Headline.Text = if ($app.Stopped) { $w.stopping } else { $w.progress -f $all.Count, $repos.Count }; $ui.Sub.Text = $Root }
    elseif ($app.Stopped) { $ui.Headline.Text = $w.stopped -f $all.Count, $repos.Count; $ui.Sub.Text = $Root }
    else {
        $n = $by.updated.Count
        $ui.Headline.Text = if ($n -eq 1) { $w.updated1 } elseif ($n) { $w.updatedN -f $n } elseif ($by.skipped.Count) { $w.none } else { $w.updated0 }
        $ui.Sub.Text = ($w.rest -f $by.current.Count, $by.skipped.Count) + "`n" + $Root
    }

    foreach ($r in $all) {
        $cell = $app.Cells[$r.Path]; $kind = Get-Kind $app.Results[$r.Path]
        $cell.Fill = $brush[$kind]
        $label = @{ updated = $w.partUpdated; current = $w.partCurrent; skipped = ($w.partSkipped -split ',')[0] }[$kind]
        $cell.ToolTip = "$($r.Name): $label"
    }

    $ui.List.Children.Clear()
    if ($by.skipped.Count) {
        Add-Part $w.partSkipped $by.skipped.Count $brush.skipped
        foreach ($r in $by.skipped) { $x = $app.Results[$r.Path]; Add-Row $r.Name $x.Branch @(Get-Reason $w $x) $r.Path }
    }
    if ($by.updated.Count) {
        Add-Part $w.partUpdated $by.updated.Count $brush.updated
        foreach ($r in $by.updated) {
            $x = $app.Results[$r.Path]
            $side = if ($x.Behind -eq 1) { $w.commits1 } else { $w.commitsN -f $x.Behind }
            $lines = @($x.Subjects); if ($x.Behind -gt $lines.Count) { $lines += $w.more -f ($x.Behind - $lines.Count) }
            Add-Row $r.Name $side $lines $r.Path
        }
    }
    if ($by.current.Count) {
        Add-Part $w.partCurrent $by.current.Count $brush.current
        $names = foreach ($r in $by.current) { $x = $app.Results[$r.Path]; if ($x.Changed) { $w.own -f $r.Name } elseif ($x.Ahead) { $w.unsent -f $r.Name } else { $r.Name } }
        [void]$ui.List.Children.Add((New-Text ($names -join ', ') 14 $brush.soft '21,2,0,0'))
    }
    if (-not $busy -and $app.Found -and @($app.Found.Plain).Count) {
        Add-Part $w.partPlain @($app.Found.Plain).Count $brush.wait
        [void]$ui.List.Children.Add((New-Text ($app.Found.Plain -join ', ') 14 $brush.soft '21,2,0,0'))
    }
    if (-not $busy -and -not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git'))) { [void]$ui.List.Children.Add((New-Text $w.notSelf 13 $brush.soft '0,20,0,0')) }
}

function Start-Run {
    $app.Results = @{}; $app.Cells = @{}; $app.Message = ''; $app.Stopped = $false; $app.Found = $null
    $ui.Cells.Children.Clear()
    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) { $app.Message = 'noGit'; Show-State; return }
    $app.Found = Find-Repositories $Root
    $others = @($app.Found.Repositories | Where-Object { $_.Path -ne $PSScriptRoot })
    if (-not $others.Count) { $app.Message = 'noFolders'; Show-State; return }
    foreach ($r in $app.Found.Repositories) {
        $cell = New-Object Windows.Shapes.Rectangle; $cell.Width = 12; $cell.Height = 20; $cell.Margin = '0,0,3,3'; $cell.Fill = $brush.wait; $cell.ToolTip = $r.Name
        $app.Cells[$r.Path] = $cell; [void]$ui.Cells.Children.Add($cell)
    }
    $app.Run = Start-Update $app.Found.Repositories
    Show-State
    $timer.Start()
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(150)
$timer.Add_Tick({
    $done = Test-UpdateDone $app.Run        # before emptying the queue, so the last result is not missed
    $item = $null; $news = $false
    while ($app.Run.Queue.TryDequeue([ref]$item)) { $app.Results[$item.Path] = $item; $news = $true }
    if ($done) { $timer.Stop(); Close-Update $app.Run; $app.Run = $null }
    if ($done -or $news) { Show-State }
    if ($done -and $Shot) { [void]$window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ContextIdle, [Action]{ Save-Shot; $window.Close() }) }
})

function Save-Shot {
    $scale = 2
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($ui.Page.ActualWidth * $scale)), ([int]($ui.Page.ActualHeight * $scale)), (96 * $scale), (96 * $scale), ([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($ui.Page)
    $png = New-Object Windows.Media.Imaging.PngBitmapEncoder; $png.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $file = [System.IO.File]::Create($Shot); try { $png.Save($file) } finally { $file.Dispose() }
}

$ui.Again.Add_Click({ if ($app.Run) { $app.Run.Stop.Value = $true; $app.Stopped = $true; Show-State } else { Start-Run } })
$ui.Other.Add_Click({ $script:Language = if ($Language -eq 'nl') { 'en' } else { 'nl' }; $settings.language = $Language; Save-Settings; Show-State })
$ui.Folder.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = $Text[$Language].pick; $dialog.SelectedPath = $Root; $dialog.ShowNewFolderButton = $false
    if ($dialog.ShowDialog() -eq 'OK') { $script:Root = $dialog.SelectedPath; $settings.root = $Root; Save-Settings; Start-Run }
})
$ui.Shortcut.Add_Click({
    try {
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Tool-updater.lnk'))
        $link.TargetPath = Join-Path $PSScriptRoot 'Update-tools.cmd'; $link.WorkingDirectory = $PSScriptRoot; $link.WindowStyle = 7
        $link.IconLocation = "$env:SystemRoot\System32\shell32.dll,238"
        $link.Save(); $ui.Shortcut.Content = $Text[$Language].made
    }
    catch { $ui.Shortcut.Content = $Text[$Language].failed }
})
# Opens a prefilled GitHub issue in the browser. Only the name, the version and the language go in: no folders and no results.
$ui.Feedback.Add_Click({ Start-Process (Get-FeedbackLink $Text[$Language] $Language) })
$ui.Restart.Add_Click({ $app.Restart = $true; $window.Close() })
$window.Add_ContentRendered({ if (-not $app.Found -and -not $app.Message) { Start-Run } })
$window.Add_Closing({ if ($app.Run) { $app.Run.Stop.Value = $true; $timer.Stop() } })

if ($Shot) { $window.Height = 900 }
$ui.Headline.Text = $Text[$Language].looking
$window.Title = $Text[$Language].title
[void]$window.ShowDialog()
# A folder that is being updated right now is finished before the program ends.
if ($app.Run) { while (-not (Test-UpdateDone $app.Run)) { Start-Sleep -Milliseconds 100 }; Close-Update $app.Run }
if ($app.Restart) { Start-Process -FilePath (Join-Path $PSScriptRoot 'Update-tools.cmd') -WindowStyle Hidden }
