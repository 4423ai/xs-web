# ============================================================
# XS セルフホストランナー セットアップ (Windows)
#
# このスクリプトが行うこと:
#   1. 前提ツール (Git / jq / GitHub CLI) の確認と、
#      無ければ winget でのインストール
#   2. Git の設定 (改行コード変換オフ / 長いパス許可)
#   3. GitHub Actions ランナー (win-x64) のダウンロードと展開
#   4. プライベートリポジトリ 4423ai/xs へのランナー登録
#      (ラベル: xs-pc)
#
# Node.js / Java / Android SDK はワークフロー側が用意するので、
# このスクリプトでは入れません。
#
# 登録トークンは GitHub の 4423ai/xs > Settings > Actions >
# Runners > New self-hosted runner で発行される文字列です。
# 有効期限が約1時間しかないので、実行直前に発行してください。
# トークンはこのスクリプト内には保存されません。
# ============================================================

$ErrorActionPreference = 'Stop'

$RepoUrl    = 'https://github.com/4423ai/xs'
$RunnerDir  = 'C:\actions-runner'
$RunnerName = 'xs-pc'
$Label      = 'xs-pc'

function Test-Cmd($name) {
  return [bool](Get-Command $name -ErrorAction SilentlyContinue)
}

function Refresh-Path {
  $machine = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
  $user    = [System.Environment]::GetEnvironmentVariable('Path', 'User')
  $env:Path = "$machine;$user"
}

function Ensure-Tool($cmd, $wingetId, $label) {
  if (Test-Cmd $cmd) {
    Write-Host "[OK] $label はインストール済みです。"
    return
  }
  if (-not (Test-Cmd 'winget')) {
    Write-Host "[NG] $label が無く、winget も見つかりません。" -ForegroundColor Red
    Write-Host "     Microsoft Store で「アプリ インストーラー」を入れてから再実行するか、"
    Write-Host "     $label を手動でインストールしてから再実行してください。"
    throw "$label が不足しています"
  }
  Write-Host "$label が無いので winget でインストールします..."
  winget install --id $wingetId --exact --accept-source-agreements --accept-package-agreements
  Refresh-Path
  if (-not (Test-Cmd $cmd)) {
    Write-Host "[注意] インストール直後のため PATH に反映されていない可能性があります。" -ForegroundColor Yellow
    Write-Host "       PowerShell を開き直して、このスクリプトを再実行してください。"
    throw "$label のインストール後に再実行が必要です"
  }
  Write-Host "[OK] $label をインストールしました。"
}

Write-Host '=== XS セルフホストランナー セットアップ ==='
Write-Host ''

# --- 1. 前提ツール ---
# Git: ワークフローの bash 手順 (Git Bash) と checkout に必要
Ensure-Tool 'git' 'Git.Git' 'Git'
# jq: リリース素材の version.json 生成にワークフローが使う
Ensure-Tool 'jq' 'jqlang.jq' 'jq'
# GitHub CLI: インストーラのワークフローが最新リリースの取得に使う
Ensure-Tool 'gh' 'GitHub.cli' 'GitHub CLI'

# --- 2. Git の設定 ---
# 改行コードの自動変換が入ると、チェックアウトしたシェル
# スクリプト (gradlew 等) が Git Bash で動かなくなるため切る。
# 長いパスは Android ビルドでパス長制限に当たらないように許可。
git config --global core.autocrlf false
git config --global core.longpaths true
Write-Host '[OK] Git の設定を行いました (core.autocrlf=false / core.longpaths=true)'

# Windows 自体の長いパス許可 (要管理者権限。失敗しても続行する)
try {
  Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' `
    -Name 'LongPathsEnabled' -Value 1 -ErrorAction Stop
  Write-Host '[OK] Windows の長いパス許可を設定しました'
} catch {
  Write-Host '[注意] 長いパスの OS 設定は変更できませんでした (管理者権限が必要)。' -ForegroundColor Yellow
  Write-Host '       必須ではありませんが、ビルドでパス長のエラーが出たら'
  Write-Host '       PowerShell を管理者として開き直して再実行してください。'
}

# --- 3. ランナー本体のダウンロードと展開 ---
if (Test-Path (Join-Path $RunnerDir 'config.cmd')) {
  Write-Host "[OK] ランナーは既に $RunnerDir に展開済みです。ダウンロードを省略します。"
} else {
  Write-Host 'GitHub Actions ランナーの最新版を取得します...'
  $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/actions/runner/releases/latest'
  $version = $release.tag_name.TrimStart('v')
  $zipName = "actions-runner-win-x64-$version.zip"
  $zipUrl  = "https://github.com/actions/runner/releases/download/v$version/$zipName"
  $zipPath = Join-Path $env:TEMP $zipName
  Write-Host "ダウンロード: $zipUrl"
  Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath
  New-Item -ItemType Directory -Force $RunnerDir | Out-Null
  Expand-Archive -Path $zipPath -DestinationPath $RunnerDir -Force
  Write-Host "[OK] ランナー $version を $RunnerDir に展開しました"
}

# --- 4. ランナー登録 ---
if (Test-Path (Join-Path $RunnerDir '.runner')) {
  Write-Host '[OK] このランナーは登録済みです。登録手順を省略します。'
} else {
  Write-Host ''
  Write-Host 'GitHub で発行した登録トークンを貼り付けてください。'
  Write-Host '(4423ai/xs > Settings > Actions > Runners > New self-hosted runner'
  Write-Host ' で表示される --token の後ろの文字列。有効期限は約1時間です)'
  $token = Read-Host '登録トークン'
  if ([string]::IsNullOrWhiteSpace($token)) {
    throw 'トークンが入力されませんでした'
  }
  Push-Location $RunnerDir
  try {
    .\config.cmd --unattended --url $RepoUrl --token $token.Trim() `
      --name $RunnerName --labels $Label
  } finally {
    Pop-Location
  }
  Write-Host '[OK] ランナーを登録しました'
}

Write-Host ''
Write-Host '=== セットアップ完了 ==='
Write-Host 'ビルドしたいときは、次のフォルダで run.cmd を実行し、'
Write-Host '窓を開いたままにしてください (閉じるとランナーが止まります):'
Write-Host ''
Write-Host "  cd $RunnerDir"
Write-Host '  .\run.cmd'
Write-Host ''
Write-Host '"Listening for Jobs" と表示されれば待機中です。'
