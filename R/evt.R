# Reuse the frozen volatility preprocessing definitions without invoking dispatch.
loc <- "."
lines <- readLines(file.path(loc,"R/run.R"))
cut <- grep("^key <-",lines)[1]
eval(parse(text=lines[seq_len(cut-1L)]))
source(file.path(loc,"R/upstream/m4_cache.R"))
d <- real("gjrGARCH"); z <- (d$y-d$mu)/d$s
i <- c(d$validation,d$test)
r <- evaluate(z,d$mu,d$s,z*0+Inf,i)
r$log_density <- NA_real_; r$pit <- NA_real_; r$nu <- NA_real_
fit <- lapply(seq_len(ncol(z)),function(j) {
  loss <- -z[d$train,j]; u <- quantile(loss,.90,names=FALSE); excess <- loss[loss>u]-u
  nll <- function(p) {
    s <- exp(p[1]); k <- p[2]; w <- excess/s
    if(any(1+k*w<=0))return(1e8)
    length(w)*log(s)+if(abs(k)<1e-7)sum(w)else (1+1/k)*sum(log1p(k*w))
  }
  opt <- optim(c(log(mean(excess)),.1),nll,method="L-BFGS-B",lower=c(-9,-.45),upper=c(5,.8))
  stopifnot(opt$convergence==0,opt$value<1e8)
  c(u=u,s=exp(opt$par[1]),k=opt$par[2],mass=length(excess)/length(loss))
})
for(alpha in c(.025,.01)) {
  esq <- vapply(fit,function(f) {
    k <- f[["k"]]; s <- f[["s"]]; u <- f[["u"]]; t <- log(f[["mass"]]/alpha)
    q <- u + if(abs(k)<1e-7) s*t else s*expm1(k*t)/k
    c(q, q+(s+k*(q-u))/(1-k))
  },numeric(2))
  q <- r$mu-r$sigma*esq[1,r$asset]; e <- r$mu-r$sigma*esq[2,r$asset]
  stopifnot(all(e<q),all(e<0))
  loss <- pmax(q-r$realized,0); lab <- if(alpha==.01)"99"else "975"
  r[[paste0("q",lab)]] <- q; r[[paste0("e",lab)]] <- e
  r[[paste0("hit",lab)]] <- r$realized<=q
  r[[paste0("idES",lab)]] <- e-q+loss/alpha
  r[[paste0("fz",lab)]] <- loss/(-alpha*e)+q/e+log(-e)-1
}
r$date <- d$dates[r$i]; r$split <- ifelse(r$i %in% d$test,"test","validation")
r$asset <- symbols[r$asset];r$model <- "M6"
key <- m4_key(tools::md5sum(c(file.path(loc,c("R/evt.R","R/run.R","R/shape.R","docs/protocols/evt.md")),
                           file.path(root,"prices-decade-panel.csv"))))
m4_atomic_save(list(key=key,rows=r,fit=fit,seconds=unname(proc.time()[3]-started)),file.path(work,"real-gjrGARCH-evt.rds"))
