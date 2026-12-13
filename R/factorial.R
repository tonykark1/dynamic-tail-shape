loc <- "."; work <- "results/core"
lines <- readLines(file.path(loc,"R/run.R"),warn=FALSE)
lines <- lines[seq_len(grep("^key <-",lines)[1]-1)]
old <- 'distribution.model="std")'
stopifnot(sum(grepl(old,lines,fixed=TRUE))==1)
lines <- sub(old,'distribution.model=distribution)',lines,fixed=TRUE)
lines <- sub('real <- function(vol) {','real <- function(vol,distribution="std") {',lines,fixed=TRUE)
lines <- sub('if\\(is.null\\(f\\)\\) stop.*', 'if(is.null(f)&&distribution=="norm") {
        gfit <- gaussian_gjr(x)
        mu[,j] <- gfit$coef[["mu"]]
        e <- y[,j]-gfit$coef[["mu"]]
        a <- gfit$coef[["alpha"]]; g <- gfit$coef[["gamma"]]
        v <- c(var(x),gfit$coef[["omega"]]+(a+g*(head(e,-1)<0))*head(e,-1)^2)
        sigma[,j] <- sqrt(as.numeric(stats::filter(v,gfit$coef[["beta"]],method="recursive",init=0)))
        message("Constrained conditional Gaussian fallback for ",symbols[j])
        next
      } else if(is.null(f)) stop("Missing volatility fit")',lines)
gaussian_gjr <- function(x) {
  unpack <- function(w) {
    p <- exp(c(w[2:3],0)); p <- p/sum(p)*.999*plogis(w[4])
    c(mu=w[1],alpha=2*p[1],gamma=2*(p[2]-p[1]),beta=p[3],omega=exp(w[5]))
  }
  obj <- function(w) {
    c <- unpack(w); e <- x-c[["mu"]]; t <- head(e,-1)
    v <- c(var(x),c[["omega"]]+(c[["alpha"]]+c[["gamma"]]*(t<0))*t*t)
    h <- as.numeric(stats::filter(v,c[["beta"]],method="recursive",init=0))
    mean(log(h)+e*e/h)/2
  }
  solve <- nlminb(c(mean(x),-3,-3,3,log(.05*var(x))),obj,
    lower=c(-3,-14,-14,-10,-20),upper=c(3,10,10,12,6),
    control=list(eval.max=550,iter.max=250,rel.tol=1e-9))
  stopifnot(solve$convergence==0)
  list(coef=unpack(solve$par))
}
eval(parse(text=lines))
suppressPackageStartupMessages(library(data.table))
d <- real("gjrGARCH","norm"); z <- (d$y-d$mu)/d$s; i <- d$test
base <- constant(z[d$train,])
ab <- fitgas(z[d$train,],eta(base))
v <- matrix(rep(base,each=nrow(z)),nrow(z))
pred <- list(M0=v*Inf,M1=v,M3=gas(z,eta(base),ab[1],ab[2]))
old <- as.data.table(readRDS(file.path(work,"real-gjrGARCH.rds"))$rows)
old <- old[split=="test" & model%in%names(pred)]
r <- rbindlist(lapply(names(pred),function(m) {
  x<-as.data.table(evaluate(z,d$mu,d$s,pred[[m]],i))
  x[, `:=`(date=d$dates[i][match(x$i,i)],asset=symbols[asset],model=m,scale_likelihood="Gaussian")]
  x
}))
old[,scale_likelihood:="Student-t"]
all <- rbindlist(list(r,old),fill=TRUE)
setorder(all,scale_likelihood,model,asset,i)
stopifnot(nrow(all)==length(i)*10*6)
fwrite(all,file.path(work,"factorial-forecasts.csv.gz"),compress="gzip")
res <- all[,.(L=mean(log_density),FZ975=mean(fz975),FZ99=mean(fz99)),by=.(scale_likelihood,model)]
res <- merge(res,res[model=="M1",.(scale_likelihood,refL=L,refFZ975=FZ975,refFZ99=FZ99)],by="scale_likelihood")
res[, `:=`(log_gain=L-refL,dFZ975=FZ975-refFZ975,dFZ99=FZ99-refFZ99)]
fwrite(res,file.path(work,"factorial-summary.csv"))
print(res)

