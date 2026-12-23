# RakugakiMap iOS

写真・ラクガキ・現地ARをiPhoneで楽しむネイティブ版です。現在は基盤とAR試作を実装中で、完成アプリではありません。

初回の実機用IPAを生成済みです。[検証成功run](https://github.com/yurashu2-droid/RakugakiMap_iOS/actions/runs/51445134583)の`RakugakiMap-unsigned-ipa`から取得し、iLoaderで署名・導入できます。Core 55件・単体172件・UI 32件のテスト成功。この版のiPhoneでの確認と、ARの実機確認は未実施です。

- iOS 17以上 / Swift 6 / SwiftUI
- ARKit + RealityKit（ARは初回版から必須、LiDARは必須にしない）
- 既存Supabaseの契約を利用予定。現時点で本番への接続はありません。

## 設計

- [設計仕様](docs/IOS_PORT_DESIGN.md)
- [Sol high / Luna max実装計画](docs/IOS_PORT_IMPLEMENTATION_PLAN.md)
- [検証・引き継ぎ](docs/IOS_PORT_VALIDATION_HANDOFF.md)
- [実施記録](docs/verification.md)

このリポジトリルートは、設計書の `MapGrapherClient/MapGrapherIOS` に相当します。Androidリポジトリは変更しません。

## 検証

GitHub ActionsのmacOSランナーでCore・署名なしiOSビルド・Simulatorのunit/UIテストを検証します。ARの平面検出・追跡はiPhone実機で別途確認します。CIは署名鍵やSupabaseの秘密情報を使いません。

```bash
swift test --package-path Packages/MapGrapherCore
```

Macでの生成・実行手順は[開発環境](docs/ENVIRONMENT.md)を参照してください。
Macを持たない場合の実機検証は[WindowsからiPhoneへ](docs/IPHONE_FROM_WINDOWS.md)を参照してください。
