# -*- coding: utf-8 -*-
"""buglist 的假数据预览脚本（不访问 Bugzilla，不读写真实 cache/state/ack）。

输出协议与 bugzilla_rainmeter.py 相同：
  @status|<时间>|<失败源>|<失败提示>
  @title|<标题>
  <url>|<显示文本>
"""
import io
import os
import sys
import time

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PREVIEW_CACHE = os.path.join(SCRIPT_DIR, "preview_cache.txt")

# 故意覆盖 NeedInfo / Assigned / RootCaused / NEW 几种状态，用来看颜色和排版。
FAKE_BUGS = [
    ("[U]", 900101, "[R2][LTE] PRACH 未发出，需补 log", "NeedInfo"),
    ("[U]", 900102, "[YB3][NR] 吞吐率抖动，待确认 RF 配置", "NeedInfo"),
    ("[BZ]", 900203, "[YB3] AGC 1504 断言复现，待定位", "Assigned"),
    ("[U]", 900104, "[R2] PSRAM 首搜异常，待验证", "Assigned"),
    ("[U]", 900105, "[YB3] TMU TCC10 排帧冲突待验证", "RootCaused"),
    ("[U]", 900106, "[IM5101][RF] TX 功率校准超差，待分析", "NEW"),
]


def build_lines():
    rows = []
    for tag, bug_id, summary, status in FAKE_BUGS:
        url = "https://example.invalid/buglist/%d" % bug_id
        rows.append("%s|%s%d-%s (%s)" % (url, tag, bug_id, summary, status))
    status_line = "@status|%s||失败:" % time.strftime("%m-%d %H:%M")
    title_line = "@title|Bugzilla · 待办 %d" % len(rows)
    return [status_line, title_line] + rows


def main():
    text = "\n".join(build_lines())
    try:
        with open(PREVIEW_CACHE, "w", encoding="mbcs", errors="replace") as handle:
            handle.write(text)
    except Exception:
        pass
    print(text)


if __name__ == "__main__":
    main()
