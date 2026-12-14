# ADR-011: データの持ち出しは ZIP バックアップのみとする（ADR-004 を置き換え）

## ステータス（Status）

Accepted

## 意思決定内容（Decision）

設定画面からのデータの持ち出しは ZIP バックアップのみとする（[ADR-004](ADR-004-zip-and-csv-export.md) を置き換え）。ZIP の内部には UTF-8 の CSV と Markdown メモを収めるため、他アプリでの閲覧・移行が必要な場合も ZIP を展開して CSV を取り出せる。

## 背景（Context）

ZIP バックアップが関係構造を保った復元と CSV による透明性の両方を満たしており、単体の CSV エクスポート UI を別途保守する必要がなかった。

## 影響（Consequences）

設定画面の操作が簡潔になり、単体 CSV エクスポートの UI・導線を保守しなくてよい。

## 他に検討したもの（Alternatives Considered）

- 設定画面に単体の CSV エクスポート UI を追加する — ZIP バックアップ内の CSV で代替でき、用途が重複する。
