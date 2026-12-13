m8_net <- torch::nn_module('PooledTailLSTM',
  initialize=function(hidden=8L) {
    self$rnn<-torch::nn_lstm(1L,hidden,batch_first=TRUE)
    self$head<-torch::nn_linear(hidden,1L)
    torch::with_no_grad({self$head$weight$mul_(.05);self$head$bias$zero_()})
  },
  forward=function(x,base_eta) {
    h<-self$rnn(x)[[1]][,x$size(2),]
    2.1+57.9*torch::torch_sigmoid(base_eta+self$head(h)$squeeze(2))
  })

m8_tensor_loss <- function(z,nu,base,shrink=.01) {
  logpdf<-torch::torch_lgamma((nu+1)/2)-torch::torch_lgamma(nu/2)-
    .5*(log(pi)+torch::torch_log(nu-2))-
    (nu+1)/2*torch::torch_log1p(z$pow(2)/(nu-2))
  -logpdf$mean()+shrink*(torch::torch_log(nu-2)-torch::torch_log(base-2))$pow(2)$mean()
}

m8_tensors <- function(sequences,base,device='cpu') {
  b<-base[sequences$stock]
  list(x=torch::torch_tensor(sequences$x,dtype=torch::torch_float(),device=device),
    y=torch::torch_tensor(sequences$y,dtype=torch::torch_float(),device=device),
    eta=torch::torch_tensor(qlogis((b-2.1)/57.9),dtype=torch::torch_float(),device=device),
    base=torch::torch_tensor(b,dtype=torch::torch_float(),device=device))
}

m8_predict <- function(model,sequences,base,device='cpu',batch=512L) {
  model$eval();t<-m8_tensors(sequences,base,device);ans<-numeric(length(sequences$y))
  torch::with_no_grad(for(first in seq(1,length(ans),by=batch)) {
    ix<-first:min(first+batch-1L,length(ans))
    ans[ix]<-as.numeric(model(t$x[ix,,,drop=FALSE],t$eta[ix])$cpu())
  })
  ans
}

m8_setup <- function(seed=8008L,device='cpu',hidden=8L,lr=.003) {
  torch::torch_manual_seed(seed);torch::torch_set_num_threads(1L)
  model<-m8_net(hidden)$to(device=device)
  list(model=model,optimizer=torch::optim_adam(model$parameters,lr=lr))
}

m8_epoch <- function(model,optimizer,tensors,batch=256L,shrink=.01) {
  model$train();n<-tensors$y$size(1);losses<-numeric();finite<-TRUE
  for(first in seq(1,n,by=batch)) {
    ix<-first:min(first+batch-1L,n);optimizer$zero_grad()
    nu<-model(tensors$x[ix,,,drop=FALSE],tensors$eta[ix])
    loss<-m8_tensor_loss(tensors$y[ix],nu,tensors$base[ix],shrink)
    loss$backward()
    finite<-finite&&is.finite(loss$item())&&all(vapply(model$parameters,function(p)
      !is.null(p$grad)&&as.logical(torch::torch_isfinite(p$grad)$all()$item()),logical(1)))
    if(!finite)stop('Nonfinite likelihood/gradient')
    torch::nn_utils_clip_grad_norm_(model$parameters,5)
    optimizer$step();losses<-c(losses,loss$item())
  }
  list(loss=mean(losses),finite_gradients=finite)
}

m8_checkpoint <- function(obj,path) {
  if(file.exists(path))stop('Refusing checkpoint overwrite')
  dir.create(dirname(path),recursive=TRUE,showWarnings=FALSE)
  tmp<-paste0(path,'.partial');torch::torch_save(obj,tmp)
  if(!file.rename(tmp,path))stop('Checkpoint commit failed')
}

m8_train <- function(observed,directory,max_epoch=40L,seed=8008L) {
  cfg<-m8_config();base<-m8_constant(observed$z,cfg$train)
  train<-m8_sequences(observed$z,cfg$train);validation<-m8_sequences(observed$z,cfg$validation)
  key<-m4_key(list(observed=observed,config=cfg,seed=seed,
    code=tools::md5sum(c('R/m8_data.R','R/m8_lstm.R'))))
  setup<-m8_setup(seed);model<-setup$model;optimizer<-setup$optimizer
  checkpoints<-list.files(directory,pattern='^epoch-[0-9]+.pt$',full.names=TRUE)
  start<-0L;history<-data.table();best<-Inf;best_state<-NULL
  if(length(checkpoints)) {
    saved<-torch::torch_load(tail(sort(checkpoints),1));stopifnot(identical(saved$key,key))
    model$load_state_dict(saved$model);optimizer$load_state_dict(saved$optimizer)
    start<-saved$epoch;history<-as.data.table(saved$history);best<-saved$best
    best_state<-saved$best_state
  }
  tensors<-m8_tensors(train,base);started<-proc.time()['elapsed']
  if(start<max_epoch)for(epoch in seq.int(start+1L,max_epoch)) {
    result<-m8_epoch(model,optimizer,tensors,cfg$batch,cfg$shrink)
    pred<-m8_predict(model,validation,base)
    nll<- -mean(m8_logpdf(validation$y,pred))
    if(nll<best) {
      best<-nll
      # state_dict tensors alias parameters: clone before further optimizer steps.
      best_state<-lapply(model$state_dict(),function(x)x$clone())
    }
    history<-rbind(history,data.table(epoch=epoch,train_loss=result$loss,
      validation_nll=nll,finite_gradients=result$finite_gradients))
    m8_checkpoint(list(key=key,epoch=epoch,model=model$state_dict(),optimizer=optimizer$state_dict(),
      best=best,best_state=best_state,history=as.data.frame(history)),
      file.path(directory,sprintf('epoch-%03d.pt',epoch)))
    cat('epoch',epoch,'validation NLL',nll,'\n');flush.console()
    if(proc.time()['elapsed']-started>220)break
  }
  model$load_state_dict(best_state)
  list(model=model,base=base,history=history,best_epoch=history$epoch[which.min(history$validation_nll)],
    key=key,seconds=unname(proc.time()['elapsed']-started),seed=seed)
}
