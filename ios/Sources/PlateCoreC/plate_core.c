#include "plate_core.h"
#include <string.h>
#include <stdint.h>

/* 合法省份汉字（UTF-8 三字节序列的首字节集合 + 完整序列表） */
static const char *k_provinces[] = {
    "京", "津", "沪", "渝", "冀", "豫", "云", "辽", "黑", "湘",
    "皖", "鲁", "新", "苏", "浙", "赣", "鄂", "桂", "甘", "晋",
    "蒙", "陕", "吉", "闽", "贵", "粤", "青", "藏", "川", "宁",
    "琼", "使", "领", "警", "学", "挂", "港", "澳"
};
static const size_t k_province_count = sizeof(k_provinces) / sizeof(k_provinces[0]);

/* 判断从 p 开始是否是合法 UTF-8 字符，返回字节数，非法返回 0 */
static size_t utf8_char_len(const unsigned char *p, size_t remain)
{
    if (remain == 0) return 0;
    unsigned char c = p[0];
    if (c < 0x80) return 1;
    if ((c & 0xE0) == 0xC0 && remain >= 2) return 2;
    if ((c & 0xF0) == 0xE0 && remain >= 3) return 3;
    if ((c & 0xF8) == 0xF0 && remain >= 4) return 4;
    return 0;
}

/* 剩余部分是否为合法车牌字符（大写字母/数字，排除 I、O） */
static int tail_charset_ok(const unsigned char *p, size_t n)
{
    for (size_t i = 0; i < n; i++) {
        unsigned char c = p[i];
        if (c >= '0' && c <= '9') continue;
        if (c >= 'A' && c <= 'Z') {
            if (c == 'I' || c == 'O') return 0;
            continue;
        }
        return 0;
    }
    return 1;
}

int plate_check_detail(const char *plate, size_t len)
{
    if (!plate || len == 0) return PLATE_ERR_LENGTH;

    const unsigned char *p = (const unsigned char *)plate;

    /* 第一个字符必须是三字节汉字 */
    size_t first_len = utf8_char_len(p, len);
    if (first_len == 0) return PLATE_ERR_ENCODING;
    if (first_len != 3) return PLATE_ERR_PROVINCE;

    int matched = 0;
    for (size_t i = 0; i < k_province_count; i++) {
        if (strlen(k_provinces[i]) == first_len &&
            memcmp(p, k_provinces[i], first_len) == 0) {
            matched = 1;
            break;
        }
    }
    if (!matched) return PLATE_ERR_PROVINCE;

    size_t tail = len - first_len;
    /* 普通 6 位 + 新能源 7 位 */
    if (tail != 6 && tail != 7) return PLATE_ERR_LENGTH;

    if (!tail_charset_ok(p + first_len, tail)) return PLATE_ERR_CHARSET;

    return PLATE_OK;
}

int plate_validate(const char *plate, size_t len)
{
    return plate_check_detail(plate, len) == PLATE_OK ? 1 : 0;
}

double plate_vote_confidence(int yes_votes, int total_votes)
{
    if (total_votes <= 0) return 0.0;
    if (yes_votes <= 0) return 0.0;
    if (yes_votes > total_votes) yes_votes = total_votes;
    return (double)yes_votes / (double)total_votes;
}

int plate_normalize(const char *plate, size_t len, char *out, size_t out_cap)
{
    if (!plate || !out) return -1;
    if (out_cap < len + 1) return -1;

    for (size_t i = 0; i < len; i++) {
        char c = plate[i];
        if (c == 'O') c = '0';
        else if (c == 'I') c = '1';
        out[i] = c;
    }
    out[len] = '\0';
    return (int)len;
}