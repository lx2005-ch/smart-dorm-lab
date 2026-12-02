import {
  CompareOp,
  ConflictInfo,
  DeviceChange,
  DeviceState,
  EngineResult,
  EnvState,
  ExecutionRecord,
  MetricKey,
  Rule,
  RuleAction,
  RuleCondition
} from './Types';

/** 规则校验失败时抛出，便于单元测试断言异常分支 */
export class RuleValidationError extends Error {
  readonly field: string;

  constructor(field: string, message: string) {
    super(message);
    this.name = 'RuleValidationError';
    this.field = field;
  }
}

/**
 * 规则引擎：纯函数式实现，不依赖任何 UI 或存储，便于单元测试。
 *
 * 执行语义：
 * 1. 只执行 enabled = true 的规则；
 * 2. 规则按 priority 从高到低排序，priority 相同时先创建者先执行（稳定顺序）；
 * 3. 同一台设备在同一轮执行中若被多条规则控制，先执行者生效，
 *    后执行者被跳过并写入冲突记录（即「优先级高者优先」）；
 * 4. 每条命中的规则都会产生一条带 seq 的记录，便于日志回看执行顺序。
 */
export class RuleEngine {

  /** 单条件判定 */
  static matchCondition(condition: RuleCondition, env: EnvState): boolean {
    let actual: number = 0;
    switch (condition.metric) {
      case MetricKey.TEMPERATURE:
        actual = env.temperature;
        break;
      case MetricKey.HUMIDITY:
        actual = env.humidity;
        break;
      case MetricKey.LIGHT:
        actual = env.light;
        break;
      default:
        throw new RuleValidationError('metric', '不支持的环境指标');
    }
    if (!Number.isFinite(actual) || !Number.isFinite(condition.threshold)) {
      throw new RuleValidationError('env', '环境数据或阈值不是有效数字');
    }
    return RuleEngine.compare(actual, condition.op, condition.threshold);
  }

  static compare(actual: number, op: CompareOp, threshold: number): boolean {
    switch (op) {
      case '>':
        return actual > threshold;
      case '>=':
        return actual >= threshold;
      case '<':
        return actual < threshold;
      case '<=':
        return actual <= threshold;
      case '==':
        return Math.abs(actual - threshold) < 0.001;
      default:
        throw new RuleValidationError('op', `不支持的比较运算符：${op}`);
    }
  }

  /** 规则是否被环境数据触发（多个条件为「与」关系） */
  static matchRule(rule: Rule, env: EnvState): boolean {
    if (rule.conditions === null || rule.conditions === undefined || rule.conditions.length === 0) {
      throw new RuleValidationError('conditions', `规则「${rule.name}」缺少触发条件`);
    }
    for (let i = 0; i < rule.conditions.length; i++) {
      if (!RuleEngine.matchCondition(rule.conditions[i], env)) {
        return false;
      }
    }
    return true;
  }

  /** 条件文本，用于日志展示 */
  static conditionText(rule: Rule): string {
    let text: string = '';
    for (let i = 0; i < rule.conditions.length; i++) {
      const c: RuleCondition = rule.conditions[i];
      if (i > 0) {
        text += ' 且 ';
      }
      text += `${RuleEngine.metricName(c.metric)} ${c.op} ${c.threshold}`;
    }
    return text;
  }

  private static metricName(metric: MetricKey): string {
    switch (metric) {
      case MetricKey.TEMPERATURE:
        return '温度';
      case MetricKey.HUMIDITY:
        return '湿度';
      case MetricKey.LIGHT:
        return '光照';
      default:
        return '指标';
    }
  }

  /** 规则排序：优先级降序，其次创建时间升序 */
  static sortRules(rules: Rule[]): Rule[] {
    const list: Rule[] = rules.slice();
    list.sort((a: Rule, b: Rule): number => {
      if (b.priority !== a.priority) {
        return b.priority - a.priority;
      }
      return a.createdAt - b.createdAt;
    });
    return list;
  }

  /**
   * 执行一轮规则。
   * @param env 当前模拟环境
   * @param rules 全部规则
   * @param devices 当前设备状态
   * @throws RuleValidationError 环境非法、规则结构非法、动作指向不存在的设备
   */
  static evaluate(env: EnvState, rules: Rule[], devices: DeviceState[]): EngineResult {
    RuleEngine.validateEnv(env);
    if (devices === null || devices === undefined || devices.length === 0) {
      throw new RuleValidationError('devices', '设备列表为空，无法执行联动');
    }

    const workDevices: DeviceState[] = [];
    for (let i = 0; i < devices.length; i++) {
      const d: DeviceState = devices[i];
      workDevices.push({
        id: d.id,
        name: d.name,
        type: d.type,
        on: d.on,
        level: d.level,
        updatedAt: d.updatedAt
      });
    }

    const sorted: Rule[] = RuleEngine.sortRules(rules);
    const claimedBy: Map<string, Rule> = new Map<string, Rule>();
    const records: ExecutionRecord[] = [];
    const conflicts: ConflictInfo[] = [];
    const now: number = Date.now();
    let seq: number = 0;
    let matchedCount: number = 0;

    for (let i = 0; i < sorted.length; i++) {
      const rule: Rule = sorted[i];
      if (!rule.enabled) {
        continue;
      }
      if (!RuleEngine.matchRule(rule, env)) {
        continue;
      }
      matchedCount++;
      seq++;
      const changes: DeviceChange[] = [];
      let skipped: boolean = false;
      let skipReason: string = '';
      let conflictWith: string = '';

      for (let a = 0; a < rule.actions.length; a++) {
        const action: RuleAction = rule.actions[a];
        const target: DeviceState | undefined = RuleEngine.findDevice(workDevices, action.deviceId);
        if (target === undefined) {
          throw new RuleValidationError('action.deviceId', `规则「${rule.name}」动作指向不存在的设备：${action.deviceId}`);
        }
        const owner: Rule | undefined = claimedBy.get(action.deviceId);
        if (owner !== undefined && owner.id !== rule.id) {
          skipped = true;
          skipReason = `设备「${target.name}」已被更高优先级规则「${owner.name}」控制，本次动作跳过`;
          conflictWith = owner.id;
          conflicts.push({
            deviceId: action.deviceId,
            deviceName: target.name,
            winnerRuleId: owner.id,
            winnerRuleName: owner.name,
            loserRuleId: rule.id,
            loserRuleName: rule.name,
            resolution: '按 priority 保留高优先级规则的控制结果，低优先级动作被跳过'
          });
          continue;
        }
        claimedBy.set(action.deviceId, rule);
        if (target.on !== action.targetOn || target.level !== action.targetLevel) {
          changes.push({
            deviceId: target.id,
            deviceName: target.name,
            fromOn: target.on,
            toOn: action.targetOn,
            fromLevel: target.level,
            toLevel: action.targetLevel
          });
        }
        target.on = action.targetOn;
        target.level = action.targetLevel;
        target.updatedAt = now;
      }

      records.push({
        seq: seq,
        ruleId: rule.id,
        ruleName: rule.name,
        priority: rule.priority,
        timestamp: now,
        conditionText: RuleEngine.conditionText(rule),
        changes: changes,
        skipped: skipped,
        skipReason: skipReason,
        conflictWithRuleId: conflictWith
      });
    }

    return {
      records: records,
      devices: workDevices,
      conflicts: conflicts,
      matchedCount: matchedCount
    };
  }

  private static findDevice(devices: DeviceState[], id: string): DeviceState | undefined {
    for (let i = 0; i < devices.length; i++) {
      if (devices[i].id === id) {
        return devices[i];
      }
    }
    return undefined;
  }

  static validateEnv(env: EnvState): void {
    if (env === null || env === undefined) {
      throw new RuleValidationError('env', '环境数据为空');
    }
    if (!Number.isFinite(env.temperature) || !Number.isFinite(env.humidity) || !Number.isFinite(env.light)) {
      throw new RuleValidationError('env', '环境数据存在非法数字');
    }
    if (env.humidity < 0 || env.humidity > 100) {
      throw new RuleValidationError('env.humidity', '湿度应在 0-100 之间');
    }
    if (env.light < 0 || env.light > 100) {
      throw new RuleValidationError('env.light', '光照应在 0-100 之间');
    }
  }
}
