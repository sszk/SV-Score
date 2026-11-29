# SV Score

SVリーグの選択した1試合をMacのウィンドウとメニューバーに表示する、非公式の個人用アプリです。macOS 14以降のApple Silicon・Intel Macに対応します。

## ビルドと起動

Xcode 16以降で `SVScore.xcodeproj` を開き、スキーム `SVScore` と実行先 `My Mac` を選んで Run します。初回はSwift Package ManagerがSwiftSoupを取得します。コマンドラインからもビルドできます。

```sh
xcodebuild -project SVScore.xcodeproj -scheme SVScore -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath DerivedData build
open "DerivedData/Build/Products/Release/SV Score.app"
```

コアの単体テストはリポジトリ直下で `swift test` を実行します。依存関係の解決後は公式サイトへの接続は不要です。

## 使い方

- 起動時は日本時間の当日の日程から試合を選びます。初期のお気に入りはヴィクトリーナ姫路です。Settings の Favorite Teams で男女のチームを追加し、矢印で優先順位を変更できます。
- カレンダーボタンで日付と試合を選びます。試合IDまたは公式試合URLを入力して Open することもできます。前回の試合は当日の同順位候補から優先します。
- 大きな数字は最新セットの得点、中央の小さな数字は獲得セット数です。表では進行中のセットを強調します。Play History を展開するとセット別の経過を新しい順に確認できます。
- ツールバーでコンパクト表示と最前面表示を切り替えます。メニューバーを有効にすると、ウィンドウを閉じても更新が続きます。Open Scoreboard で再表示できます。
- Settings で取得間隔、ロゴ、直近プレー、通知を設定できます。通知にはmacOSの許可が必要です。通知対象は選択中のお気に入り試合です。
- 通信失敗時には直前の得点とエラーを表示します。403・429の後は自動取得を停止します。手動の Refresh で再開でき、Retry-After の期間中は待機します。

## データ取得と制限

日程と試合詳細の公開HTMLをMacから直接取得します。選択中の試合だけを状態に応じて取得し、進行中は標準30秒間隔です。キャッシュ有効期間、設定した最低間隔、通信エラーの待機時間により実際の通信間隔は長くなります。アプリにチームロゴや公式のプレー本文を同梱していません。[データソース調査](docs/data-source.md)

公式HTMLの変更で取得できなくなる場合があります。速報と公式記録には差が生じることがあります。サーブ権は未取得です。日程ページに開始時刻がない試合は一覧で時刻を省略します。当日に試合がない場合の次回候補は、公式トップに掲載された日程の範囲です。スリープや試合切替で見逃した過去のプレーを通知として再送する機能はありません。[SV.LEAGUE公式サイト](https://www.svleague.jp/)

## リビジョン

変更単位で `REVISION` とアプリのビルド番号を進め、[ChangeLog.md](ChangeLog.md) に記録してコミットします。
