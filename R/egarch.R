# Secondary feasibility check on the same frozen cohort and dates.
loc <- "."
lines<-readLines(file.path(loc,"R/run.R"))
eval(parse(text=lines[seq_len(grep("^key <-",lines)[1]-1L)]))
d <- read.csv(file.path(root,"prices-decade-panel.csv"),check.names=FALSE)
dates <- as.Date(d$date[-1L])
train <- which(dates<"2017-01-01"); test <- which(dates>="2020-01-01")
y <- diff(log(as.matrix(d[,symbols])))*100
sig <- mu <- y
n <- length(train)
for(j in seq_len(ncol(y))) {
  spec <- rugarch::ugarchspec(variance.model=list(model="eGARCH",garchOrder=c(1,1)),
    mean.model=list(armaOrder=c(0,0),include.mean=TRUE),distribution.model="std")
  f <- NULL
  for(s in c("solnp","nlminb")) {
    k <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec,y[train,j],solver=s)),error=function(e)NULL)
    if(!is.null(k)&&k@fit$convergence==0L) {p<-rugarch::coef(k); if(all(is.finite(p))&&abs(p["beta1"])<1){f<-k;break}}
  }
  if(is.null(f))stop("EGARCH fit failed for ",symbols[j])
  spec <- rugarch::`setfixed<-`(spec,value=as.list(p))
  forecast <- function(w) as.numeric(rugarch::sigma(rugarch::ugarchfilter(spec,w,n.old=n)))
  a <- forecast(y[,j])
  changed <- y[,j]; changed[test[1]]<-changed[test[1]]+100
  b <- forecast(changed)
  reference <- as.numeric(rugarch::sigma(rugarch::ugarchforecast(f,n.ahead=1)))
  stopifnot(abs(a[n+1L]-reference)<1e-7,max(abs(a[seq_len(test[1])]-b[seq_len(test[1])]))<1e-10)
  sig[,j]<-a;mu[,j]<-p["mu"]
}
z <- (y-mu)/sig; fit<-predictions(z,train,test)
rs<-do.call(rbind,lapply(names(fit$models),function(m) {
  x<-evaluate(z,mu,sig,fit$models[[m]],test)
  transform(x,asset=symbols[x$asset],date=dates[x$i],model=m)
}))
write.csv(rs,gzfile(file.path(work,"egarch-forecasts.csv.gz")),row.names=FALSE)
stats <- aggregate(cbind(log_density,fz975,fz99)~model,rs,mean)
base <- stats[stats$model=="M1",2:4]
stats[,2:4] <- sweep(stats[,2:4],2,as.numeric(base),"-")
write.csv(stats,file.path(work,"egarch-summary.csv"),row.names=FALSE)
print(stats);cat("Verified",length(test),"date forecasts; time",proc.time()[3]-started,"\n")
