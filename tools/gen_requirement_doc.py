"""生成《软件需求说明书》DOCX（联动实验室项目）。"""

import os
from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

CN_BODY = '宋体'
CN_HEAD = '黑体'
EN_FONT = 'Times New Roman'


def set_run_font(run, cn=CN_BODY, en=EN_FONT, size=12, bold=False):
    run.font.name = en
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = RGBColor(0, 0, 0)
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.find(qn('w:rFonts'))
    if rfonts is None:
        rfonts = OxmlElement('w:rFonts')
        rpr.append(rfonts)
    rfonts.set(qn('w:eastAsia'), cn)
    rfonts.set(qn('w:ascii'), en)
    rfonts.set(qn('w:hAnsi'), en)


def style_font(style, cn, size, bold, space_before=0, space_after=0):
    style.font.name = EN_FONT
    style.font.size = Pt(size)
    style.font.bold = bold
    style.font.color.rgb = RGBColor(0, 0, 0)
    rpr = style.element.get_or_add_rPr()
    rfonts = rpr.find(qn('w:rFonts'))
    if rfonts is None:
        rfonts = OxmlElement('w:rFonts')
        rpr.append(rfonts)
    rfonts.set(qn('w:eastAsia'), cn)
    rfonts.set(qn('w:ascii'), EN_FONT)
    rfonts.set(qn('w:hAnsi'), EN_FONT)
    pf = style.paragraph_format
    pf.space_before = Pt(space_before)
    pf.space_after = Pt(space_after)
    pf.keep_with_next = True


def body(doc, text, indent=True):
    p = doc.add_paragraph(text, style='Normal')
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    fmt = p.paragraph_format
    fmt.line_spacing_rule = WD_LINE_SPACING.ONE_POINT_FIVE
    fmt.space_before = Pt(0)
    fmt.space_after = Pt(0)
    fmt.first_line_indent = Pt(24)
    return p


def bullet(doc, text):
    p = doc.add_paragraph(text, style='Normal')
    fmt = p.paragraph_format
    fmt.line_spacing_rule = WD_LINE_SPACING.ONE_POINT_FIVE
    fmt.space_before = Pt(0)
    fmt.space_after = Pt(0)
    fmt.left_indent = Pt(24)
    fmt.first_line_indent = Pt(0)
    return p


def shade(cell, color='F2F2F2'):
    tcpr = cell._element.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:val'), 'clear')
    shd.set(qn('w:color'), 'auto')
    shd.set(qn('w:fill'), color)
    tcpr.append(shd)


def set_cell_text(cell, text, bold=False, align=WD_ALIGN_PARAGRAPH.LEFT):
    cell.text = ''
    p = cell.paragraphs[0]
    p.alignment = align
    p.paragraph_format.first_line_indent = Pt(0)
    p.paragraph_format.left_indent = Pt(0)
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(2)
    run = p.add_run(text)
    set_run_font(run, size=10.5, bold=bold)
    cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER


def add_table(doc, caption, header, rows, widths=None, center_cols=None):
    cap = doc.add_paragraph(caption, style='Caption')
    cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    cap.paragraph_format.space_before = Pt(4)
    cap.paragraph_format.space_after = Pt(4)
    for run in cap.runs:
        set_run_font(run, size=10.5)

    table = doc.add_table(rows=1, cols=len(header))
    table.style = 'Table Grid'
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = True
    hdr = table.rows[0]
    hdr.allow_break_across_pages = False
    trpr = hdr._tr.get_or_add_trPr()
    th = OxmlElement('w:tblHeader')
    trpr.append(th)
    for i, text in enumerate(header):
        set_cell_text(hdr.cells[i], text, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER)
        shade(hdr.cells[i])

    for row in rows:
        tr = table.add_row()
        tr.allow_break_across_pages = False
        for i, text in enumerate(row):
            align = WD_ALIGN_PARAGRAPH.LEFT
            if center_cols and i in center_cols:
                align = WD_ALIGN_PARAGRAPH.CENTER
            set_cell_text(tr.cells[i], text, align=align)

    if widths:
        for row in table.rows:
            for i, w in enumerate(widths):
                row.cells[i].width = Cm(w)
    return table


def build(path):
    doc = Document()

    sec = doc.sections[0]
    sec.page_height = Cm(29.7)
    sec.page_width = Cm(21.0)
    sec.top_margin = Cm(2.5)
    sec.bottom_margin = Cm(2.5)
    sec.left_margin = Cm(2.5)
    sec.right_margin = Cm(2.5)

    style_font(doc.styles['Normal'], CN_BODY, 12, False)
    style_font(doc.styles['Title'], CN_HEAD, 18, True, 0, 18)
    style_font(doc.styles['Subtitle'], '楷体', 12, False, 0, 12)
    style_font(doc.styles['Heading 1'], CN_HEAD, 16, True, 14, 6)
    style_font(doc.styles['Heading 2'], CN_HEAD, 14, True, 11, 5)
    style_font(doc.styles['Heading 3'], CN_HEAD, 12, True, 9, 4)
    style_font(doc.styles['Caption'], CN_BODY, 10.5, False, 4, 4)

    title = doc.add_paragraph('软件需求说明书', style='Title')
    title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    sub = doc.add_paragraph('联动实验室 · 智能宿舍自动化规则编排 App', style='Subtitle')
    sub.alignment = WD_ALIGN_PARAGRAPH.CENTER

    info_rows = [
        ['项目名称', '联动实验室（智能宿舍自动化规则编排 App）'],
        ['选题方向', '主题三：联动实验室——智能宿舍自动化规则编排'],
        ['GitHub 仓库', 'https://github.com/lx2005-ch/smart-dorm-lab'],
        ['GitHub 账号', 'lx2005-ch'],
        ['开发者', '李翔（学号 20230313207，23 物联网工程 2 班）'],
        ['文档版本', 'V1.0'],
    ]
    add_table(doc, '表1 项目基本信息', ['项目', '内容'], info_rows, widths=[4.0, 11.0], center_cols=[0])

    doc.add_heading('1 引言', level=1)
    doc.add_heading('1.1 编写目的', level=2)
    body(doc, '本文档用于明确联动实验室 App 的功能范围、模块划分、数据模型、接口定义、测试方案与验收方式，'
              '作为开发、自测与期末验收的依据。文档面向任课教师与开发者本人，不涉及商业保密内容。')

    doc.add_heading('1.2 项目范围', level=2)
    body(doc, '项目实现一个可在 HarmonyOS 设备上真实运行的 Stage 模型应用：用户为智能宿舍设计「满足条件时执行设备动作」'
              '的联动规则，在可调的模拟环境中运行规则引擎，观察设备状态变化、执行顺序与冲突处理结果，'
              '全部规则、设备、环境与日志在应用退出后仍可恢复。项目不接入真实硬件、不依赖云平台，'
              '所有设备与环境数据均为本地 Mock 数据。')

    doc.add_heading('1.3 术语与缩略语', level=2)
    add_table(doc, '表2 术语表', ['术语', '说明'],
              [
                  ['规则（Rule）', '由若干触发条件与若干设备动作组成的联动描述'],
                  ['条件（Condition）', '对环境指标（温度、湿度、光照）的一次比较判断'],
                  ['动作（Action）', '把指定设备设置为目标开关状态与目标档位'],
                  ['触发', '规则的全部条件在同一轮模拟中同时成立'],
                  ['优先级', '0 到 100 的整数，数值越大越先执行，冲突时优先保留其结果'],
                  ['执行序号（seq）', '同一轮执行中规则被处理的先后编号，从 1 开始递增'],
                  ['二级限流', 'GitHub 对短时间高频请求的临时限制，与业务逻辑无关'],
              ], widths=[3.5, 11.5], center_cols=[0])

    doc.add_heading('2 系统概述', level=1)
    doc.add_heading('2.1 建设目标', level=2)
    body(doc, '面向宿舍场景，把「人手关灯、开空调、拉窗帘」这类重复操作抽象为可编辑的自动化规则，'
              '并提供一个可反复试验的模拟环境。目标是让学生完整走通「建模—规则计算—状态变更—日志追溯—数据持久化」'
              '这条业务闭环，而不是堆叠若干个互不相关的界面。')

    doc.add_heading('2.2 用户与使用场景', level=2)
    bullet(doc, '场景一：设置规则。学生为「温度高于 28℃ 自动开空调」建立规则，设置优先级 80。')
    bullet(doc, '场景二：调整环境。把温度滑到 32℃、湿度调到 28%，观察空调自动开启与日志记录。')
    bullet(doc, '场景三：发现冲突。两条规则同时控制照明灯，日志显示高优先级规则生效、低优先级动作被跳过。')
    bullet(doc, '场景四：退出恢复。杀掉应用进程后重进，规则列表、设备状态与历史日志依然存在。')

    doc.add_heading('2.3 运行环境', level=2)
    add_table(doc, '表3 运行环境', ['项目', '要求'],
              [
                  ['开发工具', 'DevEco Studio 5.0.13 及以上'],
                  ['SDK', 'HarmonyOS SDK API 17（5.0.5）'],
                  ['语言与框架', 'ArkTS / ArkUI（Stage 模型）'],
                  ['运行设备', 'Phone、Tablet 或 2in1 模拟器/真机'],
                  ['测试框架', '@ohos/hypium 1.0.19'],
                  ['数据存储', '@kit.ArkData 中的 Preferences'],
              ], widths=[4.0, 11.0], center_cols=[0])

    doc.add_heading('3 功能需求', level=1)
    body(doc, '系统共划分 8 项功能需求，每项均给出标识、内容与验收要点，编号在后续模块划分与测试章节中沿用。')
    add_table(doc, '表4 功能需求清单', ['编号', '功能', '需求描述', '验收要点'],
              [
                  ['FR-01', '设备控制', '提供照明灯、空调、电动窗帘、加湿器 4 类可控设备，'
                   '每台设备具备开关状态与 0—100 档位，可手动控制', '设备页可见 4 台设备，开关与档位调整即时生效'],
                  ['FR-02', '环境模拟', '提供温度、湿度、光照 3 项可调环境数据，'
                   '并内置「炎热干燥」「阴冷潮湿」两组场景一键切换', '滑杆调整后数值实时刷新，场景按钮可改变三项数据'],
                  ['FR-03', '规则管理', '支持新增、修改优先级、启用/停用、删除规则；'
                   '内置 4 条示例规则，其中不少于 1 条为双条件规则', '规则页可完成四类操作，规则总数与状态即时反映'],
                  ['FR-04', '规则引擎', '按实际环境输入计算触发结果，多条件为「与」关系；'
                   '记录触发条件、设备变化与执行顺序', '运行后日志给出 seq、条件文本与设备前后状态'],
                  ['FR-05', '冲突处理', '同一设备被多条规则控制时，按优先级保留高优先级结果，'
                   '低优先级动作跳过并写明原因', '冲突发生时环境页出现冲突提示，日志标注跳过与冲突对象'],
                  ['FR-06', '执行日志', '保存最近 50 条执行记录，含规则名、优先级、条件、'
                   '设备变化、冲突说明与时间', '日志页按时间倒序展示，条目信息完整'],
                  ['FR-07', '持久化恢复', '环境、设备、规则与日志写入 Preferences，'
                   '进程结束后重新进入可恢复', '杀进程重进后数据与退出前一致'],
                  ['FR-08', '场景演练', '支持至少 2 组环境场景的模拟演练，'
                   '保存设备设置、规则与执行记录', '两组场景分别运行后可对比设备与日志结果'],
              ], widths=[1.6, 2.4, 6.6, 4.4], center_cols=[0, 1])

    doc.add_heading('4 系统模块划分与相互关系', level=1)
    body(doc, '系统按「界面层—业务层—数据层」三段划分，模块之间以接口调用串联，界面层不直接读写存储，'
              '业务层不感知具体界面。规则引擎为纯函数实现，可脱离界面独立测试。')
    add_table(doc, '表5 模块职责', ['模块', '文件', '职责', '依赖'],
              [
                  ['界面层', 'pages/Index.ets', '四个页签（环境/规则/设备/日志）、交互事件、状态刷新、结果提示',
                   '调用 RuleEngine 与 StorageService'],
                  ['业务层', 'model/RuleEngine.ets', '条件判定、规则排序、冲突仲裁、生成执行记录', '仅依赖 model/Types'],
                  ['业务层', 'model/Types.ets', '设备、环境、规则、日志等数据结构与枚举定义', '无'],
                  ['数据层', 'service/StorageService.ets', 'Preferences 初始化、快照读写、默认数据装配',
                   '依赖 @kit.ArkData'],
                  ['入口', 'entryability/EntryAbility.ets', '应用生命周期、加载主页、初始化存储', '依赖 StorageService'],
                  ['测试', 'ohosTest/ets/test/RuleEngine.test.ets', '10 条自动化用例，覆盖正常、边界、异常与排序',
                   '依赖 RuleEngine'],
              ], widths=[2.4, 5.0, 5.2, 4.4], center_cols=[0])

    body(doc, '模块交互顺序为：EntryAbility 启动时初始化存储；Index 页面在 aboutToAppear 阶段读取快照，'
              '若无快照则装载默认设备与 4 条示例规则；用户调整环境后触发 RuleEngine.evaluate，'
              '引擎返回新的设备状态、执行记录与冲突列表，界面据此刷新并调用 StorageService.save 落盘。')

    doc.add_heading('5 数据模型', level=1)
    body(doc, '全部数据模型位于 model/Types.ets，均为可 JSON 序列化的纯数据结构，直接用于 Preferences 快照。')
    add_table(doc, '表6 核心数据结构', ['结构', '字段', '说明'],
              [
                  ['DeviceState', 'id、name、type、on、level、updatedAt',
                   '设备标识、名称、设备类型枚举、开关、档位、更新时间'],
                  ['EnvState', 'temperature、humidity、light', '温度（℃）、湿度（%）、光照（%），湿度与光照限定 0—100'],
                  ['RuleCondition', 'metric、op、threshold', '指标枚举、比较运算符（> >= < <= ==）、阈值'],
                  ['RuleAction', 'deviceId、targetOn、targetLevel', '目标设备、目标开关、目标档位'],
                  ['Rule', 'id、name、enabled、priority、conditions、actions、createdAt',
                   '规则标识、名称、启用状态、优先级、条件集合、动作集合、创建时间'],
                  ['DeviceChange', 'deviceId、deviceName、fromOn、toOn、fromLevel、toLevel', '单台设备一次变化的前后状态'],
                  ['ExecutionRecord', 'seq、ruleId、ruleName、priority、timestamp、conditionText、'
                   'changes、skipped、skipReason、conflictWithRuleId', '一条触发记录，含执行序号与冲突信息'],
                  ['ConflictInfo', 'deviceId、deviceName、winnerRuleId、winnerRuleName、'
                   'loserRuleId、loserRuleName、resolution', '冲突对象与仲裁说明'],
                  ['AppSnapshot', 'version、env、devices、rules、records、savedAt', '持久化快照，版本号用于后续兼容'],
              ], widths=[3.0, 7.0, 6.0], center_cols=[0])

    doc.add_heading('6 接口定义', level=1)
    body(doc, '业务接口以静态方法形式暴露，调用方只需提供当前环境、规则集合与设备集合，不持有任何内部状态。')
    add_table(doc, '表7 主要接口', ['接口', '签名', '返回/异常'],
              [
                  ['规则执行', 'RuleEngine.evaluate(env: EnvState, rules: Rule[], devices: DeviceState[]): EngineResult',
                   '返回记录、设备、冲突与命中数量；环境非法、规则缺条件、动作指向不存在设备时抛 RuleValidationError'],
                  ['条件判定', 'RuleEngine.matchRule(rule: Rule, env: EnvState): boolean',
                   '条件全部满足返回 true；条件为空抛异常'],
                  ['规则排序', 'RuleEngine.sortRules(rules: Rule[]): Rule[]',
                   '返回优先级降序、同优先级按创建时间升序的新数组'],
                  ['存储初始化', 'StorageService.init(context: common.Context): Promise<void>', '重复调用直接返回'],
                  ['快照保存', 'StorageService.save(snapshot: AppSnapshot): Promise<boolean>',
                   '写入并 flush，返回是否成功'],
                  ['快照读取', 'StorageService.load(): Promise<AppSnapshot | null>',
                   '无数据或解析失败返回 null'],
                  ['清空数据', 'StorageService.clear(): Promise<boolean>', '删除快照并 flush'],
              ], widths=[2.4, 8.0, 5.6], center_cols=[0])

    doc.add_heading('7 核心业务规则', level=1)
    body(doc, '规则引擎的一次执行包含以下固定步骤，顺序不可调换：')
    bullet(doc, '校验环境数据，湿度与光照越界、出现非法数字时终止本次执行并提示。')
    bullet(doc, '只保留启用状态的规则，按优先级降序排序，优先级相同则创建时间早的在前，保证执行顺序稳定可复现。')
    bullet(doc, '逐条判断条件，多个条件为「与」关系，任一条件不成立即跳过该规则。')
    bullet(doc, '命中规则后逐条应用动作；若目标设备已被优先级更高的规则控制，则跳过该动作并写入冲突记录。')
    bullet(doc, '每条命中规则生成一条执行记录，seq 从 1 递增，记录条件文本、设备前后状态与冲突说明。')
    body(doc, '冲突仲裁采用「先执行者保留、后执行者跳过」策略，与优先级排序一致，因此高优先级规则的结果不会被低优先级覆盖，'
              '既保证结果确定，也能在日志中还原完整的处理过程。')

    doc.add_heading('8 非功能需求', level=1)
    add_table(doc, '表8 非功能需求', ['类别', '要求'],
              [
                  ['性能', '单轮规则执行在 50 条规则以内应即时完成（实际为毫秒级），界面无可感知卡顿'],
                  ['可靠性', '快照写入失败不影响界面继续使用，仅在页面提示保存失败；解析失败回落默认数据'],
                  ['可维护性', '业务逻辑与界面分离，规则引擎不引用任何 UI 组件；数据结构集中在单一文件'],
                  ['可测试性', '规则引擎为纯函数，6 项核心行为均可通过 Hypium 直接断言'],
                  ['易用性', '四个页签职责单一，运行规则后给出明确的触发与冲突提示'],
              ], widths=[3.0, 13.0], center_cols=[0])

    doc.add_heading('9 测试方案', level=1)
    body(doc, '自动化测试位于 entry/src/ohosTest/ets/test/RuleEngine.test.ets，共 10 条用例，'
              '覆盖正常、边界、异常与排序四类场景，可在 DevEco Studio 中直接运行。')
    add_table(doc, '表9 自动化测试用例', ['序号', '用例', '类型', '输入（Mock）', '预期结果'],
              [
                  ['1', 'normal_single_condition_triggers', '正常', '光照 8%，规则「光照 < 20 则开灯」',
                   '命中 1 条，灯开、档位 80，seq=1'],
                  ['2', 'normal_two_conditions_all_match', '正常', '光照 70%、温度 30℃，双条件规则',
                   '命中 1 条，窗帘关闭、档位 0'],
                  ['3', 'boundary_two_conditions_partial_match', '边界', '光照 70%、温度 25℃',
                   '命中 0 条，窗帘保持开启'],
                  ['4', 'boundary_threshold_equal_value', '边界', '温度 28 与阈值 28、光照 60 与阈值 60',
                   '严格大于不触发，大于等于触发，命中 1 条'],
                  ['5', 'exception_rule_without_conditions', '异常', '规则条件为空数组',
                   '抛 RuleValidationError，field=conditions'],
                  ['6', 'exception_env_humidity_out_of_range', '异常', '湿度 120',
                   '抛异常并终止执行'],
                  ['7', 'exception_action_target_missing_device', '异常', '动作指向 dev_unknown',
                   '抛异常，不产生执行记录'],
                  ['8', 'conflict_lower_priority_skipped', '正常+冲突', '高优先级开灯 90、低优先级关灯 0',
                   '保留高优先级结果，冲突 1 条，低优先级 skipped=true'],
                  ['9', 'disabled_rule_not_executed', '边界', '规则 enabled=false',
                   '命中 0 条，设备状态不变'],
                  ['10', 'order_sort_by_priority_then_created', '排序', '优先级 20 与 90 各一条',
                   '排序结果高优先级在前，记录 seq=1 为高优先级规则'],
              ], widths=[1.2, 4.4, 2.0, 4.8, 3.6], center_cols=[0, 2])

    body(doc, '手工验证流程：环境页将光照调至 10% 运行规则，检查灯光开启与日志条目；'
              '再调至 75% 且温度 32℃ 运行，检查双条件规则与冲突提示；退出应用后重新进入，检查规则、设备与日志是否恢复。')

    doc.add_heading('10 验收方式', level=1)
    add_table(doc, '表10 验收标准', ['验收项', '判定方式'],
              [
                  ['真实交互', '在模拟器或真机上完成环境调整、规则新增/启停、设备联动、日志查看，无静态占位页面'],
                  ['核心业务规则', '运行规则后由引擎计算得出设备变化，日志中的条件文本与实际环境一致'],
                  ['冲突处理', '构造两条规则同时控制同一设备，界面给出冲突提示且高优先级结果生效'],
                  ['数据恢复', '杀进程重进，环境、设备、规则、日志与退出前一致'],
                  ['测试覆盖', '10 条 Hypium 用例全部通过，覆盖正常、边界、异常'],
                  ['提交留存', '仓库内包含源码、需求说明书与本文件，提交记录可追溯到本人账号'],
              ], widths=[3.4, 12.6], center_cols=[0])

    doc.add_heading('11 项目分工与提交约定', level=1)
    body(doc, '本项目由李翔独立完成，不组队，因此模块划分不涉及跨人接口协商；'
              '界面层、业务层、数据层与测试均由本人设计与实现，接口定义已在第 6 章给出，便于后续扩展为多人协作。')
    add_table(doc, '表11 分工与产出', ['角色', '负责内容', '产出'],
              [
                  ['李翔（lx2005-ch）', '需求分析、数据建模、规则引擎、界面实现、持久化、自动化测试、文档',
                   '全部源码、需求说明书、README、录屏'],
              ], widths=[3.4, 7.6, 5.0], center_cols=[0])
    body(doc, '提交约定：所有代码由本人 GitHub 账号 lx2005-ch 提交至仓库 smart-dorm-lab，'
              '按功能拆分提交（骨架与配置、数据模型与引擎、界面与持久化、测试与文档），提交信息说明改动范围，'
              '便于评阅时逐条核对代码贡献。')

    doc.save(path)
    print('saved:', path)


if __name__ == '__main__':
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'docs')
    os.makedirs(out_dir, exist_ok=True)
    build(os.path.join(out_dir, '软件需求说明书.docx'))
