lf <- function(z,v) {
  h <- v-2
  lgamma((v+1)/2)-lgamma(v/2)-.5*log(pi*h)-(v+1)/2*log1p(z*z/h)
}
shape <- function(e) 2.1+57.9*plogis(e)
eta <- function(v) qlogis(pmin(1-1e-6,pmax(1e-6,(v-2.1)/57.9)))
score <- function(z,e) {
  v <- shape(e); h <- v-2; x <- z*z; p <- plogis(e)
  d <- .5*(digamma((v+1)/2)-digamma(v/2)-1/h-log1p(x/h)+(v+1)*x/(h*(h+x)))
  d*57.9*p*(1-p)
}
gas <- compiler::cmpfun(function(z, base, a, b) {
  out <- matrix(0,nrow(z),ncol(z))
  e <- base
  for(i in seq_len(nrow(z))) {
    out[i,] <- shape(e)
    e <- (1-b)*base+b*e+a*score(z[i,],e)
  }
  out
})
constant <- function(z) vapply(seq_len(ncol(z)), function(j)
  optimize(function(v)-mean(lf(z[,j],v)),c(2.1,60),tol=1e-6)$minimum, 0.)
fitgas <- function(z, base) {
  objective <- function(ab) -mean(lf(z,gas(z,base,ab[1],ab[2])))
  bounds <- list(lower=c(0,0), upper=c(5,.98))
  fits <- lapply(list(c(.25,.4),c(.7,.85)),function(start)
    optim(start,objective,method="L-BFGS-B",lower=bounds$lower,upper=bounds$upper))
  ok <- Filter(function(f) f$convergence==0 && is.finite(f$value),fits)
  if(!length(ok))stop("GAS optimization failed")
  best <- ok[[which.min(vapply(ok,function(f)f$value,0.))]]
  if(objective(c(0,0))<=best$value) c(0,0) else best$par
}
roll <- function(z, targets, w) {
  ans <- matrix(NA_real_,nrow(z),ncol(z))
  for(i in targets) ans[i,] <- constant(z[(i-w):(i-1L),,drop=FALSE])
  ans
}
feature <- function(z) {
  x <- matrix(0,nrow(z),ncol(z))
  for(i in 2:nrow(z)) x[i,] <- .90*x[i-1,]+.10*(pmin(abs(z[i-1,]),4)-.75)
  tanh(4*x)
}
predictions <- function(z, train, targets, alt=FALSE) {
  v <- constant(z[train,,drop=FALSE]); b <- eta(v)
  ab <- fitgas(z[train,,drop=FALSE],b)
  X <- feature(z); scale <- function(p) shape(sweep(p[2]*X,2,b+p[1],"+"))
  fn <- function(p) -mean(lf(z[train,],scale(p)[train,]))+.001*sum(p*p)
  p <- optim(c(0,0),fn,method="L-BFGS-B", lower=c(-2,-3),upper=c(2,3))
  if(p$convergence!=0)stop("Nonlinear benchmark failed")
  cs <- matrix(rep(v,each=nrow(z)),nrow(z))
  models <- list(M0=cs*Inf,M1=cs,M2=roll(z,targets,250),M3=gas(z,b,ab[1],ab[2]),M5=scale(p$par))
  if(alt) models <- c(models,list(M2_125=roll(z,targets,125),M2_500=roll(z,targets,500)))
  list(models=models,ab=ab)
}
evaluate <- function(z,mu,sig,v,i) {
  n <- length(i); p <- ncol(z); zz <- as.vector(z[i,]); vv <- as.vector(v[i,])
  s <- as.vector(sig[i,]); m <- as.vector(mu[i,]); y <- m+s*zz
  normal <- all(is.infinite(vv))
  k <- if(normal) rep(1,length(vv)) else sqrt((vv-2)/vv)
  d <- if(normal) dnorm(zz,log=TRUE) else lf(zz,vv)
  pit <- if(normal) pnorm(zz) else pt(zz/k,vv)
  result <- data.frame(i=rep(i,p),asset=rep(seq_len(p),each=n),nu=vv,mu=m,sigma=s,
    realized=y,log_density=d-log(s),pit=pit)
  for(alpha in c(.025,.01)) {
    q <- if(normal) qnorm(alpha) else qt(alpha,vv)
    e <- if(normal) -dnorm(q)/alpha else -((vv+q*q)/(vv-1))*dt(q,vv)/alpha
    q <- m+s*k*q; e <- m+s*k*e
    x <- pmax(q-y,0); lab <- if(alpha==.01) "99" else "975"
    result[[paste0("q",lab)]] <- q
    result[[paste0("e",lab)]] <- e
    result[[paste0("hit",lab)]] <- y<=q
    result[[paste0("idES",lab)]] <- e-q+x/alpha
    ok <- e<0
    fz <- rep(NA_real_,length(e))
    fz[ok] <- x[ok]/(-alpha*e[ok])+q[ok]/e[ok]+log(-e[ok])-1
    result[[paste0("fz",lab)]] <- fz
  }
  result
}
