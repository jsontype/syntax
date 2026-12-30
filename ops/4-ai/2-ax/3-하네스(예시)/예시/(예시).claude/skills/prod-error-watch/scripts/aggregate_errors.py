#!/usr/bin/env python3
"""운영 에러 로그 집계 스크립트(prod-error-watch 스킬).

gcloud logging read --format=json 의 원본 로그(배열 JSON)를 입력으로,
known-errors.yaml 의 패턴으로 분류한 집계 JSON 을 stdout 에 출력한다.
해석·원인 분석은 하지 않는다(결정적 처리만).

Usage:
    aggregate_errors.py --known known-errors.yaml \
        --window-start "2026-06-11T12:00:00+09:00" \
        --window-end "2026-06-11T15:00:00+09:00" \
        file1.json [file2.json ...]
"""

import argparse
import json
import re
import sys
from collections import defaultdict
from datetime import datetime, timezone, timedelta

import yaml

JST = timezone(timedelta(hours=9))
UUID_RE = re.compile(
    r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", re.I
)
MAX_SESSIONS_PER_PATTERN = 20
MAX_SAMPLES_PER_CANDIDATE = 3


def load_patterns(path):
    with open(path) as f:
        data = yaml.safe_load(f)
    patterns = data.get("patterns", [])
    for p in patterns:
        p["_re"] = re.compile(p["match"])
    return patterns


def find_first(obj, keys, max_depth=4):
    """중첩된 dict 에서 keys 중 하나의 값을 너비 우선으로 찾는다."""
    queue = [(obj, 0)]
    while queue:
        cur, depth = queue.pop(0)
        if not isinstance(cur, dict) or depth > max_depth:
            continue
        for k in keys:
            v = cur.get(k)
            if isinstance(v, str) and v:
                return v
        for v in cur.values():
            if isinstance(v, dict):
                queue.append((v, depth + 1))
    return None


def normalize_path(url):
    """URL 에서 쿼리를 제거하고, UUID 등의 ID 세그먼트를 {id} 로 정규화한다."""
    path = re.sub(r"^https?://[^/]+", "", url or "").split("?")[0]
    path = UUID_RE.sub("{id}", path)
    path = re.sub(r"/\d{4,}", "/{id}", path)
    return path.rstrip("/") or "/"


def message_key(msg):
    """신규 후보의 그룹핑용으로 메시지를 정규화한다."""
    key = UUID_RE.sub("{id}", msg)
    key = re.sub(r"\d+", "{n}", key)
    key = re.sub(r"\s+", " ", key).strip()
    return key[:200]


def classify_entry(entry, service):
    """로그 항목 1건을 (layer, message, user_id, session_id, ts) 로 정규화한다.

    layer: client / http / server / api-server
    """
    ts = entry.get("timestamp")
    jp = entry.get("jsonPayload") or {}
    http = entry.get("httpRequest") or {}
    text = entry.get("textPayload") or ""

    # ③ 클라이언트 전송 action-log
    if jp.get("action_type") or jp.get("component") == "action-log":
        meta = jp.get("metadata") or {}
        action_type = jp.get("action_type") or ""
        err_msg = (
            find_first(
                jp,
                ["error_message", "errorMessage", "message", "error", "reason"],
            )
            or ""
        )
        msg = f"{action_type}: {err_msg}" if err_msg else action_type
        session_id = (
            meta.get("session_id")
            or jp.get("session_id")
            or next(iter(UUID_RE.findall(jp.get("path") or "")), None)
        )
        user_id = jp.get("user_id") or meta.get("user_id")
        return ("client", msg, user_id, session_id, ts)

    # ② HTTP 5xx 요청 로그
    if http.get("status"):
        method = http.get("requestMethod", "?")
        url = http.get("requestUrl", "")
        status = http.get("status")
        msg = f"{method} {normalize_path(url)} {status}"
        session_id = next(iter(UUID_RE.findall(url)), None)
        return ("http", msg, None, session_id, ts)

    # ① 서버 사이드 stdout/stderr(web) 또는 api 서비스의 로그
    layer = "api-server" if service == "api" else "server"
    if text:
        msg = text.strip().split("\n")[0][:300]
    else:
        msg = (
            find_first(jp, ["message", "error", "msg", "event"])
            or json.dumps(jp, ensure_ascii=False)[:200]
        )
        ctx_session = find_first(
            jp, ["sessionId", "session_id"]
        )
        if ctx_session:
            return (layer, msg, find_first(jp, ["userId", "user_id"]), ctx_session, ts)
    session_id = next(iter(UUID_RE.findall(msg)), None)
    return (layer, msg, None, session_id, ts)


def hour_jst(ts):
    if not ts:
        return "unknown"
    try:
        dt = datetime.fromisoformat(ts.replace("Z", "+00:00"))
        return dt.astimezone(JST).strftime("%m-%d %H:00")
    except ValueError:
        return "unknown"


def guess_service(filename):
    if "_api" in filename or "api-entry" in filename:
        return "api"
    return "web"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--known", required=True)
    ap.add_argument("--window-start", required=True)
    ap.add_argument("--window-end", required=True)
    ap.add_argument("files", nargs="+")
    args = ap.parse_args()

    patterns = load_patterns(args.known)

    by_pattern = defaultdict(lambda: {"count": 0, "sessions": []})
    candidates = defaultdict(lambda: {"count": 0, "samples": []})
    timeline = defaultdict(int)
    by_category = defaultdict(int)
    total = 0

    for path in args.files:
        with open(path) as f:
            try:
                entries = json.load(f)
            except json.JSONDecodeError:
                print(f"WARN: {path} is not valid JSON, skipped", file=sys.stderr)
                continue
        if not isinstance(entries, list):
            continue
        service = guess_service(path)
        for entry in entries:
            layer, msg, user_id, session_id, ts = classify_entry(entry, service)
            total += 1
            timeline[hour_jst(ts)] += 1

            matched = None
            for p in patterns:
                if p.get("layer") in (layer, None) or layer == "api-server":
                    if p["_re"].search(msg):
                        matched = p
                        break
            if matched:
                rec = by_pattern[matched["id"]]
                rec["count"] += 1
                rec["category"] = matched["category"]
                rec["blocking"] = bool(matched.get("blocking"))
                rec["cause"] = matched.get("cause", "")
                by_category[matched["category"]] += 1
                if (
                    matched.get("blocking")
                    and len(rec["sessions"]) < MAX_SESSIONS_PER_PATTERN
                ):
                    rec["sessions"].append(
                        {
                            "user_id": user_id,
                            "session_id": session_id,
                            "ts": ts,
                        }
                    )
            else:
                key = f"[{layer}] {message_key(msg)}"
                c = candidates[key]
                c["count"] += 1
                c["layer"] = layer
                c["service"] = service
                if len(c["samples"]) < MAX_SAMPLES_PER_CANDIDATE:
                    c["samples"].append(
                        {
                            "message": msg[:300],
                            "user_id": user_id,
                            "session_id": session_id,
                            "ts": ts,
                        }
                    )
                by_category["(unclassified)"] += 1

    out = {
        "window": {"start": args.window_start, "end": args.window_end},
        "total": total,
        "by_pattern": [
            {"id": pid, **rec} for pid, rec in sorted(
                by_pattern.items(), key=lambda kv: -kv[1]["count"]
            )
        ],
        "new_candidates": [
            {"key": k, **v} for k, v in sorted(
                candidates.items(), key=lambda kv: -kv[1]["count"]
            )
        ],
        "by_category": dict(
            sorted(by_category.items(), key=lambda kv: -kv[1])
        ),
        "timeline": dict(sorted(timeline.items())),
    }
    json.dump(out, sys.stdout, ensure_ascii=False, indent=1)
    print()


if __name__ == "__main__":
    main()
