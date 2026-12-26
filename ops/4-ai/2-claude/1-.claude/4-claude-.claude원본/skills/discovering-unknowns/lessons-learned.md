# Lessons Learned（再発防止策）- Discovering Unknowns

作業時に必ず確認すること。過去の指摘・失敗から学んだプロジェクト固有のルール集。

---

## アンチパターン

### （記入例）パターン名を書く
- **日付**: YYYY-MM-DD
- **状況**: どの依頼・どの場面で発生したか
- **指摘内容**: 何を指摘されたか
- **正しいやり方**:
  - 具体的な対処
- **再発防止策**: 次回同じ状況で何を確認するか

### navigator.clipboard だけに依存した Copy ボタン（Artifact サンドボックスで無反応）
- **日付**: 2026-07-06
- **状況**: 不具合マップ HTML を Claude Artifact として共有し、ユーザーが「Copy 選択結果」を押しても何もコピーされなかった。ローカル file:// では正常動作しており、Artifact（claude.ai）のサンドボックス iframe で `navigator.clipboard.writeText` が拒否されることが原因
- **指摘内容**: 「Copy 選択結果ってやっても選択した内容コピーできないよ？」
- **正しいやり方**:
  - `navigator.clipboard.writeText` の reject 時に `document.execCommand('copy')`（一時 textarea + select）へフォールバックする
  - 失敗時もボタンに可視フィードバックを出す（無反応にしない）
  - 検証は Playwright で「通常」と「writeText を reject に差し替えたサンドボックス模擬」の 2 経路を通す
- **再発防止策**: Copy ボタンを実装したら、必ず execCommand フォールバックとエラーフィードバックをセットで入れる。Artifact 配布前提の HTML は clipboard API が使えない環境を既定として扱う
- **反映状況**: 2026-08-06 に SKILL.md「やってはいけない逸脱」と references の Copy ボタン規約へ恒久ルールとして昇格済み

---
