param(
    [switch]$Check,
    [string]$Vault = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

function Read-StudyHeader([IO.StreamReader]$Reader, [string]$NoteName, [string]$Field = 'current_lesson') {
    if ($Reader.ReadLine() -ne '---') {
        throw "В заметке «$NoteName» отсутствует начальный блок frontmatter."
    }
    $lines = [Collections.Generic.List[string]]::new()
    $lines.Add('---')
    $lesson = $null
    while ($null -ne ($line = $Reader.ReadLine())) {
        $lines.Add($line)
        if ($line -match "^$($Field):") {
            if ($null -ne $lesson) { throw "В «$NoteName» повторяется поле $Field." }
            if ($line -notmatch "^$($Field):\s*([1-9][0-9]*)\s*$") { throw "В «$NoteName» неверное поле $Field." }
            $lesson = $Matches[1]
        }
        if ($line -eq '---') {
            if ($null -eq $lesson) { throw "В «$NoteName» отсутствует номер $Field." }
            return [pscustomobject]@{ Lesson = $lesson; Lines = $lines }
        }
    }
    throw "В заметке «$NoteName» не закрыт блок frontmatter."
}

$vault = (Get-Item -LiteralPath $Vault).FullName
$homeNote = '00 Главная.md'
$progressNote = '01 Прогресс и следующий шаг.md'
$homeReader = [IO.File]::OpenText((Join-Path $vault $homeNote))
try {
    $homeHeader = Read-StudyHeader $homeReader $homeNote
} finally {
    $homeReader.Dispose()
}

$required = @('Продолжить отсюда', 'Формат ответов ученика')
if ($Check) { $required += 'Результаты до сводки', 'Очередь повторений' }
$sections = @{}
$progressReader = [IO.File]::OpenText((Join-Path $vault $progressNote))
try {
    $progressHeader = Read-StudyHeader $progressReader $progressNote
    if ($homeHeader.Lesson -ne $progressHeader.Lesson) {
        throw "Номера урока расходятся. В «$homeNote» указан $($homeHeader.Lesson), в «$progressNote» — $($progressHeader.Lesson)."
    }

    $section = $null
    while ($null -ne ($line = $progressReader.ReadLine())) {
        if ($line -match '^##\s+(.+?)\s*$') {
            if (!$Check -and $sections.Count -eq $required.Count) { break }
            $section = $Matches[1]
            if ($required -contains $section) {
                if ($Check -and $sections.ContainsKey($section)) { throw "Повторяется раздел «$section»." }
                $sections[$section] = [Collections.Generic.List[string]]::new()
            } else {
                $section = $null
            }
        }
        if ($null -ne $section) { $sections[$section].Add($line) }
    }
} finally {
    $progressReader.Dispose()
}

foreach ($title in $required) {
    if (-not $sections.ContainsKey($title)) {
        throw "В «$progressNote» отсутствует обязательный раздел «$title»."
    }
}

if ($Check) {
    & (Join-Path $PSScriptRoot 'study-check.ps1') -Vault $vault -Header $progressHeader -Sections $sections
    return
}

"$homeNote — current_lesson: $($homeHeader.Lesson)"
''
$progressHeader.Lines
''
foreach ($title in $required) {
    $sections[$title]
}
