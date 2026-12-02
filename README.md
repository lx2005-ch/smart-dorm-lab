# 联动实验室 · 智能宿舍自动化规则编排 App

基于 HarmonyOS（ArkTS + ArkUI）实现的智能宿舍自动化联动应用：用户自定义「满足条件时执行设备动作」的规则，在 Mock 环境中模拟运行，观察设备联动、冲突处理与执行日志，所有数据本地持久化。

- 选题：主题三「联动实验室」
- 仓库：https://github.com/lx2005-ch/smart-dorm-lab
- 作者：李翔（lx2005-ch）

## 功能清单

| 能力 | 说明 |
|---|---|
| 4 类可控设备 | 照明灯、空调、电动窗帘、加湿器，各自带开关与 0-100 档位 |
| 3 项模拟环境数据 | 温度、湿度、光照，滑杆实时调整；内置「炎热干燥」「阴冷潮湿」两组场景 |
| 规则管理 | 新增、修改优先级、启用/停用、删除；内置 4 条示例规则（含 2 条双条件规则） |
| 规则引擎 | 按优先级从高到低执行，条件为「与」关系；记录触发条件、设备变化、执行顺序（seq） |
| 冲突处理 | 同一设备被多条规则控制时保留高优先级结果，低优先级动作跳过并写入冲突日志 |
| 执行日志 | 展示每轮触发的规则、条件文本、设备状态变化、冲突原因与时间 |
| 数据持久化 | Preferences 保存环境、设备、规则与日志快照，杀进程后重启自动恢复 |
| 自动化测试 | 10 条 Hypium 用例，覆盖正常、边界、异常与冲突排序 |

## 开发环境

- DevEco Studio 26.0.1.450（HarmonyOS SDK API 26，版本 26.0.1）
- 语言：ArkTS / ArkUI（Stage 模型）
- 测试框架：@ohos/hypium 1.0.29
- 运行设备：Phone / Tablet / 2in1 模拟器或真机

## 目录结构

```
smart-dorm-lab/
├── AppScope/                       # 应用级配置与图标
├── entry/src/main/ets/
│   ├── entryability/EntryAbility.ets
│   ├── model/Types.ets             # 数据模型（设备、环境、规则、日志）
│   ├── model/RuleEngine.ets        # 规则引擎（条件判定、排序、冲突处理）
│   ├── service/StorageService.ets  # Preferences 持久化 + 默认数据
│   └── pages/Index.ets             # 主界面（环境/规则/设备/日志 四个页签）
├── entry/src/ohosTest/ets/test/    # 自动化测试
├── docs/                           # 需求说明书等文档
└── build-profile.json5
```

## 运行方法

1. 用 DevEco Studio 打开工程根目录 `smart-dorm-lab`
2. 等待 Sync 完成（会自动拉取 hvigor、hypium 依赖）
3. 选择 `entry` 模块，签名方式选 Automatic（或使用本地调试签名）
4. 启动模拟器或连接真机，点击 Run 运行

运行后的基本流程：**环境页调整温湿度光照 → 点「运行规则」→ 设备页看状态变化 → 日志页看执行顺序与冲突 → 退出应用再进入，状态自动恢复**。

## 自动化测试

测试文件：`entry/src/ohosTest/ets/test/RuleEngine.test.ets`

| # | 用例 | 类型 | 预期 |
|---|---|---|---|
| 1 | normal_single_condition_triggers | 正常 | 光照 8% 触发开灯，灯开、档位 80 |
| 2 | normal_two_conditions_all_match | 正常 | 光照 70% 且 30℃ 触发关窗帘 |
| 3 | boundary_two_conditions_partial_match | 边界 | 仅光照满足，规则不触发 |
| 4 | boundary_threshold_equal_value | 边界 | 阈值相等时 `>` 不触发、`>=` 触发 |
| 5 | exception_rule_without_conditions | 异常 | 抛 RuleValidationError(field=conditions) |
| 6 | exception_env_humidity_out_of_range | 异常 | 湿度 120 越界，拒绝执行 |
| 7 | exception_action_target_missing_device | 异常 | 动作指向不存在设备，抛错 |
| 8 | conflict_lower_priority_skipped | 正常+冲突 | 高优先级保留，低优先级跳过并记录冲突 |
| 9 | disabled_rule_not_executed | 边界 | 禁用规则不执行 |
| 10 | order_sort_by_priority_then_created | 排序 | 优先级降序、同优先级按创建时间升序 |

运行方式：DevEco Studio 中右键 `RuleEngine.test.ets` → Run 'RuleEngineTest'，或在 ohosTest 模块上执行测试。

## 截图

> 运行录屏与界面截图见 `docs/screenshots/`（提交前补充环境页、规则页、日志页各一张）。

## 说明

- 数据全部为本地 Mock，不依赖真实硬件与云平台。
- 规则引擎为纯函数实现，不依赖 UI，因此可以被单元测试直接覆盖。
