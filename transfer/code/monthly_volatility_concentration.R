library(data.table)
setDTthreads(1L)
out <- "outputs/dynamic-t-empirical-v1/eligible/monthly-refit-v1/location-scale-factorial-v1"
x <- fread(file.path(out,"paired-by-date.csv"))[comparison=="volatility_only"]
a <- fread(file.path(out,"paired-by-stock.csv"))[comparison=="volatility_only"]
p <- fread(file.path(out,"paired-calendar-intervals.csv"))[
  comparison=="volatility_only" & metric=="fz99" & block==20L]
setorder(x,date)
n <- nrow(x)
stopifnot(n==1724L,nrow(a)==61L,abs(sum(x$fz99)/sum(x$n)-p$estimate)<1e-12)
blocks <- rbindlist(lapply(c(20L,40L),function(k) {
  start <- seq_len(n-k+1L)
  end <- start+k-1L
  loss <- c(0,cumsum(x$fz99))
  counts <- c(0,cumsum(x$n))
  data.table(block=k,first=x$date[start],last=x$date[end],
    estimate=(sum(x$fz99)-loss[end+1L]+loss[start])/(sum(x$n)-counts[end+1L]+counts[start]))
}))
coverage <- fread("outputs/dynamic-t-empirical-v1/eligible/monthly-refit-v1/fit-coverage.csv")
fail <- coverage[successful==FALSE,.(asset,month)]
original <- fread("outputs/dynamic-t-empirical-v1/eligible/monthly-refit-v1/location-scale-factorial-v1/paired-by-date.csv")
stopifnot(all(original$n<=61L),nrow(fail)==25L)
counts <- data.table(date=x$date)
counts[,month:=format(date,"%Y-%m")]
counts <- counts[,.N,by=month]
totals <- fail[counts,on="month",allow.cartesian=TRUE][!is.na(asset),.(missing=sum(N)),by=asset]
a <- totals[a,on="asset"]
a[is.na(missing),missing:=0L]
a[, stock_days:=n-missing]
stopifnot(sum(a$stock_days)==sum(x$n),abs(sum(a$fz99*a$stock_days)/sum(x$n)-p$estimate)<1e-12)
a[, omitted_stock_estimate:=(sum(fz99*stock_days)-fz99*stock_days)/(sum(stock_days)-stock_days)]
fwrite(blocks,file.path(out,"volatility-leave-block-out.csv"))
fwrite(a[,.(asset,stock_days,fz99,omitted_stock_estimate)],file.path(out,"volatility-leave-stock-out.csv"))
fwrite(data.table(stock_improvements=sum(a$fz99<0),stocks=nrow(a),
  leave_stock_min=min(a$omitted_stock_estimate),leave_stock_max=max(a$omitted_stock_estimate),
  leave_block_min=min(blocks$estimate),leave_block_max=max(blocks$estimate)),
  file.path(out,"volatility-concentration-summary.csv"))
