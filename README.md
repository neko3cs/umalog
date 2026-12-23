# umalog

競馬の予想メモと馬券収支を記録するiOSアプリです。

レースごとに出走馬の予想印を付け、馬券の購入内容と払戻結果を入力すると、日別・月別・年別・任意期間の収支をまとめて確認できます。データはデバイス内にのみ保存され、外部への送信はありません。

## アプリイメージ

<img src="docs/app_screenshot/Merged.png" width="600">

## 主な機能

- 出走馬ごとの予想印（◎ ○ ▲ △ ☆ 注 押 消）
- 馬券の種類・買い目・購入額・払戻額の管理
- ボックス・フォーメーション・流しの点数自動計算
- 日別 / 月別 / 年別 / 任意期間の収支集計と回収率の表示
- AI 出力の JSON テキスト貼り付けによるレース・出走馬の取り込み・更新
- シェイクで直前の削除を取り消し（Undo）
- ZIP でのデータバックアップ・復元

## 使い方

1. 「レース」タブの＋ボタンでレースを追加する
2. レース詳細から出走馬を登録し、予想印を設定する
3. 馬券を登録して購入額を入力する
4. レース後に着順と払戻額を入力する
5. 「収支」タブで期間を選んで集計を確認する

## インストール方法

App Storeにて近日公開予定です。

## ランディングページ

公開先は https://umalog.neko3cs.net/ です。ソースは [site/](site/) にあり、`main` へのマージで GitHub Pages に自動デプロイされます。ビルドは不要で、`site/index.html` をブラウザで開けば確認できます。

独自ドメインの CNAME レコードは [terraform/](terraform/) で管理し、ローカルから手動で適用します。Cloudflare API トークン（`neko3cs.net` の DNS 編集・ゾーン読み取り）と R2 の S3 互換 API トークン（`neko3cs-terraform-state` のオブジェクト読み書き）を作業時だけ発行し、作業後に失効させてください。

```bash
# 1. 一時トークンを環境変数に設定
export CLOUDFLARE_API_TOKEN="<Cloudflare API Token>"
export CLOUDFLARE_ACCOUNT_ID="<Cloudflare Account ID>"
export AWS_ACCESS_KEY_ID="<R2 Access Key ID>"
export AWS_SECRET_ACCESS_KEY="<R2 Secret Access Key>"

# 2. backend.hcl を作成して初期化
sed "s/<CLOUDFLARE_ACCOUNT_ID>/${CLOUDFLARE_ACCOUNT_ID}/g" \
  terraform/backend.hcl.example > terraform/backend.hcl
terraform -chdir=terraform init -backend-config=backend.hcl

# 3. 差分を確認して適用
terraform -chdir=terraform plan
terraform -chdir=terraform apply

# 4. 後片付け（あわせてダッシュボードで一時トークンを失効）
unset CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
rm -f terraform/backend.hcl
```

## 免責事項

本アプリは予想・馬券の記録を目的とした個人向けツールです。馬券の購入・払戻・ベッティングに関する機能は一切含まれていません。

本アプリの利用により生じた損害（記録の誤り・データ損失・収支判断の相違等）について、開発者はいかなる責任も負いません。
