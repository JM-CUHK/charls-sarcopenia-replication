# Supplementary participant flow, based on the two input files and cohort log.
library(grid)
args <- commandArgs(TRUE)
RES <- file.path(if(length(args)) args[1] else getwd(), "results")
path <- file.path(RES,"survey_counts.csv")
if(!file.exists(path)) stop("Missing survey_counts.csv. Re-run 01_cohort.R first.")
waves <- read.csv(path)
n <- read.csv(file.path(RES,"cohort_flow.csv"))$n
stopifnot(all(waves$wave==2014:2015), length(n)==6, all(diff(n)<=0), all(waves$n>=n[1]))
lost <- waves$n-n[1]
draw <- function() {
  grid.newpage()
  pushViewport(viewport(xscale=c(0,610),yscale=c(402,0)))
  u <- function(x) unit(x,"native")
  box <- function(x,y,w,h) grid.rect(u(x),u(y),unit(w/610,"npc"),unit(h/402,"npc"),
    just=c("left","top"),gp=gpar(fill="#FCF9EB",col="#30373B",lwd=1.45))
  line <- function(x,y,X,Y,end=FALSE) grid.segments(u(x),u(y),u(X),u(Y),
    arrow=if(end) arrow(length=unit(2.4,"mm"),angle=20,type="closed"),
    gp=gpar(col="#30373B",fill="#30373B",lwd=1.3))
  txt <- function(x,y,s,b=FALSE,j="left") grid.text(s,u(x),u(y),just=j,
    gp=gpar(fontfamily="serif",fontsize=10,fontface=if(b) "bold" else "plain"))
  entry <- function(x,y,v,s) {
    txt(x,y,v,TRUE,"right")
    txt(x+4,y,s)
  }
  for(i in 1:2) {
    x <- c(114,401)[i]
    box(x-94,20,188,44)
    entry(x-51,34,waves$n[i],"Participants recorded in")
    txt(x,51,c("CHARLS 2014 life history survey","CHARLS 2015 sample file")[i],j="center")
    line(x,64,x,75)
  }
  line(114,75,401,75)
  line(256,75,256,162,TRUE)
  line(256,118,307,118,TRUE)
  box(307,90,284,56)
  entry(343,101,sum(lost),"Participants excluded")
  entry(362,118,lost[2],"Without a matching 2014 record")
  entry(362,135,lost[1],"Without a matching 2015 record")
  box(118,162,278,45)
  entry(168,184,n[1],"Participants matched across both surveys")
  line(256,207,256,340,TRUE)
  line(256,273,307,273,TRUE)
  box(307,218,284,111)
  entry(343,230,n[1]-n[6],"Participants excluded")
  reasons <- c("Not confirmed alive in 2015","Without a physical examination",
               "Aged <60 or missing age","Missing sarcopenia data","Missing demographic data")
  for(i in 1:5) entry(362,230+17*i,-diff(n)[i],reasons[i])
  box(115,340,283,42)
  entry(177,361,n[6],"Participants in the analytic sample")
}
png(file.path(RES,"figS1_flow.png"),width=7.09,height=4.67,units="in",res=600)
draw()
dev.off()
tiff(file.path(RES,"figS1_flow.tif"),width=7.09,height=4.67,units="in",res=600,compression="lzw")
draw()
dev.off()
