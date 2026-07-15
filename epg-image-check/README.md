# epg-image-check

查詢 OFIII NewID 已發布的 EPG 節目表,列出指定節目的圖片連結,用來人工稽核發布結果的圖片是否正確。

## 前置需求

- `bash`、`curl`、`jq`(macOS 可 `brew install jq`)
- 時間戳以 macOS BSD `date -v` 計算(僅支援 macOS,不相容 GNU date)

## 設定

第一次使用先複製範例並填值:

```bash
cp .env.example .env
```

`.env` 內容:

| 變數 | 說明 |
|---|---|
| `CDN_CODE` | 要查詢的頻道 cdn_code |
| `OFIII_CDI_TOKEN` | API 的 Bearer token |

`.env` 已被 `.gitignore` 排除,不會進 git。

## 使用

```bash
./epg-image-check.sh
```

執行後依提示輸入**節目名稱**(cdn_code 與 token 由 `.env` 讀取)。

範例:

```
$ ./epg-image-check.sh
請輸入節目名稱:三立1100整點新聞
找到 1 筆符合的節目:

title:     三立1100整點新聞
image:     https://p-cdnstatic.svc.litv.tv/pics/program/xxx_400x225.jpg
image1920: https://p-cdnstatic.svc.litv.tv/pics/xxx.jpg
image768:  https://p-cdnstatic.svc.litv.tv/pics/program/xxx_768x432.jpg
```

查無符合時,會列出當日所有節目 title 供對照:

```
查無符合節目名稱「XXX」的節目(當日共 26 個節目)。
當日所有節目 title:
  - 新台派上線
  - ...
```

## 行為說明

- **查詢範圍**:Asia/Taipei(UTC+8)今天 00:00 ~ 明天 00:00。
- **比對方式**:節目名稱做空白正規化後比對——去頭尾空白、連續空白(含全形空格 `　`)壓成單一半形空格,以容忍資料來源 title 帶多餘空格。符合者全部列出、不去重,輸出印原始 title。
- **API**:`GET https://cdi.ofiii.com/ppn_cdi/v3/content/epg/new_id/schedule/{CDN_CODE}?start_time=...&end_time=...`,帶 `Authorization: Bearer {OFIII_CDI_TOKEN}`。

## 錯誤處理

| 狀況 | 行為 |
|---|---|
| 缺 `curl` / `jq` | 報錯並提示安裝,`exit 1` |
| `.env` 未設 `CDN_CODE` 或 `OFIII_CDI_TOKEN` | 報錯指向 `.env`,`exit 1` |
| 節目名稱為空 | 報錯,`exit 1` |
| API 請求失敗(含 401 token 無效) | 報錯並印出 URL,`exit 1` |
| 回應非合法 JSON | 報錯,`exit 1` |
