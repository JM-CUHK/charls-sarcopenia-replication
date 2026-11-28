---
name: charls-sarcopenia-replication
description: 复现 CHARLS 生命历程体力活动与老年肌少症的横断面研究（BMC Geriatrics 2026;26:153）。当用户要求用 CHARLS 数据做"体力活动×肌少症"复现、按 AWGS 2019 判定肌少症、构建 4 暴露×5 结局×4 模型的逐步调整 logistic 回归、画森林图，或要产出 BMC 双栏版式的英文稿件 PDF 时使用。触发词：CHARLS 肌少症复现、生命历程体力活动、AWGS 2019、sarcopenia replication、BMC Geriatrics 版式。
agent_created: true
---

# CHARLS 生命历程体力活动 × 肌少症复现

## 这个 skill 做什么

把 BMC Geriatrics 2026;26:153（Huang et al., CHARLS 2014 生命历程 × 2015 体检 →
肌少症）的分析链完整复现一遍，并产出一份与原文版式一致的英文稿 PDF。

固定 **四个步骤**，脚本在 `scripts/`，全部可重跑：

| 步骤 | 脚本 | 产出 |
|---|---|---|
| 0 数据校验 | `00_check_data.R` | `results/data_check.csv`（9 文件 + 9 组变量 + Chrome 工具链） |
| 1 人群/暴露/结局/协变量/基线表 | `01_cohort.R` | `data/analytic.rds`、`results/table1_full.csv`、`cohort_flow.csv`、`summary.json` |
| 2 逐步调整 logistic 回归 | `02_models.R` | `results/models_long.csv`（80 个估计）、`table2_full.csv` |
| 3 森林图 | `03_forest.R` | `results/fig1_forest.png`、`fig_forest_vs_published.png` |
| 4 装配稿件 | `04_manuscript.py` | `results/manuscript.json` |
| 5 渲染 PDF | `05_render_pdf.py` | `results/manuscript.pdf` |

## 交互规则（重要）

用户要求**逐步汇报**：每跑完一个步骤，汇报该步结果，**询问是否继续**，得到确认后再跑下一步。
不要一口气跑完四个步骤再汇报。第 3 步完成后才进入 PDF 输出。

汇报时给具体数字（n、率、OR 与 95%CI、与原文的偏差），不要只说"已完成"。

## 依赖

- R 4.6.1：`Rscript`（haven、dplyr、tidyr、ggplot2）
- Python 3 + PyMuPDF（`pip install pymupdf`）——用当前 WorkBuddy 内置的 Python 即可
- Chrome：`C:\Program Files\Google\Chrome\Application\chrome.exe`
- 项目根目录默认 `F:/CHARLS/sarcopenia_replicate`，可传参覆盖

## 路径配置（换机器必看）

原始 CHARLS 数据的位置由环境变量 `CHARLS_RAW` 指定，指向含 `CHARLS2011/`、
`CHARLS2013/`、`CHARLS2015/` 的那一层目录：

```bash
setx CHARLS_RAW "D:/data/CHARLS"      # Windows 永久
export CHARLS_RAW=/path/to/CHARLS     # Linux / macOS
```

未设置时脚本会依次探测 `F:/CHARLS`、`C:/CHARLS`、`D:/CHARLS`、`E:/CHARLS`、
`./CHARLS`、`../CHARLS`、`/data/CHARLS`、`~/CHARLS`。全部落空会明确报错并提示
该设哪个变量。**不要为此去改脚本源码。**

## 作者信息（第一次使用时必须设置）

**本 skill 不含任何作者姓名、单位、邮箱**，`04_manuscript.py` 默认输出占位符
`[First author]` / `[Department], [Institution]` / `[email]`，并在终端提示。

第一次运行前，把 `assets/author.example.json` 复制到
`<项目根目录>/config/author.json` 再填真实信息：

```json
{
 "running_head": "Zhang et al. Life-course physical activity and sarcopenia",
 "authors": [{"name": "San Zhang", "sup": "1", "corr": true}],
 "affiliations": {"1": "Department of ..., ..., China"},
 "corresponding": "*Correspondence: xxx@example.edu.cn",
 "contributions": "SZ conceived the study, ...",
 "acknowledgements": "The authors thank ..."
}
```

字段可只填一部分，其余自动用占位符补齐。没有这个文件也能跑，但 PDF 上会是占位符，
**不要拿它投稿**。

运行顺序（在项目根目录执行）：

```bash
Rscript <skill>/scripts/01_cohort.R  .
Rscript <skill>/scripts/02_models.R  .
Rscript <skill>/scripts/03_forest.R  .
python  <skill>/scripts/04_manuscript.py .
python  <skill>/scripts/05_render_pdf.py .
```

## 需要的数据

```
$CHARLS_RAW/
├── 2014 CHARLS Life History Survey/
│   ├── Health_History.dta          # hc023s1..s96, hc024_1_s1..s7  暴露
│   └── w2013/{PSU,Demographic_Background}.dta
├── CHARLS2011/demographic_background.dta    # bd001 教育（最全）
├── CHARLS2015/
│   ├── Biomarker.dta               # 握力/身高/体重/步速/椅子/平衡
│   ├── Demographic_Background.dta  # 性别 ba000_w2_3、出生年 ba004_w3_1、婚姻 be001
│   ├── Sample_Infor.dta            # died
│   ├── Health_Status_and_Functioning.dta  # da049 睡眠、da059/da061 吸烟、da067 饮酒
│   ├── Household_Income.dta        # ge006..ge010_10 人均支出
│   └── Household_Member.dta        # 家庭规模
```

缺任何一个，`00_check_data.R` 会报 MISSING 并指出缺哪组变量。

其中 `data/lh2014/Health_History.dta` 与 `data/w2013/PSU.dta` 在原始发布包里是压缩的，
第一次使用先跑一次：

```bash
Rscript scripts/prep_data.R <项目根目录>
```

它会把 `Health_History.zip` 和 `CHARLS2013_Dataset.zip` 里的三个 .dta 解到 `data/` 下，
已存在则跳过，可重复执行。

## 关键分析口径

这些口径是逐条试错定下来的，**改任何一条都会让结果偏离原文**，详见
`references/paper_targets.md`。

- **ID 对齐**：2011 是 11 位 ID，需
  `paste0(substr(ID,1,9),"0",substr(ID,nchar(ID)-1,nchar(ID)))` 补成 12 位。
- **暴露**：`hc023s1==1` 为"曾规律活动"；`hc024_1_s1..s3 / s4..s5 / s6..s7`
  分别对应 0-40 / 41-65 / >65 岁；三档可重叠，`Ever` = 任一年龄段。
- **身高**：39 条以米录入（1.51），必须在"有体格检查记录"筛选后立刻
  `ifelse(height<100 & >3, ×100)`，再限 120–220；否则 SMI 出现 −18,495。
- **步速**：用 **4 m 折算**（`4/时间`），不是 2.5 m；再清理 `<0.1 | >2.5` 的离谱值。
  2.5 m 口径会让 LMP 命中 85%。
- **SMI**：`0.193×weight + 0.107×height(cm) − 4.157×sex − 0.037×age − 2.631`
  （男=1，女=2），`ASM/身高²`；低肌肉量 = 性别特异**样本内第 20 百分位**。
- **LMP**：`步速(4m)<1.0 | 椅子≥12s | SPPB≤9`。SPPB 含平衡项，
  **平衡缺失时只丢 SPPB 项，不要把整条判定置 NA**（否则 6 例被静默归入非肌少症）。
- **吸烟**：`da061==2` 是"已戒烟"，必须计为**不吸烟**；否则吸烟率虚高到 44%。
- **教育**：用 3 分类（<初中 / 初中 / 高中及以上），`edu_raw 1-4 / 5 / 6+`。
- **协变量**：年龄、性别、城乡、教育、人均支出四分位、婚姻、吸烟、饮酒、睡眠(<7h)。
- **表 1**：`年龄/性别/城乡/教育/支出四分位/婚姻/睡眠/吸烟/饮酒/PA` 十组，
  列 = All + 三分类 + P 值；连续变量 ANOVA，分类变量卡方，PA 各档对余下做卡方。

## 复现靶子

`02_models.R` 会自动比对原文 Table 2（Model 4 的 20 个 OR），输出
`results/model_vs_published.csv`。当前实测 **mean |diff| = 0.13，max 0.44，
方向一致 14/20**。偏差集中在 **LMP 与 Possible sarcopenia** 两个结局——
原文这两列本身与它自己的 LMM/LMS 不同调（详见 `references/paper_targets.md`）。
`Sarcopenia` 这个主结局吻合最好（4 个暴露的 OR 分别差 0.06/0.10/0.03/0.02）。

若某次运行 mean |diff| 明显变大（>0.20），说明上游口径被改坏了，先查身高单位、
步速口径、吸烟编码这三处。

## 已知的原文问题

原文有 6 处内部矛盾或不可复现处，**不要在复现结果里替它圆回来**，照实报告：
见 `references/paper_targets.md` 的"原文问题"一节。

## 排错

- R 在 Windows 下写 CSV：**表头用英文**，中文列名会乱码。
- 图内文字**一律英文**，中文在默认设备渲染成方块。
- `left_join` 报 `communityID` 不存在：demo 表没选该列，从 outcome 组件带入。
- `as.formula` 空 rhs 报错：`rhs <- if (nzchar(trimws(cov))) paste(...) else x`。
- PDF 第 2 页正文重复：Chrome 对 `column-span: all` 有缺陷，
  必须**交替输出独立 `.cols` 块与 `.span` 块**，不能嵌套。
- 双栏高度不均：`.cols > *` 全设 `break-inside: avoid-column` 会让段落无法跨栏，
  只对 `h2/h3` 设即可。
- `05_render_pdf.py` 报 `relative path can't be expressed as a file URI`：
  传项目根目录时用绝对路径（脚本已 `.resolve()`）。

## 资源

- `scripts/00_check_data.R` … `05_render_pdf.py`
- `assets/bmc_template.html` — BMC 双栏 CSS 模板（A4，17/15/16mm 页边距，Times 9.4pt）
- `assets/references.json` — 原文 50 条参考文献
- `assets/author.example.json` — 作者信息模板（复制到 `<项目>/config/author.json` 使用）
- `references/paper_targets.md` — 原文全部靶值、口径依据、6 处问题
