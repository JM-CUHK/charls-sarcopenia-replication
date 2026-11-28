# =============================================================================
# 03_forest.R  —  STEP 3
#   Figure 1 in the layout of the reference paper: a table-style forest plot
#   with one text column (Group / N) and two side-by-side forest columns
#   (unadjusted = Model 1, adjusted = Model 4).
# Usage: Rscript 03_forest.R [PROJECT_ROOT]
# Inputs : results/models_long.csv, results/table2_full.csv
# Outputs: results/fig1_forest.png, results/fig_forest_vs_published.png
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else "F:/CHARLS/sarcopenia_replicate"
project_plot <- file.path(ROOT, "scripts", "08_forest_plots.R")
if (file.exists(project_plot)) {
  if (.Platform$OS.type == "windows" && !isTRUE(l10n_info()[["UTF-8"]])) {
    invisible(Sys.setlocale("LC_CTYPE", "English_United States.utf8"))
  }
  setwd(ROOT)
  source(file.path("scripts", "08_forest_plots.R"), encoding = "UTF-8")
  render_manuscript_forests()
  quit(status = 0L)
}
suppressPackageStartupMessages({
  library(dplyr); library(ggplot2); library(patchwork)
})
RES  <- file.path(ROOT, "results")

long <- read.csv(file.path(RES, "models_long.csv"))
t2   <- read.csv(file.path(RES, "table2_full.csv"), check.names = FALSE)

GRP_LAB <- c("0-40 y" = "PA (0\u201340)", "41-65 y" = "PA (41\u201365)",
             ">65 y" = "PA (> 65)", "Any stage" = "PA (Ever)")
OUT_ORD <- c("LMM", "LMP", "LMS", "Possible sarcopenia", "Sarcopenia")
COL     <- c("0-40 y" = "#E45756", "41-65 y" = "#4C78A8",
             ">65 y" = "#54A24B", "Any stage" = "#EECA3B")
# figure-facing group label -> exposure key used in models_long.csv
EXP_MAP <- c("PA (0-40 y)" = "0-40 y", "PA (41-65 y)" = "41-65 y",
             "PA (>65 y)"  = ">65 y",  "PA (Any stage)" = "Any stage")

# ---------------------------------------------------------------- row skeleton
# table2_full.csv already carries the paper's row order and every N, so the
# figure and Table 2 cannot disagree.
rows <- list()
cur  <- NULL
for (i in seq_len(nrow(t2))) {
  if (nzchar(t2$grp[i])) {
    cur <- t2$grp[i]
    nm  <- sub("a$", "", cur)
    rows[[length(rows) + 1]] <- data.frame(
      key = cur, lab = nm, grp_lab = nm, ind = 0L, n = t2$N[i],
      outcome = NA_character_, stringsAsFactors = FALSE)
  } else {
    key <- paste0(cur, "|", t2$label[i])
    rows[[length(rows) + 1]] <- data.frame(
      key = key, lab = paste0("   ", sub("c$", "", t2$label[i])),
      grp_lab = sub("a$", "", cur), ind = 1L, n = t2$N[i],
      outcome = sub("c$", "", t2$label[i]), stringsAsFactors = FALSE)
  }
}
sk <- do.call(rbind, rows)
sk$y <- rev(seq_len(nrow(sk)))          # first row on top
sk$exp_key <- unname(EXP_MAP[sk$grp_lab])

m1 <- long %>% filter(model == "M1") %>% select(exposure, outcome, OR, lo, hi)
m4 <- long %>% filter(model == "M4") %>% select(exposure, outcome, OR, lo, hi)

pk <- sk %>%
  filter(!is.na(outcome), !is.na(exp_key)) %>%
  left_join(m1, by = c("exp_key" = "exposure", "outcome")) %>%
  rename(OR1 = OR, lo1 = lo, hi1 = hi) %>%
  left_join(m4, by = c("exp_key" = "exposure", "outcome")) %>%
  rename(OR4 = OR, lo4 = lo, hi4 = hi)

NUMS <- function(a, l, h) sprintf("%.2f (%.2f\u2013%.2f)", a, l, h)

# ---------------------------------------------------------------- text column
lab_df <- sk
lab_df$face <- ifelse(lab_df$ind == 0, "bold", "plain")

p_txt <- ggplot(lab_df, aes(y = y)) +
  geom_text(aes(x = 0, label = lab, fontface = face), hjust = 0, size = 2.62,
            family = "serif") +
  geom_text(aes(x = 1, label = as.character(n)), hjust = 1, size = 2.62, family = "serif") +
  annotate("text", x = 1, y = max(lab_df$y) + 1.15, label = "N", hjust = 1,
           size = 2.62, fontface = "bold", family = "serif") +
  annotate("text", x = 0, y = max(lab_df$y) + 1.15, label = "Group", hjust = 0,
           size = 2.62, fontface = "bold", family = "serif") +
  scale_x_continuous(limits = c(-0.02, 1.02), expand = c(0, 0)) +
  scale_y_continuous(limits = c(0.2, max(lab_df$y) + 1.6), expand = c(0, 0)) +
  theme_void()

# ---------------------------------------------------------------- forest panel
YLIM <- c(0.2, max(lab_df$y) + 1.6)

forest_panel <- function(df, or, lo, hi, shape, title, show_legend = FALSE) {
  d <- df[!is.na(df[[or]]), ]
  d$col <- d$exp_key
  ggplot(d, aes(y = y)) +
    geom_vline(xintercept = 1, linetype = 3, colour = "grey35", linewidth = 0.3) +
    geom_errorbar(aes(xmin = .data[[lo]], xmax = .data[[hi]], colour = col),
                  orientation = "y", width = 0, linewidth = 0.42) +
    geom_point(aes(x = .data[[or]], colour = col), shape = shape, size = 1.35) +
    scale_colour_manual(values = COL, name = "Group",
                        labels = c("PA (0\u201340)", "PA (41\u201365)",
                                   "PA (> 65)", "PA (Ever)")) +
    scale_x_log10(limits = c(0.07, 3.1), breaks = c(0.5, 1, 2),
                  labels = c("0.5", "1", "2")) +
    scale_y_continuous(limits = YLIM, expand = c(0, 0)) +
    labs(x = NULL, y = NULL) +
    ggtitle(title) +
    theme_bw(base_size = 7) +
    theme(
      plot.title = element_text(size = 7.0, face = "bold", hjust = 0.5,
                                family = "serif", margin = margin(b = 1.2)),
      panel.grid.minor = element_blank(),
      panel.grid.major.y = element_blank(),
      panel.grid.major.x = element_line(colour = "grey93", linewidth = 0.2),
      axis.text.y  = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.x  = element_text(size = 6.0, family = "serif"),
      panel.border = element_rect(colour = "grey30", linewidth = 0.32),
      legend.position = if (show_legend) "right" else "none",
      legend.title = element_text(size = 6.4, face = "bold", family = "serif"),
      legend.text  = element_text(size = 6.0, family = "serif"),
      legend.key.size = unit(0.24, "cm"),
      legend.margin = margin(0, 0, 0, 0),
      plot.margin = margin(2, 1, 2, 1)
    )
}

# numbers live in their own column so they can never overlap a CI bar
nums_panel <- function(df, or, lo, hi) {
  d <- df[!is.na(df[[or]]), ]
  ggplot(d, aes(y = y)) +
    geom_text(aes(x = 0, label = NUMS(d[[or]], d[[lo]], d[[hi]])),
              hjust = 0, size = 2.0, family = "serif", colour = "grey12") +
    scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    scale_y_continuous(limits = YLIM, expand = c(0, 0)) +
    theme_void() +
    theme(plot.margin = margin(2, 2, 2, 1))
}

p_un  <- forest_panel(pk, "OR1", "lo1", "hi1", 15, "Unadjusted")
p_ad  <- forest_panel(pk, "OR4", "lo4", "hi4", 18, "Adjusted", show_legend = TRUE)
n_un  <- nums_panel(pk, "OR1", "lo1", "hi1")
n_ad  <- nums_panel(pk, "OR4", "lo4", "hi4")

fig1 <- p_txt + p_un + n_un + p_ad + n_ad +
  plot_layout(widths = c(2.15, 1.40, 0.86, 1.62, 0.86))

# authored at the final print size (180 mm text width) so the points survive
ggsave(file.path(RES, "fig1_forest.png"), fig1,
       width = 7.09, height = 3.50, dpi = 600, bg = "white")

# ---------------------------------------------------------------- diagnostic
pub <- data.frame(
  exposure = factor(c("0-40 y", "41-65 y", ">65 y", "Any stage"),
                    c("0-40 y", "41-65 y", ">65 y", "Any stage")),
  OR_t = c(0.92, 0.36, 0.49, 0.53), lo_t = c(0.30, 0.19, 0.32, 0.40),
  hi_t = c(2.89, 0.69, 0.75, 0.69)
)
ours <- long %>% filter(model == "M4", outcome == "Sarcopenia") %>%
  select(exposure, OR, lo, hi) %>% mutate(series = "Replication")
pd <- bind_rows(ours, pub %>% mutate(series = "Published") %>%
                  rename(OR = OR_t, lo = lo_t, hi = hi_t)) %>%
  mutate(series = factor(series, c("Published", "Replication")))

p2 <- ggplot(pd, aes(x = OR, y = exposure, colour = series)) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey45") +
  geom_pointrange(aes(xmin = lo, xmax = hi), position = position_dodge(width = 0.5),
                  size = 0.5, linewidth = 0.7) +
  scale_x_log10(breaks = c(0.25, 0.5, 1, 2, 3)) +
  scale_colour_manual(values = c("Published" = "#B22222", "Replication" = "#1F4E79")) +
  labs(x = "Odds ratio (95% CI, log scale)", y = NULL, colour = NULL,
       title = "Sarcopenia, Model 4: replication vs published") +
  theme_bw(base_size = 9) +
  theme(legend.position = "top", panel.grid.minor = element_blank())

ggsave(file.path(RES, "fig_forest_vs_published.png"), p2,
       width = 7, height = 3.2, dpi = 300)

cat("Saved: fig1_forest.png, fig_forest_vs_published.png\n")
