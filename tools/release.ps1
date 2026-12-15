# Проверяем байты одобренных файлов. Учебные каталоги не перечисляются.
[CmdletBinding()]
param(
    [switch]$CheckIndex,
    [string]$Zip
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$manifest = 'PUBLIC.sha256'
$approved = @(
    '.agents/skills/build-katakana-wordset/SKILL.md'
    '.agents/skills/build-katakana-wordset/agents/openai.yaml'
    '.gitattributes'
    '.gitignore'
    '20 Справочники/assets/kanji-stroke-order/04e00.svg'
    '20 Справочники/assets/kanji-stroke-order/04e03.svg'
    '20 Справочники/assets/kanji-stroke-order/04e07.svg'
    '20 Справочники/assets/kanji-stroke-order/04e09.svg'
    '20 Справочники/assets/kanji-stroke-order/04e0a.svg'
    '20 Справочники/assets/kanji-stroke-order/04e0b.svg'
    '20 Справочники/assets/kanji-stroke-order/04e2d.svg'
    '20 Справочники/assets/kanji-stroke-order/04e5d.svg'
    '20 Справочники/assets/kanji-stroke-order/04e8c.svg'
    '20 Справочники/assets/kanji-stroke-order/04e94.svg'
    '20 Справочники/assets/kanji-stroke-order/04eba.svg'
    '20 Справочники/assets/kanji-stroke-order/04eca.svg'
    '20 Справочники/assets/kanji-stroke-order/04f11.svg'
    '20 Справочники/assets/kanji-stroke-order/04f55.svg'
    '20 Справочники/assets/kanji-stroke-order/05148.svg'
    '20 Справочники/assets/kanji-stroke-order/0516b.svg'
    '20 Справочники/assets/kanji-stroke-order/0516d.svg'
    '20 Справочники/assets/kanji-stroke-order/05186.svg'
    '20 Справочники/assets/kanji-stroke-order/05206.svg'
    '20 Справочники/assets/kanji-stroke-order/05341.svg'
    '20 Справочники/assets/kanji-stroke-order/05343.svg'
    '20 Справочники/assets/kanji-stroke-order/0534a.svg'
    '20 Справочники/assets/kanji-stroke-order/053f3.svg'
    '20 Справочники/assets/kanji-stroke-order/056db.svg'
    '20 Справочники/assets/kanji-stroke-order/056fd.svg'
    '20 Справочники/assets/kanji-stroke-order/0571f.svg'
    '20 Справочники/assets/kanji-stroke-order/0591c.svg'
    '20 Справочники/assets/kanji-stroke-order/05973.svg'
    '20 Справочники/assets/kanji-stroke-order/05b50.svg'
    '20 Справочники/assets/kanji-stroke-order/05c71.svg'
    '20 Справочники/assets/kanji-stroke-order/05ddd.svg'
    '20 Справочники/assets/kanji-stroke-order/05de6.svg'
    '20 Справочники/assets/kanji-stroke-order/05e74.svg'
    '20 Справочники/assets/kanji-stroke-order/065e5.svg'
    '20 Справочники/assets/kanji-stroke-order/06642.svg'
    '20 Справочники/assets/kanji-stroke-order/066dc.svg'
    '20 Справочники/assets/kanji-stroke-order/06708.svg'
    '20 Справочники/assets/kanji-stroke-order/06728.svg'
    '20 Справочники/assets/kanji-stroke-order/0672c.svg'
    '20 Справочники/assets/kanji-stroke-order/06765.svg'
    '20 Справочники/assets/kanji-stroke-order/06c34.svg'
    '20 Справочники/assets/kanji-stroke-order/0706b.svg'
    '20 Справочники/assets/kanji-stroke-order/0751f.svg'
    '20 Справочники/assets/kanji-stroke-order/07530.svg'
    '20 Справочники/assets/kanji-stroke-order/07537.svg'
    '20 Справочники/assets/kanji-stroke-order/0767e.svg'
    '20 Справочники/assets/kanji-stroke-order/079c1.svg'
    '20 Справочники/assets/kanji-stroke-order/07c73.svg'
    '20 Справочники/assets/kanji-stroke-order/0884c.svg'
    '20 Справочники/assets/kanji-stroke-order/08eca.svg'
    '20 Справочники/assets/kanji-stroke-order/09031.svg'
    '20 Справочники/assets/kanji-stroke-order/091d1.svg'
    '20 Справочники/assets/kanji-stroke-order/096e8.svg'
    '20 Справочники/Вопросительные слова.md'
    '20 Справочники/Календарь и даты.md'
    '20 Справочники/Кана и катакана.md'
    '20 Справочники/Катакана — словарь.md'
    '20 Справочники/Люди и отношения.md'
    '20 Справочники/Минуты — чтение ふん и ぷん.md'
    '20 Справочники/Транспорт и движение.md'
    '20 Справочники/Фразы общения.md'
    '20 Справочники/Числа и деньги.md'
    'AGENTS.md'
    'LICENSE'
    'LLM — инструкция по работе с хранилищем.md'
    'README.md'
    'katakana-useful-words.md'
    'templates/00 Главная.md.template'
    'templates/01 Прогресс и следующий шаг.md.template'
    'templates/10 Уроки/Урок 01 — Знакомство.md.template'
    'templates/20 Личные справочники/Кандзи — изученные.md.template'
    'templates/30 Практика/Грамматика — карта освоения.md.template'
    'templates/30 Практика/Журнал ошибок.md.template'
    'templates/30 Практика/Кандзи — лог упражнений.md.template'
    'templates/30 Практика/Отдельные занятия и отложенные задания.md.template'
    'tools/release.ps1'
    'tools/study-check.ps1'
    'tools/study-init.ps1'
    'tools/study-start.ps1'
    'tools/study-words.ps1'
    'tools/tests/behaviour.md'
    'tools/tests/privacy.tests.ps1'
    'tools/tests/study-check.tests.ps1'
    'tools/tests/study-words.tests.ps1'
)

function Read-ReleaseBytes([string]$Name) {
    $path = $root
    foreach ($component in $Name.Split('/')) {
        $path = Join-Path $path $component
        if ([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint) {
            throw "В комплекте недопустима ссылка или точка соединения — $Name"
        }
    }
    return ,([IO.File]::ReadAllBytes($path))
}

# Загружаем ровно проверенные файлы и именно эти байты передаём в ZIP.
$files = [ordered]@{}
$files[$manifest] = Read-ReleaseBytes $manifest
$lines = [Text.Encoding]::UTF8.GetString($files[$manifest]) -split '\r?\n'
$expected = @{}
foreach ($line in $lines) {
    if (!$line) { continue }
    if ($line -cnotmatch '^([a-f0-9]{64})  (.+)$' -or
        $Matches[2] -cnotin $approved -or $expected.ContainsKey($Matches[2])) {
        throw 'В PUBLIC.sha256 есть лишняя, повторная или повреждённая строка.'
    }
    $expected[$Matches[2]] = $Matches[1]
}
$sha = [Security.Cryptography.SHA256]::Create()
try {
    foreach ($name in $approved) {
        $bytes = Read-ReleaseBytes $name
        $digest = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant()
        if ($expected[$name] -cne $digest) {
            throw "Изменён файл «$name» или отсутствует его контрольная сумма. Просмотрите изменения перед выпуском."
        }
        $files[$name] = $bytes
    }
} finally { $sha.Dispose() }

if ($CheckIndex) {
    # Не подниматься в родительский Git, даже если копия лежит внутри хранилища.
    if (!(Test-Path -LiteralPath (Join-Path $root '.git') -PathType Container)) {
        throw 'Нужен собственный репозиторий Git в корне публичной копии.'
    }
    if ($env:GIT_DIR -or $env:GIT_WORK_TREE -or $env:GIT_INDEX_FILE) {
        throw 'Проверяйте собственный индекс копии без переопределений путей Git.'
    }
    $entries = @(& git -C $root ls-files --stage)
    if ($LASTEXITCODE -ne 0 -or $entries.Count -ne $files.Count) {
        throw 'В индексе Git лишние или пропущенные файлы. Сверьте git status.'
    }
    foreach ($name in $files.Keys) {
        $entry = @(& git -C $root --literal-pathspecs ls-files --stage -- $name)
        if ($LASTEXITCODE -ne 0 -or $entry.Count -ne 1 -or $entry[0] -notmatch '^100644 ([0-9a-f]+) 0\t') {
            throw "В индексе нет обычного файла «$name»."
        }
        $oid = $Matches[1]
        $actual = & git -C $root hash-object --no-filters -- $name
        if ($LASTEXITCODE -ne 0 -or $actual -cne $oid) {
            throw "Содержимое «$name» в индексе отличается от проверенного файла."
        }
    }
    'В индексе Git только файлы публичной копии.'
}
"Проверено файлов — $($files.Count)."
if (!$Zip) { return }
if ([IO.Path]::GetExtension($Zip) -ne '.zip') { throw 'Укажите новое имя файла с расширением .zip.' }
Add-Type -AssemblyName System.IO.Compression
$outPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Zip)
$stream = [IO.File]::Open($outPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
try {
    $archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true, [Text.Encoding]::UTF8)
    try {
        foreach ($name in $files.Keys) {
            $entry = $archive.CreateEntry("japanese-learning-harness/$name")
            $entry.LastWriteTime = [DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
            $dest = $entry.Open()
            try { $dest.Write($files[$name],0,$files[$name].Length) }
            finally { $dest.Dispose() }
        }
    } finally { $archive.Dispose() }
} finally { $stream.Dispose() }
"Создан архив $outPath"
