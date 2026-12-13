library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
out <- args[1]
filters <- c("gjrGARCH","sGARCH","EWMA")
ids <- read.csv(file.path(out,"run-roster.csv"))$symbol
models <- c("M0","M1","M2","M2_125","M2_500","M3","M4","M5","M6")
metrics <- c("nll","cnll","loss95","loss975","loss99","fz95","fz975","fz99")
tab <- list(); aggregate <- list(); regime_results <- list()
set.seed(20261129)
n <- 1724L
blocks <- lapply(c(20L,40L),function(k) replicate(2000,{
  a <- sample.int(n,ceiling(n/k),replace=TRUE)
  head(as.vector(outer(seq_len(k)-1L,a,function(i,j)(i+j-1L)%%n+1L)),n)
}))
for (vol in filters) {
  stem <- file.path(out,paste0("exploratory-",vol))
  evt <- readRDS(paste0(stem,"-evt.rds"))
  x <- rbindlist(lapply(list(readRDS(paste0(stem,".rds")),
                         readRDS(paste0(stem,"-neural.rds")),evt),function(o) as.data.table(o$rows)),
                 use.names=TRUE)
  x <- x[split=="test"]
  stopifnot(setequal(x$model,models),nrow(x)==n*length(ids)*length(models))
  evt_parameters <- do.call(rbind,evt$fit)
  rownames(evt_parameters) <- ids
  x[,c("q95","e95"):={
    if(model[1]=="M6") {
      p <- evt_parameters[asset,,drop=FALSE]
      k <- p[,"k"]; s <- p[,"s"]; u <- p[,"u"]; h <- log(p[,"mass"]/.05)
      q <- u+ifelse(abs(k)<1e-7,s*h,s*expm1(k*h)/k)
      list(mu-sigma*q,mu-sigma*(q+(s+k*(q-u))/(1-k)))
    } else {
      normal <- model[1]=="M0"; q <- if(normal) qnorm(.05) else qt(.05,nu)
      e <- if(normal) -dnorm(q)/.05 else -(nu+q*q)/(nu-1)*dt(q,nu)/.05
      scale <- if(normal) sigma else sigma*sqrt((nu-2)/nu)
      list(mu+scale*q,mu+scale*e)
    }
  },by=model]
  for (label in c("95","975","99")) {
    a <- c("95"=.05,"975"=.025,"99"=.01)[label]
    q <- x[[paste0("q",label)]]; e <- x[[paste0("e",label)]]
    stopifnot(all(is.finite(q)),all(is.finite(e)),all(q>e))
    excess <- pmax(q-x$realized,0)
    set(x,j=paste0("loss",label),value=excess+a*(x$realized-q))
    if(label=="95") {
      set(x,j="idES95",value=e-q+excess/a)
      set(x,j="hit95",value=x$realized<=q)
      fz <- rep(NA_real_,length(e))
      ok <- e<0
      fz[ok] <- excess[ok]/(-a*e[ok])+q[ok]/e[ok]+log(-e[ok])-1
      set(x,j="fz95",value=fz)
    }
  }
  base <- x[model=="M1",.(asset,date,threshold=q99)]
  x <- base[x,on=.(asset,date)]
  x[,nll:=-log_density]
  x[,cnll:={
    z <- (threshold-mu)/sigma
    if(model[1]=="M6") rep(NA_real_,.N) else {
      ln <- if(model[1]=="M0") pnorm(z,lower.tail=FALSE,log.p=TRUE) else
        pt(z/sqrt((nu-2)/nu),nu,lower.tail=FALSE,log.p=TRUE)
      ifelse(realized<=threshold,nll,-ln)
    }
  },by=model]
  mean_ok <- function(v) if(all(is.na(v))) NA_real_ else mean(v,na.rm=TRUE)
  per <- x[,c(lapply(.SD,mean_ok),list(n=.N,nu_sd=if(all(is.finite(nu))) sd(nu) else NA_real_)),
    by=.(asset,model),.SDcols=c(metrics,"hit95","hit975","hit99","idES95","idES975","idES99")]
  per[,filter:=vol]
  tab[[vol]] <- per
  base <- x[model=="M1",c("asset","date",metrics),with=FALSE]
  setnames(base,metrics,paste0(metrics,"_fixed"))
  joined <- base[x,on=.(asset,date)]
  for(k in metrics) joined[,(k):=get(k)-get(paste0(k,"_fixed"))]
  deltas <- joined[,lapply(.SD,mean_ok),by=.(asset,model),.SDcols=metrics]
  fwrite(deltas,file.path(out,paste0("paired-by-equity-",vol,".csv")))
  daily <- joined[,lapply(.SD,mean_ok),by=.(date,model),.SDcols=metrics]
  setorder(daily,date)
  result <- list()
  for(i in seq_along(blocks)) for(k in metrics) for(m in models) {
    v <- daily[model==m][[k]]
    if(anyNA(v)) next
    boot <- colMeans(matrix(v[blocks[[i]]],nrow=n))
    result[[length(result)+1L]] <- data.table(filter=vol,model=m,metric=k,block=c(20L,40L)[i],
      dates=n,mean=mean(v),lower=quantile(boot,.025),upper=quantile(boot,.975))
  }
  aggregate[[vol]] <- rbindlist(result)
}
fwrite(rbindlist(tab),file.path(out,"empirical-by-equity.csv"))
fwrite(rbindlist(aggregate),file.path(out,"paired-block-intervals.csv"))
