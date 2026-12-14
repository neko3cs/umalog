# ADR-002: 永続化に SwiftData を採用する

## ステータス（Status）

Accepted

## 意思決定内容（Decision）

端末内の永続化に SwiftData を用いる。

## 背景（Context）

単一デバイス・単一利用者で、リレーションを持つ構造化データを保持する必要がある。

## 影響（Consequences）

SwiftData のスキーマ移行の制約を受け入れる。

## 他に検討したもの（Alternatives Considered）

- Core Data の直接利用 — SwiftUI との結線に定型コードが増える。
- ファイル直書き（JSON 等）— リレーションと差分更新を自前で扱うことになる。
