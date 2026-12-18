# アーチェリーワールド（ロブロックス版）

仕様書: https://claude.ai/artifact/HfXteNvYMnmys1AkrebiDB

## 中身
- `src/shared` … ReplicatedStorage.Shared（Config＝調整用の数値、Ballistics＝矢の飛び方、Text＝英語・日本語の文字）
- `src/server` … ServerScriptService.Server（Main＝サーバー本体、Data＝保存、Map＝練習場を組み立てる）
- `src/client` … StarterPlayerScripts.Client（操作・カメラ・矢の見た目・画面）

## Studio で開く
- `ArcheryWorld.rbxlx` をダブルクリック、または Studio の「ファイル > 開く」。
- 保存を試すには、公開後に「ゲーム設定 > セキュリティ > API サービスへの Studio アクセスを有効化」をオン。

## 作り直し（開発者向け）
```
rojo build -o ArcheryWorld.rbxlx
```
