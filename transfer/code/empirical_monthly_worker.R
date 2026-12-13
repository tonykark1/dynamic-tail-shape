library(data.table)
setDTthreads(1L)
source("dynamic-nu-research/R/shape.R")
a <- commandArgs(TRUE)
root <- "outputs/dynamic-t-empirical-v1/eligible"
ids <- strsplit(a[1],",",fixed=TRUE)[[1]]
spec <- rugarch::ugarchspec(variance.model=list(model="gjrGARCH",garchOrder=c(1,1)),
    mean.model=list(armaOrder=c(0,0),include.mean=TRUE),distribution.model="std")
forecast <- function(z,mu,s,shape,days,asset,mode) {
  result <- as.data.table(evaluate(matrix(z),matrix(mu),matrix(s),matrix(shape),days))
  result[, `:=`(asset=asset,mode=mode)]
  result
}
rows <- telemetry <- list()
for (symbol in ids) {
  d <- readRDS(file.path(root,"shards",paste0("gjrGARCH-",symbol,".rds")))$data
  y <- c(d$y); mu <- c(d$mu); sig <- c(d$s); z <- (y-mu)/sig
  n <- length(d$train)
  for(days in split(d$test,format(d$dates[d$test],"%Y-%m"))) {
    tt <- proc.time()[3]
    last <- min(days)-1L
    train <- seq.int(last-n+1L,last)
    stopifnot(length(train)==n,max(train)<min(days),min(train)>0)
    current <- constant(matrix(z[train]))
    rows[[length(rows)+1L]] <- forecast(z,mu,sig,rep(current,length(y)),days,symbol,"monthly_shape")
    attempts <- list(); accepted <- NULL
    for(solver in c("solnp","nlminb")) {
      f <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec,y[train],solver=solver)),error=function(e)e)
      code <- if(inherits(f,"error")) NA_integer_ else f@fit$convergence
      diagnostic <- if(inherits(f,"error")) conditionMessage(f) else ""
      ok <- FALSE
      if(isTRUE(code==0)) {
        coef <- rugarch::coef(f)
        ok <- all(is.finite(coef)) && coef[["omega"]]>0 &&
          min(coef[["alpha1"]],coef[["alpha1"]]+coef[["gamma1"]],coef[["beta1"]])>=0 &&
          coef[["alpha1"]]+coef[["gamma1"]]/2+coef[["beta1"]]<1
        if(ok) accepted <- f
      }
      attempts[[length(attempts)+1L]] <- data.table(asset=symbol,month=format(d$dates[min(days)],"%Y-%m"),
          train_first=d$dates[min(train)],train_last=d$dates[last],forecast_first=d$dates[min(days)],
          solver=solver,convergence=code,admissible=ok,error=diagnostic)
      if(ok) break
    }
    if(!is.null(accepted)) {
      p <- rugarch::coef(accepted); m <- p[["mu"]]
      fitted <- as.numeric(rugarch::sigma(accepted))
      tnu <- constant(matrix((y[train]-m)/fitted))
      v <- numeric(length(days)); h <- tail(fitted,1L)^2
      for(j in seq_along(days)) {
        u <- y[days[j]-1L]-m
        h <- p[["omega"]]+(p[["alpha1"]]+p[["gamma1"]]*(u<0))*u^2+p[["beta1"]]*h
        v[j] <- sqrt(h)
      }
      stopifnot(all(is.finite(v)&v>0))
      ref <- as.numeric(rugarch::sigma(rugarch::ugarchforecast(accepted,n.ahead=1L)))
      stopifnot(abs(v[1]-ref)<1e-7)
      row <- forecast((y[days]-m)/v,rep(m,length(days)),v,rep(tnu,length(days)),
                      seq_along(days),symbol,"monthly_scale_and_shape")
      row[,i:=days]
      rows[[length(rows)+1L]] <- row
    }
    info <- rbindlist(attempts)
    info[,seconds:=proc.time()[3]-tt]
    telemetry[[length(telemetry)+1L]] <- info
  }
}
saveRDS(list(rows=rbindlist(rows),telemetry=rbindlist(telemetry)),a[2])
