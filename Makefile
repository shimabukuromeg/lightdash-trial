.PHONY: up down seed run deploy refresh logs clean status ps

# dbt PATH設定（必要に応じて調整）
export PATH := $(HOME)/Library/Python/3.9/bin:$(PATH)

# 環境変数
DBT_DIR := $(shell pwd)/dbt
DOCKER_COMPOSE := docker compose

## Docker操作 ##

# 起動（Lightdash + PostgreSQL + MinIO + headless-browser）
up:
	DBT_PROJECT_DIR=$(DBT_DIR) $(DOCKER_COMPOSE) up -d
	@echo "Lightdash: http://localhost:8080"

# 停止
down:
	$(DOCKER_COMPOSE) down

# 停止（ボリュームも削除）
clean:
	$(DOCKER_COMPOSE) down -v
	@echo "Volumes removed. All data deleted."

# コンテナ状態確認
status:
	$(DOCKER_COMPOSE) ps

ps: status

# ログ表示
logs:
	$(DOCKER_COMPOSE) logs -f

# Lightdashのみログ表示
logs-lightdash:
	$(DOCKER_COMPOSE) logs -f lightdash

## dbt操作 ##

# シードデータ投入
seed:
	cd $(DBT_DIR) && dbt seed

# モデル実行
run:
	cd $(DBT_DIR) && dbt run

# テスト実行
test:
	cd $(DBT_DIR) && dbt test

# dbt build（run + test）
build:
	cd $(DBT_DIR) && dbt build

## Lightdash操作 ##

# Lightdash CLIにログイン
login:
	cd $(DBT_DIR) && lightdash login http://localhost:8080

# Lightdashへデプロイ（モデル変更時）
deploy:
	cd $(DBT_DIR) && lightdash deploy

# 新規プロジェクト作成（初回のみ）
deploy-create:
	cd $(DBT_DIR) && lightdash deploy --create

## ワークフロー ##

# 初回セットアップ：起動 → seed → run → Lightdashプロジェクト作成
setup: up
	@echo "Waiting for PostgreSQL to be ready..."
	@sleep 10
	$(MAKE) seed
	$(MAKE) run
	@echo "Now run 'make deploy-create' to create Lightdash project"

# データ更新：seed → run → deploy
refresh:
	$(MAKE) seed
	$(MAKE) run
	$(MAKE) deploy

# ヘルプ
help:
	@echo "Lightdash + dbt ローカル環境"
	@echo ""
	@echo "Docker操作:"
	@echo "  make up           - 起動（http://localhost:8080）"
	@echo "  make down         - 停止"
	@echo "  make clean        - 停止＆データ削除"
	@echo "  make status       - コンテナ状態確認"
	@echo "  make logs         - ログ表示"
	@echo ""
	@echo "dbt操作:"
	@echo "  make seed         - シードデータ投入"
	@echo "  make run          - モデル実行"
	@echo "  make test         - テスト実行"
	@echo "  make build        - run + test"
	@echo ""
	@echo "Lightdash操作:"
	@echo "  make login        - Lightdash CLIにログイン"
	@echo "  make deploy       - Lightdashへデプロイ"
	@echo "  make deploy-create - 新規プロジェクト作成（初回）"
	@echo ""
	@echo "ワークフロー:"
	@echo "  make setup        - 初回セットアップ（up → seed → run）"
	@echo "  make refresh      - データ更新（seed → run → deploy）"
