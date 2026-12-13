m4_key <- function(object) {
  path<-tempfile();on.exit(unlink(path));saveRDS(object,path,version=2)
  unname(tools::md5sum(path))
}

m4_atomic_save <- function(object,path) {
  dir.create(dirname(path),recursive=TRUE,showWarnings=FALSE)
  if(file.exists(path))stop("Refusing checkpoint overwrite: ",path)
  if(is.list(object)&&!is.null(object$key))object$payload_hash<-m4_key(object)
  temporary<-paste0(path,".partial-",Sys.getpid())
  saveRDS(object,temporary,version=2)
  if(!file.rename(temporary,path))stop("Atomic checkpoint commit failed")
  invisible(path)
}

m4_read <- function(path,key) {
  x<-tryCatch(readRDS(path),error=function(e)stop("Unreadable checkpoint: ",path))
  if(!is.list(x)||!identical(x$key,key))stop("Checkpoint fingerprint mismatch: ",path)
  hash<-x$payload_hash;payload<-x;payload$payload_hash<-NULL
  if(is.null(hash)||!identical(hash,m4_key(payload)))stop("Checkpoint integrity mismatch: ",path)
  x
}

m4_context <- function(regime,root="results/milestone4") {
  data_path<-file.path(root,"data",paste0(regime,"-observed.rds"))
  if(!file.exists(data_path))stop("Run init first")
  config<-list(window=750L,oos=100L,batch_size=20L,n_sim=40000L,k=3L,
               scheme="daily-marginals-block20-factors-v1")
  mfiles<-c("R/marginals.R","R/m4_marginals.R")
  dfile<-c("R/dependence.R","R/portfolio_risk.R","R/factor_dcc.R","R/m4_experiment.R")
  mk<-m4_key(list(data=unname(tools::md5sum(data_path)),config=config,
                  code=tools::md5sum(mfiles),rugarch=as.character(packageVersion("rugarch"))))
  rk<-m4_key(list(marginal_key=mk,code=tools::md5sum(dfile),config=config))
  list(root=root,regime=regime,config=config,data_path=data_path,marginal_key=mk,run_key=rk,
       marginal_dir=file.path(root,"marginals",regime,mk),
       run_dir=file.path(root,"runs",regime,rk))
}

m4_path <- function(directory,kind,index)file.path(directory,sprintf("%s-%03d.rds",kind,index))

m4_initialize <- function(root="results/milestone4") {
  for(regime in c("null","alternative")) {
    data<-m4_generate(regime)
    for(part in c("panel","truth")) {
      path<-file.path(root,"data",paste0(regime,if(part=="panel")"-observed.rds" else "-truth.rds"))
      if(file.exists(path)) {
        if(!identical(readRDS(path),data[[part]]))stop("Existing data differ from reproducible generator")
      } else m4_atomic_save(data[[part]],path)
    }
  }
}
