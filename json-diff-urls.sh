#!/usr/bin/env bash
# 比對兩個 URL 回傳的 JSON 差異（key 排序後再 diff，忽略鍵順序與排版）。
#
# 用法：
#   json-diff-urls.sh <url_a> <url_b> [-H "Header: value"]... [--keep]
#
# 範例：
#   json-diff-urls.sh https://staging-fino.svc.litv.tv/Mobile/MainMenu/LTAGP00 https://fino.svc.litv.tv/Mobile/MainMenu/LTAGP00
#   json-diff-urls.sh <url_a> <url_b> -H "Authorization: Bearer xxx"
#
# 選項：
#   -H "K: V"  附加 request header（可重複，兩個 URL 都會帶）
#   --keep     保留排序後的暫存檔並印出路徑（方便用其他 diff 工具開）
#
# 結束碼：0 = 完全相同，1 = 有差異，2 = 參數或下載、解析失敗

set -uo pipefail

usage() {
    sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
}

headers=()
urls=()
keep=0

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        -H) [ $# -ge 2 ] || { echo '錯誤：-H 需要接 header 內容' >&2; exit 2; }; headers+=(-H "$2"); shift 2 ;;
        --keep) keep=1; shift ;;
        *) urls+=("$1"); shift ;;
    esac
done

if [ "${#urls[@]}" -ne 2 ]; then
    echo '錯誤：需要剛好兩個 URL' >&2
    usage >&2
    exit 2
fi

command -v jq >/dev/null 2>&1 || { echo '錯誤：找不到 jq，請先安裝（brew install jq）' >&2; exit 2; }

tmp="$(mktemp -d)"
if [ "$keep" -eq 0 ]; then
    trap 'rm -rf "$tmp"' EXIT
fi

fetch() {
    local url="$1" out="$2"
    if ! curl -fsSL --max-time 30 ${headers[@]+"${headers[@]}"} "$url" -o "$tmp/raw"; then
        echo "錯誤：下載失敗：$url" >&2
        return 1
    fi
    if ! jq -S . "$tmp/raw" > "$out" 2>"$tmp/jq.err"; then
        echo "錯誤：不是合法的 JSON：$url" >&2
        sed 's/^/  /' "$tmp/jq.err" >&2
        return 1
    fi
}

fetch "${urls[0]}" "$tmp/a.json" || exit 2
fetch "${urls[1]}" "$tmp/b.json" || exit 2

if [ -t 1 ] && command -v git >/dev/null 2>&1; then
    # 有 git 時用 --no-index 取得彩色輸出（不需在 repo 內）
    git --no-pager diff --no-index --color=always -U3 \
        --src-prefix='A/' --dst-prefix='B/' "$tmp/a.json" "$tmp/b.json"
    status=$?
else
    diff -u -L "A: ${urls[0]}" -L "B: ${urls[1]}" "$tmp/a.json" "$tmp/b.json"
    status=$?
fi

if [ "$status" -eq 0 ]; then
    echo '兩邊 JSON 內容相同（忽略鍵順序與排版）'
else
    echo
    echo "A: ${urls[0]}"
    echo "B: ${urls[1]}"
fi

if [ "$keep" -eq 1 ]; then
    echo "暫存檔：$tmp/a.json  $tmp/b.json"
fi

exit $([ "$status" -eq 0 ] && echo 0 || echo 1)
