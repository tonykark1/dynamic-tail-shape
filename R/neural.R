neural <- function(d,id,key) {
  stopifnot(requireNamespace("torch",quietly=TRUE))
  parent <- "R/upstream"
  source(file.path(parent,"m8_data.R"));source(file.path(parent,"m8_lstm.R"))
  source(file.path(parent,"m4_cache.R"))
  key <- m4_key(list(key,tools::md5sum(c(file.path(parent,c("m8_data.R","m8_lstm.R")),"R/neural.R")),
                 torch=as.character(packageVersion("torch")), device="cpu"))
  file <- file.path(work,paste0(id,"-neural.rds"))
  if(file.exists(file)) { m4_read(file,key);return(invisible(NULL)) }
  dir <- file.path(work,"neural",id,key);dir.create(dir,recursive=TRUE,showWarnings=FALSE)
  z <- (d$y-d$mu)/d$s
  train <- m8_sequences(z,d$train[d$train>20L]); val <- m8_sequences(z,d$validation)
  base <- shape(eta(constant(z[d$train,])))
  fit <- m8_setup(6810); tensors <- m8_tensors(train,base); history <- numeric()
  files <- sort(list.files(dir,pattern="^epoch-[0-9]+[.]pt$",full.names=TRUE))
  best <- NULL; best_epoch <- 0; init <- 1
  if(length(files)) {
    f <- tail(files,1); expect <- readLines(paste0(f,".md5"),warn=FALSE)
    stopifnot(identical(unname(tools::md5sum(f)),expect))
    old <- torch::torch_load(f);stopifnot(identical(old$key,key))
    fit$model$load_state_dict(old$model);fit$optimizer$load_state_dict(old$optimizer)
    best <- old$best;best_epoch <- old$best_epoch;history <- old$history;init <- length(history)+1
  }
  for(epoch in seq_len(18)[seq_len(18)>=init]) {
    if(length(history)>0 && length(history)-best_epoch>=4)break
    m8_epoch(fit$model,fit$optimizer,tensors,256L,.01)
    pred <- m8_predict(fit$model,val,base)
    history[epoch] <- -mean(lf(val$y,pred))
    if(epoch==which.min(history)) {
      best <- lapply(fit$model$state_dict(),function(x)x$clone());best_epoch <- epoch
    }
    p <- file.path(dir,sprintf("epoch-%03d.pt",epoch))
    m8_checkpoint(list(key=key,model=fit$model$state_dict(),optimizer=fit$optimizer$state_dict(),
                    best=best,best_epoch=best_epoch,history=history),p)
    writeLines(unname(tools::md5sum(p)),paste0(p,".md5"))
    cat(id,"epoch",epoch,"validation NLL",history[epoch],"\n");flush.console()
    if(proc.time()[3]-started>205)quit(status=75)
  }
  fit$model$load_state_dict(best)
  i <- c(d$validation,d$test); seqs <- m8_sequences(z,i)
  v <- z*NA_real_; v[cbind(seqs$date,seqs$stock)] <- m8_predict(fit$model,seqs,base)
  rs <- evaluate(z,d$mu,d$s,v,i)
  rs$date <- d$dates[rs$i];rs$split <- ifelse(rs$i %in% d$test,"test","validation")
  rs$asset <- symbols[rs$asset];rs$model <- "M4"
  m4_atomic_save(list(key=key,rows=rs,history=history,best_epoch=best_epoch,
                      seconds=unname(proc.time()[3]-started)),file)
}

