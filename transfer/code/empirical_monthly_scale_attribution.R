library(data.table)
setDTthreads(1L)
root <- "outputs/dynamic-t-empirical-v1/eligible"
out <- file.path(root,"monthly-refit-v1")
x <- as.data.table(read.csv(gzfile(file.path(out,"matched-forecast-differences.csv.gz"))))
x[,date:=as.Date(date)]
x <- x[mode=="monthly_scale_and_shape"]
b <- as.data.table(readRDS(file.path(root,"exploratory-gjrGARCH.rds"))$rows)
b <- b[split=="test" & model=="M1",.(asset,date,realized,old_shape=nu,
      base_fz99=fz99,base_fz975=fz975,base_nll=-log_density)]
x <- b[x,on=.(asset,date)]
stopifnot(!anyNA(x$realized),!anyDuplicated(x,by=c("asset","date")))
nu <- x$old_shape; s <- x$sigma*sqrt((nu-2)/nu)
z <- (x$realized-x$mu)/s
x[,fixed_shape_nll:=-dt(z,old_shape,log=TRUE)+log(s)-base_nll]
for(a in c(.025,.01)) {
  q0 <- qt(a,nu)
  q <- x$mu+s*q0
  e <- x$mu-s*(nu+q0*q0)/(nu-1)*dt(q0,nu)/a
  stopifnot(all(e<q),all(e<0))
  loss <- pmax(q-x$realized,0)/(-a*e)+q/e+log(-e)-1
  l <- if(a==.01) "fz99" else "fz975"
  set(x,j=paste0("fixed_shape_",l),value=loss-x[[paste0("base_",l)]])
}
set.seed(20261129)
n <- uniqueN(x$date)
res <- list()
for(k in c(20L,40L)) {
  draw <- replicate(2000,{
    start <- sample.int(n,ceiling(n/k),replace=TRUE)
    head(as.vector(outer(seq_len(k)-1L,start,function(i,j)(i+j-1L)%%n+1L)),n)
  })
  for(metric in c("nll","fz975","fz99")) {
    a <- x[[paste0("fixed_shape_",metric)]]
    for(comparison in c("monthly_scale_vs_frozen","monthly_shape_increment_on_monthly_scale")) {
      delta <- if(comparison=="monthly_scale_vs_frozen") a else x[[metric]]-a
      daily <- data.table(date=x$date,value=delta)[,.(d=sum(value),n=.N),by=date][order(date)]
      boot <- colSums(matrix(daily$d[draw],nrow=n))/colSums(matrix(daily$n[draw],nrow=n))
      res[[length(res)+1L]] <- data.table(comparison,metric,block=k,stock_days=nrow(x),
        estimate=mean(delta),lower=quantile(boot,.025),upper=quantile(boot,.975))
    }
  }
}
result <- rbindlist(res)
j <- fread(file.path(out,"paired-results.csv"))[mode=="monthly_scale_and_shape"]
stopifnot(max(abs(result[,.(sum=sum(estimate)),by=.(metric,block)][j,on=.(metric,block),
  sum-estimate]))<1e-12)
fwrite(result,file.path(out,"scale-shape-attribution-corrected.csv"))
