# ADR-003: データモデルを最初から CloudKit 互換で設計する

## ステータス（Status）

Accepted

## 意思決定内容（Decision）

iCloud 同期を設ける前の段階から、CloudKit の制約を満たすモデル定義を強制する。

## 背景（Context）

同期を後から有効化する際、非互換なスキーマからの移行は破壊的かつ高リスクになる。

## 影響（Consequences）

一意制約や順序付きリレーションといった表現力を、実装当初から諦めている。具体的な制約は [architecture.md](../architecture.md#不変条件境界) を参照。

## 他に検討したもの（Alternatives Considered）

- 同期の実装時にまとめて移行する — 既存利用者の記録を失うリスクが大きい。
