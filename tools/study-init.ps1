# Один раз создаёт личные заметки из фиксированного набора шаблонов.
# Из корня проекта запустите .\tools\study-init.ps1
param(
    [ValidateNotNullOrEmpty()]
    [string]$Vault = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

# Ссылки и точки соединения могут направить чтение или запись за пределы хранилища.
function Assert-StudyLocalPath([string]$Path) {
    for ($part = $Path; $part; $part = [IO.Path]::GetDirectoryName($part)) {
        try {
            $attributes = [IO.File]::GetAttributes($part)
        } catch [IO.DirectoryNotFoundException], [IO.FileNotFoundException] {
            continue
        }
        if ($attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "В пути есть ссылка или точка соединения «$part». Укажите обычную папку."
        }
    }
}

$provider = $drive = $null
$root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Vault, [ref]$provider, [ref]$drive)
if ($provider.Name -ne 'FileSystem' -or [string]::IsNullOrWhiteSpace($Vault)) {
    throw 'Укажите путь к папке на диске.'
}
$root = [IO.Path]::GetFullPath($root)
$templates = Join-Path (Split-Path -Parent $PSScriptRoot) 'templates'
$separator = [IO.Path]::DirectorySeparatorChar
$project = Split-Path -Parent $PSScriptRoot
$protectedPaths = @($templates, $PSScriptRoot)
foreach ($name in '.git', '.agents', '20 Справочники') {
    $protectedPaths += Join-Path $project $name
}
foreach ($reserved in $protectedPaths) {
    if (($root + $separator).StartsWith(($reserved + $separator), [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Выберите папку вне общих материалов и служебных каталогов.'
    }
}

$folders = '10 Уроки', '20 Личные справочники', '30 Практика', '90 Архив'
$notes = @(
    '00 Главная.md'
    '01 Прогресс и следующий шаг.md'
    '10 Уроки/Урок 01 — Знакомство.md'
    '20 Личные справочники/Кандзи — изученные.md'
    '30 Практика/Журнал ошибок.md'
    '30 Практика/Грамматика — карта освоения.md'
    '30 Практика/Кандзи — лог упражнений.md'
    '30 Практика/Отдельные занятия и отложенные задания.md'
)

# Не разворачиваем произвольные файлы из templates. До первой записи проверяем весь набор.
$files = foreach ($name in $notes) {
    if ($name -notmatch '\A(?:[^./\\:]+/)?[^./\\:]+\.md\z') {
        throw "Недопустимое имя заметки «$name»."
    }
    $target = Join-Path $root $name
    Assert-StudyLocalPath $target
    [pscustomobject]@{
        Source = Join-Path $templates "$name.template"
        Target = $target
        Exists = [IO.File]::Exists($target)
    }
}

if (@($files | Where-Object { $_.Exists }).Count -eq $notes.Count) {
    'В хранилище уже есть все стартовые заметки. Файлы не изменены.'
    return
}
foreach ($file in $files) {
    if ($file.Exists -or [IO.Directory]::Exists($file.Target)) {
        throw "Часть заметок уже существует. Проверьте «$($file.Target)». Файлы не изменены."
    }
    Assert-StudyLocalPath $file.Source
    if (![IO.File]::Exists($file.Source)) {
        throw "Не найден шаблон «$($file.Source)». Файлы не изменены."
    }
}

$directories = foreach ($folder in $folders) {
    $path = Join-Path $root $folder
    Assert-StudyLocalPath $path
    if ([IO.File]::Exists($path) -or ([IO.Directory]::Exists($path) -and
        (Get-ChildItem -LiteralPath $path -Force | Select-Object -First 1))) {
        throw "Путь «$path» уже занят. Файлы не изменены."
    }
    $path
}

foreach ($path in $directories) {
    [void][IO.Directory]::CreateDirectory($path)
}
foreach ($file in $files) {
    # Даже если файл появился во время проверки, не перезаписываем его.
    [IO.File]::Copy($file.Source, $file.Target, $false)
}
"Создано заметок в «$root» — $($notes.Count)."
