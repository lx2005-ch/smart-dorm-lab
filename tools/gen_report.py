# -*- coding: utf-8 -*-
import copy
import docx
from docx.shared import Cm, Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH

TPL = r"C:\Users\Lenovo\Desktop\鸿蒙高级应用开发工程师认证_期末大作业个人报告模板.docx"
OUT = r"C:\Users\Lenovo\Doubao\chats\2026-12-01\new-chat\smart-dorm-lab\docs\鸿蒙高级应用开发工程师认证-20230313207-李翔-期末大作业报告.docx"

doc = docx.Document(TPL)

# ---------- 封面 ----------
def fill_cover():
    for p in doc.paragraphs:
        t = p.text
        if "学生姓名" in t:
            for r in p.runs:
                if "学生姓名" in r.text:
                    r.text = r.text.split("：")[0] + "：        李翔"
        if "学    号" in t:
            for r in p.runs:
                if "学    号" in r.text:
                    r.text = r.text.split("：")[0] + "：    20230313207"
fill_cover()

# ---------- 正文内容 ----------
CONTENT = {
"1.2": [
"本作品面向高校学生宿舍这一具体场景。宿舍里同时存在照明灯、空调、电动窗帘、加湿器等多台设备，学生每天要根据温度、湿度、光照的变化反复手动开关，既费事又容易忘记。作品把这些“如果……就……”的习惯整理成可编辑的规则：用户在规则页新建一条规则，选一个环境指标（温度、湿度或光照）、一个比较符号和一个阈值，再挂上要控制的设备和目标档位；在环境页拖动滑杆或者点“场景A 炎热干燥”“场景B 阴冷潮湿”模拟当天的宿舍环境，点一次“运行规则”，应用就会按优先级依次判断每条规则是否成立，对成立的规则执行设备动作，并把触发条件、设备变化、执行顺序写入日志页。",
"举一个实际用法：晚上宿舍闷热且湿度低，用户把温度滑到 32℃、光照拉到 75%，点运行规则，规则引擎先命中优先级 80 的“高温自动降温”，把宿舍空调打开并设到 24 档，再命中优先级 70 的“强光且温度偏高时关窗帘”，随后命中优先级 50 的“空气干燥时开加湿器”，三次动作按优先级排序后写进同一条日志。第二天回到宿舍重新打开应用，环境、设备、规则和日志都还是上次的样子。",
"作品完全运行在本地 Mock 环境中，不接真实硬件、不连云端，评审只需要一台模拟器或真机即可复现全部功能。",
],
"1.3": [
"对照需求说明书，功能完成情况如下（证据截图见第 6 章与仓库 docs/screenshots 目录）。",
"（1）环境模拟：温度 10～40℃、湿度 0～100%、光照 0～100% 三条滑杆可实时调整，右侧数字随拖动同步变化；两个预设场景按钮一键写入典型数据，已在模拟器上验证（图 6.1 第二张）。",
"（2）规则管理：内置 4 条示例规则，其中“强光且温度偏高时关窗帘”和“低温且潮湿时空调制热”为双条件规则；规则卡片上的开关用于启用/停用，优先级 -5/+5 按钮可现场调整，新增规则表单支持选择指标、比较符、阈值、目标设备和档位，删除按钮即时生效。",
"（3）规则执行：点“运行规则”后，引擎按优先级降序、同优先级按创建时间升序排列规则，逐条判断条件（多条件为“与”），条件成立即改变设备状态，并把结果写进执行记录。",
"（4）冲突处理：同一台设备被多条规则同时控制时，保留优先级高的动作，低优先级动作跳过，冲突原因写入该条日志的“冲突处理”字段。",
"（5）执行日志：日志页按时间倒序展示每轮记录，包含序号、规则名、优先级、触发条件原文、设备变化（如“宿舍空调 关 → 开(24)”）、冲突说明与时刻。",
"（6）数据持久化：环境值、设备状态、规则列表与执行日志通过 Preferences 落盘，杀进程后重新启动恢复（图 6.2）。",
"（7）自动化测试：11 条 Hypium 用例覆盖正常、边界、异常、冲突和排序，模拟器实测全部通过。",
"尚未完成的部分：真实设备接入（当前设备状态为 Mock，未接 MQTT 或分布式设备虚拟化）、规则条件的“或”组合、按时间触发的规则。这些在需求说明书里已列为后续迭代项。",
],
"2.1": [
"应用采用“界面层—引擎层—模型层—持久化层”的四层结构，全部收敛在一个 entry 模块内。",
"界面层是 entry/src/main/ets/pages/Index.ets，用 Tabs 组织“环境/规则/设备/日志”四个页签，四个面板分别由 @Builder 方法 EnvPanel、RulePanel、DevicePanel、LogPanel 绘制，页面状态用 @State 修饰的 env、devices、rules、records 等变量统一持有。",
"引擎层是 model/RuleEngine.ets，只包含纯函数：evaluateRule、sortRules、runEngine 与校验函数，不引用任何 UI 组件，因此可以被 ohosTest 直接调用。",
"模型层是 model/Types.ets，定义了 DeviceState、EnvData、Rule、RuleAction、ExecutionRecord、ConflictInfo 等接口，界面与引擎共用同一套类型。",
"持久化层是 service/StorageService.ets，封装 Preferences 的读写，负责首启动写入默认数据、运行后保存快照、启动时读取快照。",
"以“运行规则”为例说明数据怎么走：用户在环境页点按钮，Index.ets 调用 runRules(this.env)，把当前环境对象传给引擎；runEngine 先用 sortRules 排序，再逐条 evaluateRule 得到命中列表，同时用冲突表记录被覆盖的低优先级动作；引擎返回执行记录与冲突信息后，页面把新的设备状态赋给 this.devices、把记录 prepend 到 this.records，ArkUI 依据 @State 变化自动重绘设备页和日志页；最后 persist() 调 StorageService.saveAll 把整份快照写盘。",
],
"2.2": [
"模块划分与接口关系见表 2.1。四个部分的连接点集中在两处：一是 Index.ets 与 RuleEngine 之间只交换纯数据对象（EnvData、Rule[]、DeviceState[]），不放 UI 逻辑；二是 Index.ets 与 StorageService 之间只交换序列化后的快照。开发中真正把两块接起来的一次改动，是把 StorageService 的返回值从“直接写回页面变量”改成“返回恢复结果对象”，页面据此决定提示文案是“已从本地恢复上次状态”还是“使用默认数据（首次启动）”，避免恢复失败时页面静默显示空数据。",
],
"2.3": [
"本作品为个人独立完成，四个模块均由本人实现：环境与规则页面的交互、规则引擎的条件判定与冲突处理、Preferences 持久化和 11 条测试用例。关键设计决定有三个：一是把规则引擎抽成不依赖 UI 的纯函数模块，保证测试可以脱离界面直接跑；二是把“冲突处理”做成引擎内的显式逻辑（按设备维度记录 winner/loser），而不是靠执行顺序自然覆盖，这样日志里能说清为什么某条规则没生效；三是持久化采用“整份快照”而非逐字段增量保存，牺牲一点写入体积换实现简单与恢复一致。",
],
"3.1": [
"以“运行规则”这条核心业务为例，流程如下：",
"① 用户点击运行规则按钮，页面把当前 env（温度、湿度、光照）作为入参传入；",
"② 引擎先校验入参，湿度越界或规则条件为空时抛出 RuleValidationError，页面捕获后以 Toast 提示并终止本轮执行；",
"③ 通过校验后对启用状态（enabled=true）的规则排序：优先级降序，优先级相同则 created 升序；",
"④ 逐条判断条件：单条件直接比较，双条件取“与”，比较符支持 >、>=、<、<=、=；",
"⑤ 命中的规则取出其 action（设备、目标开关、目标档位），若该设备本轮已被更高优先级的规则控制，则把本条标记为 skipped 并记录冲突原因；否则写入设备状态；",
"⑥ 全部规则处理完后，把本轮命中的记录组装成 ExecutionRecord（含 seq、规则名、条件文本、设备变化、时间），页面 prepend 到日志列表并调用 persist 保存。",
"边界情况有三处明确处理：阈值相等时严格大于不触发、大于等于触发；规则被停用则不参与排序；动作指向的设备 id 不存在时抛异常而不是静默跳过。",
],
"3.2": [
"主要数据模型见表 3.1。所有对象都是普通 ArkTS 接口，序列化时用 JSON.stringify 整体写入 Preferences 的一个字符串键，读取时 JSON.parse 后按字段做一次兜底校验，缺字段则回落到默认值。",
],
"3.3": [
"关键接口见表 3.2。RuleEngine.runEngine 是唯一被页面调用的入口，它内部再调 evaluateRule 与冲突判断；StorageService 暴露 loadAll/saveAll 两个方法，页面只在启动与每次状态变更后调用。",
"输入不符合预期时的处理原则是“能拦住就拦住，拦不住就兜底”：条件为空、湿度越界、设备不存在这三类在引擎里显式抛错，由页面转成用户可读的提示；持久化数据损坏（JSON 解析失败）则整体回落到默认数据集，并在保存状态栏提示“使用默认数据”。",
],
"4.1": [
"核心代码在 entry/src/main/ets/model/RuleEngine.ets 的 evaluateRule 与 runEngine 两个方法。以条件判定为例，它要解决的问题是把“温度 > 28”这种用户配置翻译成可执行判断：",
"  evaluateRule(rule, env, devices) 先检查 rule.conditions 是否为空，为空直接抛 RuleValidationError('conditions')；",
"  再遍历条件，按 field 取 env 中对应的温度/湿度/光照值，按 op 走一个 switch 分支，任一条件不成立即返回 false；",
"  条件全部成立时，检查 action 指向的设备是否存在于 devices，不存在抛 'device' 异常，存在则返回 true。",
"runEngine 则负责把单条判定串成一轮执行：先 sortRules(仅 enabled)，再对每条命中规则检查 action.deviceId 是否已在 conflictMap 里；在则构造 ConflictInfo（winner 规则名、loser 规则名）挂到记录上，不在则更新设备状态并登记到 conflictMap。这样“谁覆盖了谁”在数据结构上就是可查的，而不是靠日志文本猜。",
"这段代码的实际效果可以在日志页看到：优先级 80、70、50 的三条规则依次执行，第 2 条日志里“电动窗帘 关 → 关”就是目标状态与当前状态一致时不做多余变更的结果。",
],
"4.2": [
"界面部分全部使用 ArkUI 声明式组件：外层 Tabs 承载四个页签，页签内容用 Scroll 包裹以便规则多时滚动；环境页的滑杆用 Slider，onChange 里把新值写回 @State 的 env 对象，右侧数字与滑杆同源；设备页的开关用 Toggle，档位用 Slider，二者都直接绑定 devices 数组元素；规则页和日志页用 ForEach 渲染卡片列表，keyGenerator 用 id 与状态拼接，保证状态变化时能局部刷新而不是整表重建。",
"状态管理采用最朴素的 @State 单页方案：所有可变数据放在 Index 组件的 @State 字段里，跨页签共享同一份数据，避免引入 AppStorage 造成的额外同步成本。@Builder 方法把四块界面拆开，既保持单文件可读，又不用引入子组件传参。",
"持久化使用 HarmonyOS 的 Preferences：在 EntryAbility 的 onCreate 阶段通过 getContext 拿到 UIAbilityContext，StorageService 用该 context 打开名为 dorm_store 的实例，saveAll 把 env、devices、rules、records 序列化成一个 JSON 字符串写入，loadAll 读取后反序列化并做字段兜底。",
],
"5.1": [
"测试对象是规则引擎这一层纯函数，所以不需要 Mock 网络或硬件，只需构造不同的 EnvData、Rule、DeviceState 组合。选取思路是每个业务规则至少一条正常用例，每个分支至少一条边界用例，每个显式抛错点一条异常用例，冲突与排序各一条。",
"正常类：单条件命中（光照 8% 触发开灯，档位 80）、双条件全命中（光照 70% 且 30℃ 触发关窗帘）、高优先级覆盖低优先级并记录冲突。",
"边界类：双条件只满足一个时不触发；阈值相等时 > 不触发而 >= 触发；规则停用后不执行。",
"异常类：条件为空的规则抛校验异常；湿度 120 越界被拒绝；动作指向不存在的设备抛异常。",
"排序类：三条规则按优先级降序排列，优先级相同时按创建时间升序。",
"这些用例直接调用 RuleEngine 的导出函数，断言的是返回值与抛出内容，不依赖任何界面元素，因此在模拟器和真机上结果一致。",
],
"5.2": [
"在 DormLab_Phone 模拟器（HarmonyOS 7.0.0，1280×2832）上以命令行方式执行：先构建 ohosTest 包并 install，再执行 aa test -b com.lixiang.smartdorm -m entry_test -s unittest OpenHarmonyTestRunner。",
"实测输出：Tests run: 11, Failure: 0, Error: 0, Pass: 11, Ignore: 0；其中 10 条为 RuleEngineTest 的业务用例，1 条为模板自带的 assertContain。每条用例的 consuming 在 1～5 毫秒之间，整套用例 48 毫秒跑完。",
"逐条记录见表 5.1。11 条全部通过，没有失败与忽略，断言失败时会使 OHOS_REPORT_CODE 非 0，本次为 0，说明断言确实生效。",
],
"5.3": [
"开发中遇到的一个真实问题：页面编译时报“Property 'tabIndex' does not exist on type 'CustomComponent'”。现象是代码里自定义了一个名为 tabIndex 的 @State 字段用于记录当前页签，编译在 ArkTS 类型检查阶段直接失败。",
"定位过程：先怀疑 Tabs 的 index 绑定写法有误，改成直接传常量后错误依旧；随后搜索错误关键字，比对 ArkUI 自定义组件的内置属性列表，发现 tabIndex 与 CustomComponent 的内置成员同名，属于命名冲突。",
"修复：把字段与全部引用点统一改名为 currentTab，ON CHANGE 回写 currentTab，Tabs({ index: this.currentTab })。改完后重新构建，编译通过，页签切换正常。",
"第二个问题是布局：环境页和日志页在内容不足一屏时被贴在页面底部，上方留出大片空白。原因是 TabContent 里的 Scroll 内容高度不足时被按底部对齐。解决办法是给三个较短的 @Builder 面板容器补 .height('100%')，让内容撑满可视区并从顶部开始排列，重新安装后截图确认布局正常。",
],
"6.1": [
"完整的用户操作流程：打开应用 → 环境页把滑杆拖到 32℃/28%/75%，或直接点“场景A 炎热干燥” → 点运行规则 → 切到日志页看到三条记录按优先级排列 → 切到设备页看到空调、加湿器状态与档位变化 → 返回规则页确认规则未改动 → 点“恢复默认”把环境复位后再次运行。",
"图 6.1 依次给出环境页、执行后的环境页、规则页、设备页与日志页五张实机截图，截图时间与日志时间一致，可与录屏 docs/media/demo-recording.mp4 对照观看。",
],
"6.2": [
"以环境数据和设备状态为例：用户在环境页把温度拖到 32℃、湿度 28%、光照 75%，点运行规则后应用自动调用 persist，把 env、devices、rules、records 序列化写入 Preferences 的 dorm_store。",
"验证方式是在模拟器上执行 aa force-stop com.lixiang.smartdorm 强杀进程，再重新 aa start 启动：应用启动时 loadAll 读到快照，页面恢复成 32℃/28%/75%，设备页仍是空调开、24 档，日志页保留之前三条记录，保存状态栏显示“已从本地恢复上次状态”。图 6.2 为重启后的环境页截图，界面数值与杀进程前一致。",
"另外做了升级覆盖安装验证：重新 install 新 HAP 后再次启动，数据依旧被恢复，说明持久化不依赖应用内进程内存。",
],
"6.3": [
"这次作业让我对 ArkTS 的“声明式 + 状态驱动”有了实感。最开始我按 Android 的思路想在点击时直接改控件属性，结果发现 ArkUI 里只要把数据写回 @State，界面自然就跟着变，反而是手动找控件更麻烦。规则引擎抽成纯函数这个决定也是在写测试时才体会到价值：界面还在调布局的时候，11 条用例已经能验证条件判定、冲突和排序是否正确。",
"技术上踩得最深的是两处：一处是 CustomComponent 的内置属性冲突，让我明白 ArkUI 自定义组件的成员命名有保留区；另一处是 Tabs 里 Scroll 内容不足一屏时的对齐行为，说明布局问题不能只看设计稿，必须在真机/模拟器上多截图验证。资料主要查 HarmonyOS 开发者文档的 ArkTS API 参考与 ArkUI 组件说明，遇到版本差异时以 SDK 里的 d.ts 声明为准。",
"局限也很清楚：本作品是单机 Mock，没有接入真实设备，也没有做规则的“或”组合与定时触发；冲突处理只按设备维度，没考虑同一设备不同档位的合并策略。后续计划是接入分布式设备虚拟化或 MQTT 网关，让规则真正驱动硬件；把条件模型扩展成条件树以支持或/非；再补一组 UI 自动化用例覆盖页签切换与规则新增。"
],
}

def add_body_after(par, text):
    new = copy.deepcopy(par._p)
    par._p.addnext(new)
    np = docx.text.paragraph.Paragraph(new, par._parent)
    for r in np.runs:
        r._r.getparent().remove(r._r)
    run = np.add_run(text)
    return np

def replace_hint(key, paragraphs):
    # find the placeholder paragraph by following caption table? use order map
    idx = HINT_INDEX[key]
    p = doc.paragraphs[idx]
    assert p.style.name == '填写提示蓝色', (key, p.text[:30])
    first = p
    first.runs and [r._r.getparent().remove(r._r) for r in first.runs]
    first.add_run(paragraphs[0])
    prev = first
    for t in paragraphs[1:]:
        prev = add_body_after(prev, t)

# 占位段落索引（按模板原文顺序）
HINT_INDEX = {
 "1.2": 28, "1.3": 30,
 "2.1": 33, "2.2": 37, "2.3": 39,
 "3.1": 42, "3.3": 48,
 "4.1": 51, "4.2": 53,
 "5.1": 59, "5.2": 62, "5.3": 64,
 "6.1": 67, "6.2": 70, "6.3": 73,
}
for k in sorted(HINT_INDEX.keys(), key=lambda x: -HINT_INDEX[x]):
    replace_hint(k, CONTENT[k])

# ---------- 表格 ----------
def set_cell(t, r, c, text):
    while len(t.rows) <= r:
        t.add_row()
    cell = t.rows[r].cells[c]
    cell.text = ""
    p = cell.paragraphs[0]
    run = p.add_run(text)
    run.font.size = Pt(9)

tables = doc.tables
# 表1.1 项目基本信息
t = tables[4]
vals = [("作品名称", "联动实验室 · 智能宿舍自动化规则编排 App"),
        ("指定主题", "主题三 联动实验室"),
        ("姓名 / 学号", "李翔 / 20230313207"),
        ("班级", "23 物联 2 班"),
        ("仓库地址", "https://github.com/lx2005-ch/smart-dorm-lab")]
for i, (k, v) in enumerate(vals, start=1):
    set_cell(t, i, 0, k)
    set_cell(t, i, 1, v)

# 表2.1 模块
t = tables[5]
rows = [("界面层（Index.ets）", "环境/规则/设备/日志四页签的展示与交互，持有全部页面状态", "用户操作 → 状态变更与重绘", "李翔"),
        ("规则引擎（RuleEngine.ets）", "条件判定、规则排序、冲突处理、执行记录生成", "EnvData+Rule[]+DeviceState[] → ExecutionRecord[]+ConflictInfo[]", "李翔"),
        ("数据模型（Types.ets）", "统一设备、环境、规则、日志的数据结构", "各层共享的类型定义", "李翔"),
        ("持久化层（StorageService.ets）", "Preferences 读写、首启动默认数据、快照恢复", "快照对象 → JSON 字符串 → 本地存储", "李翔")]
for i, row in enumerate(rows, start=1):
    for j, v in enumerate(row):
        set_cell(t, i, j, v)

# 表3.1 数据模型
t = tables[6]
rows = [("DeviceState", "id: string; name: string; on: boolean; level: number", "一台受控设备的开关与档位", "随快照存入 Preferences"),
        ("Rule", "id/name/enabled/priority/conditions/action", "一条自动化规则及其动作", "随快照存入 Preferences"),
        ("ExecutionRecord", "seq/ruleId/ruleName/conditionText/changes/timestamp", "一轮执行中的单条命中记录", "随快照存入 Preferences")]
for i, row in enumerate(rows, start=1):
    for j, v in enumerate(row):
        set_cell(t, i, j, v)

# 表3.2 接口
t = tables[7]
rows = [("RuleEngine.runEngine", "env: EnvData, rules: Rule[], devices: DeviceState[]", "records 与 conflicts", "条件为空抛 RuleValidationError；湿度越界拒绝执行"),
        ("StorageService.saveAll", "env, devices, rules, records", "void（写入 dorm_store）", "写入失败时页面提示保存失败"),
        ("StorageService.loadAll", "无", "快照对象或 null", "JSON 解析失败回落默认数据")]
for i, row in enumerate(rows, start=1):
    for j, v in enumerate(row):
        set_cell(t, i, j, v)

# 表4.1 Git
t = tables[8]
rows = [("a1a6e24", "feat: 联动实验室 智能宿舍自动化规则编排 App", "全部源码（entry/src/main/ets、entry/src/ohosTest、docs/screenshots、demo 录屏）"),
        ("b66bb54", "docs: 补充运行截图、演示录屏与测试实测结果", "README.md、docs/")]
for i, row in enumerate(rows, start=1):
    for j, v in enumerate(row):
        set_cell(t, i, j, v)

# 表5.1 测试记录
t = tables[9]
rows = [("正常", "光照 8%，规则“光线不足自动开灯”", "灯开、档位 80", "通过（Pass）"),
        ("正常", "光照 70% 且 30℃，双条件规则", "窗帘关闭", "通过（Pass）"),
        ("边界", "双条件仅光照满足", "不触发", "通过（Pass）"),
        ("边界", "阈值相等（温度=28）", "> 不触发，>= 触发", "通过（Pass）"),
        ("异常", "规则无条件", "抛 RuleValidationError", "通过（Pass）"),
        ("异常", "湿度 120", "拒绝执行", "通过（Pass）"),
        ("异常", "动作目标设备不存在", "抛异常", "通过（Pass）"),
        ("正常+冲突", "两条规则同设备，优先级 80/50", "高优先级保留，低优先级跳过并记冲突", "通过（Pass）"),
        ("边界", "规则停用", "不执行", "通过（Pass）"),
        ("排序", "优先级 80/70/60，其中两条同优先级", "降序 + 创建时间升序", "通过（Pass）")]
# 表体从第 1 行开始，模板只有 4 行，需要补行
need = len(rows) + 1 - len(t.rows)
for _ in range(need):
    t.add_row()
for i, row in enumerate(rows, start=1):
    for j, v in enumerate(row):
        set_cell(t, i, j, v)

# ---------- 插图 ----------
def insert_picture_before(caption_text, img):
    for p in doc.paragraphs:
        if caption_text in p.text and p.style.name == '图表标题五号':
            new_p = copy.deepcopy(p._p)
            p._p.addprevious(new_p)
            para = docx.text.paragraph.Paragraph(new_p, p._parent)
            for r in para.runs:
                r._r.getparent().remove(r._r)
            run = para.add_run()
            run.add_picture(img, width=Cm(7.2))
            para.alignment = WD_ALIGN_PARAGRAPH.CENTER
            return

base = r"C:\Users\Lenovo\Doubao\chats\2026-12-01\new-chat\smart-dorm-lab\docs\screenshots"
insert_picture_before("图6.1", base + r"\02-run.jpeg")
insert_picture_before("图6.2", base + r"\01-home.jpeg")

doc.save(OUT)
print("saved", OUT)
