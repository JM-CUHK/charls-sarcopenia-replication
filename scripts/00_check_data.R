# =============================================================================
# 00_check_data.R  —  Data completeness check (run this FIRST)
# Verifies every file + every variable the pipeline needs.
# Usage: Rscript 00_check_data.R [PROJECT_ROOT]
# Output: <root>/results/data_check.csv  and console table
# =============================================================================

suppressPackageStartupMessages(library(haven))

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else getwd()
DATA <- file.path(ROOT, "data")
RES  <- file.path(ROOT, "results")
dir.create(RES, recursive = TRUE, showWarnings = FALSE)

# ---- locate the raw CHARLS release -----------------------------------------
# Point the CHARLS_RAW environment variable at the folder that contains
# CHARLS2011/ CHARLS2013/ CHARLS2015/ ...  If it is unset a few common
# locations are probed, so the scripts still run out-of-the-box on the
# author's machine. See README "Path configuration".
charls_raw <- function() {
  # A folder "looks like" the CHARLS release when it directly contains at least
  # one of the wave folders. A candidate that merely exists (e.g. a parent
  # directory holding the real data in a subfolder) is skipped -- otherwise the
  # first existing path wins and every file is then reported as missing with no
  # explanation of why.
  looks_like <- function(p) {
    subs <- c("CHARLS2011", "CHARLS2013", "CHARLS2013_Dataset",
              "CHARLS2013_Dataset.zip", "CHARLS2015",
              "2014 CHARLS Life History Survey")
    any(file.exists(file.path(p, subs)))
  }
  p <- Sys.getenv("CHARLS_RAW", unset = "")
  if (nzchar(p)) {
    if (!dir.exists(p)) return("")
    return(normalizePath(p, winslash = "/"))   # explicit setting: trust it
  }
  base <- c("F:/CHARLS", "C:/CHARLS", "D:/CHARLS", "E:/CHARLS",
            "/data/CHARLS", "/mnt/data/CHARLS",
            path.expand("~/CHARLS"), path.expand("~/Documents/CHARLS"),
            path.expand("~/Desktop/CHARLS"), path.expand("~/Downloads/CHARLS"),
            path.expand("~/Downloads/CHARLS数据"), path.expand("~/数据/CHARLS"),
            file.path(getwd(), "CHARLS"), file.path(getwd(), "..", "CHARLS"))
  cand <- c(base, file.path(base, "test"), file.path(base, "data"),
            file.path(base, "raw"), file.path(base, "原始数据"))
  cand <- cand[dir.exists(cand)]
  hit  <- cand[vapply(cand, looks_like, logical(1))]
  if (length(hit)) return(normalizePath(hit[1], winslash = "/"))
  ""    # not found
}
RAW    <- charls_raw()
raw_ok <- nzchar(RAW)
# Placeholder paths keep the table readable when the folder is unknown.
rfile <- function(...) if (raw_ok) file.path(RAW, ...) else
  paste0("<CHARLS_RAW>/", paste(c(...), collapse = "/"))

rows <- list()
add <- function(item, path, status, detail = "") {
  rows[[length(rows) + 1]] <<- data.frame(item = item, path = path,
                                          status = status, detail = detail,
                                          stringsAsFactors = FALSE)
}

# ---- 1. required files ------------------------------------------------------
files <- c(
  "exposure_2014"   = file.path(DATA, "lh2014", "Health_History.dta"),
  "edu_2011"        = rfile("CHARLS2011", "demographic_background.dta"),
  "psu_2013"        = file.path(DATA, "w2013", "PSU.dta"),
  "biomarker_2015"  = rfile("CHARLS2015", "Biomarker.dta"),
  "demographic_2015"= rfile("CHARLS2015", "Demographic_Background.dta"),
  "behaviour_2015"  = rfile("CHARLS2015", "Health_Status_and_Functioning.dta"),
  "household_2015"  = rfile("CHARLS2015", "Household_Income.dta"),
  "members_2015"    = rfile("CHARLS2015", "Household_Member.dta"),
  "sample_2015"     = rfile("CHARLS2015", "Sample_Infor.dta")
)
for (nm in names(files)) {
  ok <- file.exists(files[[nm]])
  add(paste0("file:", nm), files[[nm]], if (ok) "OK" else "MISSING",
      if (ok) paste0(round(file.size(files[[nm]]) / 1048576, 1), " MB")
      else if (!raw_ok && startsWith(files[[nm]], "<CHARLS_RAW>"))
        "CHARLS_RAW 未设置"
      else "not found")
}

# ---- 2. required variables --------------------------------------------------
need <- list(
  "exposure_2014"    = c("ID", "hc023s1", "hc023s2", "hc023s3", "hc023s4", "hc023s96",
                         paste0("hc024_1_s", 1:7)),
  "edu_2011"         = c("ID", "bd001"),
  "psu_2013"         = c("communityID", "urban_nbs"),
  "biomarker_2015"   = c("ID", "communityID", "qc003", "qc004", "qc005", "qc006",
                         "qi002", "ql002", "qg002", "qg003", "qh002", "qh003",
                         "qd002", "qd003", "qe002", "qe003", "qf002"),
  "demographic_2015" = c("ID", "householdID", "ba000_w2_3", "ba004_w3_1", "be001"),
  "behaviour_2015"   = c("ID", "da049", "da059", "da061", "da067"),
  "household_2015"   = c("householdID", "ge006", "ge007", "ge008",
                         paste0("ge009_", 1:7), paste0("ge010_", 1:10)),
  "members_2015"     = c("householdID"),
  "sample_2015"      = c("ID", "died", "crosssection")
)

for (nm in names(need)) {
  f <- files[[nm]]
  if (!file.exists(f)) { add(paste0("vars:", nm), f, "SKIP", "file missing"); next }
  d <- tryCatch(read_dta(f, n_max = 0), error = function(e) NULL)
  if (is.null(d)) { add(paste0("vars:", nm), f, "ERROR", "cannot read"); next }
  miss <- setdiff(need[[nm]], names(d))
  add(paste0("vars:", nm), f, if (length(miss) == 0) "OK" else "MISSING",
      if (length(miss) == 0) paste0(length(names(d)), " vars") else paste(miss, collapse = ", "))
}

# ---- 3. software environment ------------------------------------------------
add("env:r", R.version.string, "OK", paste0("R ", R.version$major, ".", R.version$minor))

for (p in c("haven", "dplyr", "tidyr", "ggplot2")) {
  ok <- requireNamespace(p, quietly = TRUE)
  add(paste0("pkg:", p), p, if (ok) "OK" else "MISSING",
      if (ok) paste0("v", as.character(utils::packageVersion(p)))
      else paste0("install.packages(\"", p, "\")"))
}

py_cand <- unique(c(Sys.getenv("CHARLS_PYTHON", ""),
                    unname(Sys.which(c("python", "python3", "py")))))
# PATH often exposes only one interpreter (and Windows may hand back an 8.3
# short path). Look inside the ones WorkBuddy / conda manage as well, so a
# usable interpreter is found instead of being reported missing.
extra_roots <- c(path.expand("~/.workbuddy/binaries/python"),
                 path.expand("~/miniconda3"), path.expand("~/anaconda3"),
                 path.expand("~/miniforge3"), "/opt/conda", "/usr/local/miniconda3")
for (r in extra_roots) {
  if (!dir.exists(r)) next
  py_cand <- c(py_cand,
               list.files(r, pattern = "^(python|python3)(\\.exe)?$",
                          recursive = TRUE, full.names = TRUE))
}
py_cand <- unique(py_cand)
py_cand <- py_cand[nzchar(py_cand) & file.exists(py_cand) & !dir.exists(py_cand)]
py_ok   <- function(p) identical(as.integer(suppressWarnings(
  system2(p, c("-c", shQuote("import pymupdf")), stdout = FALSE, stderr = FALSE))), 0L)
py_ver  <- function(p) tryCatch(trimws(paste(system2(p, "--version",
                          stdout = TRUE, stderr = TRUE), collapse = " ")),
                          error = function(e) "unknown")
if (!length(py_cand)) {
  add("env:python", "-", "MISSING", "python not found on PATH")
  add("pkg:pymupdf", "-", "SKIP", "needs python first")
  PY <- ""
} else {
  # Several interpreters often sit on PATH and only some have PyMuPDF.
  # Pick the first one that already imports it, rather than failing and
  # making the user install a package into the wrong environment.
  good <- py_cand[vapply(py_cand, py_ok, logical(1))]
  PY   <- if (length(good)) good[1] else py_cand[1]
  add("env:python", PY, "OK", py_ver(PY))
  if (length(good)) {
    add("pkg:pymupdf", PY, "OK", "import pymupdf")
  } else {
    add("pkg:pymupdf", PY, "MISSING", "pip install pymupdf")
  }
  # later steps must use the same interpreter
  writeLines(PY, file.path(RES, "python_path.txt"))
}

# ---- 4. HTML -> PDF toolchain ----------------------------------------------
chrome <- c(Sys.getenv("CHROME_PATH", ""),
            "C:/Program Files/Google/Chrome/Application/chrome.exe",
            "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
            "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            "/usr/bin/google-chrome", "/usr/bin/chromium", "/usr/bin/chromium-browser")
ch <- chrome[nzchar(chrome) & file.exists(chrome)]
add("tool:chrome", if (length(ch)) ch[1] else "-",
    if (length(ch)) "OK" else "MISSING", "render HTML -> PDF")

out <- do.call(rbind, rows)

# ---- 5. console report (ASCII-safe) ----------------------------------------
cat("\n=== PREPARATION CHECK ===\n")
print(out[, c("item", "status", "detail")], row.names = FALSE)
n_ok    <- sum(out$status == "OK")
n_miss  <- sum(out$status == "MISSING")
n_err   <- sum(out$status == "ERROR")
n_skip  <- sum(out$status == "SKIP")
cat("\nSummary: ", n_ok, " OK, ", n_miss, " MISSING, ",
    n_err, " ERROR, ", n_skip, " SKIPPED\n", sep = "")
write.csv(out, file.path(RES, "data_check.csv"), row.names = FALSE)
cat("Saved: ", file.path(RES, "data_check.csv"), "\n", sep = "")

# ---- 6. Chinese hand-off note (read this, do not rely on console) ----------
LBL <- c(
  "file:exposure_2014"    = "2014 生命历程 · 健康史（体力活动）",
  "file:edu_2011"         = "2011 人口学（教育）",
  "file:psu_2013"         = "2013 抽样社区（城/乡）",
  "file:biomarker_2015"   = "2015 体格检查（握力/身高/体重/步速/椅子/平衡）",
  "file:demographic_2015" = "2015 人口学（性别/出生年/婚姻）",
  "file:behaviour_2015"   = "2015 健康与功能（睡眠/吸烟/饮酒）",
  "file:household_2015"   = "2015 家庭收入（人均支出）",
  "file:members_2015"     = "2015 家庭成员（家庭规模）",
  "file:sample_2015"      = "2015 样本信息（存活状态）",
  "env:r"                 = "R 语言环境",
  "env:python"            = "Python 环境",
  "pkg:haven"             = "R 包 haven（读 .dta）",
  "pkg:dplyr"             = "R 包 dplyr（整理数据）",
  "pkg:tidyr"             = "R 包 tidyr（数据变形）",
  "pkg:ggplot2"           = "R 包 ggplot2（画图）",
  "pkg:pymupdf"           = "Python 包 pymupdf（给 PDF 加页码）",
  "tool:chrome"           = "Chrome / Edge（把网页转成 PDF）"
)
ST <- c(OK = "✅ 正常", MISSING = "❌ 缺失", ERROR = "❌ 读取失败", SKIP = "⏭ 已跳过")
# details that are plain English in the CSV get a Chinese gloss in the .md
DT <- c("not found" = "文件不存在",
        "file missing" = "文件不存在，跳过变量检查",
        "cannot read" = "文件读不出来，可能下载时损坏了",
        "needs python first" = "要先有 Python",
        "CHARLS_RAW 未设置" = "没告诉我在哪（见下方第 1 条）")
zh <- function(x) {
  vapply(x, function(v) {
    k <- if (startsWith(v, "vars:")) sub("^vars:", "file:", v) else v
    if (k %in% names(LBL)) unname(LBL[[k]]) else v
  }, character(1), USE.NAMES = FALSE)
}
zdt <- function(x) {
  vapply(x, function(v) if (v %in% names(DT)) unname(DT[[v]]) else v,
         character(1), USE.NAMES = FALSE)
}
mk <- function(df) {
  if (!nrow(df)) return("_（无）_")
  c(paste0("| 检查项 | 状态 | 说明 |", "\n", "|---|---|---|"),
    sprintf("| %s | %s | %s |", zh(df$item), ST[df$status], zdt(df$detail)))
}

sec_file <- out[grepl("^file:", out$item), ]
sec_var  <- out[grepl("^vars:", out$item), ]
sec_env  <- out[grepl("^(env:|pkg:)", out$item), ]
sec_tool <- out[grepl("^tool:", out$item), ]

md <- c(
  "# 准备情况检查", "",
  paste0("- 时间：", format(Sys.time(), "%Y-%m-%d %H:%M")),
  paste0("- 项目目录：`", ROOT, "`"),
  paste0("- 原始数据目录：", if (raw_ok) paste0("`", RAW, "`") else "_未找到（见「还差什么」第 1 条）_"),
  "", paste0("**总览：", n_ok, " 项正常，", n_miss, " 项缺失，",
             n_err, " 项失败，", n_skip, " 项跳过。**"),
  "", "## 一、CHARLS 数据文件", "", mk(sec_file), "",
  "## 二、变量完整性", "", mk(sec_var), "",
  "## 三、软件环境", "", mk(sec_env), "",
  "## 四、PDF 生成工具", "", mk(sec_tool), ""
)

if (any(out$status %in% c("MISSING", "ERROR"))) {
  md <- c(md, "## 还差什么", "")
  miss_items <- out$item[out$status %in% c("MISSING", "ERROR")]

  # (0) raw release folder not found -- the first wall a new user hits
  if (!raw_ok) {
    md <- c(md, paste0(
      "- **没找到 CHARLS 原始数据文件夹（最要紧的一条）。** 本流程需要的是一个目录，",
      "里面直接有 `CHARLS2011/`、`CHARLS2013_Dataset.zip`、`CHARLS2015/` 这些内容。\n",
      "  把你的数据目录路径告诉我（macOS 例如 `/Users/你/Downloads/CHARLS`，",
      "Windows 例如 `D:/data/CHARLS`），我设好 `CHARLS_RAW` 再重跑这一步。"))
  }

  # (0b) folder was found but looks wrong -- too many raw files missing
  raw_files <- c("file:edu_2011", "file:biomarker_2015", "file:demographic_2015",
                 "file:behaviour_2015", "file:household_2015", "file:members_2015",
                 "file:sample_2015")
  if (raw_ok && sum(miss_items %in% raw_files) >= 4) {
    md <- c(md, paste0(
      "- **CHARLS 数据目录可能指错了。** 现在指的是 `", RAW, "`，",
      "它里面应该直接有 `CHARLS2011/`、`CHARLS2015/` 这些子文件夹。",
      "如果它们其实在下一级（比如 `", RAW, "/test/` 或 `", RAW, "/data/`），",
      "把真实路径告诉我，我改一下再重跑。"))
  }

  # (a) the two files that ship compressed in the public release
  if (raw_ok && any(miss_items %in% c("file:exposure_2014", "file:psu_2013"))) {
    md <- c(md, paste0(
      "- `Health_History.dta`、`PSU.dta` 在原始发布包里是压缩的，要先解压一次。",
      "**这一步我来做，你不用动手**（下面是实际执行的命令）：\n",
      "  `Rscript scripts/prep_data.R \"", ROOT, "\"`"))
  }

  # (b) R packages -- guard against an empty vector
  rpkg <- sub("^pkg:", "", miss_items[grepl("^pkg:(haven|dplyr|tidyr|ggplot2)$", miss_items)])
  if (length(rpkg)) {
    md <- c(md, paste0("- 缺 R 包，运行一次即可：`install.packages(c(",
                       paste0("\"", rpkg, "\"", collapse = ", "), "))`"))
  }

  # (c) Python stack
  if ("env:python" %in% miss_items) {
    md <- c(md, paste0("- 没找到 Python。**让我装就行**（只在最后一步出 PDF 时用到，",
                       "前面几步不受影响）；或者用环境变量 `CHARLS_PYTHON` 指向你已有的解释器"))
  } else if ("pkg:pymupdf" %in% miss_items) {
    md <- c(md, paste0("- 现在用的解释器（`", PY, "`）里没有 PyMuPDF。",
                       "**这一步我来装，你不用打命令**：会执行 `", PY, " -m pip install pymupdf`。",
                       "如果你想用别的解释器，设 `CHARLS_PYTHON` 即可"))
  }

  # (d) Chrome / Edge
  if (any(miss_items == "tool:chrome")) {
    md <- c(md, paste0("- 没找到 Chrome/Edge：仅影响最后一步出 PDF，前四步不受影响。",
                       "可用环境变量 `CHROME_PATH` 指定"))
  }

  # (e) variables that did not match -> release-version mismatch
  badvar <- miss_items[grepl("^vars:", miss_items)]
  if (length(badvar)) {
    md <- c(md, paste0("- 变量名对不上：", paste0("`", zh(badvar), "`", collapse = "、"),
                       "。多半是 CHARLS 数据版本不同（本流程按 2011 / 2013 / 2015 的变量命名），",
                       "把这一条和上表「说明」列发我"))
  }

  # (f) anything left over
  known <- c("file:exposure_2014", "file:psu_2013", "env:python", "tool:chrome",
             raw_files,
             paste0("pkg:", c("haven", "dplyr", "tidyr", "ggplot2", "pymupdf")), badvar)
  other <- setdiff(miss_items, known)
  if (length(other)) {
    md <- c(md, paste0("- 其它未就绪：", paste0("`", zh(other), "`", collapse = "、"),
                       "，原因见上表「说明」列"))
  }

  md <- c(md, "", "**结论：暂不能进入第 1 步，先把上面几项补齐。**")
} else {
  md <- c(md, "## 结论", "",
          "全部就绪，可以进入第 1 步（数据处理）。")
}

writeLines(md, file.path(RES, "prep_check.md"), useBytes = TRUE)
cat("Saved: ", file.path(RES, "prep_check.md"), " (Chinese, read this)\n", sep = "")

if (any(out$status %in% c("MISSING", "ERROR"))) {
  cat("\n!! Not ready. See results/prep_check.md for what is missing.\n")
  quit(status = 1)
} else {
  cat("\nAll checks passed. Ready for step 1 (data processing).\n")
}
