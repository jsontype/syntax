# 面接バグ調査ガイド

## 調査フロー

```
1. 原因切り分け（Backend vs Frontend）
   ↓
2-A. Backend起因 → ログ解析 → API遅延・ターン制御確認
   ↓
2-B. Frontend起因 → 環境起因 vs ロジック起因
   ↓
3. 根本原因特定 → レポート作成
```

## 1. 原因切り分けチェックリスト

### Backend起因の兆候
- [ ] API応答が遅い（interview_response > 3秒）
- [ ] synthesize_speech APIが遅い（> 1秒）
- [ ] ターン制御の不整合（同一ユーザーで複数リクエスト）
- [ ] エラーログが出ている

### Frontend起因の兆候
- [ ] 状態遷移ログに異常がある
- [ ] コールバックが発火していない
- [ ] Web Speech APIタイムアウト（14秒）
- [ ] 特定ブラウザ/環境でのみ発生

## 2. Backendログ解析

### 取得コマンド
```bash
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00" \
  all \
  production
```

### 確認ポイント

#### interview_response API
- 処理時間（正常: 1-3秒、異常: 5秒以上）
- リクエストパラメータの妥当性
- LLM応答の遅延有無

#### synthesize_speech API
- TTS処理時間（正常: 0.2-0.8秒）
- 音声合成エラー

#### tokenize_text API
- テキスト分割処理時間（正常: 5-30ms）

### ログ解析パターン

```
# 遅延時間の抽出例
grep "elapsed_time" log.csv | awk -F',' '{print $3}'

# エラーの抽出
grep -E "ERROR|Exception|Failed" log.csv
```

## 3. Frontendログ解析

### 状態遷移の確認ポイント

#### 正常フロー
```
IDLE → USER_SPEAKING → USER_STOPS_SPEAKING → IDLE
  → CHECK_USER_SPEECH → VH_START_PROCESSING → VH_PROCESSING
  → VH_START_SPEAKING → VH_SPEAKING → VH_STOPS_SPEAKING → IDLE
```

#### 異常パターン
1. **CHECK_USER_SPEECHコールバック未発火**
   - 状態がUSER_SPEECH_CHECKに遷移したがコールバックログがない
   - VH_FORCE_START_PROCESSINGが'do nothing'で無視される

2. **Web Speech APIタイムアウト**
   - `recognition.stop()`が呼ばれず14秒待機
   - `onsoundend`発火後に再初期化

3. **ユーザー割り込み処理**
   - USER_INTERRUPTSが正しく処理されているか
   - タイマーがクリアされているか

### 重要なログキーワード
```
## Change state:     # 状態遷移
CHECK_USER_SPEECH:  # 発話内容確認
VH_START_PROCESSING: # VH処理開始
VH_READY_TO_SPEAK:  # VH応答準備完了
stopVoiceToText:    # 音声認識停止
onSpeechEndCallback: # 発話終了検知
caseType:           # CASE判定結果
```

## 4. 可視化パターン

### タイムライン表

| 時刻 | 状態遷移 | イベント | 備考 |
|------|----------|----------|------|
| 17:01:53.761 | - | onSpeechEndCallback | 発話終了検知 |
| 17:01:53.767 | USER_SPEAKING → IDLE | USER_STOPS_SPEAKING | |

### Ganttチャート（遅延の内訳可視化）

```mermaid
gantt
    title 遅延の内訳
    dateFormat YYYY-MM-DD HH:mm:ss
    axisFormat %H:%M:%S

    section Delay Phases
    API Processing (3s)    :crit, a1, 2025-01-01 17:00:00, 3s
    TTS Synthesis (1s)     :active, a2, after a1, 1s
```

### シーケンス図（処理フロー可視化）

```mermaid
sequenceDiagram
    participant User
    participant WSA as Web Speech API
    participant SM as 状態マシン
    participant VH as Virtual Human
    participant BE as Backend

    User->>WSA: 発話
    WSA->>SM: onSpeechEndCallback
    SM->>BE: interview_response API
    BE-->>SM: LLM応答
    SM->>BE: synthesize_speech API
    BE-->>SM: 音声データ
    SM->>VH: VH_START_SPEAKING
```

## 5. 既知の問題パターン

### I. システム起因（Frontend）

#### 状態遷移・状態管理

**パターン1: VH応答停止/30秒遅延**
- 症状: VHが応答しない、または30秒遅延
- 原因: CHECK_USER_SPEECHコールバック未発火 + VH_FORCE_START_PROCESSING 'do nothing'
- 参照: `.claude/bug/20251212-30sec-latency-edge-webspeechapi.md`

**パターン2: 状態遷移定義の不足**
- 症状: 「Unexpected state」警告
- 原因: 状態マシンの遷移定義が不完全（USER_SPEECH_CHECKからの遷移など）

#### 音声認識・音声処理

**パターン3: 音声途中停止（割り込み時）**
- 症状: USER_INTERRUPTS状態で音声認識が停止、「already active」エラー
- 原因: stopVoiceToText/startVoiceToTextの順序が非同期で前後

**パターン4: 音声冒頭部分の欠落**
- 症状: ユーザー発話の最初の言葉が認識されない（例:「学生」→「時代は...」）
- 原因: Web Speech API初期化に約1秒のラグ、VAD検出後に開始するため

**パターン5: 音声認識結果の文字列破損**
- 症状: 形態素解析に渡される文字列の中間部分や末尾が欠落
- 原因: mergeMessages関数のアルゴリズムバグ（maxOverlap vs maxOverlapIndex）

**パターン6: 疑問文の不十分判定**
- 症状: 「それは、どういった意味でしょうか」が「不十分な発話」と判定
- 原因: 助詞「か」がCASE1条件（終助詞のみ）に未対応

#### 動画・メディア処理

**パターン7: 録画チャンク破損**
- 症状: GCSアップロードチャンクが合計0秒、動画再生不可
- 原因: 動的ストリーム切り替え（removeTrack/addTrack）でMediaRecorder停止

**パターン8: カメラ映像表示されない（Windows）**
- 症状: カメラテストでは映るが面接画面で映らない
- 原因: VAD/VideoBoxで同一ストリームから複数AudioSource作成（Windows排他制御が厳格）

### II. 応募者環境起因

#### OS/ブラウザ固有

**パターン9: iOS Safari 音声入力不可**
- 症状: iPhone 14 Proで音声入力不可、画面白化、VH音声ガビガビ
- 原因: AudioContext suspended状態 + メモリ不足（48MP + ProMotion 120Hz）
- 対象: iOS 17/18

**パターン10: iOS 17 mimeType エラー**
- 症状: `NotSupportedError: mimeType is not supported`
- 原因: WebM/Opus未サポート（MP4/H.264/AACのみ対応）

**パターン11: Edge Web Speech API 遅延**
- 症状: 約30秒の遅延（VH応答停止と同様の症状）
- 原因: Web Speech API 14秒タイムアウト + 再初期化後の音声入力待機12秒

#### 通信・デバイス

**パターン12: モバイルパフォーマンス低下**
- 症状: 端末発熱、メモリ不足、アプリクラッシュ
- 原因: WebGL（Three.js）+ WebRTC + VAD/ONNX + 複数録画処理の同時実行

**パターン13: WebSocket接続失敗**
- 症状: 接続確立されない、onopen未発火
- 原因: ファイアウォール/SSL証明書/CORS設定問題

### III. Backend関連

**パターン14: turn数カウント問題**
- 症状: 割り込み時にturn数がリセット/不正カウント
- 原因: バックエンドのturn管理と状態遷移の同期不整合

**パターン15: API遅延（10秒+）**
- 症状: VH応答が10秒程度遅延
- 原因: interview_response API遅延（LLM処理）+ TTS処理時間
- 調査: Backendログで各APIの処理時間を確認

## 6. レポート作成

### 出力先
`.claude/bug/YYYYMMDD-問題概要.md`

### レポート構成
1. 結論（1-2文で要約）
2. タイムライン（表形式）
3. 根本原因（確定事実と未解明点を分離）
4. 修正方針（該当する場合）
5. 関連ファイル
