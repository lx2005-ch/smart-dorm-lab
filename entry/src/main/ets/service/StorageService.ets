import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppSnapshot, DeviceState, DeviceType, EnvState, MetricKey, Rule, RuleCondition } from '../model/Types';

const DOMAIN: number = 0x0001;
const TAG: string = 'SmartDorm';
const STORE_NAME: string = 'smart_dorm_store';
const KEY_SNAPSHOT: string = 'snapshot';

/**
 * 基于 Preferences 的轻量持久化。
 * 只保存一个 JSON 快照，保证退出进程后重新进入可恢复环境、设备、规则与日志。
 */
export class StorageService {
  private static store: preferences.Preferences | null = null;

  static async init(context: common.Context): Promise<void> {
    if (StorageService.store !== null) {
      return;
    }
    const options: preferences.Options = { name: STORE_NAME };
    StorageService.store = await preferences.getPreferences(context, options);
    hilog.info(DOMAIN, TAG, '%{public}s', 'preferences ready');
  }

  static async save(snapshot: AppSnapshot): Promise<boolean> {
    if (StorageService.store === null) {
      hilog.error(DOMAIN, TAG, '%{public}s', 'store not ready, save skipped');
      return false;
    }
    await StorageService.store.put(KEY_SNAPSHOT, JSON.stringify(snapshot));
    await StorageService.store.flush();
    return true;
  }

  static async load(): Promise<AppSnapshot | null> {
    if (StorageService.store === null) {
      return null;
    }
    const raw: string = await StorageService.store.get(KEY_SNAPSHOT, '') as string;
    if (raw === null || raw === undefined || raw.length === 0) {
      return null;
    }
    try {
      const parsed: AppSnapshot = JSON.parse(raw) as AppSnapshot;
      return parsed;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'parse snapshot failed: %{public}s', String(err));
      return null;
    }
  }

  static async clear(): Promise<boolean> {
    if (StorageService.store === null) {
      return false;
    }
    await StorageService.store.delete(KEY_SNAPSHOT);
    await StorageService.store.flush();
    return true;
  }
}

/** 首次启动时的默认设备、环境与 4 条示例规则（其中 1 条为双条件规则） */
export class DefaultData {
  static devices(): DeviceState[] {
    return [
      { id: 'dev_light', name: '主照明灯', type: DeviceType.LIGHT, on: false, level: 30, updatedAt: 0 },
      { id: 'dev_ac', name: '宿舍空调', type: DeviceType.AIR_CONDITIONER, on: false, level: 26, updatedAt: 0 },
      { id: 'dev_curtain', name: '电动窗帘', type: DeviceType.CURTAIN, on: false, level: 20, updatedAt: 0 },
      { id: 'dev_humidifier', name: '加湿器', type: DeviceType.HUMIDIFIER, on: false, level: 40, updatedAt: 0 }
    ];
  }

  static env(): EnvState {
    return { temperature: 24, humidity: 45, light: 35 };
  }

  private static condition(metric: MetricKey, op: string, threshold: number): RuleCondition {
    return { metric: metric, op: op as '>' | '>=' | '<' | '<=' | '==', threshold: threshold };
  }

  static rules(): Rule[] {
    const hotCondition: RuleCondition = DefaultData.condition(MetricKey.TEMPERATURE, '>', 28);
    const brightCondition: RuleCondition = DefaultData.condition(MetricKey.LIGHT, '>=', 60);
    const dryCondition: RuleCondition = DefaultData.condition(MetricKey.HUMIDITY, '<', 35);
    const darkCondition: RuleCondition = DefaultData.condition(MetricKey.LIGHT, '<', 20);
    const coldCondition: RuleCondition = DefaultData.condition(MetricKey.TEMPERATURE, '<', 18);
    const wetCondition: RuleCondition = DefaultData.condition(MetricKey.HUMIDITY, '>=', 70);
    return [
      {
        id: 'rule_hot_ac',
        name: '高温自动降温',
        enabled: true,
        priority: 80,
        conditions: [hotCondition],
        actions: [{ deviceId: 'dev_ac', targetOn: true, targetLevel: 24 }],
        createdAt: 1700000001
      },
      {
        id: 'rule_dark_light',
        name: '光线不足自动开灯',
        enabled: true,
        priority: 60,
        conditions: [darkCondition],
        actions: [{ deviceId: 'dev_light', targetOn: true, targetLevel: 80 }],
        createdAt: 1700000002
      },
      {
        id: 'rule_dry_humid',
        name: '空气干燥时开加湿器',
        enabled: true,
        priority: 50,
        conditions: [dryCondition],
        actions: [{ deviceId: 'dev_humidifier', targetOn: true, targetLevel: 55 }],
        createdAt: 1700000003
      },
      {
        id: 'rule_bright_close_curtain',
        name: '强光且温度偏高时关窗帘',
        enabled: true,
        priority: 70,
        conditions: [brightCondition, hotCondition],
        actions: [{ deviceId: 'dev_curtain', targetOn: false, targetLevel: 0 }],
        createdAt: 1700000004
      },
      {
        id: 'rule_cold_wet_ac',
        name: '低温且潮湿时空调制热',
        enabled: true,
        priority: 65,
        conditions: [coldCondition, wetCondition],
        actions: [{ deviceId: 'dev_ac', targetOn: true, targetLevel: 28 }],
        createdAt: 1700000005
      }
    ];
  }
}
