# AI Furniture — lệnh phát triển (cách tổ chức theo dự án Laravel tham khảo)
SHELL := /bin/bash
COMPOSE := docker compose
SKETCHUP_VERSION ?= 2026
EXT_VERSION := $(shell sed -n "s/.*VERSION = '\(.*\)'.*/\1/p" extension/ai_cabinet/version.rb)

.PHONY: help setup up down restart build logs api-connect web-connect db-connect \
        db-migrate db-reset test package link bridge-fake verify-log check-core-syntax token \
        mcp-install mcp-config

help:
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  make %-12s %s\n", $$1, $$2}'

setup: ## Tạo .env, sinh token cầu nối, build image, cài gem + npm
	@test -f .env || cp .env.example .env
	@if grep -q '^SKETCHUP_BRIDGE_TOKEN=$$' .env; then \
	  sed -i.bak "s/^SKETCHUP_BRIDGE_TOKEN=$$/SKETCHUP_BRIDGE_TOKEN=$$(openssl rand -hex 24)/" .env && rm -f .env.bak; \
	fi
	$(COMPOSE) build
	$(COMPOSE) run --rm --no-deps api bundle install --quiet
	$(COMPOSE) run --rm --no-deps web npm install --no-audit --no-fund
	@$(MAKE) --no-print-directory token

token: ## In token để dán vào SketchUp
	@echo ""
	@echo "Token cầu nối SketchUp (Extensions → AI Furniture → Cài đặt kết nối…):"
	@grep '^SKETCHUP_BRIDGE_TOKEN=' .env | cut -d= -f2-

up: ## Chạy db, api, web (http://localhost:5173)
	$(COMPOSE) up -d
	@echo "UI:  http://localhost:$${WEB_PORT:-5173}"
	@echo "API: http://localhost:$${API_PORT:-4567}/api/v1/health"

down: ## Dừng tất cả container
	$(COMPOSE) down

build: ## Build lại image và chạy
	$(COMPOSE) up -d --build

restart: ## Dừng rồi chạy lại
	$(COMPOSE) down
	$(COMPOSE) up -d

logs: ## Xem log (make logs s=api)
	$(COMPOSE) logs -f $(s)

api-connect: ## Mở shell trong container api
	$(COMPOSE) exec api bash

web-connect: ## Mở shell trong container web
	$(COMPOSE) exec web sh

db-connect: ## Mở psql
	$(COMPOSE) exec db sh -c 'psql -U "$$POSTGRES_USER" -d "$$POSTGRES_DB"'

db-migrate: ## Chạy migration (dev + test)
	$(COMPOSE) run --rm api sh -c "until pg_isready -q -h db; do sleep 1; done; bundle exec rake db:migrate"
	$(COMPOSE) run --rm -e RACK_ENV=test api bundle exec rake db:migrate

db-reset: ## Xóa và tạo lại database dev
	$(COMPOSE) exec db sh -c 'dropdb -U "$$POSTGRES_USER" --if-exists "$$POSTGRES_DB" && createdb -U "$$POSTGRES_USER" "$$POSTGRES_DB"'
	$(MAKE) --no-print-directory db-migrate

test: ## Test extension + server (Ruby 3.2), kiểm tra kiểu + vitest của UI và MCP server
	$(COMPOSE) run --rm -e RACK_ENV=test api sh -c "until pg_isready -q -h db; do sleep 1; done; bundle install --quiet && ruby -v && bundle exec rake db:migrate && bundle exec rake test"
	$(COMPOSE) run --rm --no-deps web sh -c "npm install --no-audit --no-fund --silent && npm run typecheck && npm test"
	$(COMPOSE) run --rm --no-deps mcp sh -c "npm ci --no-audit --no-fund --silent && npm run typecheck && npm test"

package: ## Đóng gói dist/ai_cabinet-<version>.rbz
	mkdir -p dist
	ruby bin/package_files.rb --zip dist/ai_cabinet-$(EXT_VERSION).rbz
	@echo "Đã tạo dist/ai_cabinet-$(EXT_VERSION).rbz — danh sách file: ruby bin/package_files.rb"

link: ## Symlink extension vào Plugins của SketchUp (chạy trên máy thật): make link SKETCHUP_VERSION=2026
	@PLUGINS="$$HOME/Library/Application Support/SketchUp $(SKETCHUP_VERSION)/SketchUp/Plugins"; \
	if [ ! -d "$$PLUGINS" ]; then \
	  echo "Không thấy thư mục $$PLUGINS. SketchUp $(SKETCHUP_VERSION) đã cài và mở ít nhất 1 lần chưa?"; exit 1; \
	fi; \
	ln -sfn "$(CURDIR)/extension/ai_cabinet.rb" "$$PLUGINS/ai_cabinet.rb"; \
	ln -sfn "$(CURDIR)/extension/ai_cabinet" "$$PLUGINS/ai_cabinet"; \
	echo "Đã link extension vào $$PLUGINS"

bridge-fake: ## Chạy cầu nối giả lập trên máy thật (thay SketchUp khi thử)
	ruby bin/fake_bridge.rb

verify-log: ## Đối chiếu nhật ký dựng với kích thước kỳ vọng: make verify-log [FILE=tmp/bridge-logs/x.json]
	@file="$(FILE)"; \
	if [ -z "$$file" ]; then file=$$(ls -t tmp/bridge-logs/*.json 2>/dev/null | head -n 1); fi; \
	if [ -z "$$file" ]; then \
	  echo "Chưa có nhật ký nào trong tmp/bridge-logs/. Chạy make bridge-fake và dựng một món trước, hoặc truyền FILE=..."; exit 2; \
	fi; \
	ruby bin/verify_build_log.rb "$$file"

check-core-syntax: ## Kiểm cú pháp toàn bộ extension (gói .rbz) + test support + bin bằng Ruby hệ thống 2.6 (không nằm trong make test)
	@if [ ! -x /usr/bin/ruby ]; then echo "Bỏ qua: không có Ruby hệ thống"; exit 0; fi; \
	fail=0; \
	for f in $$(find extension/ai_cabinet.rb extension/ai_cabinet extension/test/support bin -name '*.rb' | sort); do \
	  /usr/bin/ruby -c "$$f" >/dev/null 2>&1 || { echo "Lỗi cú pháp Ruby 2.6: $$f"; fail=1; }; \
	done; \
	if [ $$fail -ne 0 ]; then exit 1; fi; \
	echo "Cú pháp lõi hợp lệ trên Ruby $$(/usr/bin/ruby -e 'print RUBY_VERSION')"

mcp-install: ## Cài MCP server trên máy thật (Node >= 22.18) cho Claude Desktop / Claude Code, rồi in cấu hình
	@command -v node >/dev/null || { echo "Không thấy node. Cài Node >= 22.18 (vd nvm install 24) rồi chạy lại."; exit 1; }
	cd mcp && npm ci --omit=dev --no-audit --no-fund
	@$(MAKE) --no-print-directory mcp-config

mcp-config: ## In cấu hình MCP server cho Claude Desktop và lệnh claude mcp add (không sửa file nào)
	@command -v node >/dev/null || { echo "Không thấy node. Cài Node >= 22.18 rồi chạy lại."; exit 1; }
	@node mcp/scripts/print-config.ts
