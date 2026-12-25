#ifndef PLATE_CORE_H
#define PLATE_CORE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// 校验结果码
typedef enum {
    PLATE_OK            = 0,
    PLATE_ERR_LENGTH    = 1,  ///< 长度不对（普通车牌 7 位字符，新能源 8 位）
    PLATE_ERR_PROVINCE  = 2,  ///< 首位不是合法省份汉字
    PLATE_ERR_CHARSET   = 3,  ///< 含非法字符（如 I、O）
    PLATE_ERR_ENCODING  = 4   ///< 不是合法 UTF-8
} plate_result;

/// 详细校验，返回 plate_result
/// plate: UTF-8 字符串，不需要以 \0 结尾，长度由 len 给出
int plate_check_detail(const char *plate, size_t len);

/// 便捷接口：合法返回 1，否则返回 0
int plate_validate(const char *plate, size_t len);

/// 多帧投票置信度：yes 票数 / 总票数，返回 0.0 ~ 1.0
double plate_vote_confidence(int yes_votes, int total_votes);

/// 把车牌中的易混字符归一化（O->0, I->1），写回 out（容量至少 len+1）
/// 返回写入长度；容量不足返回 -1
int plate_normalize(const char *plate, size_t len, char *out, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif /* PLATE_CORE_H */