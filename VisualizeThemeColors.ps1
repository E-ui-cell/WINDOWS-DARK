Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ofd = New-Object System.Windows.Forms.OpenFileDialog
$ofd.Filter = "Theme Files (*.theme)|*.theme|All Files (*.*)|*.*"
$ofd.Title = "Select a Windows .theme file"
$initialDir = "$env:windir\Resources\Themes"
if (Test-Path $initialDir) { $ofd.InitialDirectory = $initialDir }

if ($ofd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
    $themePath = $ofd.FileName
} else {
    $themePath = Get-ChildItem "$env:windir\Resources\Themes" -Filter "*.theme" -Recurse | Select-Object -First 1 -ExpandProperty FullName
}

if (-not $themePath -or -not (Test-Path $themePath)) {
    Write-Error "No theme file found or selected."
    exit
}

$colors = [ordered]@{}
$inColorsSection = $false

foreach ($line in Get-Content $themePath) {
    $trimmed = $line.Trim()
    if ($trimmed -match '^\[(.*)\]$') {
        $section = $Matches[1]
        $inColorsSection = ($section -eq 'Control Panel\Colors')
        continue
    }
    if ($inColorsSection -and $trimmed -match '^([^=]+)=(.*)$') {
        $key = $Matches[1].Trim()
        $val = $Matches[2].Trim()
        $colors[$key] = $val
    }
}

if ($colors.Count -eq 0) {
    [System.Windows.Forms.MessageBox]::Show("No colors found in [Control Panel\Colors] for theme: $themePath", "Theme Visualizer", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
    exit
}

$itemWidth = 350
$itemHeight = 30
$padding = 10
$cols = 2
$rows = [Math]::Ceiling($colors.Count / $cols)

$width = $cols * $itemWidth + ($cols + 1) * $padding
$height = $rows * $itemHeight + ($rows + 1) * $padding + 50

$bmp = New-Object System.Drawing.Bitmap $width, $height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(40, 40, 40))

$font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Regular)
$titleFont = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
$brushWhite = [System.Drawing.Brushes]::White
$penGray = [System.Drawing.Pens]::DarkGray

$themeName = [System.IO.Path]::GetFileNameWithoutExtension($themePath)
$g.DrawString("Theme Colors: $themeName", $titleFont, $brushWhite, $padding, $padding)
$startY = $padding + 45

$i = 0
foreach ($entry in $colors.GetEnumerator()) {
    $c = $entry.Key
    $rgb = $entry.Value -split '\s+'
    if ($rgb.Count -ge 3) {
        $r = [int]$rgb[0]
        $gVal = [int]$rgb[1]
        $b = [int]$rgb[2]
    } else {
        $r = 0; $gVal = 0; $b = 0
    }
    
    $colIdx = $i % $cols
    $rowIdx = [Math]::Floor($i / $cols)
    
    $x = $padding + $colIdx * ($itemWidth + $padding)
    $y = $startY + $rowIdx * ($itemHeight + $padding)
    
    $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($r, $gVal, $b))
    $g.FillRectangle($brush, $x, $y, 60, $itemHeight)
    $g.DrawRectangle($penGray, $x, $y, 60, $itemHeight)
    
    $text = "$c ($r, $gVal, $b)"
    $g.DrawString($text, $font, $brushWhite, $x + 70, $y + 4)
    
    $brush.Dispose()
    $i++
}

$outputPath = "$env:TEMP\ThemeColors.png"
$bmp.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$bmp.Dispose()

Start-Process "mspaint.exe" -ArgumentList "`"$outputPath`""
