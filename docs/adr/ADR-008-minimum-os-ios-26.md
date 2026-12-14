# ADR-008: 最小対応 OS を iOS 26 に引き上げる（ADR-006 を置き換え）

## ステータス（Status）

Deprecated（[ADR-009](ADR-009-minimum-os-ios-27.md) により置き換えられた）

## 意思決定内容（Decision）

deployment target を iOS 26.0 とする（[ADR-006](ADR-006-minimum-os-ios-18.md) を置き換え）。

## 背景（Context）

個人利用が主目的であり、対象端末は開発者本人の端末に限られる。旧 OS を支える利益より、最新 SDK の機能をそのまま使える利益が上回った。

## 影響（Consequences）

対応端末が大きく狭まる。App Store で公開する際の到達範囲を犠牲にしている。

## 他に検討したもの（Alternatives Considered）

他の候補との比較検討は行っていない。
