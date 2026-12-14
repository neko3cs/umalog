# ADR-009: 最小対応 OS を iOS 27 に引き上げる（ADR-008 を置き換え）

## ステータス（Status）

Accepted

## 意思決定内容（Decision）

deployment target を iOS 27.0 とする（[ADR-008](ADR-008-minimum-os-ios-26.md) を置き換え）。

## 背景（Context）

[ADR-008](ADR-008-minimum-os-ios-26.md) と同じく、対象端末は開発者本人の端末に限られる。旧 OS を支える利益より、最新 SDK の機能をそのまま使える利益を優先した。

## 影響（Consequences）

iOS 26 の端末は対象外になり、App Store 公開時の到達範囲がさらに狭まる。

## 他に検討したもの（Alternatives Considered）

他の候補との比較検討は行っていない。
