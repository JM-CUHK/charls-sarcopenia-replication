# =============================================================================
# 02_models.R  —  STEP 2
#   Four progressively adjusted logistic models x 5 outcomes x 4 exposures
# Usage: Rscript 02_models.R [PROJECT_ROOT]
# Inputs : data/analytic.rds
# Outputs: results/models_long.csv, results/table2.csv, results/model_fit.csv
# =============================================================================

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
DATA <- file.path(ROOT, "data"); RES <- file.path(ROOT, "results")
LOGDIR <- file.path(ROOT, "output", "logs"); dir.create(LOGDIR, recursive = TRUE, showWarnings = FALSE)

log_lines <- character()
say <- function(...) { m <- paste0(...); cat(m, "\n", sep = ""); log_lines <<- c(log_lines, m) }

d <- readRDS(file.path(DATA, "analytic.rds"))
say("=== 02_models ===  n = ", nrow(d))

expos <- c("ev_0_40" = "0-40 y", "ev_41_65" = "41-65 y", "ev_65p" = ">65 y", "ev_ever" = "Any stage")
outs  <- c(y_lmm = "LMM", y_lmp = "LMP", y_lms = "LMS", y_poss = "Possible sarcopenia", y_sarc = "Sarcopenia")
mods  <- c(
  M1 = "",
  M2 = "+ age + sex_f",
  M3 = "+ age + sex_f + urban + edu3 + pce_q + marital2",
  M4 = "+ age + sex_f + urban + edu3 + pce_q + marital2 + smoke + drink + sleep_lt7"
)

d <- d %>% mutate(
  y_lmm = LMM, y_lmp = LMP, y_lms = LMS, y_poss = poss_bin, y_sarc = sarc_bin,
  ev_0_40 = pa_0_40, ev_41_65 = pa_41_65, ev_65p = pa_65p,
  ev_ever = as.integer(pa_raw == 1)
)

fit_one <- function(y, x, cov) {
  rhs <- if (nzchar(trimws(cov))) paste(c(x, cov), collapse = " + ") else x
  f <- as.formula(paste(y, "~", rhs))
  m <- glm(f, data = d, family = binomial())
  b <- summary(m)$coefficients
  if (!x %in% rownames(b)) return(NULL)
  ci <- suppressMessages(confint.default(m))
  list(est = data.frame(term = x, OR = exp(b[x, 1]), lo = exp(ci[x, 1]),
                        hi = exp(ci[x, 2]), p = b[x, 4], n = nrow(m$model)),
       m = m)
}

res <- list(); fits <- list()
for (mn in names(mods)) for (on in names(outs)) for (xn in names(expos)) {
  r <- fit_one(on, xn, mods[[mn]])
  if (is.null(r)) next
  res[[length(res) + 1]] <- cbind(model = mn, outcome = outs[[on]], exposure = expos[[xn]], r$est)
  fits[[length(fits) + 1]] <- data.frame(model = mn, outcome = outs[[on]],
                                         exposure = expos[[xn]], n = nrow(r$m$model),
                                         AIC = round(AIC(r$m), 1))
}
long <- do.call(rbind, res)
long$OR <- round(long$OR, 3); long$lo <- round(long$lo, 3); long$hi <- round(long$hi, 3)
long$p  <- signif(long$p, 3)
write.csv(long, file.path(RES, "models_long.csv"), row.names = FALSE)
write.csv(do.call(rbind, fits), file.path(RES, "model_fit.csv"), row.names = FALSE)

# wide table for the manuscript (Model 4 by default)
wide <- long %>% filter(model == "M4") %>%
  mutate(cell = sprintf("%.2f (%.2f-%.2f)", OR, lo, hi)) %>%
  select(outcome, exposure, cell) %>%
  pivot_wider(names_from = exposure, values_from = cell)
write.csv(wide, file.path(RES, "table2.csv"), row.names = FALSE)

say("\n--- Model 4, odds ratios (95% CI) ---")
print(as.data.frame(wide), row.names = FALSE)

target <- tribble(
  ~outcome, ~exposure, ~OR_t,
  "LMM","0-40 y",0.70, "LMM","41-65 y",0.49, "LMM",">65 y",0.57, "LMM","Any stage",0.59,
  "LMS","0-40 y",0.84, "LMS","41-65 y",0.96, "LMS",">65 y",0.65, "LMS","Any stage",0.75,
  "LMP","0-40 y",1.27, "LMP","41-65 y",1.09, "LMP",">65 y",0.96, "LMP","Any stage",0.93,
  "Possible sarcopenia","0-40 y",1.11, "Possible sarcopenia","41-65 y",1.02,
  "Possible sarcopenia",">65 y",0.81, "Possible sarcopenia","Any stage",0.87,
  "Sarcopenia","0-40 y",0.92, "Sarcopenia","41-65 y",0.36, "Sarcopenia",">65 y",0.49,
  "Sarcopenia","Any stage",0.53
)
cmp <- long %>% filter(model == "M4") %>% select(outcome, exposure, OR) %>%
  left_join(target, by = c("outcome", "exposure")) %>%
  mutate(diff = round(OR - OR_t, 2), flag = ifelse(abs(diff) > 0.10, "CHECK", ""))
say("\n--- Deviation from published Table 2 (Model 4) ---")
say(sprintf("  mean |diff| = %.3f ; max |diff| = %.3f ; |diff|>0.10 in %d of 20",
            mean(abs(cmp$diff), na.rm = TRUE), max(abs(cmp$diff), na.rm = TRUE),
            sum(cmp$flag == "CHECK", na.rm = TRUE)))
write.csv(cmp, file.path(RES, "model_vs_published.csv"), row.names = FALSE)

# ---------------------------------------------------------------- Table 2
# Layout follows the published Table 2: blank | N | Model 1-4, one block per
# exposure with five outcome rows underneath.
cell <- function(mn, on, xn) {
  r <- long[long$model == mn & long$outcome == outs[[on]] & long$exposure == expos[[xn]], ]
  if (!nrow(r)) return("")
  sprintf("%.2f (%.2f-%.2f)", r$OR, r$lo, r$hi)
}
n_case <- function(xn, on) sum(d[[xn]] == 1 & d[[on]] == 1, na.rm = TRUE)
n_grp  <- function(xn) sum(d[[xn]] == 1)

blk <- list(); push <- function(...) blk[[length(blk) + 1]] <<- data.frame(..., stringsAsFactors = FALSE)
push(grp = "PA (Never)a", label = "", N = sum(d$pa_raw == 0),
     M1 = "1.00 (Ref)", M2 = "1.00 (Ref)", M3 = "1.00 (Ref)", M4 = "1.00 (Ref)", style = "grp")
for (xn in names(expos)) {
  push(grp = sprintf("PA (%s)a", expos[[xn]]), label = "", N = n_grp(xn),
       M1 = "", M2 = "", M3 = "", M4 = "", style = "grp")
  for (on in names(outs)) {
    mk <- if (outs[[on]] %in% c("LMM", "LMP", "LMS")) "c" else ""
    push(grp = "", label = paste0(outs[[on]], mk), N = n_case(xn, on),
         M1 = cell("M1", on, xn), M2 = cell("M2", on, xn),
         M3 = cell("M3", on, xn), M4 = cell("M4", on, xn), style = "")
  }
}
t2 <- do.call(rbind, blk)
write.csv(t2, file.path(RES, "table2_full.csv"), row.names = FALSE)

say("\n--- Table 2 (paper layout) ---")
say(paste(sprintf("%-18s %6s %-18s", t2$grp, t2$N, t2$M4), collapse = "\n"))

writeLines(log_lines, file.path(LOGDIR, "02_models.log"))
say("\nSaved: models_long.csv, table2.csv, table2_full.csv, model_fit.csv, model_vs_published.csv")
