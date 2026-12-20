# SV Score

SVリーグの選択した1試合をiPhone、iPad、Macに表示する、非公式の個人用アプリです。iOS・iPadOS 17以降、およびmacOS 14以降のApple Silicon・Intel Macに対応します。

## ビルドと起動

Xcodeで `SVScore.xcodeproj` を開き、スキーム `SVScore` を選びます。実行先をiPhone、iPad、または `My Mac` にして Run します。iOSシミュレータでも起動できます。初回はSwift Package ManagerがSwiftSoupを取得します。コマンドラインからもビルドできます。

```sh
xcodebuild -project SVScore.xcodeproj -scheme SVScore -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath DerivedData build
open "DerivedData/Build/Products/Release/SV Score.app"
```

コアの単体テストはリポジトリ直下で `swift test` を実行します。依存関係の解決後は公式サイトへの接続は不要です。

## 使い方

- 起動時は日本時間の当日の日程から試合を選びます。初期のお気に入りはヴィクトリーナ姫路です。Settings の Favorite Teams で男女のチームを追加し、矢印で優先順位を変更できます。
- カレンダーボタンで日付と試合を選びます。iPhone・iPadではスコア・Scoring Order・Play Historyを含む試合画面全体を左右にスワイプして、同日の別試合に切り替えられます。試合IDまたは公式試合URLを入力して Open することもできます。前回の試合は当日の同順位候補から優先します。
- 大きな数字は最新セットの得点、中央の小さな数字は獲得セット数です。表では進行中のセットを強調します。Scoring Order の下に Play History を常時表示し、最新のプレーを先頭で強調します。両方の表示に各クラブの色を使います。iPhone・iPadではスコアとScoring Orderを固定し、Play Historyだけを縦スクロールできます。
- Macではツールバーでコンパクト表示と最前面表示を切り替えます。メニューバーを有効にすると、ウィンドウを閉じても更新が続きます。Open Scoreboard で再表示できます。
- Settings で取得間隔、ロゴ、通知を設定できます。iPhone・iPadでは右上の歯車から設定を開けます。通知には端末の許可が必要です。通知対象は選択中のお気に入り試合です。
- iPhone・iPadの自動更新と試合通知はアプリを開いている間に動作します。バックグラウンドに移ると取得を休止し、アプリに戻ると自動更新の設定に従って再開します。
- 通信失敗時には直前の得点とエラーを表示します。403・429の後は自動取得を停止します。手動の Refresh で再開でき、Retry-After の期間中は待機します。

## データ取得と制限

日程と試合詳細の公開HTMLを端末から直接取得します。選択中の試合だけを状態に応じて取得し、進行中は標準30秒間隔です。キャッシュ有効期間、設定した最低間隔、通信エラーの待機時間により実際の通信間隔は長くなります。アプリにチームロゴや公式のプレー本文を同梱していません。[データソース調査](docs/data-source.md)

公式HTMLの変更で取得できなくなる場合があります。速報と公式記録には差が生じることがあります。サーブ権は未取得です。日程ページに開始時刻がない試合は一覧で時刻を省略します。当日に試合がない場合の次回候補は、公式トップに掲載された日程の範囲です。スリープや試合切替で見逃した過去のプレーを通知として再送する機能はありません。[SV.LEAGUE公式サイト](https://www.svleague.jp/)

## Pebble

Pebble Time 2 と Pebble Round 2 向け watchapp は [Pebble/README.md](Pebble/README.md) を参照してください。

## リビジョン

変更単位で `REVISION` とアプリのビルド番号を進め、[ChangeLog.md](ChangeLog.md) に記録してコミットします。
