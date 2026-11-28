# charls-sarcopenia-replication

复现 **CHARLS 生命历程体力活动 × 老年肌少症** 横断面研究的 WorkBuddy Skill。

对应原文：Huang Y, Wang Q, Wang G, et al. *Cross-sectional associations between physical
activity and sarcopenia at different life stages: evidence from CHARLS.*
**BMC Geriatrics** 2026;26:153. doi:[10.1186/s12877-025-06938-x](https://doi.org/10.1186/s12877-025-06938-x)

从 2014 生命历程问卷 + 2015 体检数据出发，走完「人群筛选 → AWGS 2019 判定 → 逐步调整
logistic 回归 → 森林图 → BMC 双栏稿件 PDF」全链路，每一步都有可重跑脚本和自检断言。

---

## 前置条件

| 依赖 | 说明 |
|---|---|
| WorkBuddy 桌面端 | 运行 skill 的宿主 |
| R ≥ 4.4 | 需 `haven`、`dplyr`、`tidyr`、`ggplot2`、`patchwork` |
| Python ≥ 3.9 + PyMuPDF | `pip install pymupdf`，用于渲染 PDF 与加页眉页码 |
| Chrome 或 Edge | 无头打印 HTML → PDF |
| **CHARLS 数据** | 2011 / 2013 / 2014 Life History / 2015 四波原始 `.dta`，需向[北大 CHARLS](http://charls.pku.edu.cn) 申请，**不能随仓库分发** |

没有 CHARLS 数据可以读代码、看方法，但跑不出结果。`00_check_data.R` 会逐项列出缺什么，
不会静默出错。

---

## 安装

### 方式一：git clone（推荐，可 `git pull` 更新）

```bash
# macOS / Linux
git clone https://github.com/<you>/charls-sarcopenia-replication.git \
  ~/.workbuddy/skills/charls-sarcopenia-replication

# Windows PowerShell
git clone https://github.com/<you>/charls-sarcopenia-replication.git `
  "$env:USERPROFILE\.workbuddy\skills\charls-sarcopenia-replication"
```

克隆后**新开一个对话**才会加载（技能列表在会话初始化时注入）。

### 方式二：zip 上传

在 WorkBuddy 左侧「专家·技能·连接器」→「技能」→「添加技能」→「上传技能」，
拖入 `charls-sarcopenia-replication.zip`。

### 方式三：项目级（随分析仓库走）

把本目录放到 `<你的分析项目>/.workbuddy/skills/charls-sarcopenia-replication/`，
提交进仓库，协作者 clone 后自动拥有。

---

## 使用

在 WorkBuddy 对话里说「用 CHARLS 数据复现肌少症研究」，或直接跑脚本：

```bash
# 在项目根目录执行，默认 F:/CHARLS/sarcopenia_replicate，可传参覆盖
Rscript scripts/prep_data.R      .   # 首次运行：从压缩包解出 2 个源文件
Rscript scripts/00_check_data.R  .   # 校验 19 项（9 文件 + 9 变量组 + Chrome）
Rscript scripts/01_cohort.R      .   # 人群 / 暴露 / 结局 / 协变量 / Table 1
Rscript scripts/02_models.R      .   # 4 暴露 × 5 结局 × 4 模型
Rscript scripts/03_forest.R      .   # 森林图
python  scripts/04_manuscript.py .   # 装配稿件
python  scripts/05_render_pdf.py .   # 渲染 PDF
```

`prep_data.R` 只做一件事：把 `Health_History.zip` 和 `CHARLS2013_Dataset.zip` 里的
`Health_History.dta`、`PSU.dta`、`Demographic_Background.dta` 解到 `<项目根>/data/`。
已存在的文件会跳过，可以反复跑。

skill 约定的交互节奏：**每跑完一步汇报结果，确认后再进下一步**（`SKILL.md` 里写死了这条规则）。

### 目录约定

```
<项目根>/
├── data/            # 从 CHARLS 压缩包解出的分波 .dta
│   ├── lh2014/
│   └── w2013/
├── config/
│   └── author.json  # 作者信息，见下
├── results/         # 全部表格、图、稿件
└── output/          # 中间 HTML、日志、页面预览
```

原始 CHARLS 文件的路径**不再写死在脚本里**。`00_check_data.R` 和 `01_cohort.R` 顶部会解析一个
`CHARLS_RAW` 根目录，指向含 `CHARLS2011/`、`CHARLS2013/`、`CHARLS2015/` 的那一层：

```bash
# Windows（永久，新终端生效）
setx CHARLS_RAW "D:/data/CHARLS"

# Windows（仅当前窗口）
set CHARLS_RAW=D:/data/CHARLS

# Linux / macOS
export CHARLS_RAW=/path/to/CHARLS
```

不设也能跑：脚本会依次探测 `F:/CHARLS`、`C:/CHARLS`、`D:/CHARLS`、`E:/CHARLS`、
`./CHARLS`、`../CHARLS`、`/data/CHARLS`、`~/CHARLS`，命中第一个就用。全都没命中时会给出
明确的报错，告诉你该设哪个变量。**换机器只需设一次 `CHARLS_RAW`，不用改任何一行代码。**

---

## 作者信息（不要提交真实身份到公开仓库）

`04_manuscript.py` 默认输出占位符 `[First author]` / `[Department], [Institution]` / `[email]`。
把 `assets/author.example.json` 复制到 `<项目根>/config/author.json` 再填：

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

`config/` 已在 `.gitignore` 里，不会被误提交。

---

## 产出

| 文件 | 内容 |
|---|---|
| `results/table1_full.csv` | 基线表，6 列 × 34 行（All + 三分类 + P） |
| `results/table2_full.csv` | OR 表，4 暴露 × 5 结局 × 4 模型，论文嵌套版式 |
| `results/models_long.csv` | 80 个估计值（OR、95%CI、P、n） |
| `results/fig1_forest.png` | 表格式森林图（Unadjusted + Adjusted 双栏） |
| `results/manuscript.json` / `.pdf` | BMC 双栏英文稿，A4，含页眉页码 |

---

## 复现质量

以原文 Table 2（Model 4，20 个 OR）为靶：

| 指标 | 值 |
|---|---|
| mean \|diff\| | 0.128 |
| max \|diff\| | 0.44（LMP，0–40 岁） |
| 方向一致 | 14 / 20 |
| 主结局 Sarcopenia 的 4 个 OR 偏差 | 0.06 / 0.10 / 0.03 / 0.02 |

体力活动五档分布、城乡、饮酒几乎与原文逐位吻合（82.9/3.2/12.8/8.0/17.1 vs
83.2/3.3/12.7/7.8/16.8；城乡 36.1/63.9 精确命中）。

`references/paper_targets.md` 记录了全部靶值、每条分析口径的依据，以及**原文自身的 6 处
内部矛盾**（Table 2 与自身 N 不符、正文把未调整 OR 当调整后 OR、椅子高度写错等）。
复现报告里应当如实写出，不要替原文圆场。

---

## 已知限制

- 协变量中的教育、睡眠分布无法与原文对上（原文未说明切分方式），已记入
  `references/paper_targets.md` 第 6 项
- 未使用 CHARLS 抽样权重，方差偏小
- 项目根目录默认值仍是 `F:/CHARLS/sarcopenia_replicate`，但每一步都接受命令行参数覆盖
  （`Rscript scripts/01_cohort.R /your/project/root`），无需改代码

---

## License

脚本与文档以 MIT 协议发布。参考文献列表来自原文，版权归原作者与期刊所有。
CHARLS 数据的使用须遵守北京大学国家发展研究院的数据使用协议。
