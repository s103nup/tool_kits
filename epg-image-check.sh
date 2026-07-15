#!/usr/bin/env bash
#
# epg-image-check.sh
# 輸入 cdn_code 與節目名稱,查詢 NewID 已發布 EPG,列出符合節目的圖片連結。
# 用途:人工稽核 NewID 發布結果的圖片是否正確。

set -euo pipefail

readonly API_BASE="https://cdi.ofiii.com/ppn_cdi/v3/content/epg/new_id/schedule"

# --- 依賴檢查 ---
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "錯誤:缺少必要工具「${cmd}」。請先安裝(macOS 可執行:brew install ${cmd})。" >&2
        exit 1
    fi
done

# --- 互動輸入 ---
read -rp "請輸入 cdn_code:" cdn_code
if [[ -z "${cdn_code// /}" ]]; then
    echo "錯誤:cdn_code 不可為空。" >&2
    exit 1
fi

read -rp "請輸入節目名稱:" program_name
if [[ -z "${program_name// /}" ]]; then
    echo "錯誤:節目名稱不可為空。" >&2
    exit 1
fi

# --- 時間戳計算(Asia/Taipei 今天 00:00 ~ 明天 00:00)---
start_time=$(TZ="Asia/Taipei" date -v0H -v0M -v0S +%s)
end_time=$(TZ="Asia/Taipei" date -v+1d -v0H -v0M -v0S +%s)

echo "DEBUG start_time=${start_time} end_time=${end_time}" # 暫時,Task 3 移除
