# XS Companion かんたん更新スクリプト
#
# 使い方:
#   update-extension.bat をダブルクリックする（このファイルと
#   同じ場所に置くこと）。スクリプトを置いたフォルダの中に
#   xs-companion フォルダが作られ、常に最新版に入れ替わる。
#   初回だけ、Chrome の拡張機能画面で xs-companion フォルダを
#   「パッケージ化されていない拡張機能を読み込む」で指定する。
#   2回目以降は、このスクリプトを実行してから拡張機能画面で
#   再読み込みを押す（または Chrome を再起動する）だけ。
#
# 動作:
#   公開先の latest.json を見て最新版の zip を取り、ダウンロードと
#   展開が成功した時だけ xs-companion の中身を丸ごと入れ替える。
#   失敗した場合は今のフォルダには触らない。

$ErrorActionPreference = 'Stop'
$base = 'https://4423ai.github.io/xs-web/extension/'
$target = Join-Path $PSScriptRoot 'xs-companion'

try {
    $latest = Invoke-RestMethod ($base + 'latest.json')
    Write-Host "最新版: $($latest.version)"

    $tmp = Join-Path $env:TEMP ('xs-ext-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zipPath = Join-Path $tmp 'ext.zip'
        Invoke-WebRequest ($base + $latest.zip) -OutFile $zipPath
        Expand-Archive $zipPath (Join-Path $tmp 'out')
        $src = Join-Path $tmp 'out\extension'
        if (-not (Test-Path (Join-Path $src 'manifest.json'))) {
            throw 'ダウンロードしたファイルの内容が正しくありませんでした。'
        }
        if (Test-Path $target) {
            Remove-Item $target -Recurse -Force
        }
        Move-Item $src $target
    }
    finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }

    Write-Host "XS Companion を $($latest.version) に更新しました: $target"
    Write-Host 'Chrome の拡張機能画面で再読み込みを押すか、Chrome を再起動してください。'
}
catch {
    Write-Host "更新できませんでした: $($_.Exception.Message)"
}
