# CDISC Pilot 01 Alzheimer Clinical Data Project

基于 CDISC 官方 Pilot 01 阿兹海默试验公开数据，用 SAS 演示一条可复现的临床数据工作流：

**读取 SDTM XPT → 数据 QC → 构建 ADSL / ADLB → 生成 Table 1 基线人口学表**

> 仅使用公开示范数据，不包含真实患者隐私信息。
> 本项目是学习和求职展示用途，不是完整的 CDISC 合规交付包，也不等同于从原始病例报告表（CRF）从零创建 SDTM。

## 1. 唯一主流程

```text
sas_program/run_all.sas
        │
        ├─ import_qc.sas：读取 DM/VS/AE/LB，生成 QC 报告
        ├─ adam.sas：生成 ADSL（N=254 Safety Population）与 ADLB
        └─ tlf_table.sas：生成 Table 1 分类表和年龄连续变量表
```

运行前准备：

1. 安装 SAS 9.4（需有 SAS/STAT、SAS/GRAPH 或 ODS RTF 支持，以及 XPORT 引擎）。
2. `raw_data/` 中的 5 个 XPT（DM/VS/AE/LB/CM）来自 CDISC Pilot 01 公开数据，体积较大，不纳入 Git；请从 CDISC 官方 Pilot 01 公开项目下载后放入 `raw_data/`。
3. 如果项目不在 `E:\CDISC_Pilot_Project_SAS`，只需修改 `run_all.sas` 开头的 `%let project_root`。子程序依赖 `run_all.sas` 传入的 `project_root`，不要单独运行子程序。
4. 在 SAS 程序编辑器中提交 `%include "E:\CDISC_Pilot_Project_SAS\sas_program\run_all.sas";`（注意不是只粘贴路径），或按 `Ctrl+O` 打开 `sas_program/run_all.sas` 后按 `F3` 提交。
5. 依次检查 Log 中是否有 ERROR，再查看 `output/` 下的结果。

## 2. 目录结构

```text
CDISC_Pilot_Project_SAS/
├── .gitattributes
├── .gitignore
├── LICENSE
├── raw_data/                 # 需自行下载的 SDTM XPT（不纳入 Git）
│   ├── dm.xpt
│   ├── lb.xpt
│   ├── ae.xpt
│   ├── vs.xpt
│   └── cm.xpt
├── sas_program/
│   ├── run_all.sas           # 唯一入口
│   ├── import_qc.sas         # 读取 XPT + 单域/跨域 QC
│   ├── adam.sas              # ADSL / ADLB
│   └── tlf_table.sas         # Table 1.1
├── output/
│   └── QC_Query_Report.rtf   # 样例 QC 报告（其余 sas7bdat 运行后生成，不纳入 Git）
└── README.md
```

仓库只保留主流程脚本、README、`LICENSE`、`.gitignore`、`.gitattributes` 和 QC 报告样例。`raw_data/*.xpt`、`output/*.sas7bdat`、SAS Log 以及本地历史草稿均由 `.gitignore` 排除，不上传到 GitHub。

## 3. 输入与输出

| 步骤 | 输入 | 输出 | 说明 |
|---|---|---|---|
| `import_qc.sas` | `raw_data/{dm,vs,ae,lb}.xpt` | `output/QC_Query_Report.rtf` | 仅将读取结果放入 WORK，不向 `raw_data` 写永久 SAS 数据集 |
| `adam.sas` | `raw_data/dm.xpt`、`raw_data/lb.xpt` | `output/adsl.sas7bdat`、`output/adlb.sas7bdat` | ADSL 一人一行；ADLB 为实验室记录级 |
| `tlf_table.sas` | `output/adsl.sas7bdat` | `output/t1_cat.sas7bdat`、`output/t1_cont.sas7bdat` | Table 1 基线人口统计学 |

## 4. 关键派生口径

### 4.1 ADSL 分析人群

原始 `DM` 共有 **306 条记录**，其中 **52 条为 `ARM="Screen Failure"`**。

本项目 ADSL 保留随机入组的 **254 名受试者**：

```sas
where upcase(strip(ARM)) ne "SCREEN FAILURE";
```

人数核对：

| 计划治疗组（`TRT01P`） | N |
|---|---:|
| Placebo | 86 |
| Xanomeline Low Dose | 84 |
| Xanomeline High Dose | 84 |
| **合计** | **254** |

因此 Table 1 的分母是 254，不是 306。筛选失败者不进入基线人口学表。

### 4.2 治疗分组变量

ADSL 使用计划治疗与实际治疗两套变量，避免把两者混在一起：

| 变量 | 来源 | 含义 |
|---|---|---|
| `TRT01P` | `DM.ARM` | 计划治疗组 |
| `TRT01PN` | `DM.ARMCD` | 计划治疗组数值编码：Pbo=1，Xan_Lo=2，Xan_Hi=3 |
| `TRT01A` | `DM.ACTARM` | 实际治疗组 |
| `TRT01AN` | `DM.ACTARMCD` | 实际治疗组数值编码，规则同上 |
| `SAFFL` | 本项目派生 | 安全性人群标志，ADSL 中均为 `"Y"` |

Table 1 按 **计划治疗组 `TRT01P`** 展示。数值编码是项目内约定的简单映射，不应视为通用 CDISC 编码表。

同一批 254 人的实际治疗组（`TRT01A`）频数为 Placebo 86、Xanomeline High Dose 72、Xanomeline Low Dose 96，与计划组不同。交叉表显示：计划 High 组的 84 人中，72 人实际接受 High、12 人实际接受 Low，其余两组的实际治疗与计划一致。这说明实际用药与随机分组存在不一致，也说明 `TRT01P` 与 `TRT01A` 不能混用。基线人口学表按计划治疗组展示。

### 4.3 年龄分组

年龄分组只在 `adam.sas` 派生一次：

```text
AGE < 65       -> "<65"
65 <= AGE < 75 -> "65-74"
AGE >= 75      -> ">=75"
```

`tlf_table.sas` 直接使用 ADSL 的 `AGEGR1`，不再重复定义分组逻辑。

### 4.4 ADLB

- 以 SDTM `LB` 为主表，左连接 `ADSL`，把治疗组变量带入 ADLB。
- 原始 `LB` 有 **59,580 条记录、254 名受试者**；按 `USUBJID` 一对一关联 ADSL 后仍为 **59,580 条**。
- `AVALCAT1` 规则：
  - `LBSTRESN > LBSTNRHI` → `H`
  - `LBSTRESN < LBSTNRLO` → `L`
  - `LBSTRESN` 非缺失但不在上述情况 → `N`
  - `LBSTRESN` 缺失 → 空值

## 5. QC 检查内容

`import_qc.sas` 检查：

1. `DM` 中 `USUBJID` 重复；
2. `VS` 中身高/体重 ≤ 0，或收缩压超出 20–300；
3. `AE` 中 `AEDECOD` 缺失；
4. `LB` 有 `LBTEST` 但 `LBSTRESN` 缺失；
5. `VS`、`AE`、`LB` 中存在但 `DM` 中不存在的孤儿受试者。

按当前公开 XPT 数据，预期在 SAS Log 中看到：

```text
all_qc: 883 observations
```

其中 **880 条**为 `LB` 有 `LBTEST` 但 `LBSTRESN` 缺失，**3 条**为 `VS` 中身高/体重 ≤ 0 或收缩压超出 20–300 的记录。其余检查（`DM` 重复 `USUBJID`、`AE` 缺失 `AEDECOD`、三类孤儿受试者）预期为 0 条。若结果不同，应先查 Log 和输入 XPT 是否一致。

## 6. Table 1

`tlf_table.sas` 生成：

- 分类变量：性别（`SEX`）和年龄分组（`AGEGR1`），按计划治疗组和 Overall 列展示 `n (%)`；
- 连续变量：年龄 `AGE` 的 `Mean` 和 `SD`。

分类表的百分比为各治疗列内百分比（`colpctn`）。Overall 列是 254 人的汇总。

运行核验（2026-12-15，SAS 9.4）：`run_all.sas` 全流程无 ERROR；ADSL 254 条、ADLB 59,580 条、QC 共 883 条（LB 缺失 880 + VS 异常 3）、`t1_cat` 28 条、`t1_cont` 8 条；计划治疗组为 86 / 84 / 84。

## 7. 已知限制

- ADLB 是教学用简化 ADaM：包含核心变量与 `AVALCAT1`，但没有完整实现 ADaMIG 的所有变量、参数命名、溯源和 define.xml。
- QC 是项目自定义规则，不代表完整的 SDTM/Pinnacle 21 合规检查。
- `CM` 和 `VS` 原始 XPT 保存在 `raw_data`，但当前主流程只使用 DM/LB 做 ADaM，只用 VS 做 QC，未生成 ADCM 或 ADVS。
- `raw_data/*.xpt` 与 `output/*.sas7bdat` 不纳入 Git：前者需从 CDISC Pilot 01 官方公开项目获取，后者由 SAS 运行生成；仓库仅保留 `output/QC_Query_Report.rtf` 作为样例。
- 路径中包含 Windows 绝对路径（`E:\...`）。换电脑或换系统运行时必须修改 `project_root`。

## 8. 开发说明

本项目在 AI 辅助下完成初版代码骨架；本人负责需求定义、SAS 环境运行、Log 与结果核验，以及后续修订。所有人数口径、QC 结果和 Table 1 输出均以实际 SAS 运行结果为准。

## 9. License

本仓库中的 SAS 程序、README 及项目文档采用 MIT License，详见 `LICENSE`。

CDISC Pilot 01 原始数据及 CDISC 相关名称、商标不属于本项目许可范围；`raw_data/*.xpt` 未随仓库分发，请从 CDISC 官方公开项目获取。
