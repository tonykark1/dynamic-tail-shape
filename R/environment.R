if(nzchar(Sys.getenv("DTS_R_LIB"))) .libPaths(c(Sys.getenv("DTS_R_LIB"),.libPaths()))
cat(R.version.string,"\n")
for(p in c("rugarch","data.table","torch")) cat(p,as.character(packageVersion(p)),"\n")
