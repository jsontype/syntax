---
name: schema-sync
description: wing-frontend から Prisma schema を同期し Prisma Client を再生成する手順。schema が古い・db:setup・スキーマ同期・wing-frontend の schema 変更を company-web に取り込む時に発動。このリポジトリでは migration を書かない。
allowed-tools: Read, Grep, Glob, Bash(pnpm run db:setup), Bash(git diff:*), Bash(git status:*)
---

# Schema Sync Skill

このリポジトリ（`wing`）は Prisma schema を**管理しない**。schema の真実源は `wing-frontend` 側で、
`services/company-web` はそのコピーを持ち、`pnpm run db:setup` で同期する。
migration の発行・実行は `wing-frontend` 側で行う。**ここで `prisma migrate` は使わない。**

| 項目 | 場所 |
|------|------|
| schema 真実源 | `wing-frontend/prisma/schema.prisma`（main） |
| 同期コピー | `wing/services/company-web/prisma/schema.prisma` |
| 同期コマンド | `services/company-web` で `pnpm run db:setup` |
| 同期スクリプト | `sh/sync-wing-frontend.sh` → `sh/sync-wing-frontend/copy-files.sh` |

## いつ実行するか

`wing-frontend` の main で schema（または共有フロントコンポーネント）が変わり、
company-web をそれに追従させたいとき。デプロイはコミット済みコピーを使うため、
同期結果は **wing 側にコミットする**まで反映されない。

## 手順

### 1. 前提

`wing-frontend` を `wing` の隣に置き、`main` ブランチ・pull 済みにする
（`sh/sync-wing-frontend.sh` は wing-frontend が main でないと中断する）。

### 2. 同期 + Prisma Client 再生成

```bash
cd services/company-web
pnpm run db:setup   # wing-frontend から同期 + pnpm exec prisma generate
```

`db:setup` は schema だけでなく共有フロントコンポーネント・アセットも同期する。

### 3. 差分確認

```bash
git status
git diff services/company-web/prisma/schema.prisma
```

- schema の差分が意図どおりか
- schema 変更に伴わない**共有コンポーネントの想定外差分**が混ざっていないか

### 4. コミット

同期差分を `wing` にコミットする。**この skill の完了条件は「wing 側に同期コミット／PR が存在すること」**。

## 注意

- `pnpm run dev`（next dev）は生成済みの古い Prisma Client を保持する。同期後は
  `prisma generate`（`db:setup` に含まれる）を通し、dev を再起動して新しい client を反映する。
- 破壊的な schema 変更（カラム rename・削除）は company-web のクエリ／ビルドを壊し得る。
  互換性の判断は真実源である `wing-frontend` 側で行う。
