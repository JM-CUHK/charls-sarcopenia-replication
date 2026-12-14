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
suppressPackageStartupMessages({
  library(dplyr); library(ggplot2); library(grid)
})
RES  <- file.path(ROOT, "results")

long <- read.csv(file.path(RES, "models_long.csv"))
t2   <- read.csv(file.path(RES, "table2_full.csv"), check.names = FALSE)

OUT_ORD <- c("LMM", "LMP", "LMS", "Possible sarcopenia", "Sarcopenia")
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


# Coordinates in the printed figure, with y measured from the top.
stopifnot(nrow(sk)==25L, nrow(pk)==20L,
          identical(pk$outcome, rep(OUT_ORD,4)),
          identical(pk$exp_key, rep(unname(EXP_MAP),each=5)),
          all(is.finite(as.matrix(pk[c("OR1","lo1","hi1","OR4","lo4","hi4")]))))
cols <- c("#D90928","#084794","#009763","#FF9900")
labs <- c("PA(0\u201340)","PA(41\u201365)","PA(65+)","PA(Ever)")
png(file.path(RES,"fig1_forest.png"), width=7.09,height=6.13,units="in",
    res=600,bg="white",type=if(capabilities("cairo")) "cairo" else getOption("bitmapType"))
grid.newpage()
pushViewport(viewport(xscale=c(0,608),yscale=c(528,0)))
u <- function(x) unit(x,"native")
txt <- function(x,y,s,b=FALSE,j="left",size=10) {
  g <- textGrob(s,u(x),u(y),just=j,gp=gpar(fontfamily="sans",fontsize=size,
                fontface=if(b) "bold" else "plain"))
  grid.draw(g)
}
seg <- function(x,y,X,Y,col="black",lwd=1.25,lty=1)
  grid.segments(u(x),u(y),u(X),u(Y),gp=gpar(col=col,lwd=lwd,lty=lty))
mark <- function(x,y,k) grid.points(u(x),u(y),pch=c(15,18,15,18)[k],
                      size=unit(5.6,"pt"),gp=gpar(col=cols[k]))
for(i in seq(1,25,2))
  grid.rect(u(10),u(25+19*(i-.5)),u(513),unit(19/528,"npc"),just=c("left","center"),
            gp=gpar(fill="#EEF2F1",col=NA))
for(y in c(3,25,500)) seg(10,y,523,y,lwd=1.9)
txt(17,14,"Group",TRUE)
txt(162,14,"N",TRUE,"center")
for(m in 1:2) {
  x <- c(188,355)[m]
  txt(x+115,14,c("Unadjusted CI","Adjusted CI")[m],TRUE,"center")
  seg(x+34,26,x+34,499,"#555555",1,2)
  for(t in 0:2) {
    seg(x+t*34,501,x+t*34,506,lwd=.8)
    txt(x+t*34,515,t,FALSE,"center")
  }
  txt(x+115,34.5,"1.00(Reference)",FALSE,"center")
}
for(i in 1:25) {
  y <- 25+19*(i-.5)
  group <- sk$ind[i]==0
  label <- if(i==1) "PA(Never)" else if(group) labs[match(sk$exp_key[i],EXP_MAP)] else trimws(sk$lab[i])
  txt(if(group) 17 else 27,y,label,group,size=if(nchar(label)>17) 9.25 else 10)
  txt(162,y,sk$n[i],FALSE,"center")
}
for(i in 1:20) {
  y <- 25+19*(25.5-pk$y[i])
  k <- match(pk$exp_key[i],EXP_MAP)
  for(m in c(1,4)) {
    x <- if(m==1) 188 else 355
    a <- pk[[paste0("OR",m)]][i]
    l <- pk[[paste0("lo",m)]][i]
    h <- pk[[paste0("hi",m)]][i]
    stopifnot(0<=l,l<=a,a<=h)
    seg(x+34*min(l,2),y,x+34*min(h,2),y,cols[k])
    if(a<=2) mark(x+34*a,y,k)
    if(h>2) for(d in c(-2,2)) seg(x+64,y+d,x+68,y,cols[k])
    value <- sprintf("%.2f(%.2f\u2013%.2f)",a,l,h)
    txt(x+115,y,value,FALSE,"center",min(10,145/nchar(value)))
  }
}
txt(563,220,"Group",TRUE,"center")
for(k in 1:4) {
  y <- 213+23*k
  seg(527,y,541,y,cols[k])
  mark(534,y,k)
  txt(543,y,labs[k],size=9.3)
}
dev.off()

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
