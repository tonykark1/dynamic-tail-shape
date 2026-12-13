source("R/shape.R")
loc <- "."
source(file.path(loc,"R/upstream/m4_cache.R"))
work <- "results/core"; out <- "results/portfolio"
a <- readRDS(file.path(work,"real-gjrGARCH.rds"))$rows
f <- file.path(work,"real-gjrGARCH-neural.rds")
b <- m4_read(f,readRDS(f)$key)$rows
a <- rbind(a,b)
models <- paste0("M",0:5)
val <- a[a$model=="M1"&a$split=="validation",]
rho <- .9*cor(do.call(cbind,lapply(split(val,val$asset),function(s)qnorm(pmin(1-1e-10,pmax(1e-10,s$pit))))))+.1*diag(10)
times <- sort(unique(a$i[a$split=="test"])); grid<-head(times[seq(1,length(times),by=80)],20)
batch <- as.integer(commandArgs(TRUE)[1])
sel <- grid[seq_along(grid) %in% ((batch-1L)*4L+1:4)]
id <- m4_key(list(code=tools::md5sum(c(file.path(work,c("real-gjrGARCH.rds","real-gjrGARCH-neural.rds")),
                                      file.path(loc,c("R/portfolio.R","docs/protocols/portfolio_pilot.md"))))))
tail_summary <- function(x,alpha) {
  j <- round(length(x)*alpha)
  x <- sort(x,partial=j)[seq_len(j)]
  c(q=max(x),es=mean(x))
}
for(i in sel) {
  path <- file.path(out,sprintf("portfolio-%04d.rds",i))
  if(file.exists(path)){m4_read(path,id);next}
  p <- a[a$i==i,]
  date <- unique(p$date)
  m <- lapply(models,function(model){rows<-p[p$model==model,]; rows[order(rows$asset),]})
  actual <- mean(100*expm1(m[[1]]$realized/100))
  sims <- list(); chunks <- list()
  for(bank in 1:2) {
    y <- array(0,c(10000,32,6))
    set.seed(67003+i*31L+bank)
    for(k in 1:32) {
      u <- pnorm(matrix(rnorm(100000),10000,10)%*%chol(rho))
      u <- pmin(pmax(u,1e-12),1-1e-12)
      for(j in 1:6) {
        t <- m[[j]]
        vv <- if(j==1) qnorm(u) else qt(u,rep(t$nu,each=10000))*rep(sqrt((t$nu-2)/t$nu),each=10000)
        r <- sweep(sweep(vv,2,t$sigma,"*"),2,t$mu,"+")
        y[,k,j] <- rowMeans(100*expm1(r/100))
      }
    }
    for(alpha in c(.025,.01)) for(j in 1:6) {
      fz <- function(q,e) pmax(q-actual,0)/(-alpha*e)+q/e+log(-e)-1
      ct <- apply(y[,,j],2,tail_summary,alpha=alpha)
      pooled <- tail_summary(c(y[,,j]),alpha)
      g <- apply(ct,1,sd)/sqrt(32)
      sims[[length(sims)+1L]] <- data.frame(date=date,bank=bank,alpha=alpha,model=models[j],
        actual=actual,VaR=-pooled[1],ES=-pooled[2],FZ0=fz(pooled[1],pooled[2]),VaR_SE=g[1],ES_SE=g[2],
        hits=actual<=pooled[1],draws=320000)
      chunks[[length(chunks)+1L]] <- data.frame(date=date,bank=bank,alpha=alpha,model=models[j],
        chunk=1:32,FZ0=fz(ct[1,],ct[2,]))
    }
  }
  m4_atomic_save(list(key=id,forecasts=do.call(rbind,sims),chunks=do.call(rbind,chunks)),path)
  cat(date,"complete two banks\n");flush.console()
}
