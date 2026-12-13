suppressPackageStartupMessages(library(data.table))
source("R/upstream/m4_cache.R")
root <- "results/portfolio"
files <- list.files(root,pattern="^portfolio-[0-9]+[.]rds$",full.names=TRUE)
raw <- lapply(files,function(f)m4_read(f,readRDS(f)$key))
stopifnot(length(raw)>0,length(unique(vapply(raw,function(r)r$key,"")))==1)
p <- rbindlist(lapply(raw,"[[","forecasts")); ct <- rbindlist(lapply(raw,"[[","chunks"))
p[, pass:=VaR_SE<=.02 & ES_SE<=.03]
fwrite(p,file.path(root,"portfolio-forecasts.csv"))
wide <- dcast(ct,date+bank+alpha+chunk~model,value.var="FZ0")
mc <- rbindlist(lapply(c("M0","M2","M3","M4","M5"),function(m) {
   wide[,.(model=m,MC_SE=sd(get(m)-M1)/sqrt(.N)),by=.(date,bank,alpha)]
}))
ref <- p[model=="M1",.(date,bank,alpha,base=FZ0)]
paired <- merge(merge(p,ref,by=c("date","bank","alpha")),mc,by=c("date","bank","alpha","model"))
paired[, difference:=FZ0-base]
fwrite(paired,file.path(root,"portfolio-paired-by-date.csv"))
sumr <- paired[,.(dates=.N,mean_diff=mean(difference),paired_mean_SE=sqrt(sum(MC_SE^2))/.N,
  failed_risk_checks=sum(VaR_SE>.02)+sum(ES_SE>.03)),by=.(alpha,bank,model)]
sumr[, paired_pass:=paired_mean_SE<=.005]
checks <- p[,.(dates=.N,risk_fail=sum(!pass)),by=.(bank,alpha,model)]
fwrite(checks,file.path(root,"portfolio-risk-gates.csv"))
fwrite(sumr,file.path(root,"portfolio-paired-summary.csv"))
banks <- dcast(paired,date+alpha+model~bank,value.var=c("difference","MC_SE"))
banks[, bank_discrepancy:=abs(difference_1-difference_2)]
banks[, combined_SE:=sqrt(MC_SE_1^2+MC_SE_2^2)]
fwrite(banks,file.path(root,"portfolio-replication.csv"))
cat("Portfolio dates", length(raw), "completed two-bank diagnostics","\n")
