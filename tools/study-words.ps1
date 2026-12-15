# Пример в PowerShell: .\tools\study-words.ps1 -Mode Vocabulary -Words 'ねこ','たべます'
# Передавайте отдельные формы каной, глаголы на ます. Разбор предложений и спряжений не выполняется.
param(
    [Parameter(Mandatory)][ValidateSet('Vocabulary','Context')][string]$Mode,
    [Parameter(Mandatory)][string[]]$Words,
    [string]$ProgressPath = (Join-Path (Split-Path -Parent $PSScriptRoot) '01 Прогресс и следующий шаг.md')
)

$ErrorActionPreference = 'Stop'

function ConvertTo-StudyWordKey([string]$Word) {
    $key = $Word.Trim().Normalize([Text.NormalizationForm]::FormKC).ToUpperInvariant()
    if ($key -cnotmatch '\A(?:[ぁ-ゖァ-ヶー]+|[A-Z]+)\z') {
        throw "Нужна отдельная словарная форма каной или аббревиатура. Получено «$Word»."
    }
    # Парные символы катаканы и хираганы в Unicode разделяет 0x60.
    [regex]::Replace($key, '[ァ-ヶ]', { param($m) [char]([int][char]$m.Value - 0x60) })
}

$general = 'Исключены из повторений'
$onlyVocabulary = 'Исключены только из словарных опросов'
$seen = @{}
$excluded = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$inProfile = $false
$foundProfile = $false
foreach ($line in (Get-Content -LiteralPath $ProgressPath -Encoding UTF8)) {
    if ($line -match '^#{1,2}\s+') {
        $inProfile = $line -match '^##\s+Формат ответов ученика\s*$'
        if ($inProfile -and $foundProfile) { throw 'Повторяется раздел «Формат ответов ученика».' }
        if ($inProfile) { $foundProfile = $true }
        continue
    }
    if (!$inProfile -or $line -notmatch '^\s*[-+* ]*Исключены\b') { continue }
    if ($line -notmatch '^\s*-\s+\*\*([^*]+)\*\*\s+—\s+([^.]+)\.(?:\s+.*)?$' -or
        $Matches[1] -notin @($general,$onlyVocabulary)) {
        throw 'Неверный формат строки исключений в разделе «Формат ответов ученика».'
    }
    $scope = $Matches[1]
    $seen[$scope] = $true
    # Обе области есть даже в новой копии, до выбора первых исключений.
    if ($Matches[2].Trim() -eq 'нет') { continue }
    foreach ($entry in ($Matches[2] -split ',')) {
        $key = ConvertTo-StudyWordKey $entry
        if ($Mode -eq 'Vocabulary' -or $scope -eq $general) { [void]$excluded.Add($key) }
    }
}
foreach ($scope in @($general,$onlyVocabulary)) {
    if (!$seen[$scope]) { throw "В разделе «Формат ответов ученика» отсутствует список «$scope»." }
}

$blocked = foreach ($word in $Words) {
    if ($excluded.Contains((ConvertTo-StudyWordKey $word))) { $word }
}
if ($blocked) { throw "В режиме $Mode исключены $($blocked -join ', ')." }
"Постоянные исключения проверены ($Mode). Отдельно сверьте временные ограничения и условия выбранной серии."
