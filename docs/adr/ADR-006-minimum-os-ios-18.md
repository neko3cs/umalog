# ADR-006: 最小対応 OS を iOS 18 とする

## ステータス（Status）

Deprecated（[ADR-008](ADR-008-minimum-os-ios-26.md) により置き換えられた）

## 意思決定内容（Decision）

deployment target を iOS 18 に置く。

## 背景（Context）

iOS 17 は全対応端末が iOS 18 へ更新可能で実質サポート終了済み。iOS 18 なら 2018 年以降のほぼ全端末をカバーできる。

## 影響（Consequences）

iOS 17 以前の端末は対象外となる一方、iOS 18 の API を後方互換分岐なしで利用できる。

## 他に検討したもの（Alternatives Considered）

他の候補との比較検討は行っていない。
