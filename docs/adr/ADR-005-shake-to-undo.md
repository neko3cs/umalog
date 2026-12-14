# ADR-005: 取り消しはシェイクジェスチャで呼び出す

## ステータス（Status）

Accepted

## 意思決定内容（Decision）

削除の取り消しを、デバイスを振る操作に割り当てる。UIKit の `ShakeWindow` でジェスチャを検知し、`UndoManager` に登録した復元手順を実行する。

## 背景（Context）

削除は取り返しがつかない操作であり、安全網が要る。一方で画面上に常設の「元に戻す」導線を置くと記録画面が煩雑になる。

## 影響（Consequences）

SwiftUI にシェイク検知の API がないため、この1点のためだけに UIKit へ依存する。シェイクを前提にできないプラットフォームへ展開する際は代替導線が必要になる（[architecture.md](../architecture.md#不変条件境界) を参照）。

## 他に検討したもの（Alternatives Considered）

- 画面上の Undo ボタン — 画面を圧迫する。
- 確認ダイアログのみ — 削除後に気付いた場合に救済できない。
