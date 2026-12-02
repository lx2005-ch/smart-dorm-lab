import { describe, expect, it } from '@ohos/hypium';
import { RuleEngine, RuleValidationError } from '../../../main/ets/model/RuleEngine';
import {
  DeviceState,
  DeviceType,
  EnvState,
  ExecutionRecord,
  MetricKey,
  Rule,
  RuleCondition
} from '../../../main/ets/model/Types';

function baseDevices(): DeviceState[] {
  return [
    { id: 'dev_light', name: '主照明灯', type: DeviceType.LIGHT, on: false, level: 30, updatedAt: 0 },
    { id: 'dev_ac', name: '宿舍空调', type: DeviceType.AIR_CONDITIONER, on: false, level: 26, updatedAt: 0 },
    { id: 'dev_curtain', name: '电动窗帘', type: DeviceType.CURTAIN, on: true, level: 100, updatedAt: 0 },
    { id: 'dev_humidifier', name: '加湿器', type: DeviceType.HUMIDIFIER, on: false, level: 40, updatedAt: 0 }
  ];
}

function cond(metric: MetricKey, op: string, threshold: number): RuleCondition {
  return { metric: metric, op: op as '>' | '>=' | '<' | '<=' | '==', threshold: threshold };
}

function makeRule(id: string, name: string, priority: number, conditions: RuleCondition[],
                  deviceId: string, targetOn: boolean, targetLevel: number): Rule {
  return {
    id: id,
    name: name,
    enabled: true,
    priority: priority,
    conditions: conditions,
    actions: [{ deviceId: deviceId, targetOn: targetOn, targetLevel: targetLevel }],
    createdAt: 1700000000
  };
}

export default function ruleEngineTest() {
  describe('RuleEngineTest', () => {

    // 用例 1（正常）：单条件命中，开灯动作生效
    it('normal_single_condition_triggers', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 45, light: 8 };
      const rules: Rule[] = [makeRule('r1', '光线不足自动开灯', 60,
        [cond(MetricKey.LIGHT, '<', 20)], 'dev_light', true, 80)];
      const result = RuleEngine.evaluate(env, rules, baseDevices());
      expect(result.matchedCount).assertEqual(1);
      expect(result.records.length).assertEqual(1);
      expect(result.records[0].seq).assertEqual(1);
      expect(result.devices[0].on).assertTrue();
      expect(result.devices[0].level).assertEqual(80);
    });

    // 用例 2（正常）：双条件规则同时满足才触发
    it('normal_two_conditions_all_match', 0, () => {
      const env: EnvState = { temperature: 30, humidity: 40, light: 70 };
      const rules: Rule[] = [makeRule('r2', '强光且高温关窗帘', 70,
        [cond(MetricKey.LIGHT, '>=', 60), cond(MetricKey.TEMPERATURE, '>', 28)],
        'dev_curtain', false, 0)];
      const result = RuleEngine.evaluate(env, rules, baseDevices());
      expect(result.matchedCount).assertEqual(1);
      expect(result.devices[2].on).assertFalse();
      expect(result.devices[2].level).assertEqual(0);
    });

    // 用例 3（边界）：双条件只满足一个，规则不触发
    it('boundary_two_conditions_partial_match', 0, () => {
      const env: EnvState = { temperature: 25, humidity: 40, light: 70 };
      const rules: Rule[] = [makeRule('r3', '强光且高温关窗帘', 70,
        [cond(MetricKey.LIGHT, '>=', 60), cond(MetricKey.TEMPERATURE, '>', 28)],
        'dev_curtain', false, 0)];
      const result = RuleEngine.evaluate(env, rules, baseDevices());
      expect(result.matchedCount).assertEqual(0);
      expect(result.records.length).assertEqual(0);
      expect(result.devices[2].on).assertTrue();
    });

    // 用例 4（边界）：阈值相等时严格比较符不触发，非严格比较符触发
    it('boundary_threshold_equal_value', 0, () => {
      const env: EnvState = { temperature: 28, humidity: 35, light: 60 };
      const strictRule: Rule = makeRule('r4', '高温开空调', 80,
        [cond(MetricKey.TEMPERATURE, '>', 28)], 'dev_ac', true, 24);
      const looseRule: Rule = makeRule('r5', '光照达标关窗帘', 50,
        [cond(MetricKey.LIGHT, '>=', 60)], 'dev_curtain', false, 0);
      const result = RuleEngine.evaluate(env, [strictRule, looseRule], baseDevices());
      expect(RuleEngine.matchCondition(cond(MetricKey.TEMPERATURE, '>', 28), env)).assertFalse();
      expect(RuleEngine.matchCondition(cond(MetricKey.LIGHT, '>=', 60), env)).assertTrue();
      expect(result.matchedCount).assertEqual(1);
    });

    // 用例 5（异常）：规则缺少触发条件时抛出校验错误
    it('exception_rule_without_conditions', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 45, light: 30 };
      const badRule: Rule = makeRule('r6', '空条件规则', 10, [], 'dev_light', true, 50);
      let caught: boolean = false;
      let field: string = '';
      try {
        RuleEngine.evaluate(env, [badRule], baseDevices());
      } catch (err) {
        caught = true;
        field = (err as RuleValidationError).field;
      }
      expect(caught).assertTrue();
      expect(field).assertEqual('conditions');
    });

    // 用例 6（异常）：环境湿度越界时拒绝执行
    it('exception_env_humidity_out_of_range', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 120, light: 30 };
      let caught: boolean = false;
      let message: string = '';
      try {
        RuleEngine.evaluate(env, [makeRule('r7', '普通规则', 10,
          [cond(MetricKey.LIGHT, '<', 40)], 'dev_light', true, 50)], baseDevices());
      } catch (err) {
        caught = true;
        message = (err as RuleValidationError).message;
      }
      expect(caught).assertTrue();
      expect(message.length > 0).assertTrue();
    });

    // 用例 7（异常）：动作指向不存在的设备
    it('exception_action_target_missing_device', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 45, light: 10 };
      const badRule: Rule = makeRule('r8', '错误设备规则', 10,
        [cond(MetricKey.LIGHT, '<', 20)], 'dev_unknown', true, 50);
      let caught: boolean = false;
      try {
        RuleEngine.evaluate(env, [badRule], baseDevices());
      } catch (err) {
        caught = true;
      }
      expect(caught).assertTrue();
    });

    // 用例 8（正常+冲突）：高优先级规则保留控制权，低优先级动作被跳过并记录冲突
    it('conflict_lower_priority_skipped', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 20, light: 10 };
      const highRule: Rule = makeRule('r9', '高优先级开灯', 80,
        [cond(MetricKey.LIGHT, '<', 20)], 'dev_light', true, 90);
      const lowRule: Rule = makeRule('r10', '低优先级关灯', 40,
        [cond(MetricKey.HUMIDITY, '<', 30)], 'dev_light', false, 0);
      const result = RuleEngine.evaluate(env, [lowRule, highRule], baseDevices());
      expect(result.matchedCount).assertEqual(2);
      expect(result.conflicts.length).assertEqual(1);
      expect(result.conflicts[0].winnerRuleId).assertEqual('r9');
      expect(result.conflicts[0].loserRuleId).assertEqual('r10');
      expect(result.records[0].ruleId).assertEqual('r9');
      expect(result.records[0].seq).assertEqual(1);
      expect(result.records[1].skipped).assertTrue();
      expect(result.devices[0].on).assertTrue();
      expect(result.devices[0].level).assertEqual(90);
    });

    // 用例 9（异常/边界）：禁用规则不参与执行
    it('disabled_rule_not_executed', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 45, light: 5 };
      const rule: Rule = makeRule('r11', '已禁用规则', 90,
        [cond(MetricKey.LIGHT, '<', 20)], 'dev_light', true, 100);
      rule.enabled = false;
      const result = RuleEngine.evaluate(env, [rule], baseDevices());
      expect(result.matchedCount).assertEqual(0);
      expect(result.devices[0].on).assertFalse();
    });

    // 用例 10（排序）：优先级降序、同优先级按创建时间升序
    it('order_sort_by_priority_then_created', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 45, light: 5 };
      const r1: Rule = makeRule('a', '低', 20, [cond(MetricKey.LIGHT, '<', 20)], 'dev_light', true, 10);
      const r2: Rule = makeRule('b', '高', 90, [cond(MetricKey.LIGHT, '<', 20)], 'dev_light', true, 20);
      r2.createdAt = 1700000002;
      const sorted: Rule[] = RuleEngine.sortRules([r1, r2]);
      expect(sorted[0].id).assertEqual('b');
      expect(sorted[1].id).assertEqual('a');
      const result: ExecutionRecord[] = RuleEngine.evaluate(env, [r1, r2], baseDevices()).records;
      expect(result[0].ruleId).assertEqual('b');
    });
  });
}
