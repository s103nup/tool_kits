#!/usr/bin/env bash
#
# epg-image-check.sh
# 由 .env 設定 cdn_code 與 token,互動輸入節目名稱,查詢 NewID 已發布 EPG,
# 列出符合節目的圖片連結。
# 用途:人工稽核 NewID 發布結果的圖片是否正確。

set -euo pipefail

readonly API_BASE="https://cdi.ofiii.com/ppn_cdi/v3/content/epg/new_id/schedule"

# --- 載入同目錄的 .env(供本 script 獨立設定 token)---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
readonly ENV_FILE="${SCRIPT_DIR}/.env"
if [[ -f "$ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
fi

# --- 依賴檢查 ---
for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "錯誤:缺少必要工具「${cmd}」。請先安裝(macOS 可執行:brew install ${cmd})。" >&2
        exit 1
    fi
done

# --- 讀取設定(cdn_code 與 token 來自 .env)---
cdn_code="${CDN_CODE:-}"
if [[ -z "${cdn_code// /}" ]]; then
    echo "錯誤:未取得 CDN_CODE。請在 ${ENV_FILE} 設定 CDN_CODE=<頻道 cdn_code>(可複製同目錄 .env.example)。" >&2
    exit 1
fi

if [[ -z "${OFIII_CDI_TOKEN:-}" ]]; then
    echo "錯誤:未取得 OFIII_CDI_TOKEN。請在 ${ENV_FILE} 設定 OFIII_CDI_TOKEN=<你的 token>(可複製同目錄 .env.example)。" >&2
    exit 1
fi

# --- 互動輸入節目名稱 ---
read -rp "請輸入節目名稱:" program_name
if [[ -z "${program_name// /}" ]]; then
    echo "錯誤:節目名稱不可為空。" >&2
    exit 1
fi

# --- 時間戳計算(Asia/Taipei 今天 00:00 ~ 明天 00:00)---
start_time=$(TZ="Asia/Taipei" date -v0H -v0M -v0S +%s)
end_time=$(TZ="Asia/Taipei" date -v+1d -v0H -v0M -v0S +%s)

# --- 呼叫 API ---
url="${API_BASE}/${cdn_code}?start_time=${start_time}&end_time=${end_time}"

if ! response=$(curl -fsS -H "Authorization: Bearer ${OFIII_CDI_TOKEN}" "$url" 2>/dev/null); then
    echo "錯誤:API 請求失敗,請確認 cdn_code「${cdn_code}」、OFIII_CDI_TOKEN 是否有效與網路狀態。" >&2
    echo "URL:${url}" >&2
    exit 1
fi

# --- 驗證回應為合法 JSON ---
if ! printf '%s' "$response" | jq empty >/dev/null 2>&1; then
    echo "錯誤:API 回應不是合法的 JSON。" >&2
    exit 1
fi

# --- 過濾並輸出(title 空白正規化後比對,全部列出不去重)---
# norm:去頭尾空白、將連續空白(含全形空格　)壓成單一半形空格
match_count=$(printf '%s' "$response" | jq -r --arg t "$program_name" '
    def norm: gsub("^[\\s　]+";"") | gsub("[\\s　]+$";"") | gsub("[\\s　]+";" ");
    [.programs[]? | select((.title | norm) == ($t | norm))] | length')

if [[ "$match_count" -eq 0 ]]; then
    total=$(printf '%s' "$response" | jq -r '(.programs // []) | length')
    echo "查無符合節目名稱「${program_name}」的節目(當日共 ${total} 個節目)。"
    echo "當日所有節目 title:"
    printf '%s' "$response" | jq -r '.programs[]?.title | "  - \(.)"'
    exit 0
fi

echo "找到 ${match_count} 筆符合的節目:"
echo
printf '%s' "$response" | jq -r --arg t "$program_name" '
    def norm: gsub("^[\\s　]+";"") | gsub("[\\s　]+$";"") | gsub("[\\s　]+";" ");
    .programs[]? | select((.title | norm) == ($t | norm)) |
    "title:     \(.title)\nimage:     \(.image)\nimage1920: \(.image1920)\nimage768:  \(.image768)\n"
'
