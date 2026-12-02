# 软件需求说明书 内容大纲（联动实验室）

1. 引言
   1.1 编写目的
   1.2 项目范围
   1.3 术语与缩略语
2. 系统概述
   2.1 建设目标
   2.2 用户与使用场景
   2.3 运行环境
3. 功能需求（FR-01 设备控制、FR-02 环境模拟、FR-03 规则管理、FR-04 规则引擎、FR-05 冲突处理、FR-06 执行日志、FR-07 持久化恢复、FR-08 场景演练）
4. 系统模块划分与相互关系（模块职责表 + 依赖关系说明）
5. 数据模型（DeviceState / EnvState / Rule / RuleCondition / RuleAction / ExecutionRecord / ConflictInfo / AppSnapshot）
6. 接口定义（RuleEngine.evaluate、matchRule、sortRules、StorageService.init/save/load/clear、页面与模块交互）
7. 核心业务规则（条件「与」判定、优先级排序、冲突跳过、执行顺序编号）
8. 非功能需求（性能、可靠性、可维护性、可测试性）
9. 测试方案（10 条自动化用例：正常/边界/异常 + 手工验证流程）
10. 验收方式（验收标准、演示脚本、交付清单）
11. 项目分工与提交约定（独立完成、GitHub 账号与仓库、提交粒度）
