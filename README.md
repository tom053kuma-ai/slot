# 息抜きスロット

スマホ縦画面向けの自作パチスロ風スロット台です。Godot 4.5〜4.8（GDScript）で動作を確認しています。
画像や音の素材は使わず、図柄も効果音もコードで描画・合成しています。

## いま入っているもの

| 要素 | 中身 | ファイル |
| --- | --- | --- |
| リール | 3リール×21コマ、5ライン（3枚掛け） | `scripts/slot_data.gd` の `STRIPS` / `LINES` |
| 内部抽選 | レバーオン時に役を抽選。ボーナスは揃うまで持ち越し | `SlotData.draw_lottery` |
| 出目制御 | 最大4コマのスベリ。当選役は引き込み、非当選役は蹴る | `SlotData.choose_slip` |
| 目押し | ベル・リプレイは必ず揃う。7・スイカ・チェリーは目押しが必要 | リール配列の並び |
| ボーナス | BIG（7・7・7、20G）、REG（7・7・BAR、8G）。ボーナス中はベル15枚 | `main.gd` |
| 告知 | 成立時に BONUS ランプが点灯（3割はレバーオンで先告知） | `main.gd` の `_announce` |
| 1G連 | BIG終了時に25%で「次ゲームBIG確定」。レバーオンで「1G連!!」告知 | `SlotGame.begin_game` |
| 連チャンゾーン | ボーナス終了後32GはBIGが1/128に上昇。ゾーン中のボーナスは連チャンとして数える | `SlotGame` / `SlotData.ZONE_*` |
| その他 | クレジット・リプレイ・メダル補充・セーブ・振動・効果音 | `main.gd` / `sound.gd` |

### スペック（目安）

| 役 | 確率 | 配当 |
| --- | --- | --- |
| BIG | 1/360（ゾーン中 1/128、BIG後25%で1G連） | 20G（ベル15枚） |
| REG | 1/400 | 8G（ベル15枚） |
| リプレイ | 1/7.3 | 再遊技 |
| ベル | 1/7 | 8枚 |
| スイカ | 1/80 | 6枚 |
| チェリー | 1/36 | 2枚 |

7も小役も適当打ちでの機械割は約100%です（`tests/sim.gd` で30万G回した結果）。
連チャン分布は 1連 約60%、2連 約24%、3連 約10%、4連以上 約7% です。

## 操作

- **レバー**：3枚BETして回転開始（リプレイ時はメダル不要）
- **STOP**：左・中・右のリールを止める（押し順自由）
- PC で試すとき：Space=レバー、Z / X / C=停止

## スマホで動かす方法

1. **Android で手軽に試す**：Google Play の「Godot Editor」アプリでこのフォルダを開き、再生ボタンで起動。
2. **Android アプリにする**：PC の Godot で「エディター → エクスポートテンプレートを管理」からテンプレートを入れ、Android SDK / JDK を設定して「プロジェクト → エクスポート → Android」。画面の向きは縦に固定済みです。
3. **ブラウザで遊ぶ**：「エクスポート → Web」で書き出してホスティングし、スマホのブラウザで開く。
4. **iPhone アプリにする**：Mac と Xcode が必要です。

## 調整したいとき

- 確率・配当・ボーナスG数：`scripts/slot_data.gd` の `ODDS` / `PAY` / `BIG_GAMES` など
- 1G連率・ゾーンの長さと確率：`scripts/slot_data.gd` の `RENCHAN_RATE` / `ZONE_GAMES` / `ZONE_BIG_ODDS`
- ゲームの進行（画面以外）：`scripts/slot_game.gd`
- 図柄の見た目：`scripts/symbol_art.gd`（画像に差し替える場合もここ）
- 画面レイアウト：`scripts/main.gd` の `_build_ui`

## テスト

```sh
# 出目制御と機械割のシミュレーション
godot --headless --path . -s tests/sim.gd
# 画面のスクリーンショット（xvfb がある Linux）
xvfb-run godot --path . --rendering-driver opengl3 --resolution 720x1280 -s tests/shot.gd -- shot.png
```
