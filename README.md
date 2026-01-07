# Lightdash + dbt ローカル環境

## なぜ Lightdash？

### 1. dbt との深い統合（Single Source of Truth）

| 従来のBI | Lightdash |
|----------|-----------|
| BIツール側でメトリクス定義 | dbt の `schema.yml` で定義 |
| 定義が分散してバラバラ | **1箇所に集約** |
| 同じ指標を複数箇所で定義 | 1箇所で定義 → 全員同じ計算 |

```yaml
# dbt で定義したメトリクスがそのまま Lightdash に反映
meta:
  metrics:
    customer_count:
      type: count_distinct
      label: "顧客数"
```

### 2. エンジニアとビジネスの協業

- **エンジニア**: dbt でモデル・メトリクスを定義（信頼できるデータ基盤）
- **ビジネス**: SQL なしで Explore、自分でチャート作成（セルフサービス分析）

### 3. 料金モデル

| 他のBIツール | Lightdash |
|-------------|-----------|
| ユーザー課金（人数×単価） | **ユーザー数無制限** |
| クエリ数課金 | 固定料金 |
| 使うほど高くなる | 予算が読みやすい |

### 4. オープンソース / セルフホスト可能

- 無料で始められる（ローカルで検証可能）
- データを外部に出さずに運用可能
- Cloud への移行も簡単

### 5. GitOps / コードベースの管理

```bash
# メトリクス変更 → PR → レビュー → マージ → 自動デプロイ
git commit -m "売上メトリクスの計算ロジックを修正"
git push  # → GitHub Actions で lightdash deploy
```

- メトリクス定義の変更履歴が残る
- PR でレビューできる

### 向いているチーム

- dbt を既に使っている or 導入予定
- 「売上の定義」が人によって違う問題を解決したい
- ビジネスユーザーにセルフサービス分析をさせたい
- ユーザー課金の BI ツールがコスト的に厳しい

---

## クイックスタート

```bash
cd ~/work/lightdash-trial

# 起動
make up

# シードデータ投入 & モデル実行
make seed
make run

# Lightdashにプロジェクト作成（初回のみ）
make deploy-create

# ブラウザでアクセス
open http://localhost:8080
```

---

## ディレクトリ構成

```
~/work/lightdash-trial/
├── Makefile              # 操作用コマンド
├── docker-compose.yml    # Docker設定
├── .env                  # 環境変数
├── docker/
│   └── init-minio.sh     # MinIO初期化スクリプト
├── dbt/                  # dbtプロジェクト（jaffle_shop）
│   ├── dbt_project.yml
│   ├── models/
│   │   └── schema.yml    # メトリクス定義
│   └── seeds/            # サンプルデータ（CSV）
└── README.md
```

---

## Makeコマンド一覧

### Docker操作

| コマンド | 説明 |
|---------|------|
| `make up` | 起動（http://localhost:8080） |
| `make down` | 停止 |
| `make clean` | 停止 & データ削除 |
| `make status` | コンテナ状態確認 |
| `make logs` | ログ表示 |
| `make logs-lightdash` | Lightdashのログのみ表示 |

### dbt操作

| コマンド | 説明 |
|---------|------|
| `make seed` | シードデータ投入 |
| `make run` | モデル実行 |
| `make test` | テスト実行 |
| `make build` | run + test |

### Lightdash操作

| コマンド | 説明 |
|---------|------|
| `make login` | Lightdash CLIにログイン |
| `make deploy` | Lightdashへデプロイ（モデル変更時） |
| `make deploy-create` | 新規プロジェクト作成（初回のみ） |

### ワークフロー

| コマンド | 説明 |
|---------|------|
| `make setup` | 初回セットアップ（up → seed → run） |
| `make refresh` | データ更新（seed → run → deploy） |
| `make help` | ヘルプ表示 |

---

## 初回セットアップ

### 1. 起動

```bash
make up
```

### 2. データ準備

```bash
make seed   # CSVをテーブルにロード
make run    # dbtモデルを実行
```

### 3. Lightdash初期設定

1. http://localhost:8080 にアクセス
2. 管理者アカウントを作成（メール・パスワード入力）
3. 組織名を設定

### 4. Lightdash CLIにログイン

```bash
cd dbt
lightdash login http://localhost:8080
```

ブラウザが開くので認証を完了する。

### 5. プロジェクトをデプロイ

```bash
make deploy-create
```

ブラウザで表示されるURLを開いてプロジェクトを確認。

**認証エラーが出た場合**: 再度 `lightdash login http://localhost:8080` を実行してください。

---

## アーキテクチャ

```
┌─────────────────────────────────────────────────────────────────────┐
│                      Docker (localhost)                             │
│                                                                     │
│  ┌─────────────────────┐         ┌─────────────────────┐           │
│  │     PostgreSQL      │         │     Lightdash       │           │
│  │    (port 5432)      │◄───────►│    (port 8080)      │           │
│  │                     │  SQL    │                     │           │
│  │  jaffle_shop schema │  Query  │  ・ダッシュボード    │           │
│  │  ├─ raw_customers   │         │  ・チャート         │           │
│  │  ├─ raw_orders      │         │  ・メトリクス定義   │           │
│  │  ├─ raw_payments    │         │                     │           │
│  │  ├─ customers       │         │                     │           │
│  │  └─ orders          │         │                     │           │
│  └─────────────────────┘         └─────────────────────┘           │
│            ▲                               ▲                        │
└────────────│───────────────────────────────│────────────────────────┘
             │                               │
             │ SQL実行                       │ メタデータ送信
             │                               │ (lightdash deploy)
             │                               │
┌────────────┴────────────┐      ┌──────────┴───────────┐
│          dbt            │      │    Lightdash CLI     │
│      (CLI ツール)        │─────►│                      │
│                         │      │                      │
│  ・モデル定義 (SQL)      │      │                      │
│  ・スキーマ定義 (YAML)   │      │                      │
│  ・テスト                │      │                      │
└─────────────────────────┘      └──────────────────────┘
```

### 各ツールの責務

| ツール | 役割 | データを保持 |
|--------|------|:------------:|
| **PostgreSQL** | データを保存する | ○ |
| **dbt** | SQLでデータを変換・モデル定義 | × |
| **Lightdash** | データを可視化（BIツール） | × |

- **dbt** = データの「作り方」を管理（ETLの"T"）
- **Lightdash** = データの「見せ方」を管理（BI）

---

## コマンド詳細

### `lightdash deploy` はいつ実行する？

| タイミング | 実行する？ | 理由 |
|------------|:----------:|------|
| dbtモデル追加・変更 | ○ | 新しいテーブル/カラムをLightdashに反映 |
| description/meta更新 | ○ | メトリクス定義やラベルの変更を反映 |
| `dbt run` だけ | × | データが変わるだけ、スキーマは同じ |
| `dbt seed` だけ | × | データが変わるだけ |
| ダッシュボード作成 | × | Lightdash側の操作、dbtに関係ない |

**ポイント**: `lightdash deploy` はメタデータ（スキーマ定義）の同期。データ自体の更新には不要。

### コマンド比較

| コマンド | やること | データ登録 |
|----------|----------|:----------:|
| `dbt seed` | CSVをテーブルにロード | ○ |
| `dbt run` | SQLモデルを実行してテーブル作成 | ○ |
| `dbt compile` | SQLを生成するだけ | × |
| `dbt test` | データ品質テスト | × |
| `lightdash deploy` | メタデータをLightdashに送信 | × |

---

## メトリクスの定義

Lightdashは**意図的に**メトリクス（COUNT、SUM等）を自動生成しません。

### なぜ自分で定義するのか

| 自動生成の問題 | Lightdashの考え方 |
|---------------|-------------------|
| 全カラムにCOUNTが出ると邪魔 | 意味のある指標だけ定義 |
| 「売上」の計算方法が曖昧 | dbtで明示的に定義 = 信頼できる指標 |
| 人によって集計方法が違う | 1箇所で定義 → 全員同じ計算 |

### 定義方法

`dbt/models/schema.yml` で定義:

```yaml
version: 2

models:
  - name: customers
    description: "顧客マスタ：1顧客1レコード"
    columns:
      - name: customer_id
        description: "顧客ID（主キー）"
        meta:
          metrics:
            customer_count:
              type: count_distinct
              label: "顧客数"
      - name: number_of_orders
        description: "累計注文回数"
        meta:
          metrics:
            total_orders:
              type: sum
              label: "注文数合計"
            avg_orders_per_customer:
              type: average
              label: "平均注文回数"
```

### メトリクスのtype一覧

#### Aggregate Metrics（集計メトリクス）

| type | 説明 | 例 |
|------|------|-----|
| `count` | 行数カウント | 注文件数 |
| `count_distinct` | ユニーク値カウント | 顧客数 |
| `sum` | 合計 | 売上合計 |
| `average` | 平均 | 平均注文金額 |
| `min` | 最小値 | 最安値 |
| `max` | 最大値 | 最高値 |
| `median` | 中央値（50パーセンタイル） | 注文金額の中央値 |
| `percentile` | 任意のパーセンタイル | 90パーセンタイル値 |

#### Non-Aggregate Metrics（非集計メトリクス）

| type | 説明 | 例 |
|------|------|-----|
| `number` | 数値を返す計算（他のメトリクスを参照） | 利益率（売上 - コスト） |
| `string` | 文字列を返すメトリクス | ステータスラベル |
| `date` | 日付を返すメトリクス | 最終注文日 |
| `boolean` | 真偽値を返すメトリクス | 目標達成フラグ |

#### Post-Calculation Metrics（後処理メトリクス）※実験的機能

| type | 説明 | 例 |
|------|------|-----|
| `percent_of_previous` | 前行との比較（%） | 前月比 |
| `percent_of_total` | 全体に対する割合（%） | 構成比 |
| `running_total` | 累計 | 累計売上 |

> **参考**: [Lightdash Metrics Reference](https://docs.lightdash.com/references/metrics)

---

## schema.yml とは

`schema.yml` は dbt プロジェクトで**モデルのメタデータを定義する**YAMLファイルです。

### 役割

```
dbtプロジェクト
├── models/
│   ├── customers.sql      ← SQLでデータ変換ロジックを書く
│   ├── orders.sql
│   └── schema.yml         ← ↑のモデルの「説明書」を書く
```

### 定義できる内容

| 項目 | 用途 | 例 |
|------|------|-----|
| `description` | カラムやテーブルの説明 | 「顧客ID（主キー）」 |
| `tests` | データ品質テスト | `unique`, `not_null` |
| `meta` | カスタムメタデータ | Lightdashのメトリクス定義 |

### ファイル構成のパターン

1プロジェクトに複数の `schema.yml` を作成可能。ファイル名も自由です。

```
models/
├── staging/
│   ├── stg_customers.sql
│   └── _staging_schema.yml    ← stagingモデル用
├── marts/
│   ├── customers.sql
│   └── _marts_schema.yml      ← martsモデル用
└── schema.yml                 ← 全部まとめてここでもOK
```

| プロジェクト規模 | おすすめ構成 |
|------------------|--------------|
| 小規模 | 1ファイルにまとめる |
| 大規模 | ディレクトリごとに分割 |

### Lightdash との連携

`schema.yml` に書いた内容が `lightdash deploy` でLightdashに送信されます。

```yaml
# schema.yml
- name: customer_id
  description: "顧客ID"      # → Lightdashの画面に表示される
  meta:
    metrics:                  # → Lightdashのメトリクスになる
      customer_count:
        type: count_distinct
        label: "顧客数"
```

---

## 接続設定の仕組み

```
dbt_project.yml              ~/.dbt/profiles.yml
┌──────────────────┐         ┌─────────────────────────┐
│ name: jaffle_shop│         │ jaffle_shop:            │
│ profile:         │         │   target: dev           │
│   'jaffle_shop' ─┼────────►│   outputs:              │
│                  │         │     dev:                │
└──────────────────┘         │       type: postgres    │
                             │       host: localhost   │
                             │       port: 5432        │
                             │       user: postgres    │
                             │       password: ****    │
                             │       dbname: postgres  │
                             │       schema: jaffle_shop
                             └─────────────────────────┘
```

| ファイル | 場所 | 役割 | Git管理 |
|----------|------|------|:-------:|
| `dbt_project.yml` | プロジェクト内 | プロファイル名を指定 | ○ |
| `profiles.yml` | `~/.dbt/` | DB接続情報（認証情報） | × |

---

## トラブルシューティング

### dbt コマンドが見つからない

```bash
export PATH="$HOME/Library/Python/3.9/bin:$PATH"
```

`.zshrc` に追加しておくと永続化できる。

### PostgreSQL に接続できない

1. Docker コンテナが起動しているか確認:
   ```bash
   make status
   ```

2. ポート 5432 が公開されているか確認:
   ```bash
   docker compose port db 5432
   ```

### SSL 接続エラー

`~/.dbt/profiles.yml` に `sslmode: disable` が設定されているか確認。

---

## ポート一覧

| サービス | ポート |
|----------|--------|
| Lightdash | 8080 |
| PostgreSQL | 5432 |
| MinIO | 9000, 9001 |
| Headless Browser | 3001 |

---

## Lightdash Cloud 料金体系

### プラン一覧

| プラン | 月額料金 | 対象 |
|--------|----------|------|
| **Self-hosted** | 無料 | 自前インフラで運用したい場合 |
| **Cloud Starter** | $800/月 | 小規模チーム向け |
| **Cloud Pro** | $2,400/月 | 中〜大規模チーム向け |
| **Enterprise** | 要問い合わせ | 大企業向け |

### 料金モデルの特徴

- **ユーザー数無制限**: エディター、ビューワー、開発者を何人追加しても追加料金なし
- **消費量ベースではない**: クエリ数やデータ量で料金が変動しない
- **シンプルな固定料金**: 予算管理がしやすい

### 無料トライアル

- **21日間無料**
- クレジットカード登録不要
- dbtプロジェクトを接続した時点からカウント開始

---

## 導入検証チェックリスト

### Phase 1: まず動かす

| 項目 | 確認内容 | 確認 |
|------|----------|:----:|
| dbt連携 | 既存dbtプロジェクトが正常にデプロイできるか | ☐ |
| Explore | テーブル・カラムが正しく表示されるか | ☐ |
| Chart作成 | 棒グラフ、折れ線、テーブルなど基本チャート | ☐ |
| Dashboard | 複数チャートをまとめて配置 | ☐ |
| メトリクス定義 | dbtのmeta/descriptionがLightdashに反映されるか | ☐ |

### Phase 2: 実用性確認

| 項目 | 確認内容 | 確認 |
|------|----------|:----:|
| ロール | Admin / Editor / Viewer の権限差を確認 | ☐ |
| クエリ速度 | 大きなテーブルでのレスポンス | ☐ |
| 非エンジニア | ビジネスユーザーが自分でフィルター操作できるか | ☐ |

### Phase 3: 運用設計

| 項目 | 確認内容 | 確認 |
|------|----------|:----:|
| 自動デプロイ | GitHub Actions等で `lightdash deploy` を自動化 | ☐ |
| 権限設計 | 誰が何を見れるかのルール | ☐ |
| 命名規則 | チャート・ダッシュボードの命名ルール | ☐ |

---

## Q&A

### Q. クエリが重い場合はどうなる？

Lightdash はクエリを**直接 DB に投げる**ため、DB の性能がそのまま反映されます。

| 挙動 | 説明 |
|------|------|
| タイムアウト | 一定時間を超えるとエラー |
| UI ブロック | 結果が返るまで待機状態 |
| DB 負荷 | 接続先 DB に直接影響 |

**対策:**

| 対策 | 説明 |
|------|------|
| dbt でマテリアライズ | `materialized='table'` で事前にテーブル化 |
| 事前集計テーブル | 日次/週次サマリーを dbt で作成 |
| Row Limit | Lightdash のクエリ結果行数制限（デフォルト 500 行） |
| DB 最適化 | インデックス追加、パーティション |

```
重いクエリが必要
      │
      └── dbt で集計済みテーブルを作る（推奨）
            └── models/marts/daily_sales_summary.sql
```

> **根拠**: [Connect your project - Timeout in seconds](https://docs.lightdash.com/get-started/setup-lightdash/connect-project)
> - "BigQuery supports query timeouts. By default, the timeout is set to 300 seconds."
> - "If a query run by Lightdash takes longer than this timeout to complete, then BigQuery may cancel the query"

### Q. Looker との違いは？

| 項目 | Lightdash | Looker |
|------|-----------|--------|
| 価格 | OSS無料 / Cloud $800〜 | 高額（要問い合わせ） |
| 学習コスト | 低い（dbt 知っていれば簡単） | 高い（LookML 習得が必要） |
| dbt 統合 | ネイティブ対応 | 別途設定が必要 |
| キャッシュ | 基本なし（DB 直接） | 強力なキャッシュレイヤー |
| 機能の豊富さ | シンプル | 非常に豊富 |

**結論:** 小〜中規模で dbt を使っているなら Lightdash、大規模で複雑な要件なら Looker

> **根拠**: [Lightdash Pricing](https://www.lightdash.com/pricing)
> - Self-hosted: 無料（MIT License）、Cloud Starter: $800/月、Cloud Pro: $2,400/月

### Q. メトリクスを変更したら何が必要？

```bash
# 1. schema.yml を編集
# 2. Lightdash にデプロイ
make deploy
```

データ自体の再計算は不要。メタデータ（定義）の同期だけ。

### Q. ダッシュボードの自動更新はできる？

- **データの自動更新**: dbt を定期実行すれば OK（Lightdash は常に最新データを参照）
- **ダッシュボードの自動リフレッシュ**: Scheduler 機能で定期実行可能（メール・Slack送信も可）

> **根拠**: [Scheduled deliveries](https://docs.lightdash.com/guides/how-to-create-scheduled-deliveries)
> - "You can create or select an existing saved chart or dashboard, add a scheduled delivery to it, and tell Lightdash when you'd like the send out your update."
> - "You can choose if you want to send your scheduled delivery to Slack, email, or both."

### Q. 複数の dbt プロジェクトを接続できる？

できます。Lightdash の「Project」を複数作成し、それぞれ別の dbt プロジェクトを接続できます。

> **根拠**: [Projects API](https://docs.lightdash.com/api-reference/projects/get-apiv1projects)
> - 各プロジェクトは固有の `projectUuid` を持ち、それぞれ独立した dbt 接続設定（`dbtConnection`）とウェアハウス接続設定（`warehouseConnection`）を持つ

### Q. セキュリティは大丈夫？

| 項目 | 対応 |
|------|------|
| 認証 | Email/Password, Google OAuth, SAML (Enterprise) |
| 権限 | member / viewer / interactive_viewer / editor / developer / admin ロール |
| カスタムロール | 独自の権限セットを定義可能 |
| Row-level security | dbt の `meta` で設定可能 |
| セルフホスト | データを外部に出さずに運用可能 |

> **根拠**: [SCIM Integration](https://docs.lightdash.com/references/scim-integration)
> - "The following roles are supported: `member`, `viewer`, `interactive_viewer`, `editor`, `developer`, `admin`."
>
> **根拠**: [Custom Roles](https://docs.lightdash.com/references/custom-roles)
> - "Click Create New Role... Enter a Role Name (e.g., 'Marketing Analyst', 'Finance Viewer')"

### Q. BigQuery がバックエンドの場合、料金に影響する？

**はい、影響します。** Lightdash は DWH に直接クエリを投げるため、BigQuery の従量課金（スキャン量）に直接影響します。

| 操作 | BigQuery への影響 |
|------|------------------|
| Explore でデータ表示 | スキャンが発生 → 課金 |
| Chart を開く | スキャンが発生 → 課金 |
| Dashboard 表示 | 含まれる Chart 分スキャン → 課金 |
| SQL Runner でクエリ実行 | スキャンが発生 → 課金 |

**注意点:**
- 重いクエリ（大量データスキャン）= 高額になる可能性
- ユーザーが増えれば、その分クエリ回数も増える
- Dashboard を頻繁にリロードすると、毎回課金が発生

### Q. BigQuery のコストを制限する方法は？

Lightdash 自体にはスキャン量の事前制限機能がないため、**BigQuery 側で設定**します。

| 方法 | 設定場所 | 説明 |
|------|----------|------|
| カスタムコスト管理 | BigQuery コンソール | プロジェクト/ユーザー単位で日次上限を設定 |
| `maximum_bytes_billed` | クエリ設定 | クエリごとのスキャン上限（超えるとエラー） |
| パーティショニング | テーブル設計 | 日付でパーティションを切りスキャン量を削減 |
| クラスタリング | テーブル設計 | よく使うカラムでクラスタリング |
| 集計テーブル | dbt | mart レイヤーで事前集計してスキャン量を減らす |

**BigQuery での上限設定例:**

```yaml
# dbt の profiles.yml で設定
my-profile:
  target: dev
  outputs:
    dev:
      type: bigquery
      method: oauth
      project: abc-123
      dataset: my_dataset
      # クエリごとに 1GB までに制限（超えるとエラー）
      maximum_bytes_billed: 1000000000
```

> **根拠**: [dbt BigQuery Setup - Maximum bytes billed](https://docs.getdbt.com/docs/core/connect-data-platform/bigquery-setup)
> - "When a `maximum_bytes_billed` value is configured for a BigQuery profile, queries executed by dbt will fail if they exceed the configured maximum bytes threshold."
> - "If a query would bill more than a gigabyte of data, then BigQuery will reject the query"

**GCP コンソールでの設定:**
1. BigQuery → 「管理リソース」
2. プロジェクトを選択 → 「割り当て」
3. 「カスタムコスト管理」で日次上限を設定

```
ユーザーが重いクエリを実行
      │
      ├── maximum_bytes_billed 超過 → エラーで停止（課金されない）
      │
      └── 日次上限超過 → その日は実行不可
```

### Q. ダッシュボードはコード管理できる？

**はい、「Dashboards as Code」機能でコード管理が可能です。**

| 対象 | コード管理 | 説明 |
|------|:----------:|------|
| メトリクス定義 | ✅ | `schema.yml` で Git 管理可能 |
| モデル/SQL | ✅ | dbt の `.sql` ファイルで Git 管理 |
| ダッシュボード | ✅ | YAML ファイルで定義・Git 管理可能 |
| チャート | ✅ | YAML ファイルで定義・Git 管理可能 |

**Dashboards as Code の使い方:**

```yaml
# dashboards/my-cool-dashboard.yml
name: My cool dashboard
description: Shows a few of our KPIs
slug: my-cool-dashboard
spaceSlug: my-space
version: 1
tiles:
  - x: 0
    y: 0
    h: 6
    w: 18
    type: saved_chart
    properties:
      chartSlug: customer-counts
filters:
  dimensions:
    - target:
        fieldId: orders_date_day
      operator: inThePast
      values:
        - 30
      settings:
        unitOfTime: days
```

**API での操作:**

```bash
# ダッシュボードをコードとして取得
curl -H "Authorization: ApiKey YOUR_API_KEY" \
  http://localhost:8080/api/v1/projects/{projectUuid}/dashboards/code

# ダッシュボードをコードからアップサート（作成/更新）
curl -X POST -H "Authorization: ApiKey YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d @dashboard.json \
  http://localhost:8080/api/v1/projects/{projectUuid}/dashboards/{slug}/code
```

**VSCode でのスキーマ検証:**

```json
// .vscode/settings.json
{
  "yaml.schemas": {
    "https://raw.githubusercontent.com/lightdash/lightdash/refs/heads/main/packages/common/src/schemas/json/dashboard-as-code-1.0.json": [
      "dashboards/*.yml"
    ],
    "https://raw.githubusercontent.com/lightdash/lightdash/refs/heads/main/packages/common/src/schemas/json/chart-as-code-1.0.json": [
      "charts/*.yml"
    ]
  }
}
```

> **根拠**: [Dashboards as Code](https://docs.lightdash.com/references/dashboards-as-code)
> - ダッシュボードを YAML 形式で定義し、Git でバージョン管理可能
> - `GET /api/v1/projects/{projectUuid}/dashboards/code` でダッシュボードをコードとして取得
> - `POST /api/v1/projects/{projectUuid}/dashboards/{slug}/code` でコードからダッシュボードを作成/更新

---

## ハンズオン

このハンズオンでは、jaffle_shop（架空のコーヒーショップ）のデータを使って、Lightdashの基本操作を体験します。

### 前提条件

以下が完了していることを確認してください：

```bash
# 環境が起動している
make status  # db, lightdash などが running であること

# データが投入されている
make seed
make run

# Lightdashにプロジェクトがデプロイされている
make deploy-create  # 初回のみ
```

---

### 1. Explore（データ探索）

Exploreは、テーブルのデータを対話的に探索する機能です。SQLを書かずにデータを分析できます。

#### 1-1. Explore画面を開く

1. ブラウザで http://localhost:8080 を開く
2. 左サイドバーの「**Explore**」をクリック
3. 表示されるテーブル一覧から「**Customers**」をクリック

#### 1-2. 画面の構成を理解する

Explore画面は3つのエリアに分かれています：

```
┌─────────────────────────────────────────────────────────────┐
│  ┌─────────────┐  ┌───────────────────────────────────────┐ │
│  │             │  │                                       │ │
│  │  フィールド  │  │          結果表示エリア                │ │
│  │  パネル     │  │                                       │ │
│  │             │  │  ・Results（テーブル）                 │ │
│  │  ─────────  │  │  ・Chart（グラフ）                    │ │
│  │  Dimensions │  │  ・SQL（生成されたSQL）                │ │
│  │  (グループ化)│  │                                       │ │
│  │             │  │                                       │ │
│  │  ─────────  │  │                                       │ │
│  │  Metrics    │  │                                       │ │
│  │  (集計値)   │  │                                       │ │
│  │             │  │                                       │ │
│  └─────────────┘  └───────────────────────────────────────┘ │
│                                                             │
│  [ Run query ]  ← 実行ボタン                                 │
└─────────────────────────────────────────────────────────────┘
```

- **Dimensions（ディメンション）**: グループ化に使う項目（顧客ID、日付、名前など）
- **Metrics（メトリクス）**: 集計する数値（顧客数、売上合計など）

#### 1-3. 顧客一覧を表示する

1. 左パネルの **Dimensions** セクションを開く
2. 以下の項目をクリックして選択（✓マークがつく）：
   - `Customer id`
   - `First name`
   - `Last name`
3. 画面下部の「**Run query**」ボタンをクリック
4. 右側の **Results** タブに顧客一覧が表示される

#### 1-4. メトリクスを追加する

1. 左パネルの **Metrics** セクションを開く
2. `顧客数`（customer_count）をクリックして選択
3. 「**Run query**」を再度クリック
4. 結果に「顧客数」列が追加される

#### 1-5. フィルターを適用する

1. Dimensionsの `Customer id` の右にある「**︙**」（3点メニュー）をクリック
2. 「**Add filter**」を選択
3. フィルター条件を設定：
   - 演算子: `is less than`
   - 値: `50`
4. 「**Run query**」をクリック
5. Customer IDが50未満の顧客だけが表示される

---

### 2. Chart（チャート作成）

Exploreで取得したデータをグラフ化します。

#### 2-1. 月別の新規顧客数を集計する

1. 新しいExploreを開始（左メニューの「**Tables**」→「**Customers**」）
2. 前のフィルターが残っている場合は「✕」で削除
3. 以下を選択：
   - **Dimensions**: `First order` の左にある「**▶**」をクリックして展開し、「**Month**」を選択
   - **Metrics**: `顧客数`
4. 「**Run query**」をクリック
5. 月ごとの新規顧客数が表示される

**補足**: `First order` は日付型のDimensionで、展開すると以下の粒度で集計できます：
- **Day**: 日別
- **Week**: 週別
- **Month**: 月別
- **Quarter**: 四半期別
- **Year**: 年別

#### 2-2. グラフを作成する

1. 結果エリアの「**Chart**」タブをクリック
2. デフォルトで棒グラフが表示される
3. グラフ上部のグラフ種類アイコンから変更可能：
   - 📊 棒グラフ（Bar chart）
   - 📈 折れ線グラフ（Line chart）
   - 🥧 円グラフ（Pie chart）
   - など

<img width="1309" height="678" alt="image" src="https://github.com/user-attachments/assets/9a29e1fc-5827-4d25-8bda-ba2b0480094c" />


#### 2-3. グラフをカスタマイズする

1. グラフ右上の「**Configure**」をクリック
2. 以下の設定が可能：
   - **Title**: グラフのタイトル
   - **X axis**: X軸の設定
   - **Y axis**: Y軸の設定
   - **Legend**: 凡例の位置

#### 2-4. チャートを保存する

1. 画面右上の「**Save chart**」ボタンをクリック
2. 以下を入力：
   - **Name**: `月別新規顧客数`
   - **Description**: `初回注文月ごとの新規顧客数推移`（任意）
   - **Space**: 保存先フォルダ（デフォルトのままでOK）
3. 「**Save**」をクリック

**補足**: Spaceはチャートやダッシュボードを整理するフォルダ機能です。チーム別・プロジェクト別に分けたり、アクセス権限を設定できます。最初はデフォルトのスペースを使えば問題ありません。

保存したチャートは左メニューの「**Browse**」→「**All Saved Charts**」から確認できます。

---

### 3. Dashboard（ダッシュボード）

複数のチャートを1画面にまとめて、ダッシュボードを作成します。

#### 3-1. もう1つチャートを作成する

ダッシュボードに配置するために、もう1つチャートを作成しておきます：

1. 左メニュー「Explore」→「**Orders**」を選択
2. 以下を選択：
   - **Dimensions**: `Order date`（Monthでグループ化）
   - **Metrics**: `注文件数`、`売上合計`
3. 「**Run query**」→「**Chart**」タブ
4. 折れ線グラフに変更
5. 「**Save chart**」→ 名前: `月別売上推移`

<img width="1307" height="684" alt="image" src="https://github.com/user-attachments/assets/d68dcfcc-bd9b-47f5-b933-43e8d012a20f" />


#### 3-2. ダッシュボードを作成する

1. 左メニューの「**Browse**」をクリック
2. 右上の「**Create**」→「**Dashboard**」をクリック
3. ダッシュボード名を入力：`売上概要ダッシュボード`

#### 3-3. チャートを配置する

1. 空のダッシュボードが表示される
2. 「**Add tile**」ボタンをクリック
3. 「**Saved chart**」を選択
4. 先ほど保存した「月別新規顧客数」を選択
5. 同様に「月別売上推移」も追加

#### 3-4. レイアウトを調整する

1. タイルの角をドラッグしてサイズを変更
2. タイルをドラッグして位置を移動
3. 2つのチャートを横並びに配置してみる

```
┌─────────────────────────────────────────────────────┐
│           売上概要ダッシュボード                      │
├─────────────────────────┬───────────────────────────┤
│                         │                           │
│   月別新規顧客数          │     月別売上推移          │
│   [棒グラフ]             │     [折れ線グラフ]        │
│                         │                           │
└─────────────────────────┴───────────────────────────┘
```

#### 3-5. マークダウンタイルを追加する

1. 「**Add tile**」→「**Markdown**」を選択
2. 以下を入力：
   ```markdown
   ## 📊 KPIサマリー

   このダッシュボードでは、jaffle_shopの主要指標を確認できます。

   - 顧客獲得トレンド
   - 売上推移
   ```
3. タイルをダッシュボード上部に配置

#### 3-6. ダッシュボードを保存する

1. 右上の「**Save**」ボタンをクリック
2. ダッシュボードが保存される

<img width="1303" height="680" alt="image" src="https://github.com/user-attachments/assets/f534f471-24b5-493f-a0be-b47d3f83220f" />


---

### 4. 応用: SQLでカスタムクエリを実行

Lightdashでは、Exploreだけでなく直接SQLを書くこともできます。

#### 4-1. SQL Runnerを開く

1. 左メニューの「**SQL Runner**」をクリック
2. SQLエディタが表示される

#### 4-2. SQLを実行する

以下のSQLを入力して実行：

```sql
SELECT
  c.first_name,
  c.last_name,
  COUNT(o.order_id) as order_count,
  SUM(o.amount) as total_amount
FROM jaffle_shop.customers c
LEFT JOIN jaffle_shop.orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_amount DESC
LIMIT 10;
```

#### 4-3. 結果をチャート化する

1. 「**Chart**」タブをクリック
2. 棒グラフを選択
3. X軸に `first_name`、Y軸に `total_amount` を設定
4. 「**Save chart**」で保存可能

---

### ハンズオン完了！

以上で基本的なLightdashの操作を体験しました。

#### 学んだこと

| 機能 | できること |
|------|-----------|
| Explore | SQLなしでデータを探索・フィルタリング |
| Chart | データをグラフ化して視覚化 |
| Dashboard | 複数のチャートを1画面にまとめる |
| SQL Runner | 直接SQLを書いて分析 |

#### 次のステップ

- [ ] 新しいメトリクスを `schema.yml` に追加して `make deploy` してみる
- [ ] ダッシュボードにフィルターを追加してインタラクティブにする
- [ ] 他のユーザーを招待して共有してみる

---

## CI/CD運用（本番推奨）

```yaml
# .github/workflows/lightdash-deploy.yml
name: Deploy to Lightdash
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: pip install dbt-postgres
      - run: npm install -g @lightdash/cli
      - run: dbt run
      - run: lightdash deploy
```

---

## 参考リンク

- [Lightdash GitHub](https://github.com/lightdash/lightdash)
- [Lightdash ドキュメント](https://docs.lightdash.com/)
- [Lightdash Pricing](https://www.lightdash.com/pricing)
- [dbt jaffle_shop](https://github.com/dbt-labs/jaffle_shop)
- [dbt ドキュメント](https://docs.getdbt.com/)

