---
name: interview-bug-investigation
description: 面接中に発生する遅延やバグの調査スキル。「遅延」「バグ」「応答しない」「VHが止まる」などのキーワードで発動。Backend/Frontendの原因切り分け、ログ取得・解析、タイムライン可視化、レポート作成までサポート。
---

# 面接バグ調査

## 調査ワークフロー

```
1. 原因切り分け
   Backend起因? → API遅延、ターン制御
   Frontend起因? → 状態遷移、Web Speech API

2. ログ収集
   Backend → gcloudでCloud Runログ取得
   Frontend → ブラウザconsoleログ（ユーザー提供）

3. ログ解析・可視化
   表形式タイムライン、Ganttチャート、シーケンス図

4. レポート作成
   .claude/bug/YYYYMMDD-問題概要.md
```

## Backendログ取得

### 準備
```bash
# プロジェクト設定（初回のみ）
gcloud config set project terras-production  # or terras-development
```

### ログ取得スクリプト
```bash
# 基本: interview_response APIのみ
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00"

# 全API種類を取得（interview_response, synthesize_speech, tokenize_text）
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00" \
  all \
  production
```

出力先: `.claude/logs/`（.gitignoreで除外済み）

### 正常値の目安
| API | 正常範囲 | 異常閾値 |
|-----|----------|----------|
| interview_response | 1-3秒 | > 5秒 |
| synthesize_speech | 0.2-0.8秒 | > 1秒 |
| tokenize_text | 5-30ms | > 100ms |

## Frontendログ解析

### 状態遷移キーワード
```
## Change state:      # 状態遷移
CHECK_USER_SPEECH:   # 発話内容確認
VH_START_PROCESSING: # VH処理開始
VH_READY_TO_SPEAK:   # VH応答準備完了
stopVoiceToText:     # 音声認識停止
```

### よくある異常パターン
1. **CHECK_USER_SPEECHコールバック未発火** → 状態遷移ログはあるがコールバックログがない
2. **Web Speech API 14秒タイムアウト** → `recognition.stop()`未呼び出し
3. **VH_FORCE_START_PROCESSING 'do nothing'** → USER_SPEECH_CHECK状態で無視される

詳細: [references/investigation-guide.md](references/investigation-guide.md)

## レポート作成

### 出力先
`.claude/bug/YYYYMMDD-問題概要.md`

### 必須セクション
1. **結論**: 1-2文で要約
2. **タイムライン**: 表形式
3. **根本原因**: 確定事実と未解明点を分離
4. **修正方針**: 該当する場合

### 可視化テンプレート

#### タイムライン表

| 時刻 | 状態遷移 | イベント | 備考 |
|------|----------|----------|------|
| 17:01:53.761 | - | onSpeechEndCallback | 発話終了検知 |

#### Ganttチャート

```mermaid
gantt
    title 遅延の内訳
    dateFormat YYYY-MM-DD HH:mm:ss
    axisFormat %H:%M:%S
    section Phases
    API処理 :a1, 2025-01-01 17:00:00, 3s
    TTS合成 :a2, after a1, 1s
```

## Resources

- `scripts/fetch_backend_logs.sh`: Backendログ取得スクリプト
- `references/investigation-guide.md`: 詳細な調査ガイド・チェックリスト
- [lessons-learned.md](lessons-learned.md) - 過去の失敗と再発防止策（調査時に必ず確認）
