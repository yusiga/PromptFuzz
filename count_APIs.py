import clang.cindex
import os
import json
import csv

# ---------------- 配置 ----------------
# libclang 库路径，如果 Ubuntu 安装了 libclang-dev，一般不需要设置
# clang.cindex.Config.set_library_file("/usr/lib/llvm-14/lib/libclang.so")

# 脚本所在目录
BASE_DIR = os.path.expanduser("~/VSCodeProject/PromptFuzz")
# cJSON 源码头文件路径
CJSON_DIR = os.path.join(BASE_DIR, "output/build/cjson/include")
# 输出目录，用于保存 CSV/JSON
OUTPUT_DIR = os.path.join(BASE_DIR, "analysis_API_output")

os.makedirs(OUTPUT_DIR, exist_ok=True)

# ---------------- 函数 ----------------
from clang.cindex import Index, CursorKind, StorageClass

def analyze_library(lib_name, header_dir):
    headers = [os.path.join(header_dir, f) for f in os.listdir(header_dir) if f.endswith(".h")]

    public_apis = []
    helper_funcs = []

    index = Index.create()

    def visit(node):
        if node.kind == CursorKind.FUNCTION_DECL:
            # 静态函数认为是内部 helper
            if node.storage_class == StorageClass.STATIC:
                helper_funcs.append(node.spelling)
            else:
                public_apis.append(node.spelling)
        # 递归遍历子节点
        for c in node.get_children():
            visit(c)

    for header in headers:
        try:
            tu = index.parse(header, args=['-x', 'c', '-std=c11'])
            visit(tu.cursor)
        except Exception as e:
            print(f"[WARN] Failed to parse {header}: {e}")

    # 去重
    public_apis = sorted(list(set(public_apis)))
    helper_funcs = sorted(list(set(helper_funcs)))

    # 输出 JSON
    output_json = {
        "library": lib_name,
        "public_apis_count": len(public_apis),
        "helper_funcs_count": len(helper_funcs),
        "public_apis": public_apis,
        "helper_funcs": helper_funcs
    }

    json_file = os.path.join(OUTPUT_DIR, f"{lib_name}_functions.json")
    with open(json_file, "w") as f:
        json.dump(output_json, f, indent=2)

    # 输出 CSV
    csv_file = os.path.join(OUTPUT_DIR, f"{lib_name}_functions.csv")
    with open(csv_file, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["Type", "Function Name"])
        for fn in public_apis:
            writer.writerow(["Public API", fn])
        for fn in helper_funcs:
            writer.writerow(["Helper/Internal", fn])

    print(f"[INFO] {lib_name} analysis done. JSON: {json_file}, CSV: {csv_file}")
    print(f"       Public APIs: {len(public_apis)}, Helper/Internal: {len(helper_funcs)}")


# ---------------- 执行 ----------------
if __name__ == "__main__":
    analyze_library("cJSON", CJSON_DIR)