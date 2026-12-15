# Внутренние проверки study-start.ps1 -Check. Не загружают архив и не изменяют заметки.
param(
    [Parameter(Mandatory)] [string]$Vault,
    [Parameter(Mandatory)] $Header,
    [Parameter(Mandatory)] [hashtable]$Sections
)
$ErrorActionPreference = 'Stop'

function Read-StudyNumbers([string]$Csv, [string]$Field) {
    if ($Csv -eq '-') { return }
    if ($Csv -notmatch '^[1-9][0-9]*(?:,\s*[1-9][0-9]*)*$') { throw "Неверные номера в $Field." }
    $numbers = $Csv -split ',\s*'
    if (@($numbers | Select-Object -Unique).Count -ne $numbers.Count) { throw "Повтор номера в $Field." }
    $numbers
}

function Get-StudyAttempt([string[]]$Lines) {
    $markers = @($Lines -match '^\s*<!--\s*(attempt|status)\b')
    if ($markers.Count -ne 1) { throw 'В «Продолжить отсюда» нужна одна строка состояния.' }
    $questions = @($Lines -match '^\s*\d+[.)]')
    if ($markers[0] -cmatch '^\s*<!--\s*status:\s*idle\s*-->\s*$') {
        if ($questions.Count) { throw 'В состоянии idle остались пункты задания.' }
        return
    }
    $pattern = '^\s*<!--\s*attempt:\s*([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*);\s*status:\s*(waiting|partial);' +
               '\s*items:\s*([^;]+?);\s*answered:\s*([^;]+?);\s*helped:\s*([^;]+?)\s*-->\s*$'
    if ($markers[0] -cnotmatch $pattern) { throw 'Неверный формат строки attempt.' }
    $id, $status, $itemCsv, $answerCsv, $helpCsv = $Matches[1,2,3,4,5]
    $items = @(Read-StudyNumbers $itemCsv 'items')
    $answered = @(Read-StudyNumbers $answerCsv 'answered')
    $helped = @(Read-StudyNumbers $helpCsv 'helped')
    if (!$items.Count -or ($items -join ',') -ne (1..$items.Count -join ',')) {
        throw 'В items нужны все номера подряд с 1.'
    }
    $actual = foreach ($line in $questions) {
        if ($line -notmatch '^([1-9][0-9]*)\.\s+\S') { throw 'Ожидается непустой пункт вида «1. Текст».' }
        $Matches[1]
    }
    if (($items -join ',') -ne ($actual -join ',')) { throw 'Пункты задания не совпадают с items.' }
    foreach ($number in ($answered + $helped)) {
        if ($number -notin $items) { throw "Номер $number в answered или helped отсутствует в items." }
    }
    # Подсказка могла раскрыть ещё не отвеченный пункт.
    if ($status -eq 'waiting' -and $answered.Count) { throw 'У waiting не должно быть ответов.' }
    if ($status -eq 'partial' -and (!$answered.Count -or $answered.Count -eq $items.Count)) {
        throw 'Для partial нужны и отвеченные, и ожидающие пункты.'
    }
    if ($id -match '^L([0-9]+)-' -and $Matches[1] -ne $Header.Lesson) {
        throw 'Код попытки относится к другому уроку.'
    }
    [pscustomobject]@{ Id = $id; Items = $items; Answered = $answered }
}

function Test-StudyQueue([string[]]$Lines, $Attempt) {
    # Привязка основного урока имеет вид «Уже в L4-V07-A1 №3».
    # У отдельных серий своя нумерация, включая старые записи на кириллице.
    foreach ($row in $Lines) {
        if ($row -notmatch '^\|\s*([0-9]+)\s*\|' -or $Matches[1] -ne $Header.Lesson) { continue }
        if ($row -notmatch '\|\s*Уже в\s+L[0-9]+-') { continue }
        if ($row -notmatch '\|\s*Уже в\s+(L[0-9]+-[A-Za-z0-9-]+)\s+№\s*([1-9][0-9]*)(?=\s|\||$)') {
            throw 'В очереди нужны код попытки и номер пункта основного урока.'
        }
        $code, $item = $Matches[1,2]
        if (!$Attempt -or $code -cne $Attempt.Id) { throw "В очереди устаревшая попытка $code." }
        if ($item -notin $Attempt.Items) { throw "Нет пункта №$item из очереди." }
        if ($item -in $Attempt.Answered) { throw "Пункт №$item в очереди уже проверен." }
    }
}

function Get-StudyResults([string[]]$Lines, [string]$Attempt) {
    $counter = @($Header.Lines -match '^lesson_log_pending_blocks:')
    if ($counter.Count -ne 1 -or $counter[0] -notmatch '^lesson_log_pending_blocks:\s*([0-4])\s*$') {
        throw 'Нужно одно поле lesson_log_pending_blocks со значением 0–4. После пятого блока нужна сводка.'
    }
    $count = [int]$Matches[1]
    $ids = @{}
    $entries = @($Lines | Select-Object -Skip 1 | Where-Object { $_.Trim() })
    if ($entries.Count -eq 1 -and $entries[0] -match '^Нет( несведённых блоков)?\.?\s*$') { $entries = @() }
    foreach ($entry in $entries) {
        if ([regex]::Matches($entry, '<!--\s*result:').Count -ne 1 -or
            $entry -cnotmatch '^-\s+<!--\s*result:\s*([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)\s*-->\s+\S') {
            throw 'В «Результаты до сводки» нужна одна строка с result и итогом на каждую попытку.'
        }
        $id = $Matches[1]
        if ($ids.ContainsKey($id)) { throw "Повтор результата $id." }
        if ($id -eq $Attempt) { throw "Текущая попытка $id уже есть в результатах." }
        $ids[$id] = $true
    }
    if ($count -ne $ids.Count) { throw "Счётчик равен $count, несведённых результатов — $($ids.Count)." }
    $count
}

function Test-StudyLessons {
    $seen = @{}
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Vault '10 Уроки') -Filter 'Урок *.md' -File) {
        $reader = [IO.File]::OpenText($file.FullName)
        try { $note = Read-StudyHeader $reader $file.Name 'lesson' } finally { $reader.Dispose() }
        $num = $note.Lesson
        if ($seen.ContainsKey($num)) { throw "Повторяется урок $num." }
        $seen[$num] = $true
        $allowed = if ($num -eq $Header.Lesson) { 'in-progress' } else { 'review', 'studied', 'completed' }
        $status = @($note.Lines -match '^status:')
        if ($status.Count -ne 1 -or $status[0] -notmatch '^status:\s*(\S+)\s*$' -or $Matches[1] -cnotin $allowed) {
            throw "В «$($file.Name)» допустимый status — $($allowed -join ', ')."
        }
    }
    if (!$seen.ContainsKey($Header.Lesson)) { throw 'Для текущего урока нет заметки в «10 Уроки».' }
}

function Test-StudyLinks {
    $headings = @{}
    $sources = @(
        '00 Главная.md', '01 Прогресс и следующий шаг.md', 'AGENTS.md', 'LLM — инструкция по работе с хранилищем.md'
        '30 Практика/Грамматика — карта освоения.md', '30 Практика/Отдельные занятия и отложенные задания.md'
        '30 Практика/Кандзи — лог упражнений.md'
        '20 Справочники/Вопросительные слова.md'
        '20 Справочники/Календарь и даты.md'
        '20 Справочники/Кана и катакана.md'
        '20 Справочники/Катакана — словарь.md'
        '20 Справочники/Люди и отношения.md'
        '20 Справочники/Минуты — чтение ふん и ぷん.md'
        '20 Справочники/Транспорт и движение.md'
        '20 Справочники/Фразы общения.md'
        '20 Справочники/Числа и деньги.md'
    )
    # Узнаём короткие имена из полных ссылок. Содержимое и каталог архива не читаем.
    $archiveNames = @{}
    $documents = @{}
    foreach ($source in $sources) {
        $path = Join-Path $Vault $source
        if (![IO.File]::Exists($path)) { continue }
        $documents[$source] = [IO.File]::ReadAllLines($path)
        foreach ($link in [regex]::Matches(($documents[$source] -join [Environment]::NewLine), '\[\[90 Архив/([^#\]|\\]+)')) {
            $archiveNames[($link.Groups[1].Value -replace '\.md$','')] = $true
        }
    }
    foreach ($source in $sources) {
        $fence = $null
        $n = 0
        foreach ($line in $documents[$source]) {
            $n++
            if ($fence) {
                if ($line -match ('^\s*' + $fence + '\s*$')) { $fence = $null }
                continue
            }
            if ($line -match '^\s*(\x60{3,}|~{3,})') { $fence = $Matches[1]; continue }
            $plain = $line.Replace('\|','|') -replace '\x60[^\x60]*\x60',''
            foreach ($link in [regex]::Matches($plain, '\[\[([^\]|#]*)(?:#([^\]|]+))?(?:\|[^\]]+)?\]\]')) {
                $name = $link.Groups[1].Value.Trim()
                $anchor = $link.Groups[2].Value.Trim()
                if ($name -match '^(?:90 Архив[\\/]|[.\\/])|[<>:{}…]|[\\/]\.' -or $anchor -match '^\^|[<>{}…]') { continue }
                if (!$name) { $name = $source }
                if (!$name.EndsWith('.md')) { $name += '.md' }
                $target = Join-Path $Vault $name
                if ($name -notmatch '[\\/]' -and ![IO.File]::Exists($target)) {
                    $short = [IO.Path]::GetFileNameWithoutExtension($name)
                    if ($archiveNames.ContainsKey($short) -or $short -match '^(Архив|История|Индекс истории|Полная история)\b') { continue }
                }
                if (![IO.File]::Exists($target)) { throw "$($source):$n — нет заметки «$name»." }
                if (!$anchor) { continue }
                if (!$headings.ContainsKey($name)) {
                    $headings[$name] = ([IO.File]::ReadAllLines($target) -match '^#{1,6}\s+') -replace '^#{1,6}\s+|\s+$',''
                }
                if ($anchor -notin $headings[$name]) { throw "$($source):$n — нет раздела «$anchor» в «$name»." }
            }
        }
    }
}

if (!($Sections['Формат ответов ученика'] | Select-Object -Skip 1 | Where-Object { $_.Trim() })) {
    throw 'Раздел «Формат ответов ученика» пуст.'
}
$attempt = Get-StudyAttempt $Sections['Продолжить отсюда']
$pending = Get-StudyResults $Sections['Результаты до сводки'] $attempt.Id
Test-StudyQueue $Sections['Очередь повторений'] $attempt
Test-StudyLessons
Test-StudyLinks
"Проверка пройдена. Текущий урок $($Header.Lesson), несведённых блоков $pending."
