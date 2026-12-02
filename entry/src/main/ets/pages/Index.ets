import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { DefaultData, StorageService } from '../service/StorageService';
import { RuleEngine, RuleValidationError } from '../model/RuleEngine';
import {
  AppSnapshot,
  ConflictInfo,
  DeviceChange,
  DeviceState,
  EnvState,
  ExecutionRecord,
  MetricKey,
  Rule,
  RuleAction,
  RuleCondition
} from '../model/Types';

@Entry
@Component
struct Index {
  @State env: EnvState = DefaultData.env();
  @State devices: DeviceState[] = DefaultData.devices();
  @State rules: Rule[] = DefaultData.rules();
  @State records: ExecutionRecord[] = [];
  @State conflicts: ConflictInfo[] = [];
  @State currentTab: number = 0;
  @State saveHint: string = '尚未保存';
  @State editorVisible: boolean = false;

  // 新建规则时使用的编辑态字段
  @State newName: string = '';
  @State newMetric: MetricKey = MetricKey.TEMPERATURE;
  @State newOp: string = '>';
  @State newThreshold: string = '28';
  @State newDeviceId: string = 'dev_light';
  @State newTargetOn: boolean = true;
  @State newTargetLevel: string = '80';
  @State newPriority: string = '50';

  aboutToAppear(): void {
    this.restore();
  }

  private restore(): void {
    const ctx = getContext(this) as common.Context;
    StorageService.init(ctx).then(() => {
      StorageService.load().then((snap: AppSnapshot | null) => {
        if (snap !== null) {
          this.env = snap.env;
          this.devices = snap.devices;
          this.rules = snap.rules;
          this.records = snap.records;
          this.saveHint = '已从本地恢复上次状态';
        } else {
          this.saveHint = '使用默认数据（首次启动）';
        }
      });
    });
  }

  private persist(): void {
    const snapshot: AppSnapshot = {
      version: 1,
      env: this.env,
      devices: this.devices,
      rules: this.rules,
      records: this.records,
      savedAt: Date.now()
    };
    StorageService.save(snapshot).then((ok: boolean) => {
      this.saveHint = ok ? `已保存 ${this.timeText(Date.now())}` : '保存失败';
    });
  }

  private timeText(timestamp: number): string {
    const d: Date = new Date(timestamp);
    const hh: string = d.getHours() < 10 ? `0${d.getHours()}` : `${d.getHours()}`;
    const mm: string = d.getMinutes() < 10 ? `0${d.getMinutes()}` : `${d.getMinutes()}`;
    const ss: string = d.getSeconds() < 10 ? `0${d.getSeconds()}` : `${d.getSeconds()}`;
    return `${hh}:${mm}:${ss}`;
  }

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 2000 });
  }

  private runRules(env: EnvState): void {
    try {
      const result = RuleEngine.evaluate(env, this.rules, this.devices);
      this.devices = result.devices;
      const merged: ExecutionRecord[] = result.records.concat(this.records);
      this.records = merged.slice(0, 50);
      this.conflicts = result.conflicts;
      if (result.matchedCount === 0) {
        this.toast('本轮没有规则被触发，请调整环境数据');
      } else if (result.conflicts.length > 0) {
        this.toast(`触发 ${result.matchedCount} 条规则，存在 ${result.conflicts.length} 处冲突`);
      } else {
        this.toast(`触发 ${result.matchedCount} 条规则，设备已联动`);
      }
      this.persist();
    } catch (err) {
      const e = err as RuleValidationError;
      this.toast(`执行失败：${e.message}`);
    }
  }

  private applyScenario(kind: string): void {
    if (kind === 'hot') {
      this.env = { temperature: 32, humidity: 28, light: 75 };
    } else if (kind === 'cold') {
      this.env = { temperature: 15, humidity: 82, light: 12 };
    } else {
      this.env = { temperature: 24, humidity: 50, light: 40 };
    }
  }

  private toggleRule(rule: Rule, enabled: boolean): void {
    const list: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      const item: Rule = this.rules[i];
      list.push({
        id: item.id,
        name: item.name,
        enabled: item.id === rule.id ? enabled : item.enabled,
        priority: item.priority,
        conditions: item.conditions,
        actions: item.actions,
        createdAt: item.createdAt
      });
    }
    this.rules = list;
    this.persist();
  }

  private changePriority(rule: Rule, delta: number): void {
    const list: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      const item: Rule = this.rules[i];
      const next: number = item.id === rule.id ? Math.max(0, Math.min(100, item.priority + delta)) : item.priority;
      list.push({
        id: item.id,
        name: item.name,
        enabled: item.enabled,
        priority: next,
        conditions: item.conditions,
        actions: item.actions,
        createdAt: item.createdAt
      });
    }
    this.rules = list;
    this.persist();
  }

  private removeRule(id: string): void {
    const list: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].id !== id) {
        list.push(this.rules[i]);
      }
    }
    this.rules = list;
    this.persist();
  }

  private resetEditor(): void {
    this.newName = `新规则 ${this.rules.length + 1}`;
    this.newMetric = MetricKey.TEMPERATURE;
    this.newOp = '>';
    this.newThreshold = '28';
    this.newDeviceId = 'dev_light';
    this.newTargetOn = true;
    this.newTargetLevel = '80';
    this.newPriority = '50';
  }

  private createRule(): void {
    const threshold: number = parseFloat(this.newThreshold);
    const level: number = parseFloat(this.newTargetLevel);
    const priority: number = parseFloat(this.newPriority);
    if (!Number.isFinite(threshold) || !Number.isFinite(level) || !Number.isFinite(priority)) {
      this.toast('阈值、目标档位、优先级必须是数字');
      return;
    }
    if (this.newName.length === 0) {
      this.toast('请填写规则名称');
      return;
    }
    const condition: RuleCondition = {
      metric: this.newMetric,
      op: this.newOp as '>' | '>=' | '<' | '<=' | '==',
      threshold: threshold
    };
    const action: RuleAction = {
      deviceId: this.newDeviceId,
      targetOn: this.newTargetOn,
      targetLevel: level
    };
    const rule: Rule = {
      id: `rule_user_${Date.now()}`,
      name: this.newName,
      enabled: true,
      priority: priority,
      conditions: [condition],
      actions: [action],
      createdAt: Date.now()
    };
    const list: Rule[] = this.rules.slice();
    list.push(rule);
    this.rules = list;
    this.editorVisible = false;
    this.toast('规则已创建');
    this.persist();
  }

  private stepDevice(device: DeviceState, deltaOn: boolean): void {
    const list: DeviceState[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      const d: DeviceState = this.devices[i];
      if (d.id === device.id) {
        list.push({
          id: d.id,
          name: d.name,
          type: d.type,
          on: deltaOn,
          level: d.level,
          updatedAt: Date.now()
        });
      } else {
        list.push(d);
      }
    }
    this.devices = list;
    this.persist();
  }

  private changeLevel(device: DeviceState, level: number): void {
    const list: DeviceState[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      const d: DeviceState = this.devices[i];
      if (d.id === device.id) {
        list.push({
          id: d.id,
          name: d.name,
          type: d.type,
          on: d.on,
          level: level,
          updatedAt: Date.now()
        });
      } else {
        list.push(d);
      }
    }
    this.devices = list;
    this.persist();
  }

  private changeText(changes: DeviceChange[]): string {
    if (changes.length === 0) {
      return '设备状态无变化';
    }
    let text: string = '';
    for (let i = 0; i < changes.length; i++) {
      const c: DeviceChange = changes[i];
      if (i > 0) {
        text += '；';
      }
      const from: string = c.fromOn ? `开(${c.fromLevel})` : '关';
      const to: string = c.toOn ? `开(${c.toLevel})` : '关';
      text += `${c.deviceName} ${from} → ${to}`;
    }
    return text;
  }

  private deviceName(id: string): string {
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].id === id) {
        return this.devices[i].name;
      }
    }
    return id;
  }

  @Builder
  EnvPanel() {
    Column({ space: 14 }) {
      Text('模拟环境数据').fontSize(16).fontWeight(FontWeight.Bold).width('100%')
      Text('拖动滑杆模拟宿舍环境，然后点击「运行规则」观察设备联动').fontSize(12).fontColor('#888').width('100%')

      Column({ space: 6 }) {
        Row() {
          Text('温度 ℃').fontSize(14).fontColor('#333')
          Blank()
          Text(`${Math.round(this.env.temperature)}`).fontSize(14).fontColor('#3C6EF0')
            .fontWeight(FontWeight.Medium)
        }.width('100%')

        Slider({ value: this.env.temperature, min: 10, max: 40, step: 1 })
          .width('100%')
          .onChange((v: number) => {
            this.env = { temperature: Math.round(v), humidity: this.env.humidity, light: this.env.light };
          })
      }

      Column({ space: 6 }) {
        Row() {
          Text('湿度 %').fontSize(14).fontColor('#333')
          Blank()
          Text(`${Math.round(this.env.humidity)}`).fontSize(14).fontColor('#3C6EF0')
            .fontWeight(FontWeight.Medium)
        }.width('100%')

        Slider({ value: this.env.humidity, min: 0, max: 100, step: 1 })
          .width('100%')
          .onChange((v: number) => {
            this.env = { temperature: this.env.temperature, humidity: Math.round(v), light: this.env.light };
          })
      }

      Column({ space: 6 }) {
        Row() {
          Text('光照 %').fontSize(14).fontColor('#333')
          Blank()
          Text(`${Math.round(this.env.light)}`).fontSize(14).fontColor('#3C6EF0')
            .fontWeight(FontWeight.Medium)
        }.width('100%')

        Slider({ value: this.env.light, min: 0, max: 100, step: 1 })
          .width('100%')
          .onChange((v: number) => {
            this.env = { temperature: this.env.temperature, humidity: this.env.humidity, light: Math.round(v) };
          })
      }

      Row({ space: 10 }) {
        Button('场景A 炎热干燥').fontSize(12).height(32).backgroundColor('#F2E2D8').fontColor('#8A4B1F')
          .onClick(() => { this.applyScenario('hot'); })
        Button('场景B 阴冷潮湿').fontSize(12).height(32).backgroundColor('#DDE7F3').fontColor('#22456B')
          .onClick(() => { this.applyScenario('cold'); })
        Button('恢复默认').fontSize(12).height(32).backgroundColor('#EDEDED').fontColor('#555')
          .onClick(() => { this.applyScenario('normal'); })
      }.width('100%')

      Button('运行规则')
        .width('100%').height(44)
        .backgroundColor('#3C6EF0')
        .onClick(() => { this.runRules(this.env); })

      if (this.conflicts.length > 0) {
        Column({ space: 6 }) {
          Text(`检测到 ${this.conflicts.length} 处控制冲突`).fontSize(13).fontColor('#B2451F').fontWeight(FontWeight.Bold)
          ForEach(this.conflicts, (item: ConflictInfo) => {
            Text(`${item.deviceName}：保留「${item.winnerRuleName}」，跳过「${item.loserRuleName}」`)
              .fontSize(11).fontColor('#7A4030')
          }, (item: ConflictInfo) => `${item.deviceId}-${item.loserRuleId}`)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(10)
        .width('100%')
        .backgroundColor('#FBEDE6')
        .borderRadius(8)
      }

      Text(`保存状态：${this.saveHint}`).fontSize(11).fontColor('#999').width('100%')
    }
    .padding(14)
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
  }

  @Builder
  RulePanel() {
    Column({ space: 12 }) {
      Row() {
        Text('规则列表').fontSize(16).fontWeight(FontWeight.Bold)
        Blank()
        Button('新增规则').fontSize(12).height(32)
          .onClick(() => { this.resetEditor(); this.editorVisible = true; })
      }.width('100%')

      if (this.editorVisible) {
        Column({ space: 10 }) {
          Text('新建规则').fontSize(14).fontWeight(FontWeight.Bold)
          TextInput({ placeholder: '规则名称', text: this.newName })
            .height(36)
            .onChange((v: string) => { this.newName = v; })
          Text('触发条件（单条件；系统内置规则已包含双条件规则）').fontSize(11).fontColor('#888')
          Row({ space: 8 }) {
            Button('温度').fontSize(11).height(28)
              .backgroundColor(this.newMetric === MetricKey.TEMPERATURE ? '#3C6EF0' : '#EEEEEE')
              .fontColor(this.newMetric === MetricKey.TEMPERATURE ? '#FFFFFF' : '#555')
              .onClick(() => { this.newMetric = MetricKey.TEMPERATURE; })
            Button('湿度').fontSize(11).height(28)
              .backgroundColor(this.newMetric === MetricKey.HUMIDITY ? '#3C6EF0' : '#EEEEEE')
              .fontColor(this.newMetric === MetricKey.HUMIDITY ? '#FFFFFF' : '#555')
              .onClick(() => { this.newMetric = MetricKey.HUMIDITY; })
            Button('光照').fontSize(11).height(28)
              .backgroundColor(this.newMetric === MetricKey.LIGHT ? '#3C6EF0' : '#EEEEEE')
              .fontColor(this.newMetric === MetricKey.LIGHT ? '#FFFFFF' : '#555')
              .onClick(() => { this.newMetric = MetricKey.LIGHT; })
          }.width('100%')
          Row({ space: 8 }) {
            TextInput({ placeholder: '阈值', text: this.newThreshold })
              .height(36).layoutWeight(1)
              .onChange((v: string) => { this.newThreshold = v; })
            Button(this.newOp).fontSize(12).height(36).width(64)
              .backgroundColor('#EEEEEE').fontColor('#333')
              .onClick(() => {
                if (this.newOp === '>') {
                  this.newOp = '>=';
                } else if (this.newOp === '>=') {
                  this.newOp = '<';
                } else if (this.newOp === '<') {
                  this.newOp = '<=';
                } else {
                  this.newOp = '>';
                }
              })
          }.width('100%')
          Text('执行动作（目标设备）').fontSize(11).fontColor('#888')
          Row({ space: 8 }) {
            ForEach(this.devices, (d: DeviceState) => {
              Button(d.name).fontSize(11).height(28)
                .backgroundColor(this.newDeviceId === d.id ? '#3C6EF0' : '#EEEEEE')
                .fontColor(this.newDeviceId === d.id ? '#FFFFFF' : '#555')
                .onClick(() => { this.newDeviceId = d.id; })
            }, (d: DeviceState) => d.id)
          }.width('100%')
          Row({ space: 8 }) {
            Text('目标档位').fontSize(12)
            TextInput({ placeholder: '0-100', text: this.newTargetLevel })
              .height(36).layoutWeight(1)
              .onChange((v: string) => { this.newTargetLevel = v; })
            Button(this.newTargetOn ? '开' : '关').fontSize(12).height(36).width(56)
              .backgroundColor(this.newTargetOn ? '#3CBB74' : '#DDDDDD')
              .onClick(() => { this.newTargetOn = !this.newTargetOn; })
          }.width('100%')
          Row({ space: 8 }) {
            Text('优先级').fontSize(12)
            TextInput({ placeholder: '0-100', text: this.newPriority })
              .height(36).layoutWeight(1)
              .onChange((v: string) => { this.newPriority = v; })
          }.width('100%')
          Row({ space: 10 }) {
            Button('取消').height(36).layoutWeight(1).backgroundColor('#EEEEEE').fontColor('#555')
              .onClick(() => { this.editorVisible = false; })
            Button('创建').height(36).layoutWeight(1).backgroundColor('#3C6EF0')
              .onClick(() => { this.createRule(); })
          }.width('100%')
        }
        .padding(12)
        .width('100%')
        .backgroundColor('#F7F8FC')
        .borderRadius(10)
      }

      ForEach(this.rules, (rule: Rule) => {
        Column({ space: 8 }) {
          Row() {
            Text(rule.name).fontSize(14).fontWeight(FontWeight.Medium).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
              .onChange((isOn: boolean) => { this.toggleRule(rule, isOn); })
          }.width('100%')
          Text(`条件：${RuleEngine.conditionText(rule)}`).fontSize(11).fontColor('#666')
            .width('100%')
          Text(`动作：${rule.actions.length} 台设备，优先级 ${rule.priority}`).fontSize(11).fontColor('#666')
            .width('100%')
          Row({ space: 8 }) {
            Button('优先级 -5').fontSize(11).height(26).backgroundColor('#EEEEEE').fontColor('#555')
              .onClick(() => { this.changePriority(rule, -5); })
            Button('优先级 +5').fontSize(11).height(26).backgroundColor('#EEEEEE').fontColor('#555')
              .onClick(() => { this.changePriority(rule, 5); })
            Blank()
            Button('删除').fontSize(11).height(26).backgroundColor('#FBEDE6').fontColor('#B2451F')
              .onClick(() => { this.removeRule(rule.id); })
          }.width('100%')
        }
        .padding(12)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .alignItems(HorizontalAlign.Start)
      }, (rule: Rule) => `${rule.id}-${rule.enabled}-${rule.priority}`)
    }
    .padding(14)
    .width('100%')
  }

  @Builder
  DevicePanel() {
    Column({ space: 12 }) {
      Text('设备状态').fontSize(16).fontWeight(FontWeight.Bold).width('100%')
      Text('规则执行后会实时改变下列设备状态，也可手动控制用于对比').fontSize(12).fontColor('#888').width('100%')
      ForEach(this.devices, (d: DeviceState) => {
        Column({ space: 8 }) {
          Row() {
            Text(d.name).fontSize(14).fontWeight(FontWeight.Medium)
            Text(d.on ? ' 运行中' : ' 已关闭').fontSize(11)
              .fontColor(d.on ? '#2E8B57' : '#999')
            Blank()
            Toggle({ type: ToggleType.Switch, isOn: d.on })
              .onChange((isOn: boolean) => { this.stepDevice(d, isOn); })
          }.width('100%')
          Row({ space: 10 }) {
            Text(`档位 ${Math.round(d.level)}`).fontSize(11).fontColor('#666').width(70)
            Slider({ value: d.level, min: 0, max: 100, step: 1 })
              .layoutWeight(1)
              .onChange((v: number) => { this.changeLevel(d, Math.round(v)); })
          }.width('100%')
        }
        .padding(12)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
      }, (d: DeviceState) => `${d.id}-${d.on}-${d.level}`)
    }
    .padding(14)
    .width('100%')
    .height('100%')
  }

  @Builder
  LogPanel() {
    Column({ space: 10 }) {
      Row() {
        Text('执行日志').fontSize(16).fontWeight(FontWeight.Bold)
        Blank()
        Text(`共 ${this.records.length} 条`).fontSize(11).fontColor('#888')
      }.width('100%')
      if (this.records.length === 0) {
        Text('暂无执行记录，去「环境」页运行一次规则').fontSize(12).fontColor('#999').padding(20)
      }
      ForEach(this.records, (r: ExecutionRecord) => {
        Column({ space: 5 }) {
          Row() {
            Text(`#${r.seq}`).fontSize(12).fontColor('#3C6EF0').fontWeight(FontWeight.Bold)
            Text(` ${r.ruleName}`).fontSize(13).fontWeight(FontWeight.Medium)
            Blank()
            Text(`优先级 ${r.priority}`).fontSize(10).fontColor('#999')
          }.width('100%')
          Text(`触发条件：${r.conditionText}`).fontSize(11).fontColor('#666').width('100%')
          Text(`设备变化：${this.changeText(r.changes)}`).fontSize(11).fontColor('#444').width('100%')
          if (r.skipped) {
            Text(`冲突处理：${r.skipReason}`).fontSize(11).fontColor('#B2451F').width('100%')
          }
          Text(this.timeText(r.timestamp)).fontSize(10).fontColor('#AAA').width('100%')
        }
        .padding(10)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(10)
        .alignItems(HorizontalAlign.Start)
      }, (r: ExecutionRecord) => `${r.seq}-${r.timestamp}-${r.ruleId}`)
    }
    .padding(14)
    .width('100%')
    .height('100%')
  }

  build() {
    Column() {
      Row() {
        Column({ space: 2 }) {
          Text('联动实验室').fontSize(20).fontWeight(FontWeight.Bold)
          Text('智能宿舍自动化规则编排 · Mock 环境模拟').fontSize(11).fontColor('#888')
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Button('保存').fontSize(12).height(30).backgroundColor('#EAF0FE').fontColor('#3C6EF0')
          .onClick(() => { this.persist(); this.toast('已保存到本地'); })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Tabs({ index: this.currentTab }) {
        TabContent() {
          Scroll() { this.EnvPanel() }.scrollBar(BarState.Off)
        }.tabBar('环境')

        TabContent() {
          Scroll() { this.RulePanel() }.scrollBar(BarState.Off)
        }.tabBar('规则')

        TabContent() {
          Scroll() { this.DevicePanel() }.scrollBar(BarState.Off)
        }.tabBar('设备')

        TabContent() {
          Scroll() { this.LogPanel() }.scrollBar(BarState.Off)
        }.tabBar('日志')
      }
      .onChange((index: number) => { this.currentTab = index; })
      .barMode(BarMode.Fixed)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6FA')
  }
}
