# 毎朝の更新スクリプト（デスクトップのショートカット「サンリーHP空室更新」から手動で実行）
#   powershell -ExecutionPolicy Bypass -File update.ps1
# 手順: GitHub から最新を取得 → CSV置き場から取り込み → vacancy.json 生成 → GitHub Pages へ push
# 新PC・旧PCの両方で使う（PCごとに C:\dev\sunly-vacancy へ clone。GitHub が正）
$ErrorActionPreference = 'Stop'
$Repo   = Split-Path -Parent $MyInvocation.MyCommand.Path
$CsvDir = 'G:\共有ドライブ\VAIO\Claude Code\projects\サンリー\input\faboc'   # ファボックCSVの置き場（手動ダウンロード先）
$InDir  = Join-Path $Repo 'input'

New-Item -ItemType Directory -Force $InDir | Out-Null
foreach ($f in 'trunkroom.csv', 'operatingstatus.csv') {
    $src = Join-Path $CsvDir $f
    if (-not (Test-Path $src)) { throw "CSVがありません: $src" }
    Copy-Item $src (Join-Path $InDir $f) -Force
}

Set-Location $Repo

# git の英語の出力は画面に出さず、失敗したときだけ出す（2026-12-24）
#   git は進み具合を標準エラーに出すので、この中だけ Continue にする（Stop のままだとそこで止まる）
function Invoke-Git([string[]]$GitArgs) {
    $ErrorActionPreference = 'Continue'
    $out = & git @GitArgs 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    return @{ Code = $code; Out = $out }
}

$r = Invoke-Git @('pull', '--ff-only')
if ($r.Code -ne 0) { $r.Out | ForEach-Object { Write-Host "    $_" }; throw 'GitHub からの取得が失敗しました（もう一方のPCでの変更と衝突している可能性）' }
if ($r.Out -match 'Already up to date') { Write-Host 'GitHub から最新を取得：変更なし' }
else { Write-Host 'GitHub から最新を取得：もう一方の PC の変更を取り込みました' }

python build_vacancy.py --csv-dir $InDir --out docs
if ($LASTEXITCODE -ne 0) { throw 'build_vacancy.py が失敗しました' }

git add docs
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
    $n = @(git diff --cached --name-only).Count
    $r = Invoke-Git @('commit', '-m', ("空室状況更新 " + (Get-Date -Format 'yyyy-MM-dd HH:mm')))
    if ($r.Code -ne 0) { $r.Out | ForEach-Object { Write-Host "    $_" }; throw '変更の記録（git commit）が失敗しました（このPCの Git の名前・メール設定を確認）' }
    $r = Invoke-Git @('push')
    if ($r.Code -ne 0) { $r.Out | ForEach-Object { Write-Host "    $_" }; throw 'GitHub への送信（git push）が失敗しました（GitHub のログインを確認）' }
    Write-Host "公開しました（変更したファイル $n 個。HP に出るまで数分かかります）"
} else {
    Write-Host '空室の状況に変更がないので、公開はしませんでした'
}

# ポータルサイト（e-トランク・JAPANトランク・バイク庫・収納名人）の比べ直し（2026-12-16 追加）
#   同じファボックの CSV で、直す必要がある部屋の一覧（ポータル要修正一覧.xlsx）を作り直す。数分かかる
#   共有ドライブにスクリプトがあるときだけ動く。失敗しても HP の更新（上）には影響しない
$Compare = 'G:\共有ドライブ\VAIO\Claude Code\projects\サンリー\ポータルサイト更新\output\scripts\run_compare.ps1'
if (Test-Path $Compare) {
    try {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $Compare
        if ($LASTEXITCODE -ne 0) { Write-Host '比べ直しが失敗しました（HP の更新は済んでいます）' -ForegroundColor Yellow }
    } catch {
        Write-Host "比べ直しが失敗しました（HP の更新は済んでいます）：$_" -ForegroundColor Yellow
    }
}
