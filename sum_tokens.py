import os
import re

# 日志目录
log_dir = "output/cJSON"

# 匹配行的正则表达式
pattern = re.compile(
    r"OpenAI Token Usage - Prompt:\s*(\d+),\s*Completion:\s*(\d+),\s*Total:\s*(\d+)"
)

# 累积计数
prompt_sum = 0
completion_sum = 0
total_sum = 0
match_count = 0

# 遍历日志目录中的所有 .log 文件
for filename in os.listdir(log_dir):
    if filename.endswith(".log"):
        filepath = os.path.join(log_dir, filename)
        with open(filepath, "r", encoding="utf-8", errors="ignore") as f:
            for line in f:
                match = pattern.search(line)
                if match:
                    prompt = int(match.group(1))
                    completion = int(match.group(2))
                    total = int(match.group(3))
                    prompt_sum += prompt
                    completion_sum += completion
                    total_sum += total
                    match_count += 1

# 输出结果
print(f"共匹配到 {match_count} 条 Token 使用记录：\n")
print(f"#Input Tokens (Prompt):     {prompt_sum}")
print(f"#Output Tokens (Completion): {completion_sum}")
print(f"#Tokens (Total):             {total_sum}")
