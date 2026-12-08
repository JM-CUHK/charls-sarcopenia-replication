# =============================================================================
# 02b_supp.R  —  STEP 2b  (run AFTER 02_models.R, BEFORE 04_manuscript.py)
#
# Builds the two supplementary tables that are not subsets of the main ones:
#   Table S2  subgroup analysis (male / female / urban / rural), Model 4
#   Table S3  analytic sample vs people excluded for missing data
#
# Table S1 is not computed here: in the original article it is a reprint of
# main Table 2, so 04_manuscript.py re-renders table2_full.csv for it.
#
# Inputs : data/analytic.rds, data/excluded.rds, results/table2_full.csv
# Outputs: results/supp_S2.csv, results/supp_S3.csv, results/supp_summary.json
# Usage  : Rscript 02b_supp.R [PROJECT_ROOT]
# =============================================================================

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else getwd()
DATA <- file.path(ROOT, "data"); RES <- file.path(ROOT, "results")
LOGDIR <- file.path(ROOT, "output", "logs")
dir.create(LOGDIR, recursive = TRUE, showWarnings = FALSE)

log_lines <- character()
say <- function(...) { m <- paste0(...); cat(m, "\n", sep = ""); log_lines <<- c(log_lines, m) }

d   <- readRDS(file.path(DATA, "analytic.rds"))
exc <- readRDS(file.path(DATA, "excluded.rds"))
say("=== 02b_supp ===  analysed n = ", nrow(d), " | excluded n = ", nrow(exc))

expos <- c("ev_0_40" = "0-40 y", "ev_41_65" = "41-65 y", "ev_65p" = ">65 y", "ev_ever" = "Any stage")
outs  <- c(y_lmm = "LMM", y_lmp = "LMP", y_lms = "LMS", y_poss = "Possible sarcopenia", y_sarc = "Sarcopenia")

dd <- d %>% mutate(
  y_lmm = LMM, y_lmp = LMP, y_lms = LMS, y_poss = poss_bin, y_sarc = sarc_bin,
  ev_0_40 = pa_0_40, ev_41_65 = pa_41_65, ev_65p = pa_65p,
  ev_ever = as.integer(pa_raw == 1)
)

# ---------------------------------------------------------------- Table S2
# Same rows and same N column as Table 2; each column is a Model-4 fit inside
# one stratum. Sex is dropped from the covariate list when the model is already
# fitted within one sex (it would be collinear).
COV_SEX   <- "age + urban + edu3 + pce_q + marital2 + smoke + drink + sleep_lt7"
COV_URBAN <- "age + sex_f + edu3 + pce_q + marital2 + smoke + drink + sleep_lt7"
strata <- list(
  Male   = list(idx = quote(sex == 1),            cov = COV_SEX),
  Female = list(idx = quote(sex == 2),            cov = COV_SEX),
  Urban  = list(idx = quote(urban == "Urban"),    cov = COV_URBAN),
  Rural  = list(idx = quote(urban == "Rural"),    cov = COV_URBAN)
)

fit_sub <- function(sub, y, x, cov) {
  # too few events in the exposed group: report NA rather than a wild estimate
  if (sum(sub[[x]] == 1 & sub[[y]] == 1, na.rm = TRUE) < 5) return(NA_character_)
  f <- as.formula(paste(y, "~", paste(c(x, cov), collapse = " + ")))
  m <- tryCatch(suppressWarnings(glm(f, data = sub, family = binomial())),
                error = function(e) NULL)
  if (is.null(m)) return(NA_character_)
  b <- summary(m)$coefficients
  if (!x %in% rownames(b)) return(NA_character_)
  se <- b[x, 2]
  # completeness / separation guard
  if (!is.finite(se) || se > 5) return(NA_character_)
  ci <- tryCatch(suppressMessages(confint.default(m)), error = function(e) NULL)
  if (is.null(ci)) return(NA_character_)
  sprintf("%.2f (%.2f-%.2f)", exp(b[x, 1]), exp(ci[x, 1]), exp(ci[x, 2]))
}

s2cell <- list()
for (sn in names(strata)) {
  idx <- with(dd, eval(strata[[sn]]$idx))
  sub <- dd[idx, ]
  say(sprintf("  stratum %-7s n = %d", sn, nrow(sub)))
  for (xn in names(expos)) for (on in names(outs)) {
    key <- paste(sn, xn, on, sep = "|")
    s2cell[[key]] <- fit_sub(sub, on, xn, strata[[sn]]$cov)
  }
}

# reuse Table 2's row skeleton (groups, labels and the N column) so the two
# tables line up row for row
t2 <- read.csv(file.path(RES, "table2_full.csv"), stringsAsFactors = FALSE)
expo_key <- c("PA (0-40 y)a" = "ev_0_40", "PA (41-65 y)a" = "ev_41_65",
              "PA (>65 y)a" = "ev_65p", "PA (Any stage)a" = "ev_ever")
out_key  <- c("LMMc" = "y_lmm", "LMPc" = "y_lmp", "LMSc" = "y_lms",
              "Possible sarcopenia" = "y_poss", "Sarcopenia" = "y_sarc")

s2 <- t2[, c("grp", "label", "N")]
s2$Male <- ""; s2$Female <- ""; s2$Urban <- ""; s2$Rural <- ""
cur_x <- NULL
for (i in seq_len(nrow(t2))) {
  if (nzchar(t2$grp[i]) && t2$grp[i] %in% names(expo_key)) cur_x <- expo_key[[t2$grp[i]]]
  if (nzchar(t2$grp[i]) && t2$grp[i] == "PA (Never)a") {
    for (sn in names(strata)) s2[i, sn] <- "1.00 (Ref)"
    next
  }
  if (!nzchar(t2$label[i]) || is.null(cur_x)) next
  on <- if (t2$label[i] %in% names(out_key)) out_key[[t2$label[i]]] else NULL
  if (is.null(on)) next
  for (sn in names(strata)) {
    v <- s2cell[[paste(sn, cur_x, on, sep = "|")]]
    s2[i, sn] <- if (is.na(v)) "NAd" else v
  }
}
write.csv(s2, file.path(RES, "supp_S2.csv"), row.names = FALSE)

say("\n--- Table S2 (subgroup, Model 4) ---")
say(paste(sprintf("%-18s %6s %-16s %-16s %-16s %-16s", s2$grp, s2$N,
                  s2$Male, s2$Female, s2$Urban, s2$Rural), collapse = "\n"))

# ---------------------------------------------------------------- Table S3
# Analytic sample vs people aged 60+ with a physical exam who were dropped.
p_fmt <- function(p) {
  if (length(p) != 1 || is.na(p)) return("")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
p_cat <- function(a, b) {
  tb <- table(c(rep("a", length(a)), rep("b", length(b))),
              c(as.character(a), as.character(b)))
  tb <- tb[rowSums(tb) > 0, , drop = FALSE]
  tryCatch(p_fmt(suppressWarnings(chisq.test(tb)$p.value)), error = function(e) "")
}
p_cont <- function(a, b) {
  tryCatch(p_fmt(t.test(a, b)$p.value), error = function(e) "")
}

rows3 <- list()
add3 <- function(var, level, a, b, p = "") {
  rows3[[length(rows3) + 1]] <<- data.frame(var = var, level = level,
    analyze = a, excluded = b, p = p, stringsAsFactors = FALSE)
}
n_pct2 <- function(xa, xb) {
  c(sprintf("%d (%.1f)", sum(xa, na.rm = TRUE), 100 * mean(xa, na.rm = TRUE)),
    sprintf("%d (%.1f)", sum(xb, na.rm = TRUE), 100 * mean(xb, na.rm = TRUE)))
}
add_cat <- function(name, va, vb, levels_show, labs = levels_show) {
  add3(name, "", "", "", p_cat(va, vb))
  for (i in seq_along(levels_show)) {
    v <- n_pct2(as.character(va) == levels_show[i], as.character(vb) == levels_show[i])
    add3("", labs[i], v[1], v[2])
  }
}
add_cont3 <- function(name, va, vb, dig = 1) {
  f <- paste0("%.", dig, "f (%.", dig, "f)")
  add3(name, "",
       sprintf(f, mean(va, na.rm = TRUE), sd(va, na.rm = TRUE)),
       sprintf(f, mean(vb, na.rm = TRUE), sd(vb, na.rm = TRUE)), p_cont(va, vb))
}

add_cat("Gender", d$sex, exc$sex, c(1, 2), c("Male", "Female"))
add_cont3("Age, year", d$age, exc$age)
add_cat("Residential area", d$urban, exc$urban, c("Urban", "Rural"))
add_cat("Education level", d$edu3, exc$edu3,
        c("Less than middle school", "Middle school", "High school and above"))
add_cat("PCE", as.character(d$pce_q), as.character(exc$pce_q),
        as.character(1:4), paste0("Q", 1:4))
add_cat("Marital status", d$marital2, exc$marital2, c("Married", "Other"))
add_cat("Sleep", d$sleep_lt7, exc$sleep_lt7, c(1, 0), c("<7 h", ">=7 h"))
add_cat("Drinking status", d$drink, exc$drink, c(0, 1), c("No", "Yes"))
add_cat("Smoking", d$smoke, exc$smoke, c(0, 1), c("No", "Yes"))

add3("PA", "", "", "",
     p_cat(d$pa_raw, exc$pa_raw))
pa_lv <- c("PA (0-40 y)" = "pa_0_40", "PA (41-65 y)" = "pa_41_65", "PA (>65 y)" = "pa_65p")
for (k in names(pa_lv)) {
  v <- n_pct2(d[[pa_lv[[k]]]] == 1, exc[[pa_lv[[k]]]] == 1)
  add3("", k, v[1], v[2], "")
}
v <- n_pct2(d$pa_raw == 1, exc$pa_raw == 1)
add3("", "PA (Any stage)", v[1], v[2], "")

s3 <- do.call(rbind, rows3)
write.csv(s3, file.path(RES, "supp_S3.csv"), row.names = FALSE)

say("\n--- Table S3 (analytic vs excluded) ---")
say(paste(sprintf("%-24s %-14s %-14s %-14s %6s", s3$var, s3$level,
                  s3$analyze, s3$excluded, s3$p), collapse = "\n"))

# ---------------------------------------------------------------- summary
na_cells <- sum(s2[, names(strata)] == "NAd")
summ <- c(
  sprintf('"n_analyzed": %d', nrow(d)),
  sprintf('"n_excluded": %d', nrow(exc)),
  sprintf('"n_male": %d', sum(d$sex == 1)),
  sprintf('"n_female": %d', sum(d$sex == 2)),
  sprintf('"n_urban": %d', sum(d$urban == "Urban")),
  sprintf('"n_rural": %d', sum(d$urban == "Rural")),
  sprintf('"s2_na_cells": %d', na_cells)
)
writeLines(paste0("{\n  ", paste(summ, collapse = ",\n  "), "\n}"),
           file.path(RES, "supp_summary.json"))

writeLines(log_lines, file.path(LOGDIR, "02b_supp.log"))
say("\nSaved: supp_S2.csv, supp_S3.csv, supp_summary.json")
say("NEXT: run 03b_flow_chart.R, then 04_manuscript.py")
