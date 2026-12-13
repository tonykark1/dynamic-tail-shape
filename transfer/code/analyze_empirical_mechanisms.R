library(data.table)
setDTthreads(1L)
root <- commandArgs(TRUE)[1]
ids <- fread(file.path(root,"run-roster.csv"))$symbol
set.seed(67)
aggregate <- list(); features <- list(); reg <- list(); selector <- list(); selector_rules <- list()
for (v in c("gjrGARCH","sGARCH","EWMA")) {
  d <- lapply(file.path(root,"shards",paste0(v,"-",ids,".rds")),function(f)readRDS(f)$data)
  time <- d[[1]]$dates
  training <- d[[1]]$train
  val <- d[[1]]$validation; test <- d[[1]]$test
  stopifnot(max(training)<min(val),max(val)<min(test),all(vapply(d,function(z)identical(time,z$dates),TRUE)))
  y <- do.call(cbind,lapply(d,function(z) z$y))
  sigma <- do.call(cbind,lapply(d,function(z) z$s))
  pooled <- rowMeans(sigma)
  lagged <- shift(pooled)
  bands <- quantile(lagged[training],c(1/3,2/3),na.rm=TRUE)
  market <- data.table(date=time,source_date=shift(time),
    level=cut(lagged,c(-Inf,bands,Inf),labels=c("low","middle","high")),
    direction=ifelse(lagged>=shift(lagged),"rising_or_flat","falling"))
  matrices <- function(q,n) replicate(1000L,{
    starts <- sample.int(n,ceiling(n/q),replace=TRUE)
    head(as.vector(outer(0:(q-1L),starts,function(a,b) (a+b-1L)%%n+1L)),n)
  })
  train_boot <- matrices(20L,length(training))
  eval_boot <- matrices(20L,length(test))
  for(j in seq_along(d)) {
    r <- y[training,j]
    proxy <- rowMeans(y[training,-j,drop=FALSE])
    vols <- sigma[training,j]
    centered <- r-mean(r); std <- sqrt(mean(centered^2))
    beta <- cov(r,proxy)/var(proxy)
    boot_beta <- apply(train_boot,2,function(ii)cov(r[ii],proxy[ii])/var(proxy[ii]))
    features[[length(features)+1L]] <- data.table(filter=v,asset=ids[j],beta_proxy=beta,
      beta_lower=quantile(boot_beta,.025),beta_upper=quantile(boot_beta,.975),
      skew=mean((centered/std)^3),excess_kurtosis=mean((centered/std)^4)-3,
      downside_volatility=sqrt(mean(pmin(r,0)^2)),extreme_frequency=mean(abs(centered)>3*sd(r)),
      training_mean=mean(r),training_sd=sd(r),volatility_path_acf=cor(head(vols,-1),tail(vols,-1)),
      training_first=time[min(training)],training_last=time[max(training)])
    lag_vols <- shift(sigma[,j])
    med <- median(lag_vols[training],na.rm=TRUE)
    reg[[ids[j]]] <- data.table(asset=ids[j],date=time,source_date=shift(time),
      stock_level=ifelse(lag_vols>med,"high","low"),
      extreme=abs(y[,j]-mean(r))>3*sd(r))
  }
  x <- as.data.table(readRDS(file.path(root,paste0("exploratory-",v,".rds")))$rows)
  x <- x[model %chin% c("M1","M2","M3")]
  x <- rbindlist(reg)[x,on=.(asset,date)]
  stopifnot(all(x$source_date<x$date),all(is.finite(x$fz99)))
  rule <- x[split=="validation",.(n=.N,loss=mean(fz99)),by=.(asset,stock_level,model)]
  setorder(rule,asset,stock_level,loss,model)
  rule <- rule[,.(chosen=if(.N!=3L||min(n)<100L) "M1" else model[1L]),by=.(asset,stock_level)]
  grid <- unique(x[split=="test",.(asset,stock_level)])
  rule <- rule[grid,on=.(asset,stock_level)]
  rule[is.na(chosen),chosen:="M1"]
  rule[,filter:=v]
  selector_rules[[v]] <- rule
  wide <- dcast(x[split=="test"],asset+date+stock_level+extreme~model,
                value.var=c("fz99","fz975","log_density","hit99"))
  stopifnot(nrow(wide)==length(test)*length(ids))
  wide <- rule[wide,on=.(asset,stock_level)]
  choice <- function(prefix) ifelse(wide$chosen=="M1",wide[[paste0(prefix,"_M1")]],
    ifelse(wide$chosen=="M2",wide[[paste0(prefix,"_M2")]],wide[[paste0(prefix,"_M3")]]))
  wide[, `:=`(selector_fz99=choice("fz99")-fz99_M1,
               selector_fz975=choice("fz975")-fz975_M1,
               selector_nll=log_density_M1-choice("log_density"))]
  daily <- wide[,.(fz99=mean(selector_fz99),fz975=mean(selector_fz975),
        nll=mean(selector_nll)),by=date][order(date)]
  selector[[v]] <- rbindlist(lapply(c("fz99","fz975","nll"),function(k) {
    a <- daily[[k]]
    boot <- colMeans(matrix(a[eval_boot],nrow=length(test)))
    data.table(filter=v,metric=k,dates=nrow(daily),estimate=mean(a),
      lower=quantile(boot,.025),upper=quantile(boot,.975),
      share_rolling=mean(wide$chosen=="M2"),share_GAS=mean(wide$chosen=="M3"))
  }))
  wide <- market[,.(date,level,direction)][wide,on="date"]
  sets <- list(low=wide$level=="low",middle=wide$level=="middle",high=wide$level=="high",
    rising=wide$direction=="rising_or_flat",falling=wide$direction=="falling",
    covid=wide$date>=as.Date("2020-02-20") & wide$date<=as.Date("2020-06-30"),
    tightening_2022=format(wide$date,"%Y")=="2022",stock_extreme=wide$extreme)
  for(n in names(sets)) {
    cell <- wide[sets[[n]]]
    for(m in c("M2","M3")) {
      cell[, `:=`(NL=log_density_M1-get(paste0("log_density_",m)),FZ=get(paste0("fz99_",m))-fz99_M1)]
      by_date <- cell[,.(count=.N,nll=sum(NL),fz99=sum(FZ)),by=date]
      full <- by_date[data.table(date=time[test]),on="date"]
      for(k in c("count","nll","fz99")) set(full,which(is.na(full[[k]])),k,0)
      denom <- colSums(matrix(full$count[eval_boot],nrow=length(test)))
      bounds <- function(k) {
        sample <- colSums(matrix(full[[k]][eval_boot],nrow=length(test)))
        if(!any(denom>0)) return(c(NA_real_,NA_real_))
        quantile(sample[denom>0]/denom[denom>0],c(.025,.975))
      }
      nl <- bounds("nll"); fz <- bounds("fz99")
      aggregate[[length(aggregate)+1L]] <- data.table(filter=v,model=m,regime=n,
        dates=uniqueN(cell$date),stock_days=nrow(cell),nll_diff=mean(cell$NL),
        nll_lower=nl[1L],nll_upper=nl[2L],fz99_diff=mean(cell$FZ),
        fz99_lower=fz[1L],fz99_upper=fz[2L],valid_bootstrap_draws=sum(denom>0),
        hits99=sum(cell[[paste0("hit99_",m)]]),baseline_hits99=sum(cell$hit99_M1))
    }
  }
}
fwrite(rbindlist(features),file.path(root,"training-equity-characteristics.csv"))
fwrite(rbindlist(aggregate),file.path(root,"empirical-regimes.csv"))
fwrite(rbindlist(selector),file.path(root,"validation-frozen-selector.csv"))
fwrite(rbindlist(selector_rules),file.path(root,"validation-selector-rules.csv"))
