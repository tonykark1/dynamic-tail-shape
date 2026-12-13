library(data.table)
setDTthreads(1L)
root <- "outputs/dynamic-t-empirical-v1/eligible/monthly-refit-v1/location-scale-factorial-v1"
d <- fread(file.path(root,"paired-by-date.csv"))
d <- d[comparison %chin% c("mean_only","volatility_only","mean_added_to_monthly_volatility")]
stopifnot(all(d[, .N,by=comparison]$N==1724L))
setorder(d,date)
set.seed(20261129)
metrics <- c("nll","fz95","fz975","fz99","pinball99","hit99","esid99")
regions <- list(covid=function(x) x>=as.Date("2020-02-20")&x<=as.Date("2020-06-30"),
  tightening_2022=function(x) format(x,"%Y")=="2022",
  outside_crisis=function(x) !(x>=as.Date("2020-02-20")&x<=as.Date("2020-06-30")) &
    format(x,"%Y")!="2022")
by_year <- d[,lapply(.SD,function(v)sum(v)/sum(n)),by=.(comparison,year=format(date,"%Y")),
             .SDcols=metrics]
fwrite(by_year,file.path(root,"calendar-year-results.csv"))
summary <- list()
for(name in names(regions)) for(tag in unique(d$comparison)) {
  s <- d[comparison==tag]
  inside <- regions[[name]](s$date)
  n <- nrow(s)
  for(k in c(20L,40L)) {
    draws <- replicate(2000L,{
      starts <- sample.int(n,ceiling(n/k),replace=TRUE)
      head(as.vector(outer(0:(k-1L),starts,function(i,j)(i+j-1L)%%n+1L)),n)
    })
    denom <- colSums(matrix((s$n*inside)[draws],nrow=n))
    for(metric in metrics) {
      x <- s[[metric]]*inside
      b <- colSums(matrix(x[draws],nrow=n))
      p <- quantile(b[denom>0]/denom[denom>0],c(.025,.975))
      summary[[length(summary)+1L]] <- data.table(comparison=tag,window=name,metric,block=k,
        dates=sum(inside),stock_days=sum(s$n[inside]),valid_bootstrap_draws=sum(denom>0),
        estimate=sum(x)/sum(s$n[inside]),lower=p[1L],upper=p[2L])
    }
  }
}
fwrite(rbindlist(summary),file.path(root,"historical-window-results.csv"))
