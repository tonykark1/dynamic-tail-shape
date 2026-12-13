# New controlled continuation; the original 750-date history and fitted GJR
# parameters are reused exactly. Truth is returned separately and never trained on.
m8_config <- function() list(version=1L,n=600L,lookback=20L,train=41:400,
  validation=401:500,test=501:600,hidden=8L,epochs=40L,batch=256L,
  learning_rate=.003,shrink=.01,nu_min=2.1,nu_max=60,seed=8008L)

m8_generate <- function(regime=c('stationary','predictable'),n=600L,seed=8008L) {
  regime<-match.arg(regime);ctx<-m4_context('alternative')
  old<-readRDS(ctx$data_path);truth<-readRDS('results/milestone4/data/alternative-truth.rds')
  cache<-m4_read(m4_path(ctx$marginal_dir,'origin',1L),ctx$marginal_key)
  f<-copy(cache$forecasts);setorder(f,ticker)
  p<-m5_dgp_parameters();h<-m5_conditional_marginals(old,truth,751L)$sigma^2
  estimated_h<-f$sigma^2;Q<-truth$next_Q[[750L]];signal<-rep(0,10)
  zhat<-returns<-nus<-sigmas<-true_sigmas<-matrix(NA_real_,n,10)
  true_R<-vector('list',n);set.seed(seed)
  F<-matrix(rnorm(n*3),n,3);E<-matrix(rnorm(n*10),n,10)
  for(t in seq_len(n)) {
    nu<-if(regime=='stationary')p$shape else 3.2+26.8*plogis(10*signal)
    Rf<-cov2cor(Q);factor<-as.numeric(F[t,]%*%chol(Rf))
    C<-truth$loading%*%Rf%*%t(truth$loading)+diag(truth$uniqueness)
    gaussian<-(as.numeric(truth$loading%*%factor)+sqrt(truth$uniqueness)*E[t,])/sqrt(diag(C))
    z<-qt(pnorm(gaussian),nu)*sqrt((nu-2)/nu)
    returns[t,]<-p$mu+sqrt(h)*z;sigmas[t,]<-sqrt(estimated_h)
    zhat[t,]<-(returns[t,]-f$mu)/sqrt(estimated_h)
    nus[t,]<-nu;true_sigmas[t,]<-sqrt(h);true_R[[t]]<-cov2cor(C)
    residual<-returns[t,]-f$mu
    estimated_h<-f$omega+(f$alpha1+f$gamma1*(residual<0))*residual^2+f$beta1*estimated_h
    eps<-returns[t,]-p$mu
    h<-p$omega+(p$alpha+p$gamma*(eps<0))*eps^2+p$beta*h
    signal<-.85*signal+.15*sign(z) # measurable before the NEXT target
    Q<-(1-truth$a-truth$b)*truth$Qbar+truth$a*tcrossprod(factor)+truth$b*Q
  }
  days<-seq.Date(as.Date(f$origin[1],tz='UTC')+1,by='day',length.out=n*2)
  days<-days[as.POSIXlt(days)$wday%in%1:5][seq_len(n)]
  target<-as.POSIXct(paste(days,'16:00:00'),tz='UTC')
  origin<-c(f$origin[1],head(target,-1));colnames(zhat)<-f$ticker
  list(observed=list(regime=regime,z=zhat,returns=returns,sigma=sigmas,mu=f$mu,
    origin=origin,target=target,symbols=f$ticker,fit_end=f$train_end[1],
    initial_forecast=f,source_cache=unname(tools::md5sum(m4_path(ctx$marginal_dir,'origin',1L))),
    forecast_method='cached_initial_fit_frozen_parameters_causal_GJR_filter'),
    truth=list(nu=nus,sigma=true_sigmas,R=true_R))
}

m8_logpdf <- function(z,nu) dt(z*sqrt(nu/(nu-2)),nu,log=TRUE)+.5*log(nu/(nu-2))
m8_constant <- function(z,indices) vapply(seq_len(ncol(z)),function(j)
  optimize(function(nu)-mean(m8_logpdf(z[indices,j],nu)),c(2.1,60),tol=1e-7)$minimum,numeric(1))

# A simple rolling likelihood baseline. Its prior is fitted on the training dates;
# only earlier observed innovations enter each validation/test likelihood window.
m8_rolling <- function(z,base,window=100L,shrink=.01) {
  ans<-matrix(rep(base,each=nrow(z)),nrow(z))
  for(t in 2:nrow(z))for(j in seq_len(ncol(z))) {
    history<-z[max(1,t-window):(t-1L),j]
    ans[t,j]<-optimize(function(nu)-mean(m8_logpdf(history,nu))+
      shrink*(log(nu-2)-log(base[j]-2))^2,c(2.1,60),tol=1e-4)$minimum
  }
  ans
}

m8_sequences <- function(z,indices,lookback=20L) {
  stopifnot(all(indices>lookback),all(is.finite(z)))
  # Date-major ordering: whole dates, including every stock, share split membership.
  stock<-rep(seq_len(ncol(z)),times=length(indices));date<-rep(indices,each=ncol(z))
  x<-array(0,c(length(date),lookback,1L))
  for(i in seq_along(date))x[i,,1]<-pmax(-8,pmin(8,z[(date[i]-lookback):(date[i]-1L),stock[i]]))
  list(x=x,y=z[cbind(date,stock)],stock=stock,date=date,
    input_end=date-1L) # Fixed clipping; no estimated feature normalization.
}
