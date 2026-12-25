/*
 * ONNX Runtime 冒烟测试：加载一个最小模型，跑一次真实推理。
 * 用于验证 ORT 的 C API 在 Apple Silicon 上可正常加载、创建会话、执行运算。
 *
 * 编译（macOS）：
 *   clang -O2 -I <onnxruntime.framework>/Headers -F <framework 所在目录> \
 *         -framework onnxruntime -lc++ ort_smoke.c -o ort_smoke
 * 运行：
 *   ./ort_smoke tiny.onnx
 */
#include <stdio.h>
#include <stdlib.h>

#include "onnxruntime_c_api.h"

#define CK(expr)                                                          \
  do {                                                                    \
    OrtStatus* _st = (expr);                                              \
    if (_st != NULL) {                                                    \
      fprintf(stderr, "失败 [%s:%d] %s -> %s\n", __FILE__, __LINE__, #expr, \
              api->GetErrorMessage(_st));                                 \
      return 1;                                                           \
    }                                                                     \
  } while (0)

int main(int argc, char** argv) {
  if (argc < 2) {
    fprintf(stderr, "用法: %s <model.onnx>\n", argv[0]);
    return 2;
  }

  const OrtApiBase* base = OrtGetApiBase();
  printf("[1] ORT 运行时版本: %s\n", base->GetVersionString());
  printf("[2] 编译期 ORT_API_VERSION: %d\n", ORT_API_VERSION);

  const OrtApi* api = base->GetApi(ORT_API_VERSION);
  if (api == NULL) {
    fprintf(stderr, "拿不到 OrtApi，版本不匹配\n");
    return 1;
  }

  OrtEnv* env = NULL;
  OrtSessionOptions* opts = NULL;
  OrtSession* session = NULL;
  OrtMemoryInfo* mem = NULL;
  OrtAllocator* alloc = NULL;

  CK(api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "ort_smoke", &env));
  CK(api->CreateSessionOptions(&opts));
  CK(api->SetIntraOpNumThreads(opts, 2));
  CK(api->SetSessionGraphOptimizationLevel(opts, ORT_ENABLE_ALL));

  printf("[3] 加载模型: %s\n", argv[1]);
  CK(api->CreateSession(env, argv[1], opts, &session));

  size_t n_in = 0, n_out = 0;
  CK(api->SessionGetInputCount(session, &n_in));
  CK(api->SessionGetOutputCount(session, &n_out));
  printf("[4] 输入数=%zu 输出数=%zu\n", n_in, n_out);

  CK(api->GetAllocatorWithDefaultOptions(&alloc));

  char* in_name = NULL;
  char* out_name = NULL;
  CK(api->SessionGetInputName(session, 0, alloc, &in_name));
  CK(api->SessionGetOutputName(session, 0, alloc, &out_name));
  printf("[5] 输入名=%s 输出名=%s\n", in_name, out_name);

  /* 打印输入形状 */
  OrtTypeInfo* type_info = NULL;
  CK(api->SessionGetInputTypeInfo(session, 0, &type_info));
  const OrtTensorTypeAndShapeInfo* shape_info = NULL;
  CK(api->CastTypeInfoToTensorInfo(type_info, &shape_info));
  size_t dim_count = 0;
  CK(api->GetDimensionsCount(shape_info, &dim_count));
  int64_t dims[8] = {0};
  CK(api->GetDimensions(shape_info, dims, dim_count));
  printf("[6] 输入形状: [");
  for (size_t i = 0; i < dim_count; ++i) printf("%s%lld", i ? "," : "", (long long)dims[i]);
  printf("]\n");

  /* 构造输入数据：[1,2,3,4]，期望输出 [3,5,7,9] */
  float input_data[4] = {1.0f, 2.0f, 3.0f, 4.0f};
  const int64_t in_shape[2] = {1, 4};

  CK(api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mem));

  OrtValue* input_tensor = NULL;
  CK(api->CreateTensorWithDataAsOrtValue(
      mem, input_data, sizeof(input_data), in_shape, 2,
      ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &input_tensor));

  const char* input_names[1] = {in_name};
  const char* output_names[1] = {out_name};
  OrtValue* output_tensor = NULL;

  printf("[7] 执行推理...\n");
  CK(api->Run(session, NULL, input_names,
              (const OrtValue* const*)&input_tensor, 1, output_names, 1,
              &output_tensor));

  float* out_data = NULL;
  CK(api->GetTensorMutableData(output_tensor, (void**)&out_data));

  printf("[8] 输出: [%.2f, %.2f, %.2f, %.2f]\n", out_data[0], out_data[1],
         out_data[2], out_data[3]);

  int ok = (out_data[0] == 3.0f && out_data[1] == 5.0f && out_data[2] == 7.0f &&
            out_data[3] == 9.0f);
  printf("[9] 结果校验: %s\n", ok ? "通过（output = input*2+1）" : "不符合预期");

  /* shape_info 是 type_info 的子对象，由 type_info 释放，不能单独 Release */
  api->ReleaseTypeInfo(type_info);
  api->ReleaseValue(output_tensor);
  api->ReleaseValue(input_tensor);
  api->ReleaseMemoryInfo(mem);
  api->ReleaseSession(session);
  api->ReleaseSessionOptions(opts);
  api->ReleaseEnv(env);

  return ok ? 0 : 1;
}