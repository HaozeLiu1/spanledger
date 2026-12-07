# SpanLedger

SpanLedger 是一个纯 MoonBit 的断点续传基础库。下载器可以用它回答三个问题：哪些字节已落盘？进程重启后，保存的进度还属于当前文件吗？下一批要取哪些分片？只需 MoonBit 工具链即可在本机复现全部示例。

## 运行示例

在仓库根目录运行以下命令。项目验证使用 MoonBit `1.0.0-rc1+3c0520448`。

```sh
moon run examples
moon check
moon build
moon test
moon test --target js
```

| 示例 | 初始情况 | 可核对的输出 |
| --- | --- | --- |
| 下载器重启 | 16 字节输入，先写入 `[8,12)`、`[0,4)`，再重复第一片 | 确认 8 字节。版本从 v1 变为 v2 时拒绝快照。恢复 v1 只补 8 字节，重组后逐字节相同 |
| 固件写入确认 | 共三页，每页 4 字节，首页和末页已经写入 | 下一次请求恰好是中间页 `[4,8)`，确认后完成 |
| 离线缓存 | 缓存持有 `[0,5)` 和 `[9,14)`，读取 `[3,11)` | 唯一缺口是 `[5,9)` |

## 接入自己的模块

在同一 MoonBit 工作区中可以直接引用本模块。使用仓库中的源码时，在应用的 `moon.mod` 中声明依赖 `import { "HaozeLiu1/spanledger@0.1.0" }`，再把应用和本库纳入同一个 `moon.work`。以下示例只在测试中调用库，因此在应用的 `moon.pkg` 中为测试导入两个包。应用代码也要调用库时，去掉 `for "test"` 即可。

```moonbit
import {
  "HaozeLiu1/spanledger" @spans,
  "HaozeLiu1/spanledger/transfer",
} for "test"
```

把下面的测试放进应用包的 `resume_test.mbt`，运行 `moon test`。区间左闭右开，两端都是非负的 64 位整数。

```moonbit
test "resume only the missing bytes" {
  let received = @transfer.ResumePlan::new(12)
    .record(@spans.Span::new(4, 8))
  let saved = received.encode_checkpoint(object_key="tiles.bin", version="rev4")
  let resumed = @transfer.ResumePlan::decode_checkpoint(
    saved, object_key="tiles.bin", version="rev4", total_bytes=12,
  )
  assert_eq(resumed.next_requests(max_chunk=4, max_requests=2),
    [@spans.Span::new(0, 4), @spans.Span::new(8, 12)])
}
```

调用方在成功持久化每个片段后才调用 `record`，并保存返回的新计划。下一次请求始终由已确认的字节决定。同时发起多个下载时，由调用方协调在途请求。恢复前从数据源取得当前对象的标识、不可变版本及长度，连同快照一起传给 `decode_checkpoint`。如果校验和失败，可用 `invalidate` 撤销损坏范围的确认记录。

## 数据结构与限制

`SpanSet` 用有序数组保存互不重叠的区间，相邻区间会合并。若当前有 n 段，单次增加、删除或统计总长度需要 O(n) 时间。点查询使用二分查找，耗时 O(log n)。查询窗口缺口时也从二分查找开始，之后只遍历该窗口内有关的区间。`next_requests` 达到调用方设置的请求数即停止，超大的稀疏文件也可只规划下一片。大量互不相邻的单字节写入会产生线性复制开销。

检查点包含格式版本、对象键、对象版本、总长度和确认区间。大小与偏移使用十进制字符串，使 JavaScript 消费方也能准确表示大于 2⁵³ 的值。解码器线性验证已排序的规范区间并拒绝损坏的结构。对象身份由调用方与数据源核实，字节完整性由调用方校验。空文件一开始即为完成，单个记录区间必须非空。

## 验证、来源与许可

测试包含 64 种六字节初始覆盖情况、每个可能新增区间和每个查询窗口，共核对 28,224 组缺口查询。其他用例覆盖损坏快照、版本变更、校验失败后的局部重试和 Int64 上界。可以在 [测试源码](coverage_oracle_test.mbt) 和 [可运行示例](examples/main.mbt) 中查看输入与断言。

本库独立实现，运行时依赖为 MoonBit 标准库。生态调研中，[moon-http-range](https://mooncakes.io/docs/hjn0123/moon-http-range) 提供 HTTP 区间处理，[tus-core](https://mooncakes.io/docs/JSJ222/tus-core) 提供 tus 协议核心逻辑。SpanLedger 提供由客户端维护的稀疏确认记录、版本绑定的恢复和带预算的补片规划。

Codex 参与了选题调研、接口设计、代码实现、自动化测试和文档编写。分片传输的演示为本地模拟，使用固定输入和可重复的测试断言。项目采用 [MIT 许可证](LICENSE)。
