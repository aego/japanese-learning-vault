$ErrorActionPreference = 'Stop'
$checker = Join-Path (Split-Path -Parent $PSScriptRoot) 'study-words.ps1'
$profileFile = [IO.Path]::GetTempFileName()
$profileLines = @(
    '## Формат ответов ученика',
    '- **Исключены из повторений** — ねこ, カメ. Пояснение.',
    '- **Исключены из повторений** — うさぎ.',
    '- **Исключены только из словарных опросов** — みます, ABC, エービーシー.'
)

function Test-StudyWordResult([string]$Mode, [string[]]$Items, [string]$ExpectedError) {
    try {
        $null = & $checker -Mode $Mode -Words $Items -ProgressPath $profileFile
    } catch {
        if ($ExpectedError -and $_.Exception.Message.Contains($ExpectedError)) { return }
        throw
    }
    if ($ExpectedError) { throw "Пропущена ошибка «$ExpectedError» для $Mode ($Items)." }
}

try {
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value ($profileLines + @(
        '## Другой раздел', '- **Исключены из повторений** — とり.'
    ))
    Test-StudyWordResult Vocabulary @('やすみます','とり')
    Test-StudyWordResult Context @('みます','ABC','えーびーしー')
    Test-StudyWordResult Vocabulary @('とり','ネコ','かめ','ｳｻｷﾞ') 'ネコ, かめ, ｳｻｷﾞ'
    Test-StudyWordResult Context 'ウサギ' 'исключены'
    Test-StudyWordResult Vocabulary @('ミマス','ａｂｃ','えーびーしー') 'ミマス, ａｂｃ, えーびーしー'
    Test-StudyWordResult Context '鳥' 'словарная форма'
    Test-StudyWordResult Context 'ねこ です' 'словарная форма'

    foreach ($badLine in @('- **Исключены из повторений** — いぬ', '- **Исключены из повторений** — .')) {
        Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value ($profileLines + $badLine)
        Test-StudyWordResult Context 'とり' 'формат строки'
    }
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value ($profileLines + '- **Исключены из повторений** — いぬ,,とり.')
    Test-StudyWordResult Vocabulary 'いぬ' 'словарная форма'
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value ($profileLines + $profileLines)
    Test-StudyWordResult Context 'とり' 'Повторяется раздел'
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value $profileLines[0..2]
    Test-StudyWordResult Context 'とり' 'отсутствует список'
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value $profileLines[1..3]
    Test-StudyWordResult Vocabulary 'とり' 'отсутствует список'
    $emptyProfile = @(
        '## Формат ответов ученика',
        '- **Исключены из повторений** — нет.',
        '- **Исключены только из словарных опросов** — нет.'
    )
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value $emptyProfile
    Test-StudyWordResult Vocabulary 'ねこ'
    Test-StudyWordResult Context 'みます'
    Set-Content -LiteralPath $profileFile -Encoding UTF8 -Value ($emptyProfile + '- **Исключены из повторений** — さかな.')
    Test-StudyWordResult Vocabulary 'さかな' 'исключены'
    'Проверки study-words пройдены.'
} finally {
    Remove-Item -LiteralPath $profileFile
}
