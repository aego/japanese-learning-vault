# Локальные тесты на временном хранилище. Реальные заметки не используются.
$ErrorActionPreference = 'Stop'
$start = Join-Path (Split-Path -Parent $PSScriptRoot) 'study-start.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('study-check-' + [guid]::NewGuid().ToString('N'))
$lessons = Join-Path $tmp '10 Уроки'
$practice = Join-Path $tmp '30 Практика'
$mapPath = Join-Path $practice 'Грамматика — карта освоения.md'
$homePath = Join-Path $tmp '00 Главная.md'
$progressPath = Join-Path $tmp '01 Прогресс и следующий шаг.md'
$oldPath = Join-Path $lessons 'Урок 01.md'
$newPath = Join-Path $lessons 'Урок 02.md'

$homeContents = @'
---
current_lesson: 2
---
[[10 Уроки/Урок 02#Слова|Материал]]
[[90 Архив/Нет#Главное]]
`[[Пример]]`
[[{{шаблон}}]]
```md
[[Нет#Фрагмент]]
```
'@
$state = '<!-- attempt: L2-V2-A1; status: waiting; items: 1,2; answered: -; helped: - -->'
$questions = "1. Один`n2. Два"
$result = '- <!-- result: L2-V1-A1 --> 2000-01-01 Проверено.'
$base = @"
---
current_lesson: 2
lesson_log_pending_blocks: 1
---
## Продолжить отсюда
$state
$questions
## Формат ответов ученика
Кана.
## Результаты до сводки
$result
## Очередь повторений
## Другое занятие
[[#Продолжить отсюда]]
3. Три
"@
$script:passed = 0

function Assert-StudyCheck([string]$Note, [string]$ExpectedError = '') {
    [IO.File]::WriteAllText($progressPath, $Note)
    try { $output = & $start -Vault $tmp -Check }
    catch {
        if (!$ExpectedError -or !$_.Exception.Message.Contains($ExpectedError)) { throw }
        $script:passed++
        return
    }
    if ($ExpectedError) { throw "Пропущена ошибка «$ExpectedError»." }
    if ($output -notmatch '^Проверка пройдена\.') { throw 'Нет подтверждения проверки.' }
    $script:passed++
}

$null = New-Item -ItemType Directory -Path $tmp
try {
    $null = New-Item -ItemType Directory -Path $lessons
    [IO.File]::WriteAllText($homePath, $homeContents)
    $old = "---`nlesson: 1`nstatus: review`n---"
    $new = "---`nlesson: 2`nstatus: in-progress`n---`n## Слова"
    [IO.File]::WriteAllText($oldPath, $old)
    [IO.File]::WriteAllText($newPath, $new)
    Assert-StudyCheck $base
    $null = New-Item -ItemType Directory -Path $practice
    $table = '| [[10 Уроки/Урок 02#Слова\|Тема]] | [[Нет#Главное\|Архив]] | [[История прогресса#Старый раздел]] |'
    [IO.File]::WriteAllText($mapPath, $table)
    Assert-StudyCheck $base
    [IO.File]::WriteAllText($mapPath, $table.Replace('Слова','Заменено'))
    Assert-StudyCheck $base 'нет раздела'
    [IO.File]::WriteAllText($mapPath, $table)
    $before = [IO.File]::ReadAllText($progressPath)
    $display = & $start -Vault $tmp
    if ('1. Один' -notin $display -or 'Кана.' -notin $display -or $result -in $display) { throw 'Нарушен режим показа.' }
    if ($before -cne [IO.File]::ReadAllText($progressPath)) { throw 'Показ изменил запись.' }
    $script:passed++
    $partial = $base.Replace('waiting','partial').Replace('answered: -','answered: 2')
    Assert-StudyCheck ($partial.Replace('helped: -','helped: 1,2'))
    Assert-StudyCheck ($base.Replace('items: 1,2','items: 1').Replace($questions,'1. Один'))
    $heading = '## Очередь повторений'
    $pinned = $heading + [Environment]::NewLine + '| 2 | Форма | Ошибка | Уже в L2-V2-A1 №1 |'
    Assert-StudyCheck ($partial.Replace($heading,$pinned))
    Assert-StudyCheck ($partial.Replace($heading,$pinned.Replace('№1','№2'))) 'уже проверен'
    Assert-StudyCheck ($partial.Replace($heading,$pinned.Replace('№1','№3'))) 'из очереди'
    Assert-StudyCheck ($partial.Replace($heading,$pinned.Replace('V2','V8'))) 'устаревшая попытка'
    Assert-StudyCheck ($partial.Replace($heading,$pinned.Replace(' №1',''))) 'номер пункта'
    Assert-StudyCheck ($base.Replace('L2-V2','L1-V2')) 'другому уроку'
    Assert-StudyCheck ($base.Replace($heading,'')) 'обязательный раздел'
    $idle = $base.Replace($state,'<!-- status: idle -->').Replace($questions,'').Replace('blocks: 1','blocks: 0')
    Assert-StudyCheck ($idle.Replace($result,''))
    Assert-StudyCheck ($idle.Replace($result,'Нет.'))
    Assert-StudyCheck ($base.Replace('current_lesson: 2','current_lesson: 1')) 'Номера урока'
    Assert-StudyCheck ($base.Replace('current_lesson: 2','current_lesson: lesson: 2')) 'неверное поле'
    Assert-StudyCheck ($base.Replace('Кана.','')) 'пуст'
    Assert-StudyCheck ($base.Replace('## Формат ответов ученика','## Нет')) 'обязательный раздел'
    Assert-StudyCheck ($base.Replace('## Другое занятие','## Продолжить отсюда')) 'Повторяется раздел'
    Assert-StudyCheck ($base.Replace($state,'')) 'строка состояния'
    Assert-StudyCheck ($base.Replace($state,'<!-- status: idle -->')) 'idle'
    Assert-StudyCheck ($base.Replace('1,2','1,1')) 'Повтор номера'
    Assert-StudyCheck ($base.Replace('1,2','1,3')) 'номера подряд'
    Assert-StudyCheck ($base.Replace('2. Два','')) 'не совпадают'
    Assert-StudyCheck ($base.Replace('2. Два','1. Два')) 'не совпадают'
    Assert-StudyCheck ($base.Replace('2. Два','2. ')) 'непустой пункт'
    Assert-StudyCheck ($base.Replace('answered: -','answered: 1')) 'waiting'
    Assert-StudyCheck ($base.Replace('waiting','partial')) 'partial'
    Assert-StudyCheck ($partial.Replace('answered: 2','answered: 1,2')) 'partial'
    Assert-StudyCheck ($partial.Replace('helped: -','helped: 3')) 'отсутствует в items'
    Assert-StudyCheck ($partial.Replace('answered: 2','answered: 2,2')) 'Повтор номера'
    Assert-StudyCheck ($base.Replace('blocks: 1','blocks: 0')) 'Счётчик'
    Assert-StudyCheck ($base.Replace('blocks: 1','blocks: 5')) 'пятого блока'
    Assert-StudyCheck ($base.Replace('blocks: 1',"blocks: 1`nlesson_log_pending_blocks: 1")) 'одно поле'
    Assert-StudyCheck ($base.Replace($result,"$result`n$result")) 'Повтор результата'
    Assert-StudyCheck ($base.Replace('V1-A1','V2-A1')) 'уже есть'
    Assert-StudyCheck ($base.Replace($result,'- Проверено.')) 'одна строка'
    Assert-StudyCheck ($base.Replace($result,"$result $result")) 'одна строка'
    Assert-StudyCheck ($base.Replace('#Продолжить','#Забыли')) 'нет раздела'
    Assert-StudyCheck ($base.Replace('[[#','[[Пропуск#')) 'нет заметки'
    [IO.File]::WriteAllText($oldPath, $old.Replace('review','in-progress'))
    Assert-StudyCheck $base 'допустимый status'
    [IO.File]::WriteAllText($oldPath, $old)
    [IO.File]::WriteAllText($newPath, $new.Replace('in-progress','studied'))
    Assert-StudyCheck $base 'допустимый status'
    [IO.File]::WriteAllText($newPath, $new.Replace('## Слова','## Другое'))
    Assert-StudyCheck $base 'нет раздела'
    "Пройдено тестов — $script:passed."
} finally {
    # Только известные файлы в созданной тестом папке. Каталоги удаляются пустыми.
    foreach ($path in $homePath, $progressPath, $oldPath, $newPath, $mapPath) { [IO.File]::Delete($path) }
    if ([IO.Directory]::Exists($practice)) { [IO.Directory]::Delete($practice) }
    if ([IO.Directory]::Exists($lessons)) { [IO.Directory]::Delete($lessons) }
    [IO.Directory]::Delete($tmp)
}
