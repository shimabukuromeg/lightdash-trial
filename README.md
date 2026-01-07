# Lightdash + dbt ローカル環境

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

| type | 説明 | 例 |
|------|------|-----|
| `count` | 行数カウント | 注文件数 |
| `count_distinct` | ユニーク値カウント | 顧客数 |
| `sum` | 合計 | 売上合計 |
| `average` | 平均 | 平均注文金額 |
| `min` / `max` | 最小/最大 | 最安値/最高値 |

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
