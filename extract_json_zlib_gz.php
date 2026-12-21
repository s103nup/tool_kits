<?php

declare(strict_types=1);

/**
 * 取得 CLI 參數。
 *
 * @param array<int, string> $argv
 * @return array{inputPath: string, outputPath: string}
 */
function parseArguments(array $argv): array
{
    if (count($argv) < 2 || count($argv) > 3) {
        throw new InvalidArgumentException(
            "用法: php extract_json_zlib_gz.php <輸入檔案路徑> [輸出檔案路徑]"
        );
    }

    $inputPath = $argv[1];

    if (!is_file($inputPath)) {
        throw new InvalidArgumentException("找不到輸入檔案: {$inputPath}");
    }

    if (!is_readable($inputPath)) {
        throw new InvalidArgumentException("輸入檔案不可讀取: {$inputPath}");
    }

    $outputPath = $argv[2] ?? buildDefaultOutputPath($inputPath);

    return [
        'inputPath' => $inputPath,
        'outputPath' => $outputPath,
    ];
}

/**
 * 建立預設輸出路徑。
 */
function buildDefaultOutputPath(string $inputPath): string
{
    if (str_ends_with($inputPath, '.json.zlib.gz')) {
        return substr($inputPath, 0, -strlen('.json.zlib.gz')) . '.pretty.json';
    }

    if (str_ends_with($inputPath, '.gz')) {
        return substr($inputPath, 0, -strlen('.gz')) . '.pretty.json';
    }

    return $inputPath . '.pretty.json';
}

/**
 * 依序嘗試解出 gzip 後的 zlib 內容。
 */
function decodeCompressedJson(string $binary): string
{
    $gzipDecoded = gzdecode($binary);

    if ($gzipDecoded === false) {
        throw new RuntimeException('gzip 解壓失敗，請確認檔案為有效的 .gz 格式。');
    }

    $zlibDecoded = zlib_decode($gzipDecoded);

    if ($zlibDecoded !== false) {
        return $zlibDecoded;
    }

    $zlibDecoded = @gzuncompress($gzipDecoded);

    if ($zlibDecoded !== false) {
        return $zlibDecoded;
    }

    $zlibDecoded = @gzinflate($gzipDecoded);

    if ($zlibDecoded !== false) {
        return $zlibDecoded;
    }

    throw new RuntimeException('zlib 解壓失敗，請確認 gzip 內容是否為 zlib 壓縮資料。');
}

/**
 * 將 JSON 字串 prettify。
 */
function prettifyJson(string $json): string
{
    $data = json_decode($json, true, 512, JSON_THROW_ON_ERROR);

    return json_encode(
        $data,
        JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR
    ) . PHP_EOL;
}

/**
 * 主流程。
 *
 * @param array<int, string> $argv
 */
function main(array $argv): int
{
    try {
        $arguments = parseArguments($argv);

        $binary = file_get_contents($arguments['inputPath']);

        if ($binary === false) {
            throw new RuntimeException("讀取檔案失敗: {$arguments['inputPath']}");
        }

        $json = decodeCompressedJson($binary);
        $prettyJson = prettifyJson($json);

        $writtenBytes = file_put_contents($arguments['outputPath'], $prettyJson);

        if ($writtenBytes === false) {
            throw new RuntimeException("寫入檔案失敗: {$arguments['outputPath']}");
        }

        fwrite(STDOUT, "完成: {$arguments['outputPath']}\n");

        return 0;
    } catch (Throwable $throwable) {
        fwrite(STDERR, "錯誤: {$throwable->getMessage()}\n");

        return 1;
    }
}

exit(main($argv));