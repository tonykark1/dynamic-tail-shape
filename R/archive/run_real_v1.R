source("dynamic-nu-research/R/shape.R")
arg <- commandArgs(TRUE)
mode <- arg[1]; work <- "dynamic-nu-research/results"
root <- "outputs/tailrisk-decade-v1"
symbols <- c("AAPL","MSFT","JPM","XOM","WMT","JNJ","AMAT","HD","KO","ABBV")
started <- proc.time()[3]
ewma <- function(r,h0) {
  out <- r
  out[1,] <- h0
  for(i in 2:nrow(r)) out[i,] <- .94*out[i-1,]+.06*r[i-1,]^2
  sqrt(out)
}
synth <- function(regime, seed) {
  set.seed(seed)
  n <- 1200L; p <- 10L
  U <- matrix(runif(n*p),n); scale_shock <- matrix(rnorm(n*p),n)
  V <- S <- Y <- U; state <- rep(0,p); h <- rep(1,p); q <- rep(1,p)
  for(i in seq_len(n)) {
    V[i,] <- switch(regime,C=3+22*plogis(-2+5*state),E=if ((i-1)%%177<28) 3.3 else 15,7)
    S[i,] <- if(regime=="A") 1 else if(regime=="D") exp(.65*scale_shock[i,]+.20*state) else sqrt(h)
    z <- qt(U[i,],V[i,])*sqrt((V[i,]-2)/V[i,])
    if(regime=="F") {
      lambda <- if((i-1)%%143<71) .55 else -.55
      v <- 7
      a <- 4*lambda*exp(lgamma((v+1)/2)-lgamma(v/2))*(v-2)/(sqrt(pi*(v-2))*(v-1))
      b <- sqrt(1+3*lambda^2-a*a)
      left <- U[i,]<(1-lambda)/2
      u <- ifelse(left,U[i,]/(1-lambda),.5+(U[i,]-(1-lambda)/2)/(1+lambda))
      z <- (qt(u,v)*sqrt((v-2)/v)*ifelse(left,1-lambda,1+lambda)-a)/b
    }
    Y[i,] <- S[i,]*z
    state <- .85*state+.15*pmin(abs(z),4)
    h <- .04+.90*h+.06*Y[i,]^2
  }
  list(y=Y,s=S,nu=V,train=1:600,validation=601:800,test=801:1200,dates=seq_len(n))
}
real <- function(vol) {
  lib <- .libPaths()[1]
  .libPaths(c(lib,.libPaths()))
  d <- read.csv(file.path(root,"candidate-adjusted-prices.csv"),check.names=FALSE)
  p <- as.matrix(d[,symbols]); dates <- as.Date(d$date[-1L])
  stopifnot(all(is.finite(p)),all(p>0),all(diff(dates)>0))
  y <- diff(log(p))*100
  train <- which(dates<"2017-01-01"); validation <- which(dates>="2017-01-01"&dates<"2020-01-01")
  test <- which(dates>="2020-01-01")
  mu <- sigma <- y
  for(j in seq_along(symbols)) {
    x <- y[train,j]
    if(vol=="EWMA") {
      m <- mean(x); mu[,j] <- m
      sigma[,j] <- ewma(matrix(y[,j]-m,ncol=1),var(x))[,1]
    } else {
      spec <- rugarch::ugarchspec(variance.model=list(model=vol,garchOrder=c(1,1)),
         mean.model=list(armaOrder=c(0,0),include.mean=TRUE),distribution.model="std")
      f <- NULL
      for(solver in c("solnp","nlminb")) {
        candidate <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec,x,solver=solver)),error=function(e)NULL)
        if(!is.null(candidate)&&candidate@fit$convergence==0) {
          c <- rugarch::coef(candidate); g <- if(vol=="gjrGARCH") c[["gamma1"]] else 0
          if(all(is.finite(c)) && c[["omega"]]>0 && min(c[["alpha1"]],c[["alpha1"]]+g,c[["beta1"]])>=0 &&
             c[["alpha1"]]+g/2+c[["beta1"]]<1) {f <- candidate;break}
        }
      }
      if(is.null(f)) stop("No admissible volatility fit: ",symbols[j]," / ",vol)
      mu[,j] <- c[["mu"]]; sigma[train,j] <- as.numeric(rugarch::sigma(f))
      h <- tail(sigma[train,j]^2,1)
      for(i in c(validation,test)) {
        e <- y[i-1L,j]-mu[i-1L,j]
        h <- c[["omega"]]+(c[["alpha1"]]+g*(e<0))*e^2+c[["beta1"]]*h
        sigma[i,j] <- sqrt(h)
      }
    }
  }
  stopifnot(all(is.finite(sigma)),all(sigma>0))
  list(y=y,s=sigma,mu=mu,train=train,validation=validation,test=test,dates=dates)
}
emit <- function(id,d,vol) {
  path <- file.path(work,paste0(id,".rds"))
  if(file.exists(path)) { old<-readRDS(path);stopifnot(identical(old$key,key) || identical(old$key,previous_key));return(invisible(NULL)) }
  mu <- if(is.null(d$mu)) d$y*0 else d$mu
  sig <- if(vol=="EWMA_synth") ewma(d$y,colMeans(d$y[d$train,]^2)) else d$s
  z <- (d$y-mu)/sig
  targets <- c(d$validation,d$test)
  fit <- predictions(z,d$train,targets,alt=mode=="real")
  output <- do.call(rbind,lapply(names(fit$models),function(name) {
    r <- evaluate(z,mu,sig,fit$models[[name]],targets)
    r$date <- d$dates[r$i]; r$split <- ifelse(r$i %in% d$test,"test","validation")
    r$asset <- symbols[r$asset];r$model <- name
    r
  }))
  if(!is.null(d$nu)) output$truth <- as.vector(d$nu[targets,])[rep(seq_len(length(targets)*10),length(fit$models))]
  stopifnot(all(is.finite(output$log_density)),all(output$pit>=0&output$pit<=1))
  x <- list(rows=output,ab=fit$ab,key=key,seconds=unname(proc.time()[3]-started))
  tmp <- paste0(path,".partial-",Sys.getpid()); saveRDS(x,tmp)
  stopifnot(file.rename(tmp,path))
  cat(id,"A",x$ab[1],"B",x$ab[2],"sec",x$seconds,"\n")
}
key <- unname(tools::md5sum(c("dynamic-nu-research/R/shape.R","dynamic-nu-research/R/run.R",
 "dynamic-nu-research/RESEARCH_PROTOCOL.md",file.path(root,"candidate-adjusted-prices.csv"))))
previous_key <- unname(tools::md5sum(c("dynamic-nu-research/R/shape.R","dynamic-nu-research/R/run_initial.R", "dynamic-nu-research/RESEARCH_PROTOCOL.md",file.path(root,"candidate-adjusted-prices.csv"))))
if(mode=="neural") {
  source("dynamic-nu-research/R/neural.R")
  neural(real(arg[2]),paste0("real-",arg[2]),key)
} else if(mode=="synth") {
  for(seed in 1101:1104) {
    d <- synth(arg[2],seed)
    emit(paste0("synthetic-",arg[2],"-",seed),d,"oracle")
    if(arg[2]=="D") emit(paste0("synthetic-D-EWMA-",seed),d,"EWMA_synth")
  }
} else if(mode=="real") {
  emit(paste0("real-",arg[2]),real(arg[2]),arg[2])
} else stop("Unknown mode")

