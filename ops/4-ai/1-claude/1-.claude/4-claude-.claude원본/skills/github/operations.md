# GitHub操作リファレンス

## 1. Issue作成

### 基本コマンド

```bash
gh issue create --repo jsontyper/ilink \
  --title "【タイトル】" \
  --body "$(cat <<'EOF'
## 親Issue
- https://github.com/jsontyper/ilink/issues/{親issue番号}

## 該当画面
画面名

## 要件
- 要件1
- 要件2
EOF
)" \
  --assignee hirokist06
```

### 作成後にissue番号を取得する

```bash
# 作成と同時に番号を変数に保存
ISSUE_URL=$(gh issue create --repo jsontyper/ilink --title "タイトル" --body "本文" --assignee hirokist06)
ISSUE_NUM=$(echo "$ISSUE_URL" | grep -o '[0-9]*$')
echo "Created: #$ISSUE_NUM"
```

---

## 2. 親子issue紐付け（Sub-issues API）

### 手順

Sub-issues APIの `sub_issue_id` には **issue番号ではなくデータベースID（整数）** が必要。

```bash
# Step 1: 子issueのデータベースIDを取得
CHILD_DB_ID=$(gh api repos/jsontyper/ilink/issues/{子issue番号} --jq '.id')

# Step 2: 親issueにsub-issueとして追加
gh api repos/jsontyper/ilink/issues/{親issue番号}/sub_issues \
  --method POST \
  -F sub_issue_id="$CHILD_DB_ID"
```

### 一括で作成＋紐付け

```bash
# Issue作成 → 番号取得 → DB ID取得 → 親に紐付け を一括実行
ISSUE_URL=$(gh issue create --repo jsontyper/ilink \
  --title "【子issue】タイトル" \
  --body "本文" \
  --assignee hirokist06)
ISSUE_NUM=$(echo "$ISSUE_URL" | grep -o '[0-9]*$')
CHILD_DB_ID=$(gh api repos/jsontyper/ilink/issues/$ISSUE_NUM --jq '.id')
gh api repos/jsontyper/ilink/issues/{親issue番号}/sub_issues \
  --method POST \
  -F sub_issue_id="$CHILD_DB_ID"
echo "Created #$ISSUE_NUM and linked to parent #{親issue番号}"
```

### よくあるミス

| ミス | 正しい方法 |
|------|-----------|
| `sub_issue_id` にissue番号を渡す | データベースID（`gh api .../issues/N --jq '.id'`）を渡す |
| `sub_issue_id` にnode_id（文字列）を渡す | 数値のデータベースIDを渡す |
| `-f` フラグで数値を渡す | `-F` フラグを使う（`-F` は型を自動判定、`-f` は文字列固定） |

### 紐付け確認

```bash
# 親issueのsub-issues一覧を確認
gh api repos/jsontyper/ilink/issues/{親issue番号}/sub_issues --jq '.[] | "#\(.number) \(.title) [\(.state)]"'
```

---

## 3. Issueステータス一括確認

```bash
# 複数issueのステータスを一括確認
gh issue list --repo jsontyper/ilink --state all --limit 200 \
  --json number,title,state \
  --jq '.[] | select(.number == 111 or .number == 222) | "  \(.state)\t#\(.number)\t\(.title)"' | sort
```

---

## 4. PR操作

### PR一括ステータス確認

```bash
gh pr list --repo jsontyper/ilink --state all \
  --json number,title,state,reviewDecision \
  --jq '.[] | select(.number == 111 or .number == 222) | "  \(.state)\t#\(.number)\t[review: \(.reviewDecision)]\t\(.title)"' | sort
```

---

## 5. プロジェクトボード操作

### 現在のイテレーションのissue一覧

```bash
gh project item-list 88 --owner jsontyper --format json --limit 100 | python3 -c "
import json, sys
data = json.load(sys.stdin)
items = data.get('items', [])
# 最新イテレーションを取得
iterations = {}
for item in items:
    it = item.get('iteration', {})
    if it:
        title = it.get('title', '')
        iterations.setdefault(title, []).append(item)
latest = max(iterations.keys(), key=lambda k: iterations[k][0]['iteration'].get('startDate', ''))
for item in iterations[latest]:
    content = item.get('content', {})
    status = item.get('status', '')
    print(f'  [{status}] #{content.get(\"number\",\"\")} {content.get(\"title\",\"\")}')
"
```
