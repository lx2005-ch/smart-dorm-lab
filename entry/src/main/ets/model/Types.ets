/**
 * 联动实验室 — 业务数据模型
 * 所有结构均为可 JSON 序列化的纯数据，便于 Preferences 持久化。
 */

/** 可控制设备类型（共 4 类） */
export enum DeviceType {
  LIGHT = 'light',
  AIR_CONDITIONER = 'ac',
  CURTAIN = 'curtain',
  HUMIDIFIER = 'humidifier'
}

/** 设备类型展示名 */
export function deviceTypeLabel(type: DeviceType): string {
  switch (type) {
    case DeviceType.LIGHT:
      return '照明灯';
    case DeviceType.AIR_CONDITIONER:
      return '空调';
    case DeviceType.CURTAIN:
      return '窗帘';
    case DeviceType.HUMIDIFIER:
      return '加湿器';
    default:
      return '未知设备';
  }
}

/** 设备运行状态 */
export interface DeviceState {
  id: string;
  name: string;
  type: DeviceType;
  on: boolean;
  /** 0-100，灯=亮度，空调=目标温度档位，加湿器=雾量，窗帘=开合百分比 */
  level: number;
  updatedAt: number;
}

/** 可调整的模拟环境数据（共 3 项） */
export enum MetricKey {
  TEMPERATURE = 'temperature',
  HUMIDITY = 'humidity',
  LIGHT = 'light'
}

export function metricLabel(metric: MetricKey): string {
  switch (metric) {
    case MetricKey.TEMPERATURE:
      return '温度';
    case MetricKey.HUMIDITY:
      return '湿度';
    case MetricKey.LIGHT:
      return '光照';
    default:
      return '未知指标';
  }
}

export interface EnvState {
  temperature: number;
  humidity: number;
  light: number;
}

/** 比较运算符 */
export type CompareOp = '>' | '>=' | '<' | '<=' | '==';

/** 规则条件：一个条件作用于一项环境指标 */
export interface RuleCondition {
  metric: MetricKey;
  op: CompareOp;
  threshold: number;
}

/** 规则动作：把某台设备设置为目标状态 */
export interface RuleAction {
  deviceId: string;
  targetOn: boolean;
  targetLevel: number;
}

/** 联动规则 */
export interface Rule {
  id: string;
  name: string;
  enabled: boolean;
  /** 数值越大优先级越高，冲突时高优先级规则的控制结果被保留 */
  priority: number;
  /** 多个条件之间为「与」关系，必须全部满足才触发 */
  conditions: RuleCondition[];
  actions: RuleAction[];
  createdAt: number;
}

/** 单台设备在一次规则执行中的变化 */
export interface DeviceChange {
  deviceId: string;
  deviceName: string;
  fromOn: boolean;
  toOn: boolean;
  fromLevel: number;
  toLevel: number;
}

/** 一条规则触发记录（含执行顺序） */
export interface ExecutionRecord {
  seq: number;
  ruleId: string;
  ruleName: string;
  priority: number;
  timestamp: number;
  conditionText: string;
  changes: DeviceChange[];
  /** true 表示命中条件但因冲突被跳过 */
  skipped: boolean;
  skipReason: string;
  conflictWithRuleId: string;
}

/** 冲突说明 */
export interface ConflictInfo {
  deviceId: string;
  deviceName: string;
  winnerRuleId: string;
  winnerRuleName: string;
  loserRuleId: string;
  loserRuleName: string;
  resolution: string;
}

/** 规则引擎一次执行的结果 */
export interface EngineResult {
  records: ExecutionRecord[];
  devices: DeviceState[];
  conflicts: ConflictInfo[];
  matchedCount: number;
}

/** 已保存的完整快照（持久化用） */
export interface AppSnapshot {
  version: number;
  env: EnvState;
  devices: DeviceState[];
  rules: Rule[];
  records: ExecutionRecord[];
  savedAt: number;
}
