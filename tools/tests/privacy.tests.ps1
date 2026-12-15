# Изолированный тест публикации после начала занятий. Требуется Git.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$base = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$folder = 'study-privacy-' + [guid]::NewGuid().ToString('N')
$tmp = [IO.Path]::GetFullPath((Join-Path $base $folder))
if (Test-Path -LiteralPath $tmp) { throw 'Папка для теста занята.' }
$null = New-Item -ItemType Directory -Path $tmp
$sample = Join-Path $tmp 'japanese-learning-harness'
$zip = Join-Path $tmp 'sample.zip'

function Invoke-SampleGit {
    & git -C $sample @args
    if ($LASTEXITCODE -ne 0) { throw 'Ошибка Git в тестовом хранилище.' }
}

function Assert-ReleaseFailure([scriptblock]$Run, [string]$Expected) {
    try { $null = & $Run } catch {
        if ($_.Exception.Message.Contains($Expected)) { return }
        throw
    }
    throw "Проверка пропустила проблему — $Expected"
}

try {
    & (Join-Path $root 'tools/release.ps1') -Zip $zip
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$tmp)
    $publish = Join-Path $sample 'tools/release.ps1'
    $init = Join-Path $sample 'tools/study-init.ps1'
    $start = Join-Path $sample 'tools/study-start.ps1'
    $profile = Join-Path $sample '01 Прогресс и следующий шаг.md'
    if (Test-Path -LiteralPath $profile) { throw 'В исходном архиве есть прогресс.' }
    Assert-ReleaseFailure { & $publish -CheckIndex } 'собственный репозиторий'
    Invoke-SampleGit init --quiet
    Invoke-SampleGit add -- .
    & $publish -CheckIndex
    & $init
    & $start -Check
    & (Join-Path $sample 'tools/study-words.ps1') -Mode Vocabulary -Words 'ねこ'
    $sentinel = 'LOCAL-' + [guid]::NewGuid().ToString('N')
    [IO.File]::AppendAllText($profile, [Environment]::NewLine + $sentinel)
    & $init
    if (![IO.File]::ReadAllText($profile).Contains($sentinel)) { throw 'Повторный запуск затёр прогресс.' }
    foreach ($rel in @('дневник.md','secret.txt','private/image.png','output/file.jpg','tmp/photo.jpg',
        'templates/extra.md.template','tools/tests/data.json','10 Уроки/заметка.md',
        '20 Справочники/случайная заметка.md','20 Справочники/assets/kanji-stroke-order/fffff.svg',
        '.agents/skills/build-katakana-wordset/notes.md',
        '20 Личные справочники/профиль.md','30 Практика/ответы.md','90 Архив/диалог.md','.obsidian/app.json')) {
        $path = Join-Path $sample $rel
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
        [IO.File]::WriteAllText($path,$sentinel)
    }
    Invoke-SampleGit add -- .
    $second = Join-Path $tmp 'after.zip'
    & $publish -CheckIndex -Zip $second
    if ((Get-FileHash -LiteralPath $second).Hash -ne (Get-FileHash -LiteralPath $zip).Hash) {
        throw 'Архив после добавления личных заметок изменился.'
    }
    Invoke-SampleGit add --force -- '01 Прогресс и следующий шаг.md'
    Assert-ReleaseFailure { & $publish -CheckIndex } 'лишние или пропущенные'
    Assert-ReleaseFailure { & $init -Vault (Join-Path $sample '20 Справочники') } 'вне общих'
    $shared = Join-Path $sample '20 Справочники/Календарь и даты.md'
    $clean = [IO.File]::ReadAllBytes($shared)
    [IO.File]::AppendAllText($shared,$sentinel)
    Assert-ReleaseFailure { & $publish } 'Изменён файл'
    [IO.File]::WriteAllBytes($shared,$clean)
    $template = Join-Path $sample 'templates/01 Прогресс и следующий шаг.md.template'
    [IO.File]::AppendAllText($template, $sentinel)
    Assert-ReleaseFailure { & $publish } 'Изменён файл'
    $partial = Join-Path $tmp 'partial'
    [void][IO.Directory]::CreateDirectory($partial)
    [IO.File]::WriteAllText((Join-Path $partial '00 Главная.md'),$sentinel)
    Assert-ReleaseFailure { & $init -Vault $partial } 'Часть заметок'
    if (@(Get-ChildItem -LiteralPath $partial -Force).Count -ne 1) { throw 'Частичная запись.' }
    'Изоляция личных данных проверена.'
} finally {
    # Удаляем только созданный этим запуском каталог с известным именем.
    $resolved = (Resolve-Path -LiteralPath $tmp).ProviderPath
    if ($resolved -eq (Join-Path $base $folder) -and $folder -match '^study-privacy-[0-9a-f]{32}$' -and
        !((Get-Item -LiteralPath $resolved -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
