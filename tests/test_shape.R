source("R/shape.R")
z <- rep(c(-12,-3,-1,0,.25,1,5),each=7)
e <- rep(seq(-5,5,length.out=7),7)
v <- shape(e); h <- 1e-4
err <- max(abs(score(z,e)-(lf(z,shape(e+h))-lf(z,shape(e-h)))/(2*h)))
stopifnot(err<1e-7,max(abs(lf(z,v)-(dt(z*sqrt(v/(v-2)),v,log=TRUE)+.5*log(v/(v-2)))))<1e-11)
for(df in c(2.2,5,30,60)) {
  check <- integrate(function(x) 2*x^2*exp(lf(x,df)),0,Inf,rel.tol=1e-8)$value
  stopifnot(abs(check-1)<1e-6)
}
set.seed(381); base <- rep(eta(5),10); n <- 2400
u <- matrix(runif(n*10),n)
Z <- V <- u; state <- base
for(i in seq_len(n)) {
  V[i,] <- shape(state)
  Z[i,] <- qt(u[i,],V[i,])*sqrt((V[i,]-2)/V[i,])
  state <- .35*base+.65*state+.83*score(Z[i,],state)
}
ab <- fitgas(Z[1:1800,],base)
P <- gas(Z,base,ab[1],ab[2]); changed <- Z; changed[2000,] <- 10
stopifnot(max(abs(gas(Z,base,.83,.65)-V))<1e-12,
 identical(P[1:2000,],gas(changed,base,ab[1],ab[2])[1:2000,]),
 identical(gas(Z,base,0,0),matrix(5,n,10)),all(P>2),all(P<60))
test <- 1801:n
gain <- mean(lf(Z[test,],P[test,])-lf(Z[test,],5))
cat("max score error",err,"estimated A,B",ab,"test shape correlation",cor(c(P[test,]),c(V[test,])),"test log density gain",gain,"\n")
stopifnot(max(abs(ab-c(.83,.65)))<.3,gain>0)
for(v in c(2.2,4,12,55)) for(alpha in c(.025,.01)) {
  out <- evaluate(matrix(-2,1),matrix(0,1),matrix(1,1),matrix(v,1),1)
  label <- if(alpha==.01)"99"else "975"; q<-out[[paste0("q",label)]]; e<-out[[paste0("e",label)]]
  true_es<-integrate(function(u) u*exp(lf(u,v)),-Inf,q,rel.tol=1e-9)$value/alpha
  stopifnot(abs(e-true_es)<1e-7,abs(integrate(function(u) exp(lf(u,v)),-Inf,q)$value-alpha)<1e-6)
}
z <- matrix(sin(1:1400),700,2); altered<-z;altered[550,]<-99
stopifnot(identical(roll(z,549:550,250),roll(altered,549:550,250)),
 identical(feature(z)[1:550,],feature(altered)[1:550,]),
 !identical(feature(z)[551,],feature(altered)[551,]))
cat("Independent VaR and ES quadrature and rolling/feature forecast timing passed\n")
