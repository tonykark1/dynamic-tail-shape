library(data.table)
setDTthreads(1L)
root <- "outputs/dynamic-t-empirical-v1/eligible"
out <- file.path(root,"monthly-refit-v1","location-scale-factorial-v1")
dir.create(out,showWarnings=FALSE)
t0 <- proc.time()[3]
a <- as.data.table(readRDS(file.path(root,"exploratory-gjrGARCH.rds"))$rows)
a <- a[model=="M1" & split=="test",.(asset,date,realized,mu,sigma,nu,log_density,
                                    q975,e975,q99,e99,fz975,fz99)]
m <- as.data.table(read.csv(gzfile(file.path(dirname(out),"matched-forecast-differences.csv.gz"))))
m <- m[mode=="monthly_scale_and_shape",.(asset,date=as.Date(date),month_mu=mu,month_sd=sigma,
                                        joint_nll=nll,joint_fz99=fz99,joint_fz975=fz975)]
x <- a[m,on=.(asset,date)]
stopifnot(nrow(x)==104666L,!anyNA(x$realized),uniqueN(x$date)==1724L,
          !anyDuplicated(x,by=c("asset","date")),all(x$sigma>0),all(x$month_sd>0))

score <- function(location,volatility) {
  scale <- volatility*sqrt((x$nu-2)/x$nu)
  z <- (x$realized-location)/scale
  scores <- list(nll=-dt(z,x$nu,log=TRUE)+log(scale))
  for(alpha in c(.05,.025,.01)) {
    level <- c("0.05"="95","0.025"="975","0.01"="99")[as.character(alpha)]
    qt0 <- qt(alpha,x$nu)
    q <- location+scale*qt0
    e <- location-scale*(x$nu+qt0^2)/(x$nu-1)*dt(qt0,x$nu)/alpha
    stopifnot(all(e<q),all(e<0))
    hit <- x$realized<=q
    excess <- pmax(q-x$realized,0)
    scores[[paste0("fz",level)]] <- excess/(-alpha*e)+q/e+log(-e)-1
    scores[[paste0("pinball",level)]] <- excess+alpha*(x$realized-q)
    scores[[paste0("hit",level)]] <- as.numeric(hit)
    scores[[paste0("esid",level)]] <- e-q+excess/alpha
  }
  as.data.table(scores)
}
baseline <- score(x$mu,x$sigma)
stopifnot(max(abs(baseline$nll+x$log_density))<1e-12,
          max(abs(baseline$fz99-x$fz99))<1e-12,
          max(abs(baseline$fz975-x$fz975))<1e-12)
means <- score(x$month_mu,x$sigma)
scales <- score(x$mu,x$month_sd)
joint <- score(x$month_mu,x$month_sd)
delta <- list(mean_only=means-baseline,volatility_only=scales-baseline,
  mean_and_volatility=joint-baseline,interaction=joint-scales-means+baseline,
  mean_added_to_monthly_volatility=joint-scales)
existing <- fread(file.path(dirname(out),"scale-shape-attribution-corrected.csv"))
for(k in c("nll","fz975","fz99")) {
  ref <- existing[comparison=="monthly_scale_vs_frozen" & metric==k & block==20L]$estimate
  err <- abs(mean(delta$mean_and_volatility[[k]])-ref)
  cat(k,"reconciliation error",err,"\n")
  stopifnot(length(err)==1L,err<1e-10)
}
set.seed(20261129)
dates <- sort(unique(x$date))
n <- length(dates)
draws <- lapply(c(20L,40L),function(k)replicate(2000L,{
  s <- sample.int(n,ceiling(n/k),replace=TRUE)
  head(as.vector(outer(0:(k-1L),s,function(i,j)(i+j-1L)%%n+1L)),n)
}))
pa <- breadth <- calendar <- list()
for(tag in names(delta)) {
  d <- cbind(x[,.(asset,date)],delta[[tag]])
  metrics <- names(delta[[tag]])
  daily <- d[,c(list(n=.N),lapply(.SD,sum)),by=date,.SDcols=metrics][order(date)]
  stopifnot(identical(daily$date,dates))
  by_asset <- d[,lapply(.SD,mean),by=asset,.SDcols=metrics]
  by_asset[,comparison:=tag]
  breadth[[tag]] <- by_asset
  daily[,comparison:=tag]
  calendar[[tag]] <- daily
  for(i in seq_along(draws)) {
    j <- draws[[i]]
    den <- colSums(matrix(daily$n[j],nrow=n))
    for(metric in metrics) {
      num <- colSums(matrix(daily[[metric]][j],nrow=n))
      est <- sum(daily[[metric]])/sum(daily$n)
      ci <- quantile(num/den,c(.025,.975))
      pa[[length(pa)+1L]] <- data.table(comparison=tag,metric,block=c(20L,40L)[i],
        stock_days=sum(daily$n),estimate=est,lower=ci[1L],upper=ci[2L])
    }
  }
}
fwrite(rbindlist(pa),file.path(out,"paired-calendar-intervals.csv"))
fwrite(rbindlist(breadth),file.path(out,"paired-by-stock.csv"))
fwrite(rbindlist(calendar),file.path(out,"paired-by-date.csv"))
av <- list(frozen=baseline,mean_only=means,volatility_only=scales,mean_and_volatility=joint)
fwrite(rbindlist(lapply(names(av),function(k) {
  data.table(path=k,metric=names(av[[k]]),average=unlist(lapply(av[[k]],mean),use.names=FALSE))
})),file.path(out,"absolute-calibration.csv"))
calibration <- rbindlist(lapply(names(av),function(k) {
  c <- cbind(x[,.(date)],av[[k]])
  fields <- grep("^(hit|esid)",names(c),value=TRUE)
  daily <- c[,c(list(n=.N),lapply(.SD,sum)),by=date,.SDcols=fields][order(date)]
  rbindlist(lapply(seq_along(draws),function(i) {
    j <- draws[[i]]
    den <- colSums(matrix(daily$n[j],nrow=n))
    rbindlist(lapply(fields,function(metric) {
      num <- colSums(matrix(daily[[metric]][j],nrow=n))
      ci <- quantile(num/den,c(.025,.975))
      level <- sub("^(hit|esid)","",metric)
      target <- if(startsWith(metric,"esid")) 0 else c("95"=.05,"975"=.025,"99"=.01)[level]
      data.table(path=k,metric,block=c(20L,40L)[i],target=as.numeric(target),
        estimate=sum(daily[[metric]])/sum(daily$n),lower=ci[1L],upper=ci[2L])
    }))
  }))
}))
fwrite(calibration,file.path(out,"calibration-block-intervals.csv"))
pit_paths <- list(frozen=cbind(x$mu,x$sigma),volatility_only=cbind(x$mu,x$month_sd))
pit_report <- rbindlist(lapply(names(pit_paths),function(k) {
  paths <- pit_paths[[k]]
  u <- pt((x$realized-paths[,1])/(paths[,2]*sqrt((x$nu-2)/x$nu)),x$nu)
  stopifnot(all(is.finite(u)&u>=0&u<=1))
  q <- data.table(date=x$date,bin=pmin(9L,floor(10*u)))
  q <- q[,.N,by=.(date,bin)]
  grid <- CJ(date=dates,bin=0:9)
  q <- q[grid,on=.(date,bin)]
  q[is.na(N),N:=0L]
  dense <- dcast(q,date~bin,value.var="N")
  y <- as.matrix(dense[,-1L])
  den <- rowSums(y)
  stopifnot(sum(den)==nrow(x))
  j <- draws[[1L]]
  bs_den <- colSums(matrix(den[j],nrow=n))
  rbindlist(lapply(1:10,function(i) {
    bs <- colSums(matrix(y[,i][j],nrow=n))/bs_den
    ci <- quantile(bs,c(.025,.975))
    data.table(path=k,pit_bin_lower=(i-1)/10,pit_bin_upper=i/10,
      estimate=sum(y[,i])/sum(den),lower=ci[1L],upper=ci[2L])
  }))
}))
fwrite(pit_report,file.path(out,"pit-bin-calendar-intervals.csv"))
writeLines(as.character(proc.time()[3]-t0),file.path(out,"elapsed-seconds.txt"))
