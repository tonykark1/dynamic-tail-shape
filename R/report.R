suppressPackageStartupMessages(library(data.table))
work <- "results/core"
files <- list.files(work,pattern="^(real|synthetic).*rds$",full.names=TRUE)
payload <- setNames(lapply(files,readRDS),sub("[.]rds$","",basename(files)))
all <- rbindlist(lapply(names(payload),function(k) {
  a <- as.data.table(payload[[k]]$rows)
  a[, job:=sub("-(neural|evt)$","",k)]
  a[, date:=as.character(date)]
  a
}),fill=TRUE)
stopifnot(!anyDuplicated(all[,.(job,asset,i,model)]))
out <- function(name) file.path(work,paste0(name,".csv"))
fwrite(all,paste0(out("forecasts"),".gz"),compress="gzip")
fwrite(rbindlist(lapply(names(payload),function(k) {
  a<-payload[[k]]
  data.table(job=k,seconds=a$seconds,gas_A=if(length(a$ab))a$ab[1] else NA_real_,
     gas_B=if(length(a$ab))a$ab[2] else NA_real_,neural_epoch=if(length(a$best_epoch))a$best_epoch else NA_integer_)
})),out("timing-and-parameters"))
setkey(all,job,split,asset,i,model)
fixed <- all[model=="M1",.(job,split,asset,i,L=log_density,F97=fz975,F99=fz99)]
x <- merge(all,fixed,by=c("job","split","asset","i"))
stopifnot(nrow(x)==nrow(all))
x[, `:=`(gain=log_density-L,d975=fz975-F97,d99=fz99-F99)]
truth_rows <- x[model=="M1"&is.finite(truth),.(job,asset,i,true=truth)]
x[truth_rows,on=.(job,asset,i), truth:=i.true]
s <- x[,.(dates=uniqueN(i),assets=uniqueN(asset),log_density=mean(log_density),NLL=-mean(log_density),
 V025=mean(-q975),E025=mean(-e975),V01=mean(-q99),E01=mean(-e99),
 gain=mean(gain),d975=mean(d975,na.rm=TRUE),d99=mean(d99,na.rm=TRUE),
 hits975=sum(hit975),hits99=sum(hit99),pit_mean=mean(pit),pit_var=var(pit),pit_01=mean(pit<.01),
 pit_99=mean(pit>.99),esid975=mean(idES975),esid99=mean(idES99),
 shape_tracking=if(any(is.finite(truth))&&sd(truth)>0&&all(is.finite(nu))&&sd(nu)>0)cor(nu,truth)else NA_real_,
 sd_shape=if(all(is.finite(nu)))mean(tapply(nu,asset,sd))else NA_real_),by=.(job,split,model)]
fwrite(s,out("model-scores"))
fwrite(s[grepl("^synthetic",job)&split=="test",.(replications=.N,gain=mean(gain),gain_seed_sd=sd(gain),
 wins=sum(gain>0),d975=mean(d975),d99=mean(d99),mean_shape_sd=mean(sd_shape),shape_tracking=mean(shape_tracking,na.rm=TRUE)),
 by=.(regime=sub("-[0-9]+$","",job),model)],out("synthetic-summary"))
lr <- function(h,alpha) {
  ll <- function(k,n,p) dbinom(k,n,p,log=TRUE)
  n <- length(h); k <- sum(h)
  s <- 2*(ll(k,n,k/n)-ll(k,n,alpha))
  tr <- table(factor(head(h,-1),levels=c(FALSE,TRUE)),factor(tail(h,-1),levels=c(FALSE,TRUE)))
  terms <- function(k,n) if(n>0) ll(k,n,k/n) else 0
  # Remove binomial combinatorial terms before combining transition rows.
  b <- function(k,n,p) dbinom(k,n,p,log=TRUE)-lchoose(n,k)
  edge <- function(row) if(sum(row)>0)b(row[2],sum(row),row[2]/sum(row)) else 0
  both <- colSums(tr)
  t <- max(0,2*(edge(tr[1,])+edge(tr[2,])-edge(both)))
  list(n=n,hits=k,LR_uc=s,LR_ind=t,p_uc=if(n*alpha>=5)pchisq(s,1,lower.tail=FALSE)else NA_real_,
    p_ind=if(min(tr)>=5)pchisq(t,1,lower.tail=FALSE)else NA_real_,trans11=unname(tr[2,2]))
}
e <- x[grepl("^real-",job)&split=="test"]
if(!nrow(e))quit(status=0)
setorder(e,job,model,asset,i)
fwrite(rbindlist(list(e[,lr(hit975,.025),by=.(job,model,asset)][,level:=.975],
                       e[,lr(hit99,.01),by=.(job,model,asset)][,level:=.99])),out("coverage"))
e[, period:=fcase(date>="2020-02-20"&date<="2020-04-30","COVID shock",substr(date,1,4)=="2022","2022",
                    date>="2024-01-01","2024 onward",default="Other")]
fwrite(e[,.(gain=mean(gain),d99=mean(d99,na.rm=TRUE),hits99=sum(hit99),asset_days=.N),by=.(job,model,period)],out("subperiod"))
fwrite(e[,.(gain=mean(gain),d99=mean(d99,na.rm=TRUE),hits99=sum(hit99),asset_days=.N),by=.(job,model,asset)],out("asset-sensitivity"))
day <- e[,.(gain=mean(gain),d975=mean(d975,na.rm=TRUE),d99=mean(d99,na.rm=TRUE),log_p=mean(log_density)),
 by=.(job,model,i,date)][order(job,model,i)]
fwrite(day,out("daily-real-scores"))
bootstrap <- function(z,L) {
 n <- length(z); if(any(!is.finite(z)))return(c(NA_real_,NA_real_))
 set.seed(9011+L)
 off <- seq_len(L)-1L
 v <- replicate(1999,{
    heads <- sample.int(n,ceiling(n/L),TRUE)
    ids <- (as.vector(outer(off,heads-1L,"+"))[seq_len(n)] %% n)+1L
    mean(z[ids])
 })
 unname(quantile(v,c(.025,.975)))
}
inf <- rbindlist(lapply(c(20L,40L),function(L) rbindlist(lapply(c("gain","d975","d99"),function(metric)
 day[,{
    z<-get(metric); ci<-bootstrap(z,L)
    .(estimate=mean(z),lower=ci[1],upper=ci[2],dates=.N)
 },by=.(job,model)][, `:=`(measure=metric,block=L)]))))
fwrite(inf,out("real-paired-intervals"))
png(file.path(work,"cumulative-log-score.png"),width=1450,height=840,res=160,type="cairo")
par(mar=c(4,5,3,1),las=1)
chosen <- if("real-gjrGARCH" %in% day$job)"real-gjrGARCH" else "real-EWMA"
main <- day[job==chosen & model%in%c("M2","M3","M4","M5")]
main[,cum:=cumsum(gain),by=model]
cols <- c(M2="#AE551F",M3="#126A69",M4="#584991",M5="#3D657E")
plot(as.Date(range(main$date)),range(c(0,main$cum)),type="n",xlab="Evaluation date",ylab="Cumulative mean stock log-score difference",
 main="Shape forecasts relative to fixed Student-t")
abline(h=0,col="grey70")
for(m in unique(main$model))lines(as.Date(main[model==m]$date),main[model==m]$cum,lwd=2,col=cols[m])
legend("topleft",legend=unique(main$model),col=cols[unique(main$model)],lwd=2,bty="n")
invisible(dev.off())
cat("Report rows",nrow(all),"checkpoints",length(payload),"\n")


maincon <- rbindlist(lapply(list(c("M3","M2"),c("M4","M3"),c("M4","M5")),function(pair) {
  lhs<-day[model==pair[1],.(job,i,gain,d975,d99)]
  rhs<-day[model==pair[2],.(job,i,gain,d975,d99)]
  z<-merge(lhs,rhs,by=c("job","i"),suffixes=c(".a",".b"))
  rbindlist(lapply(c("gain","d975","d99"),function(m) {
    z[,{
      v<-get(paste0(m,".a"))-get(paste0(m,".b")); a<-bootstrap(v,20L)
      .(estimate=mean(v),lower=a[1],upper=a[2],dates=.N)
    },by=job][, `:=`(model=pair[1],reference=pair[2],measure=m)]
  }))
}))
fwrite(maincon,out("direct-comparisons"))
png(file.path(work,"volatility-robustness.png"),width=1300,height=840,res=150,type="cairo")
par(mar=c(4,9,4,1),las=1)
ip <- inf[measure=="gain"&block==20&model%in%c("M2","M3","M4","M5")]
at <- seq_len(nrow(ip))
plot(ip$estimate,at,xlim=range(c(0,ip$lower,ip$upper)),ylim=range(at)+c(-.5,.5),pch=19,col=cols[ip$model],
 xlab="Mean log-density difference vs fixed Student-t",ylab="",yaxt="n", main="Changing tail shape under common volatility forecasts")
axis(2,at,labels=paste(sub("real-","",ip$job),ip$model),cex.axis=.8)
segments(ip$lower,at,ip$upper,at,col=cols[ip$model],lwd=2);abline(v=0,col="gray60",lty=2)
invisible(dev.off())
png(file.path(work,"synthetic-tail-tracking.png"),width=1450,height=850,res=150,type="cairo")
par(mar=c(4,5,3,1),las=1)
tr <- x[job=="synthetic-C-1101"&asset=="AAPL"&split=="test"&model%in%c("M1","M2","M3","M4","M5")][order(i)]
if(nrow(tr)) {
  t <- tr[model=="M1"]
  plot(t$i,t$truth,type="l",lwd=2,ylim=range(tr$nu,tr$truth),xlab="Simulated date index",ylab="Student-t degrees of freedom",
       main="Predictable shape path and fitted forecasts")
  for(m in setdiff(unique(tr$model),"M1")) lines(tr[model==m]$i,tr[model==m]$nu,col=cols[m],lwd=1.5)
  abline(h=t$nu[1],lty=3,col="grey40")
  legend("topright",c("DGP","M1",setdiff(unique(tr$model),"M1")),col=c("black","grey40",cols[setdiff(unique(tr$model),"M1")]),
         lty=c(1,3,rep(1,length(setdiff(unique(tr$model),"M1")))),lwd=2,bty="n")
}
invisible(dev.off())
