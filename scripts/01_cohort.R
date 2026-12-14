# =============================================================================
# 01_cohort.R  —  STEP 1
#   Population selection + exposure + sarcopenia outcome + covariates + Table 1
# Usage: Rscript 01_cohort.R [PROJECT_ROOT]
# Outputs:
#   data/analytic.rds, results/table1.csv, results/cohort_flow.csv,
#   results/summary.json
# =============================================================================

suppressPackageStartupMessages({ library(haven); library(dplyr); library(tidyr) })

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
DATA <- file.path(ROOT, "data"); RES <- file.path(ROOT, "results")
LOGDIR <- file.path(ROOT, "output", "logs")
dir.create(LOGDIR, recursive = TRUE, showWarnings = FALSE)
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
RAW <- charls_raw()
if (!nzchar(RAW)) {
  stop("Cannot locate the raw CHARLS folder.\n",
       "  Point the CHARLS_RAW environment variable at the directory that directly\n",
       "  contains CHARLS2011/ CHARLS2013_Dataset.zip CHARLS2015/ etc., then re-run.\n",
       "  Windows  : setx CHARLS_RAW \"D:/data/CHARLS\"\n",
       "  Linux/mac: export CHARLS_RAW=/path/to/CHARLS\n",
       "  Not sure where the data is? Run 00_check_data.R first -- it writes a\n",
       "  Chinese note (results/prep_check.md) listing exactly what is missing.",
       call. = FALSE)
}
log_lines <- character()
say <- function(...) { m <- paste0(...); cat(m, "\n", sep = ""); log_lines <<- c(log_lines, m) }
say("=== 01_cohort  ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " ===")

# ---------------------------------------------------------------- 1. exposure
hh <- read_dta(file.path(DATA, "lh2014", "Health_History.dta"))
beh <- c("hc023s1", "hc023s2", "hc023s3", "hc023s4", "hc023s96")
stg <- paste0("hc024_1_s", 1:7)

exp14 <- hh %>% mutate(
  n_beh = rowSums(!is.na(pick(all_of(beh)))),
  pa_raw = case_when(hc023s1 == 1 ~ 1L, n_beh >= 1 ~ 0L),
  pa_0_40  = case_when(pa_raw == 0L ~ 0L,
                       pa_raw == 1L ~ as.integer(!is.na(hc024_1_s1) | !is.na(hc024_1_s2) | !is.na(hc024_1_s3))),
  pa_41_65 = case_when(pa_raw == 0L ~ 0L,
                       pa_raw == 1L ~ as.integer(!is.na(hc024_1_s4) | !is.na(hc024_1_s5))),
  pa_65p   = case_when(pa_raw == 0L ~ 0L,
                       pa_raw == 1L ~ as.integer(!is.na(hc024_1_s6) | !is.na(hc024_1_s7)))
) %>% select(ID, pa_raw, pa_0_40, pa_41_65, pa_65p)
say("Exposure built: ", nrow(exp14), " rows; Ever = ", sum(exp14$pa_raw == 1, na.rm = TRUE))

# ---------------------------------------------------------------- 2. outcome
cl <- function(x, codes = c(993, 999)) { x <- as.numeric(x); x[x %in% codes] <- NA_real_; x }

bm <- read_dta(file.path(RAW, "CHARLS2015", "Biomarker.dta")) %>%
  mutate(
    g_L1 = cl(qc003), g_R1 = cl(qc004), g_L2 = cl(qc005), g_R2 = cl(qc006),
    height = cl(qi002), weight = cl(ql002),
    walk1 = cl(qg002), walk2 = cl(qg003)
  ) %>%
  mutate(
    across(c(g_L1, g_L2, g_R1, g_R2), ~ ifelse(.x <= 0, NA_real_, .x)),
    grip_L = pmax(g_L1, g_L2, na.rm = TRUE), grip_R = pmax(g_R1, g_R2, na.rm = TRUE),
    grip_L = ifelse(is.infinite(grip_L), NA_real_, grip_L),
    grip_R = ifelse(is.infinite(grip_R), NA_real_, grip_R),
    grip = rowMeans(cbind(grip_L, grip_R), na.rm = TRUE),
    grip = ifelse(is.nan(grip), NA_real_, grip),
    walk_mean = rowMeans(cbind(walk1, walk2), na.rm = TRUE),
    walk_mean = ifelse(is.nan(walk_mean) | walk_mean <= 0, NA_real_, walk_mean),
    # distance: 4 m is the option that reproduces the paper (see references/paper_targets.md)
    gait_4m = 4 / walk_mean,
    gait_4m = ifelse(!is.na(gait_4m) & (gait_4m < 0.1 | gait_4m > 2.5), NA_real_, gait_4m),
    walk_time = walk_mean,
    chair_time = as.numeric(qh003),
    chair_time = ifelse(chair_time <= 0, NA_real_, chair_time),
    bal_semi = case_when(qd002 == 1 ~ 1L, qd002 %in% c(5, 993, 999) ~ 0L),
    bal_full = case_when(qe002 == 1 ~ 1L, qe002 %in% c(5, 993, 999) ~ 0L),
    bal_side = case_when(qf002 == 1 ~ 1L, qf002 %in% c(5, 993, 999) ~ 0L),
    sppb_bal = case_when(
      bal_semi == 1 & bal_full == 1                              ~ 4L,
      bal_semi == 1 & bal_full == 0 & !is.na(qe003) & qe003 >= 3 ~ 3L,
      bal_semi == 1 & bal_full == 0                              ~ 2L,
      bal_semi == 0 & bal_side == 1                              ~ 1L,
      bal_semi == 0 & bal_side == 0                              ~ 0L),
    s_gait_fix = case_when(is.na(walk_mean) ~ 0L, walk_mean <= 3.01 ~ 4L,
                           walk_mean <= 3.88 ~ 3L, walk_mean <= 5.44 ~ 2L, TRUE ~ 1L),
    s_chair_fix = case_when(is.na(chair_time) ~ 0L, chair_time <= 11.19 ~ 4L,
                            chair_time <= 13.69 ~ 3L, chair_time <= 16.69 ~ 2L, TRUE ~ 1L),
    sppb = sppb_bal + s_gait_fix + s_chair_fix,
    # SPPB is built from gait + chair + balance, so a missing balance test must
    # not invalidate the whole criterion: drop the SPPB term instead of the row
    LMP_primary = as.integer(gait_4m < 1.0 | chair_time >= 12 |
                             (!is.na(sppb) & sppb <= 9)),
    LMP_sens    = as.integer((2.5 / walk_time) < 1.0 | chair_time >= 12 | sppb <= 9)
  ) %>%
  select(ID, householdID, communityID, grip, height, weight, walk_time,
         gait_4m, chair_time, sppb, LMP_primary, LMP_sens)

bm <- bm %>% mutate(                          # height recorded in metres for a few cases
  height = ifelse(!is.na(height) & height > 3 & height < 100, height * 100, height),
  height = ifelse(height < 120 | height > 220, NA_real_, height)
)
say("Outcome components built: ", nrow(bm), " rows")

# ---------------------------------------------------------------- 3. demographics
demo <- read_dta(file.path(RAW, "CHARLS2015", "Demographic_Background.dta"),
                 col_select = c("ID", "ba000_w2_3", "ba004_w3_1", "be001"))
si15 <- read_dta(file.path(RAW, "CHARLS2015", "Sample_Infor.dta"), col_select = c("ID", "died"))
hsf  <- read_dta(file.path(RAW, "CHARLS2015", "Health_Status_and_Functioning.dta"),
                 col_select = c("ID", "da049", "da059", "da061", "da067"))

# education: 2011 baseline is the only complete source
adj11 <- function(id) paste0(substr(id, 1, 9), "0", substr(id, nchar(id) - 1, nchar(id)))
edu_all <- bind_rows(
  read_dta(file.path(RAW, "CHARLS2011", "demographic_background.dta"), col_select = c("ID", "bd001")) %>%
    mutate(ID = adj11(as.character(ID))) %>% rename(edu_raw = bd001),
  read_dta(file.path(DATA, "w2013", "Demographic_Background.dta"), col_select = c("ID", "zbd001")) %>%
    rename(edu_raw = zbd001),
  read_dta(file.path(RAW, "CHARLS2015", "Demographic_Background.dta"), col_select = c("ID", "bd001_w2_4")) %>%
    rename(edu_raw = bd001_w2_4)
) %>% filter(!is.na(edu_raw)) %>% distinct(ID, .keep_all = TRUE)

psu <- read_dta(file.path(DATA, "w2013", "PSU.dta")) %>%
  select(communityID, urban_nbs) %>% distinct(communityID, .keep_all = TRUE)

exp_items <- c("ge006", "ge007", "ge008", paste0("ge009_", 1:7), paste0("ge010_", 1:10))
hinc <- read_dta(file.path(RAW, "CHARLS2015", "Household_Income.dta"),
                 col_select = c("householdID", all_of(exp_items))) %>%
  mutate(across(all_of(exp_items), ~ ifelse(.x < 0 | .x >= 999999, NA_real_, as.numeric(.x)))) %>%
  group_by(householdID) %>%
  summarise(hh_exp = rowSums(across(all_of(exp_items)), na.rm = TRUE), .groups = "drop") %>%
  mutate(hh_exp = ifelse(hh_exp == 0, NA_real_, hh_exp))
hhm <- read_dta(file.path(RAW, "CHARLS2015", "Household_Member.dta"), col_select = "householdID") %>%
  count(householdID, name = "hh_size")

# ---------------------------------------------------------------- 4. merge + flow
d <- exp14 %>% inner_join(si15, by = "ID") %>% left_join(bm, by = "ID") %>%
  left_join(demo %>% rename(sex = ba000_w2_3, byr = ba004_w3_1), by = "ID") %>%
  mutate(sex = as.numeric(sex), age = 2015 - as.numeric(byr))

write.csv(data.frame(wave=c(2014,2015), n=c(n_distinct(exp14$ID), n_distinct(si15$ID))),
          file.path(RES, "survey_counts.csv"), row.names=FALSE)
flow <- data.frame(step = character(), n = integer())
rec <- function(lbl, df) {
  flow <<- rbind(flow, data.frame(step = lbl, n = nrow(df)))
  say(sprintf("  %-38s %6d", lbl, nrow(df)))
}
say("\n--- Cohort flow ---")
rec("2014 and 2015 both completed", d)
d <- d %>% filter(died == 0);                                             rec("  alive in 2015", d)
d <- d %>% filter(!is.na(height) | !is.na(weight) | !is.na(grip));        rec("with physical exam", d)
d <- d %>% filter(age >= 60);                                             rec("aged 60+", d)

# snapshot before the outcome / demographic filters: Table S3 compares the
# analytic sample against the people these next two lines drop
d60 <- d

d <- d %>% filter(!is.na(grip), !is.na(height), !is.na(weight),
                  !is.na(gait_4m), !is.na(chair_time));                   rec("with sarcopenia data", d)
d <- d %>% filter(!is.na(age), !is.na(sex), !is.na(pa_raw));              rec("complete demographics", d)

# ---------------------------------------------------------------- 5. covariates
# Wrapped in a function because Table S3 needs the same covariates on the
# excluded rows as well. Every lookup table above is already one row per key,
# so the joins cannot duplicate rows.
make_covars <- function(df) {
  df %>%
  left_join(edu_all, by = "ID") %>%
  left_join(psu, by = "communityID") %>%
  left_join(hinc, by = "householdID") %>%
  left_join(hhm, by = "householdID") %>%
  left_join(hsf, by = "ID") %>%
  mutate(
    sex_f = factor(sex, 1:2, c("Male", "Female")),
    edu = case_when(edu_raw %in% c(1, 2, 3) ~ "Less than primary",
                    edu_raw == 4 ~ "Primary school",
                    edu_raw == 5 ~ "Middle school",
                    edu_raw >= 6 ~ "High school or above"),
    edu = factor(edu, c("Less than primary", "Primary school", "Middle school", "High school or above")),
    urban = factor(case_when(urban_nbs == 1 ~ "Urban", urban_nbs == 0 ~ "Rural"), c("Urban", "Rural")),
    marital = case_when(be001 %in% c(1, 2, 7) ~ "Married",
                        be001 == 3 ~ "Separated",
                        be001 %in% c(4, 5, 6) ~ "Unmarried/divorced/widowed"),
    marital = factor(marital, c("Married", "Separated", "Unmarried/divorced/widowed")),
    smoke = case_when(da059 == 1 ~ 1L, da059 == 2 ~ 0L,
                      da061 == 1 ~ 1L, da061 %in% c(2, 3) ~ 0L),
    drink = case_when(da067 %in% c(1, 2) ~ 1L, da067 == 3 ~ 0L),
    sleep = as.numeric(da049),
    sleep_lt7 = case_when(is.na(sleep) ~ NA_integer_, sleep < 7 ~ 1L, TRUE ~ 0L),
    pce = hh_exp / hh_size,
    pce_q = ifelse(!is.na(pce), ntile(pce, 4), NA_integer_),
    # 3-level education and 2-level marital status, matching the published Table 1
    edu3 = case_when(edu_raw %in% c(1, 2, 3, 4) ~ "Less than middle school",
                     edu_raw == 5 ~ "Middle school",
                     edu_raw >= 6 ~ "High school and above"),
    edu3 = factor(edu3, c("Less than middle school", "Middle school", "High school and above")),
    marital2 = factor(ifelse(marital == "Married", "Married", "Other"), c("Married", "Other"))
  )
}
d <- make_covars(d)

# ---------------------------------------------------------------- 6. sarcopenia
d <- d %>% mutate(
  ASM = 0.193 * weight + 0.107 * height - 4.157 * sex - 0.037 * age - 2.631,
  SMI = ASM / (height / 100)^2
)
cut <- d %>% group_by(sex) %>% summarise(cut = quantile(SMI, .2, na.rm = TRUE), .groups = "drop")
say("\nSMI 20th percentile: male = ", round(cut$cut[cut$sex == 1], 3),
    "  female = ", round(cut$cut[cut$sex == 2], 3))

d <- d %>% mutate(
  LMM = case_when(sex == 1 & SMI <= cut$cut[cut$sex == 1] ~ 1L,
                  sex == 2 & SMI <= cut$cut[cut$sex == 2] ~ 1L,
                  !is.na(SMI) ~ 0L),
  LMS = case_when(sex == 1 & grip < 28 ~ 1L, sex == 2 & grip < 18 ~ 1L, !is.na(grip) ~ 0L),
  LMP = LMP_primary
) %>% mutate(
  sarc3 = case_when(LMM == 1 & (LMS == 1 | LMP == 1) ~ "Sarcopenia",
                    LMS == 1 | LMP == 1 ~ "Possible sarcopenia",
                    TRUE ~ "Non-sarcopenia"),
  sarc3 = factor(sarc3, c("Non-sarcopenia", "Possible sarcopenia", "Sarcopenia")),
  sarc_bin = as.integer(sarc3 == "Sarcopenia"),
  poss_bin = as.integer(sarc3 == "Possible sarcopenia")
)

# ---------------------------------------------------------------- 7. Table 1
# Layout follows the published Table 1: Characteristic | All | Non | Possible |
# Sarcopenia | P value, with variable blocks and per-level P values.
GRP <- c("All", levels(d$sarc3))

p_fmt <- function(p) {
  if (length(p) != 1 || is.na(p)) return("")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
p_cat <- function(v) {
  tb <- table(v, d$sarc3)
  tb <- tb[rowSums(tb) > 0, , drop = FALSE]
  tryCatch(p_fmt(suppressWarnings(chisq.test(tb)$p.value)), error = function(e) "")
}
p_cont <- function(v) {
  p <- tryCatch(summary(aov(v ~ d$sarc3))[[1]][["Pr(>F)"]][1], error = function(e) NA)
  p_fmt(p)
}
n_pct <- function(ind) {
  sapply(GRP, function(g) {
    x <- if (identical(g, "All")) ind else ind[d$sarc3 == g]
    sprintf("%d (%.1f)", sum(x, na.rm = TRUE), 100 * mean(x, na.rm = TRUE))
  })
}

rows <- list()
add <- function(var, level, vals, p = "") {
  rows[[length(rows) + 1]] <<- data.frame(var = var, level = level,
    all = vals[1], non = vals[2], poss = vals[3], sarc = vals[4],
    p = p, stringsAsFactors = FALSE)
}
# block header carries only the overall P value; levels carry the data
add_block <- function(name, v, levels_show, labs = levels_show) {
  add(name, "", rep("", 4), p_cat(v))
  for (i in seq_along(levels_show))
    add("", labs[i], n_pct(as.character(v) == levels_show[i]))
}
add_cont <- function(name, v, dig = 1) {
  vals <- sapply(GRP, function(g) {
    x <- if (identical(g, "All")) v else v[d$sarc3 == g]
    sprintf(paste0("%.", dig, "f (%.", dig, "f)"), mean(x, na.rm = TRUE), sd(x, na.rm = TRUE))
  })
  add(name, "", vals, p_cont(v))
}

add_block("Gender", d$sex_f, c("Female", "Male"))
add_cont("Age, year", d$age)
add_block("Residential area", d$urban, c("Urban", "Rural"))
add_block("Education level", d$edu3,
          c("Less than middle school", "Middle school", "High school and above"))
add_block("PCE", as.character(d$pce_q), as.character(1:4), paste0("Q", 1:4))
add_block("Marital status", d$marital2, c("Married", "Other"))

# 0/1 covariates need explicit labels before they can be tabulated by level
f_lab <- function(x, labels) factor(labels[as.integer(x) + 1L], labels)
add_block("Sleep", f_lab(d$sleep_lt7, c("<7 h", ">=7 h")), c("<7 h", ">=7 h"))
add_block("Drinking status", f_lab(d$drink, c("No", "Yes")), c("No", "Yes"))
add_block("Smoking", f_lab(d$smoke, c("No", "Yes")), c("No", "Yes"))

# physical activity: every level tested against the rest, P value on its own row
add("PA", "", rep("", 4), "")
add("", "Never", n_pct(d$pa_raw == 0), p_cat(d$pa_raw == 0))
add("", "0-40", n_pct(d$pa_0_40 == 1), p_cat(d$pa_0_40 == 1))
add("", "41-65", n_pct(d$pa_41_65 == 1), p_cat(d$pa_41_65 == 1))
add("", "65+", n_pct(d$pa_65p == 1), p_cat(d$pa_65p == 1))
add("", "Ever", n_pct(d$pa_raw == 1), p_cat(d$pa_raw == 1))

t1 <- do.call(rbind, rows)
write.csv(t1, file.path(RES, "table1_full.csv"), row.names = FALSE)

# compact one-row-per-group summary kept for downstream convenience
pct <- function(x) round(100 * mean(x, na.rm = TRUE), 1)
t1s <- d %>% group_by(Group = sarc3) %>%
  summarise(n = n(), age_mean = round(mean(age), 1), age_sd = round(sd(age), 1),
            male_pct = pct(sex == 1), smi_mean = round(mean(SMI, na.rm = TRUE), 2),
            smi_sd = round(sd(SMI, na.rm = TRUE), 2),
            grip_mean = round(mean(grip, na.rm = TRUE), 1),
            gait_mean = round(mean(gait_4m, na.rm = TRUE), 2),
            chair_mean = round(mean(chair_time, na.rm = TRUE), 1),
            edu_lt_primary_pct = pct(edu == "Less than primary"),
            rural_pct = pct(urban == "Rural"), smoke_pct = pct(smoke == 1),
            drink_pct = pct(drink == 1), sleep_lt7_pct = pct(sleep_lt7 == 1),
            pce_q1_pct = pct(pce_q == 1), .groups = "drop")
write.csv(t1s, file.path(RES, "table1.csv"), row.names = FALSE)
write.csv(flow, file.path(RES, "cohort_flow.csv"), row.names = FALSE)
saveRDS(d, file.path(DATA, "analytic.rds"))

# ---------------------------------------------------------------- 8. summary.json
esc <- function(x) gsub('"', '\\"', as.character(x))
summ <- c(
  sprintf('"n": %d', nrow(d)),
  sprintf('"n_never": %d', sum(d$pa_raw == 0)),
  sprintf('"n_ever": %d', sum(d$pa_raw == 1)),
  sprintf('"n_pa_0_40": %d', sum(d$pa_0_40 == 1)),
  sprintf('"n_pa_41_65": %d', sum(d$pa_41_65 == 1)),
  sprintf('"n_pa_65p": %d', sum(d$pa_65p == 1)),
  sprintf('"age_mean": %.1f', mean(d$age)),
  sprintf('"age_sd": %.1f', sd(d$age)),
  sprintf('"male_pct": %.1f', 100 * mean(d$sex == 1)),
  sprintf('"smi_cut_male": %.3f', cut$cut[cut$sex == 1]),
  sprintf('"smi_cut_female": %.3f', cut$cut[cut$sex == 2]),
  sprintf('"n_non": %d', sum(d$sarc3 == "Non-sarcopenia")),
  sprintf('"n_possible": %d', sum(d$sarc3 == "Possible sarcopenia")),
  sprintf('"n_sarc": %d', sum(d$sarc3 == "Sarcopenia")),
  sprintf('"pct_non": %.1f', 100 * mean(d$sarc3 == "Non-sarcopenia")),
  sprintf('"pct_possible": %.1f', 100 * mean(d$sarc3 == "Possible sarcopenia")),
  sprintf('"pct_sarc": %.1f', 100 * mean(d$sarc3 == "Sarcopenia")),
  sprintf('"n_lmm": %d', sum(d$LMM)),
  sprintf('"n_lms": %d', sum(d$LMS)),
  sprintf('"n_lmp": %d', sum(d$LMP))
)
writeLines(paste0("{\n  ", paste(summ, collapse = ",\n  "), "\n}"),
           file.path(RES, "summary.json"))

say("\n--- Prevalence ---")
say(sprintf("  Non %d (%.1f%%) | Possible %d (%.1f%%) | Sarcopenia %d (%.1f%%)",
            nrow(t1) * 0 + sum(d$sarc3 == "Non-sarcopenia"), 100 * mean(d$sarc3 == "Non-sarcopenia"),
            sum(d$sarc3 == "Possible sarcopenia"), 100 * mean(d$sarc3 == "Possible sarcopenia"),
            sum(d$sarc3 == "Sarcopenia"), 100 * mean(d$sarc3 == "Sarcopenia")))
say("\nSaved: analytic.rds, table1_full.csv, table1.csv, cohort_flow.csv, summary.json")

# ---------------------------------------------------------------- 9. Table S3 input
# People aged 60+ with a physical exam who were then dropped, with the same
# covariates as the analytic sample, so 02b_supp.R can compare the two groups.
excl <- make_covars(d60) %>% filter(!ID %in% d$ID) %>% distinct(ID, .keep_all = TRUE)
# reuse the analytic sample's expenditure quartiles instead of recomputing
# them inside the excluded group, otherwise the two columns are not comparable
brk <- unique(quantile(d$pce, 0:4 / 4, na.rm = TRUE))
excl <- excl %>% mutate(
  pce_q = ifelse(is.na(pce), NA_integer_, as.integer(cut(pce, brk, include.lowest = TRUE)))
)
saveRDS(excl, file.path(DATA, "excluded.rds"))
say("\nTable S3 input: ", nrow(excl), " excluded vs ", nrow(d), " analysed")
writeLines(log_lines, file.path(LOGDIR, "01_cohort.log"))
