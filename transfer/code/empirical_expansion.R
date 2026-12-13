args <- commandArgs(TRUE)
mode <- args[1]; vol <- args[2]; work <- args[3]
loc <- "dynamic-nu-research/R"
lines <- readLines(file.path(loc,"run.R"))
prefix <- lines[seq_len(grep("^key <-",lines)[1]-1L)]
data.table::setDTthreads(1L)
if (mode=="asset") {
  needle <- grep("candidate <- tryCatch",prefix,fixed=TRUE)
  stopifnot(length(needle)==1L)
  prefix <- append(prefix,c(
    'telemetry[[length(telemetry)+1L]] <<- list(solver=solver,convergence=if(is.null(candidate)) NA else candidate@fit$convergence,iterations=if(is.null(candidate)) NULL else if(solver=="solnp") candidate@fit$solver$sol$outer.iter else candidate@fit$solver$sol$iterations)'
  ),after=needle)
}
eval(parse(text=prefix))
root <- "outputs/equity100-pilot"
work <- args[3]
key <- args[4]
if(mode=="asset") {
  symbols <- args[5]
  telemetry <- list()
  t <- proc.time()[3]
  d <- tryCatch(real(vol),error=function(e)e)
  saveRDS(list(data=if(inherits(d,"error")) NULL else d,key=key,
    error=if(inherits(d,"error")) conditionMessage(d) else NULL,
    telemetry=telemetry,seconds=proc.time()[3]-t),args[6])
} else {
  roster <- read.csv(file.path(work,"run-roster.csv"))
  symbols <- roster$symbol
  parts <- lapply(file.path(work,"shards",paste0(vol,"-",symbols,".rds")),readRDS)
  stopifnot(all(vapply(parts,function(p) identical(p$key,key)&&!is.null(p$data),TRUE)))
  d <- parts[[1]]$data
  stopifnot(all(vapply(parts,function(p) identical(p$data$dates,d$dates),TRUE)),length(d$test)==1724L)
  for(n in c("y","mu","s")) d[[n]] <- do.call(cbind,lapply(parts,function(p)p$data[[n]]))
  id <- paste0("exploratory-",vol)
  if(mode=="core") {
    mode <- "real"; previous_key <- key
    emit(id,d,vol)
  } else if(mode=="neural") {
    source(file.path(loc,"neural.R"))
    neural(d,id,key)
  } else if(mode=="evt") {
    lines <- readLines(file.path(loc,"evt.R"))
    lines <- lines[grep("^d <- real",lines):length(lines)]
    lines[1] <- "z <- (d$y-d$mu)/d$s"
    lines <- sub('"real-gjrGARCH-evt.rds"',sprintf('"%s-evt.rds"',id),lines,fixed=TRUE)
    source(file.path(loc,"upstream/m4_cache.R"))
    loc <- "dynamic-nu-research"
    if(!file.exists(file.path(work,paste0(id,"-evt.rds")))) eval(parse(text=lines))
  } else if(mode=="validate") {
    for(suffix in c("","-neural","-evt")) {
      rows <- readRDS(file.path(work,paste0(id,suffix,".rds")))$rows
      expected <- switch(suffix, "-neural"="M4", "-evt"="M6", c("M0","M1","M2","M3","M5","M2_125","M2_500"))
      stopifnot(setequal(rows$model,expected),setequal(rows$asset,symbols),
                nrow(rows)==length(expected)*length(symbols)*length(c(d$validation,d$test)),
                !anyDuplicated(rows[,c("model","asset","date")]),
                all(rows$e99<rows$q99),all(rows$e975<rows$q975),
                max(abs(rows$realized-d$y[cbind(rows$i,match(rows$asset,symbols))]))<1e-12)
    }
  } else stop("Unknown execution mode")
}
