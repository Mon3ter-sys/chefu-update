#!/usr/bin/env python3
"""生成一个最小的 ONNX 模型，用于验证 ORT 在 Apple 平台上的推理链路。

模型语义：output = input * 2 + 1
输入 "input": float32[1,4]
输出 "output": float32[1,4]
"""
import sys

import onnx
from onnx import TensorProto, helper

out_path = sys.argv[1] if len(sys.argv) > 1 else "tiny.onnx"

x = helper.make_tensor_value_info("input", TensorProto.FLOAT, [1, 4])
y = helper.make_tensor_value_info("output", TensorProto.FLOAT, [1, 4])

two = helper.make_tensor("two", TensorProto.FLOAT, [1], [2.0])
one = helper.make_tensor("one", TensorProto.FLOAT, [1], [1.0])

n_mul = helper.make_node("Mul", ["input", "two"], ["scaled"])
n_add = helper.make_node("Add", ["scaled", "one"], ["output"])

graph = helper.make_graph([n_mul, n_add], "tiny", [x], [y], [two, one])
model = helper.make_model(graph, opset_imports=[helper.make_opsetid("", 13)])
model.ir_version = 8

onnx.checker.check_model(model)
onnx.save(model, out_path)

print("已生成模型:", out_path)
print("输入 input[1,4] -> 输出 output[1,4]，语义 output = input*2+1")