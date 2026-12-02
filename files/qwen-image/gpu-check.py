import json
import os

import torch

if not torch.version.hip or not torch.cuda.is_available():
    raise SystemExit(
        "ROCm GPU unavailable; check /dev/kfd and the render device permissions."
    )
props = torch.cuda.get_device_properties(0)
if props.gcnArchName.split(":")[0] != "gfx1100":
    raise SystemExit(
        f"Expected gfx1100, got {props.gcnArchName}; select the intended render node."
    )
a = torch.randint(-7, 8, (64, 128), device="cuda", dtype=torch.int8)
b = torch.randint(-7, 8, (128, 64), device="cuda", dtype=torch.int8)
actual = torch._int_mm(a, b)
expected = a.cpu().int() @ b.cpu().int()
torch.testing.assert_close(actual.cpu(), expected, rtol=0, atol=0)
x = torch.ones((64, 64), device="cuda", dtype=torch.bfloat16)
torch.testing.assert_close(x @ x, x * 64)
import comfy_kitchen as kitchen
from comfy_kitchen.backends import hip

status = kitchen.list_backends()["hip"]
if not status["available"] or "int8_linear" not in status["capabilities"]:
    raise SystemExit(f"HIP INT8 backend unavailable: {status}")
inputs = torch.randn(4, 256, device="cuda", dtype=torch.bfloat16)
weights = torch.randn(64, 256, device="cuda", dtype=torch.bfloat16)
quantized, scale = hip.quantize_int8_convrot_weight(weights, group_size=256)
arguments = dict(
    x=inputs,
    weight=quantized,
    weight_scale=scale,
    out_dtype=inputs.dtype,
    convrot=True,
    convrot_groupsize=256,
)
implementation = kitchen.registry.get_implementation(
    "int8_linear", backend="hip", kwargs=arguments
)
assert implementation.__module__ == "comfy_kitchen.backends.hip"
result = implementation(**arguments)
assert result.shape == (4, 64) and torch.isfinite(result).all()
print("HIP ConvRot INT8: ok")
torch.cuda.synchronize()
print(
    json.dumps(
        {
            "torch": torch.__version__,
            "rocm": torch.version.hip,
            "gpu": props.name,
            "arch": props.gcnArchName,
            "vram": props.total_memory,
            "uid": os.getuid(),
            "bf16_matmul": "ok",
            "int8_matmul": "ok",
        }
    )
)
