# V10 | Execute na pasta R; Rscript 04_robustez.R dados.
# Tres fases internas, sem scripts auxiliares externos.
local({
# ===== V10 | APRENDENDO COM O PIXEL =====
# Leitura, qualidade, pareamento, tendencias e eventos. Mantem IDs antigos; normalizacao nao representa percentual de recuperacao.
# Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
# Campos legados sao preservados para compatibilidade.
# Funcoes compartilhadas. R >=4.1; data.table, ggplot2, glmnet (07B).
suppressPackageStartupMessages({library(data.table);library(ggplot2)})
med <- function(x) if(any(is.finite(x))) median(x[is.finite(x)]) else NA_real_
av <- function(x) if(any(is.finite(x))) mean(x[is.finite(x)]) else NA_real_
sdv <- function(x) if(sum(is.finite(x))>1) sd(x[is.finite(x)]) else NA_real_
qt <- function(x,p) if(any(is.finite(x))) unname(quantile(x[is.finite(x)],p)) else NA_real_
corv <- function(x,y) {ok<-is.finite(x)&is.finite(y);if(sum(ok)<5 || sd(x[ok])==0 || sd(y[ok])==0) return(NA_real_);cor(x[ok],y[ok],method='spearman')}
write07 <- function(x,n) fwrite(x,file.path(saida,paste0(n,'.csv')),na='')
plot07 <- function(p,n,w=12,h=7) {if(is.data.frame(p$data)&&!nrow(p$data)){message('Sem dados para ',n);return(invisible(NULL))};ggsave(file.path(saida,paste0(n,'.png')),p,width=w,height=h,dpi=160,bg='white')}
theme_set(theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom',plot.title.position='plot'))
read07 <- function(entrada) {
 f<-list.files(entrada,pattern='^caatinga_m3_mensal_.*atlas_v10_completo.*\\.csv$',full.names=TRUE)
 if(!length(f)) stop('Banco mensal V10 completo ausente em ',entrada)
 b<-rbindlist(lapply(f,fread,na.strings=c('','NA','NaN','-9999')),use.names=TRUE,fill=TRUE)
 k<-c('grupo_id','unidade_id','date'); if(anyNA(b[,..k])||anyDuplicated(b[,..k]))stop('Chaves ausentes/duplicadas; retire exportacoes sobrepostas')
 b[,date:=as.IDate(date)]; if(anyNA(b$date))stop('Datas invalidas')
 b[,`:=`(year=as.integer(format(date,'%Y')),month=as.integer(format(date,'%m')))]
 b[,tempo:=year+(month-1)/12]
 expected<-as.IDate(seq(as.Date('2017-01-01'),as.Date('2026-11-01'),by='month'));if(length(unique(b$date))!=length(expected)||!all(expected%in%b$date)||any(b[, .N,by=.(grupo_id,unidade_id)]$N!=length(expected)))stop('Campanha incompleta: use todos os meses jan/2017-nov/2026, sem diagnosticos')
 b[,orbita_unica:=NA_real_]
 if(all(c('orbit_s1_min_min','orbit_s1_max_max')%in%names(b))) b[is.finite(orbit_s1_min_min)&orbit_s1_min_min==orbit_s1_max_max,orbita_unica:=orbit_s1_min_min]
 b[,tipo:=fcase(unidade_tipo=='focal_recuperacao','F',unidade_tipo=='controle_pasto','P',unidade_tipo=='controle_vegetacao','V',default=NA_character_)]
 if(anyNA(b$tipo)||anyNA(b$local_id))stop('Tipo ou local_id ausente')
 for(i in c('NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI','PSRI','MTCI','VH','VV','VH_VV_ratio','VH_minus_VV','RVI')){nm<-paste0(i,c('_p10','_p50','_p90','_count'));if(all(nm%in%names(b))){for(j in nm[1:3])set(b,i=which(is.na(b[[nm[4]]])|b[[nm[4]]]<10),j=j,value=NA_real_);b[,(paste0(i,'_amp_esp')):=get(nm[3])-get(nm[1])]}}
 b
}
dict07 <- function(b) {
 opt<-c('NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI','PSRI','MTCI'); sar<-c('VV','VH','VH_VV_ratio','VH_minus_VV','RVI'); all<-c(opt,sar)
 d<-rbindlist(list(data.table(coluna=paste0(all,'_mean'),familia=all,metrica='Media'),data.table(coluna=paste0(all,'_stdDev'),familia=all,metrica='DP espacial'),data.table(coluna=paste0(all,'_spatial_sd_mean'),familia=all,metrica='Textura local'),rbindlist(lapply(c('p10','p50','p90','amp_esp'),function(m)data.table(coluna=paste0(all,'_',m),familia=all,metrica=m)))))
 d<-d[coluna%in%names(b)];d[,sensor:=ifelse(familia%in%sar,'SAR','OPT')];d
}
meta07 <- function(b) {m<-unique(b[,.(grupo_id,unidade_id,local_id,tipo,formacao_focal,ano_inicio_vs,latitude,longitude,altitude_m,chuva_media_anual_mm,declividade_graus,pureza_focal,pureza_controle,persistencia_controle,rank_controle)]);if(anyDuplicated(m[,.(grupo_id,unidade_id)]))stop('Metadados variam no tempo');m}
# O mesmo conjunto de meses para referencias e focal nas trajetorias; separabilidade usa P/V.
pair07 <- function(z,minref=2L,alvo=NULL,excluir=NULL){
 if(!is.null(excluir))z<-z[!local_id%in%excluir]
 if(!is.null(alvo)){ # pseudofocal: remove focal original e retira o local alvo das referencias
  z<-z[tipo!='F'];z[tipo!='F' & local_id==alvo,tipo:='F']
 }
 a<-z[,.(v=av(v),rain=av(rain),nr=uniqueN(local_id)),by=.(grupo_id,year,month,tempo,tipo)]
 a<-a[tipo=='F'|nr>=minref]
 if(!nrow(a))return(data.table())
 w<-dcast(a,grupo_id+year+month+tempo~tipo,value.var=c('v','rain','nr'))
 for(n in as.vector(outer(c('v','rain','nr'),c('F','P','V'),paste,sep='_')))if(!n%in%names(w))w[,(n):=NA_real_]
 w[,`:=`(sep=v_V-v_P,dp=abs(v_F-v_P),dv=abs(v_F-v_V),contraste=v_F-v_P)]
 w
}
# Regressao por grupo: coeficiente anual. Mes e chuva antecedente por categoria.
fit07 <- function(w,y,modo='chuva',minn=36L){
 x<-w[is.finite(get(y))];rc<-c('rain_F','rain_P','rain_V')
 if(modo%in%c('chuva','quadratico'))x<-x[is.finite(rain_F)&rain_F>=0&is.finite(rain_P)&rain_P>=0&is.finite(rain_V)&rain_V>=0]
 if(nrow(x)<minn||uniqueN(x$year)<3|| (modo!='bruto'&&uniqueN(x$month)<6))return(NA_real_)
 X<-cbind(1,x$tempo)
 if(modo!='bruto')X<-cbind(X,model.matrix(~factor(month),data=x)[,-1,drop=FALSE])
 if(modo%in%c('chuva','quadratico')){rr<-log1p(as.matrix(x[,..rc]));rr<-rr[,apply(rr,2,sd)>1e-9,drop=FALSE];if(ncol(rr)){X<-cbind(X,rr);if(modo=='quadratico')X<-cbind(X,rr^2)}}
 if(nrow(X)<=ncol(X)+3)return(NA_real_)
 unname(lm.fit(X,x[[y]])$coefficients[2])
}
summary07 <- function(w,modo='chuva',minn=36L){
 a<-w[is.finite(sep)];t<-a[is.finite(v_F)];gap<-med(abs(t$sep));scale<-sdv(c(a$v_P,a$v_V));dir<-med(t$sep);cons<-if(nrow(t))max(mean(t$sep>0),mean(t$sep<0)) else NA_real_;efeito<-if(nrow(a)>=minn&&uniqueN(a$year)>=3&&is.finite(scale)&&scale>0)av(a$sep)/scale else NA_real_;esc<-sdv(c(t$v_P,t$v_V));eftri<-if(is.finite(esc)&&esc>0)abs(dir)/esc else NA_real_
 ok<-nrow(t)>=minn&&is.finite(gap)&&gap>1e-8&&is.finite(cons)&&cons>=.70&&is.finite(eftri)&&eftri>=.25
 bp<-fit07(t,'dp',modo,minn);bv<-fit07(t,'dv',modo,minn);bc<-fit07(t,'contraste',modo,minn)
 recent<-t[year%in%2023:2025]; nr<-if(uniqueN(recent$year)>=2)nrow(recent) else 0L
 data.table(n_sep=nrow(a),n_traj=nrow(t),efeito=efeito,delta=av(a$sep),gap=gap,consistencia=cons,ref_ok=ok,beta_fp=bc,beta_dp=bp,beta_dv=bv,af=if(ok)4*bp/gap else NA_real_,ap=if(ok)-4*bv/gap else NA_real_,dp_rec=if(ok)med(recent$dp)/gap else NA_real_,dv_rec=if(ok)med(recent$dv)/gap else NA_real_,n_rec=nr)
}
getz07 <- function(b,d,q=.7,raincol='P_pre60d',inicio=2019L,fim=2025L){
 qcol<-if(d$sensor=='SAR')'frac_valida_s1_mean' else 'frac_valida_s2_mean'; vcol<-d$coluna
 vq<-paste0('valid_',d$familia,if(d$metrica=='Textura local')'_spatial_sd' else '', '_mean');if(vq%in%names(b))qcol<-vq
 b[year>=inicio & year<=fim & is.finite(get(vcol)) & get(qcol)>=q,.(grupo_id,unidade_id,local_id,tipo,year,month,tempo,v=get(vcol),rain=get(raincol),pureza_controle,persistencia_controle,rank_controle,orbita_unica)]
}

# EVENTO CARTOGRAFICO: compara anos relativos com os mesmos meses validos.
# A deteccao anual nao e uma data de intervencao nem inicio ecologico.
# Ajuste remove sazonalidade e chuva estimadas na serie inteira, preserva tendencia.
# Referencias fixam a escala em 2019+, sem pressupor monotonicidade do indice.
event07 <- function(w,ano,minmes=6L,modo='chuva') {
 if(!nrow(w) || !is.finite(ano))return(data.table())
 x<-copy(w[is.finite(v_F)&is.finite(v_P)&is.finite(v_V)])
 if(!nrow(x))return(data.table())
 a<-x[year>=2019 & year<=2025];gap<-med(abs(a$sep));dir<-med(a$sep);esc<-sdv(c(a$v_P,a$v_V))
 cons<-if(nrow(a))max(mean(a$sep>0),mean(a$sep<0))else NA_real_
 ok<-nrow(a)>=36&&is.finite(gap)&&gap>1e-8&&is.finite(esc)&&esc>0&&abs(dir)/esc>=.25&&is.finite(cons)&&cons>=.70
 x[,rel:=year-ano];x[,`:=`(dp_n=if(ok)dp/gap else NA_real_,dv_n=if(ok)dv/gap else NA_real_,pos=if(ok)(dp-dv)/gap else NA_real_)]
 # Ajuste do contraste/distancia; nao calcula distancia de uma curva ja ajustada.
 adj<-function(y){
  z<-rep(NA_real_,nrow(x)); good<-is.finite(x[[y]])
  if(modo=='chuva')good<-good&is.finite(x$rain_F)&x$rain_F>=0&is.finite(x$rain_P)&x$rain_P>=0&is.finite(x$rain_V)&x$rain_V>=0
  if(sum(good)<36||uniqueN(x$year[good])<3||uniqueN(x$month[good])<6)return(z)
  a<-x[good];X<-cbind(1,a$tempo)
  if(modo!='bruto')X<-cbind(X,model.matrix(~factor(month),a)[,-1,drop=FALSE])
  if(modo=='chuva'){R<-log1p(as.matrix(a[,.(rain_F,rain_P,rain_V)]));R<-R[,apply(R,2,sd)>1e-9,drop=FALSE];if(ncol(R))X<-cbind(X,R)}
  if(nrow(X)<=ncol(X)+3)return(z)
  fit<-lm.fit(X,a[[y]]);if(!is.finite(fit$coefficients[2]))return(z)
  z[good]<-fit$residuals+fit$coefficients[2]*(a$tempo-mean(a$tempo))+mean(a[[y]])
  z
 }
 x[,excesso:=v_F-(v_P+v_V)/2]; x[,`:=`(dp_adj=adj('dp_n'),dv_adj=adj('dv_n'),excesso_adj=adj('excesso'))]
 # Ano 0 excluido: data intra-anual da mudanca nao conhecida.
 windows<-list(c(-3L,-2L),c(-2L,-1L),c(-1L,1L),c(1L,2L),c(2L,3L),c(-2L,2L))
 rbindlist(lapply(windows,function(ab){
  u<-x[rel==ab[1],.(month,dp0=dp_n,dv0=dv_n,pa0=dp_adj,va0=dv_adj,fp0=contraste,e0=excesso,ea0=excesso_adj,F0=v_F,P0=v_P,V0=v_V)]
  v<-x[rel==ab[2],.(month,dp1=dp_n,dv1=dv_n,pa1=dp_adj,va1=dv_adj,fp1=contraste,e1=excesso,ea1=excesso_adj,F1=v_F,P1=v_P,V1=v_V)]
  z<-merge(u,v,by='month');n<-nrow(z);nc<-sum(is.finite(z$pa0)&is.finite(z$pa1)&is.finite(z$va0)&is.finite(z$va1))
  zc<-z[is.finite(pa0)&is.finite(pa1)&is.finite(va0)&is.finite(va1)]
  amp<-function(v)qt(v,.9)-qt(v,.1)
  da<-if(n>=9)(amp(z$F1)-amp(z$F0))-((amp(z$P1)-amp(z$P0))+(amp(z$V1)-amp(z$V0)))/2 else NA_real_
  data.table(delta_amplitude_temporal=da,inicio=ab[1],fim=ab[2],janela=paste(ab,collapse=' a '),n_meses=n,n_ajustados=nc,ref_ok=ok,gap=gap,delta_excesso=if(n>=minmes)med(z$e1-z$e0)else NA_real_,delta_excesso_adj=if(sum(is.finite(z$ea1-z$ea0))>=minmes)med(z$ea1-z$ea0)else NA_real_,delta_fp=if(n>=minmes)med(z$fp1-z$fp0)else NA_real_,af=if(ok&&n>=minmes)med(z$dp1-z$dp0)else NA_real_,ap=if(ok&&n>=minmes)med(z$dv0-z$dv1)else NA_real_,af_adj=if(ok&&nc>=minmes)med(zc$pa1-zc$pa0)else NA_real_,ap_adj=if(ok&&nc>=minmes)med(zc$va0-zc$va1)else NA_real_)
 }))
}

readhist07 <- function(entrada,b){
 f<-list.files(entrada,pattern='^caatinga_historico_mapbiomas_.*atlas_v10.*\\.csv$',full.names=TRUE)
 if(!length(f))return(NULL)
 x<-rbindlist(lapply(f,fread),use.names=TRUE,fill=TRUE)
 k<-c('grupo_id','unidade_id','year');req<-c(k,'mb_valid','mb_pasto','mb_vs');if(!all(req%in%names(x))||anyNA(x[,..k])||anyDuplicated(x[,..k]))stop('Historico MapBiomas invalido ou duplicado')
 u<-unique(b[,.(grupo_id,unidade_id,tipo,ano_inicio_vs,formacao_focal)])
 if(nrow(x[!u,on=.(grupo_id,unidade_id)]))stop('Historico MapBiomas pertence a outra campanha')
 x<-x[,.(grupo_id,unidade_id,year,mb_valid,mb_pasto,mb_vs)]
 x<-merge(x,u,by=c('grupo_id','unidade_id'));x[,rel:=year-ano_inicio_vs];x
}

# ===== V10 | APRENDENDO COM O PIXEL =====
# Sensibilidade continua, um fator por vez, base 2019-2025 e cenario AteNov2026. Eventos usam meses pareados ate nov/2026. Nao calibra farol.
# Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
# Campos legados sao preservados para compatibilidade.
# Fase A interna: sensibilidade; chamada pelo modulo 04.
# Rscript 07A_robustez_cientifica.R dados resultados_07A

args<-commandArgs(TRUE);entrada<-if(length(args))args[1] else 'dados';saida<-'resultados_07A'
dir.create(saida,recursive=TRUE,showWarnings=FALSE)
b<-read07(entrada);d<-dict07(b);m<-meta07(b);f<-m[tipo=='F'];write07(d,'00_dicionario');write07(f,'00_focais')
# Um fator por vez. Pureza focal e do controle sao filtros, nao nova amostragem.
sc<-data.table(cenario=c('Base','Q50','Q90','Pureza65','Pureza75','Pureza85','Controle75','Controle90','Persistencia100','Ref1','Ref3','RetiraP1','RetiraP2','RetiraP3','RetiraV1','RetiraV2','RetiraV3','Inicio2020','Inicio2021','Chuva30','Chuva90','Bruto','Sazonal','Chuva_quadratica','SAR_orbita_constante','AteNov2026'),q=.70,pf=0,pc=0,persist=0,minref=2L,inicio=2019L,chuva='P_pre60d',modo='chuva',drop_tipo='',drop_rank=0L,fim=2025L)
sc[cenario=='AteNov2026',fim:=2026L];sc[cenario=='Q50',q:=.50];sc[cenario=='Q90',q:=.90];sc[cenario=='Pureza65',pf:=.65];sc[cenario=='Pureza75',pf:=.75];sc[cenario=='Pureza85',pf:=.85];sc[cenario=='Controle75',pc:=.75];sc[cenario=='Controle90',pc:=.90];sc[cenario=='Persistencia100',persist:=1];sc[cenario=='Ref1',minref:=1L];sc[cenario=='Ref3',minref:=3L];sc[cenario=='Inicio2020',inicio:=2020L];sc[cenario=='Inicio2021',inicio:=2021L];sc[cenario=='Chuva30',chuva:='P_pre30d'];sc[cenario=='Chuva90',chuva:='P_pre90d'];sc[cenario=='Bruto',modo:='bruto'];sc[cenario=='Sazonal',modo:='sazonal'];sc[cenario=='Chuva_quadratica',modo:='quadratico'];sc[grepl('^Retira',cenario),`:=`(drop_tipo=substr(cenario,7,7),drop_rank=as.integer(substr(cenario,8,8)))]
# Historico opcional: focais com >=70% de pastagem cartografica nos tres anos anteriores.
hist<-readhist07(entrada,b);preids<-character()
if(!is.null(hist)){hs<-hist[tipo=='F'&rel%in%(-3:-1),.(n=sum(is.finite(mb_pasto)&mb_valid>=.70,na.rm=TRUE),min_pasto=if(all(is.finite(mb_pasto)))min(mb_pasto)else NA_real_),by=grupo_id];preids<-hs[n==3&min_pasto>=.70,grupo_id];write07(hs,'00_historico_pre');sc<-rbind(sc,copy(sc[cenario=='Base'])[,cenario:='Pasto_pre70'])}
# Todos os indicadores na base; 24 cenarios para as medias. Nas metricas espaciais
# use os oito cenarios essenciais por padrao; TRUE habilita todos.
SENS_ESPACIAL_COMPLETA <- FALSE
ESP_CEN <- c('Base','Q50','Q90','Pureza65','Pureza75','Pureza85','Chuva30','Chuva90','Ref3','SAR_orbita_constante','Pasto_pre70','AteNov2026')
plano <- CJ(cenario=sc$cenario,coluna=d$coluna)
plano <- merge(plano,d[,.(coluna,metrica)],by='coluna')
if(!SENS_ESPACIAL_COMPLETA)plano<-plano[metrica=='Media'|cenario%in%ESP_CEN]
plano<-plano[cenario!='SAR_orbita_constante'|coluna%in%d[sensor=='SAR',coluna]]
# Orbita predominante da focal, entre meses de orbita unica; sem misturar orbitas.
orb<-b[tipo=='F'&year>=2019&year<=2025&is.finite(orbita_unica),.N,by=.(grupo_id,orbita_unica)][order(grupo_id,-N,orbita_unica),.SD[1],by=grupo_id][,.(grupo_id,orbita_alvo=orbita_unica)]
write07(orb,'00_orbita_alvo')
write07(plano,'00_plano_executado')
write07(sc,'00_cenarios');pot<-data.table(cenario=sc$cenario,grupos=vapply(sc$pf,function(p)sum(f$pureza_focal>=p,na.rm=TRUE),integer(1)));pot[cenario=='Pasto_pre70',grupos:=length(preids)];write07(pot,'00_grupos_potenciais')
res<-list();eventos<-list();fen<-list();clim<-list();resid<-list();saz<-list();idx<-0L
for(i in seq_len(nrow(d))){di<-d[i];message('07A: ',i,'/',nrow(d),' ',di$coluna)
 for(j in seq_len(nrow(sc))){s<-sc[j];if(s$cenario=='SAR_orbita_constante'&&di$sensor!='SAR')next;if(!SENS_ESPACIAL_COMPLETA && di$metrica!='Media' && !s$cenario%in%ESP_CEN)next;message('  ',s$cenario);z<-getz07(b,di,s$q,s$chuva,s$inicio,s$fim);ids<-f[pureza_focal>=s$pf,grupo_id];if(s$cenario=='Pasto_pre70')ids<-intersect(ids,preids);z<-z[grupo_id%in%ids & (tipo=='F'|(pureza_controle>=s$pc & persistencia_controle>=s$persist))];if(nzchar(s$drop_tipo))z<-z[!(tipo==s$drop_tipo & rank_controle==s$drop_rank)];if(s$cenario=='SAR_orbita_constante'){z<-merge(z,orb,by='grupo_id');z<-z[is.finite(orbita_unica)&orbita_unica==orbita_alvo]}
  if(!nrow(z))next
  w<-pair07(z,s$minref);if(!nrow(w))next
  a<-w[,summary07(.SD,s$modo),by=grupo_id];a[,`:=`(cenario=s$cenario,coluna=di$coluna)];idx<-idx+1L;res[[idx]]<-a
  # Eventos: todas as metricas na base; sensibilidade das medias e heterogeneidade selecionada.
  if(j==1L || (s$cenario%in%c('Q50','Q90','Pureza75','Chuva30','Chuva90','Ref3','SAR_orbita_constante','Pasto_pre70') && (di$metrica=='Media'||di$coluna%in%c('VH_stdDev','VH_spatial_sd_mean','PSRI_stdDev','NBR2_stdDev')))){
   ze<-getz07(b,di,s$q,s$chuva,2017L,2026L);ze<-ze[grupo_id%in%ids & (tipo=='F'|(pureza_controle>=s$pc & persistencia_controle>=s$persist))];if(s$cenario=='SAR_orbita_constante'){ze<-merge(ze,orb,by='grupo_id');ze<-ze[is.finite(orbita_unica)&orbita_unica==orbita_alvo]}
   we<-pair07(ze,s$minref)
   if(nrow(we)){we<-merge(we,f[,.(grupo_id,ano_inicio_vs)],by='grupo_id');ev<-we[,event07(.SD,ano_inicio_vs[1]),by=grupo_id];if(nrow(ev)){ev[,`:=`(coluna=di$coluna,cenario=s$cenario)];eventos[[idx]]<-ev}}
  }
  if(j==1L){
   # Fenologia anual, meses comuns entre as tres categorias. DP espacial tambem tem variacao temporal.
   t<-w[is.finite(v_F)&is.finite(v_P)&is.finite(v_V)];if(nrow(t)){
    l<-melt(t,id.vars=c('grupo_id','year','month','tempo'),measure.vars=c('v_F','v_P','v_V'),variable.name='tipo',value.name='valor');l[,tipo:=sub('v_','',tipo)]
    ff<-l[,.(n=.N,p10=qt(valor,.1),p50=qt(valor,.5),p90=qt(valor,.9)),by=.(grupo_id,year,tipo)][n>=9];ff[,`:=`(amplitude=p90-p10,coluna=di$coluna)];fen[[i]]<-ff
   }
   # Resposta climatica por grupo/categoria. Coeficiente parcial da chuva, retirando mes e tendencia.
   g<-z[,.(v=av(v),rain=av(rain),nr=uniqueN(local_id)),by=.(grupo_id,tipo,year,month,tempo)][tipo=='F'|nr>=s$minref]
   g<-g[is.finite(rain)&rain>=0];if(nrow(g)){
    g[,resid:= {if(.N>=36&&uniqueN(year)>=3&&uniqueN(month)>=6){fit<-lm(v~tempo+factor(month)+log1p(rain));residuals(fit)}else rep(NA_real_,.N)},by=.(grupo_id,tipo)]
    cc<-g[,.(n=.N,beta_chuva=if(.N>=36&&uniqueN(year)>=3&&uniqueN(month)>=6&&sd(rain)>0)unname(coef(lm(v~tempo+factor(month)+log1p(rain)))['log1p(rain)']) else NA_real_),by=.(grupo_id,tipo)];cc[,coluna:=di$coluna];clim[[i]]<-cc
    if(di$metrica=='Media'||di$metrica%in%c('Textura local','amp_esp','DP espacial'))resid[[i]]<-g[is.finite(resid),.(grupo_id,tipo,year,month,coluna=di$coluna,resid)]
   }
   # Tercis definidos uma vez a partir da chuva focal, nao da disponibilidade do indicador.
   cc0<-b[tipo=='F'&year>=2019&year<=2025,.(grupo_id,year,month,r=P_pre60d)];cc0[,cond:=fifelse(r<=qt(r,1/3)&qt(r,1/3)<qt(r,2/3),'Seco',fifelse(r>=qt(r,2/3)&qt(r,1/3)<qt(r,2/3),'Umido','Meio')),by=grupo_id]
   sw<-merge(w,cc0,by=c('grupo_id','year','month'))[cond%in%c('Seco','Umido')&is.finite(sep)];if(nrow(sw)){ss<-sw[,.(n=.N,delta=av(sep),esc=sdv(c(v_P,v_V))),by=.(grupo_id,cond)][n>=6];ss[,`:=`(efeito=delta/esc,coluna=di$coluna)];saz[[i]]<-ss}
  }
 }
}
if(length(eventos)){ev<-merge(rbindlist(eventos,fill=TRUE),f[,.(grupo_id,formacao_focal,ano_inicio_vs)],by='grupo_id');write07(ev,'08_evento_grupo');es<-ev[,.(n_bruto=sum(is.finite(af)&is.finite(ap)),n_aj=sum(is.finite(af_adj)&is.finite(ap_adj)),n_excesso=sum(is.finite(delta_excesso)),excesso=med(delta_excesso),excesso_aj=med(delta_excesso_adj),af=med(af),ap=med(ap),af_adj=med(af_adj),ap_adj=med(ap_adj),convergencia=av(as.numeric(af_adj>0&ap_adj>0))),by=.(cenario,formacao_focal,ano_inicio_vs,coluna,janela,inicio,fim)];write07(es,'08_evento_sintese'); eb<-ev[cenario=='Base',.(grupo_id,coluna,janela,af0=af_adj,ap0=ap_adj)];ex<-merge(ev,eb,by=c('grupo_id','coluna','janela'));er<-ex[,.(n=sum(is.finite(af_adj)&is.finite(ap_adj)&is.finite(af0)&is.finite(ap0)),delta_af=med(af_adj-af0),delta_ap=med(ap_adj-ap0),concordancia_af=av(as.numeric(sign(af_adj)==sign(af0))),concordancia_ap=av(as.numeric(sign(ap_adj)==sign(ap0)))),by=.(cenario,formacao_focal,ano_inicio_vs,coluna,janela)];write07(er,'08_evento_sensibilidade');plot07(ggplot(es[cenario=='Base'&coluna%in%c('NDVI_mean','EVI_mean','NBR2_mean','VH_mean','PSRI_mean','VH_stdDev')&n_aj>=3],aes(af_adj,ap_adj,colour=factor(ano_inicio_vs)))+geom_hline(yintercept=0,linetype=2)+geom_vline(xintercept=0,linetype=2)+geom_point(size=2)+facet_grid(coluna~formacao_focal)+labs(title='Mudanca em janelas relativas a deteccao',subtitle='Medianas por ano de deteccao e janela; mesmos meses; n na tabela',x='Afastamento da pastagem',y='Aproximacao da vegetacao',colour='Ano de deteccao'),'J_evento',12,12)}
r<-merge(rbindlist(res),f[,.(grupo_id,formacao_focal,pureza_focal,latitude,longitude,altitude_m,chuva_media_anual_mm,ano_inicio_vs)],by='grupo_id');r<-merge(r,d,by='coluna');write07(r,'01_resultados_grupo_cenario')
base<-r[cenario=='Base',.(grupo_id,coluna,e0=efeito,b0=beta_fp,af0=af,ap0=ap)]
x<-merge(r,base,by=c('grupo_id','coluna'),all.x=TRUE);x[,`:=`(de=efeito-e0,db=beta_fp-b0,daf=af-af0,dap=ap-ap0)]
su<-x[,.(n_sep=sum(is.finite(efeito)),n_traj=sum(is.finite(beta_fp)),n_ref_ok=sum(ref_ok),efeito=med(efeito),efeito_base_mesmos=med(e0[is.finite(efeito)&is.finite(e0)]),delta_efeito=med(de),beta=med(beta_fp),delta_beta=med(db),af=med(af),ap=med(ap),concordancia_sinal=av(as.numeric(sign(beta_fp)==sign(b0))),concordancia_convergencia=av(ifelse(is.finite(af)&is.finite(ap)&is.finite(af0)&is.finite(ap0),as.numeric((af>0&ap>0)==(af0>0&ap0>0)),NA_real_)),rho_traj=corv(beta_fp,b0),n_comum=sum(is.finite(beta_fp)&is.finite(b0))),by=.(cenario,formacao_focal,coluna,metrica,familia)];write07(su,'02_sensibilidade_sintese');write07(r[cenario=='Base',.(n_sep=sum(is.finite(efeito)),n_traj=sum(is.finite(beta_fp)),efeito=med(efeito),beta_fp=med(beta_fp),af=med(af),ap=med(ap)),by=.(formacao_focal,ano_inicio_vs,coluna,metrica)],'02_por_ano_deteccao')
# Cobertura de resultados inclui cenarios sem nenhum grupo elegivel.
cov<-merge(plano[,.(cenario,coluna,aux=1L)],data.table(formacao_focal=unique(f$formacao_focal),aux=1L),by='aux',allow.cartesian=TRUE)[,aux:=NULL];cov<-merge(cov,su[,.(cenario,formacao_focal,coluna,n_sep,n_traj,n_ref_ok)],all.x=TRUE,by=c('cenario','formacao_focal','coluna'));for(v in c('n_sep','n_traj','n_ref_ok'))set(cov,which(is.na(cov[[v]])),v,0L);write07(cov,'02_cobertura_cenarios')
means<-su[metrica=='Media'];plot07(ggplot(means[cenario=='Base'],aes(formacao_focal,familia,fill=efeito))+geom_tile()+geom_text(aes(label=sprintf('%.2f\nn=%d',efeito,n_sep)),size=3)+scale_fill_gradient2(low='#b47742',mid='white',high='#267d9b')+labs(title='Diferenciacao cartografica: todos os indices',subtitle='Vegetacao - pastagem / DP conjunto; sinal negativo = ordenacao inversa',x=NULL,y=NULL,fill='Efeito'),'A_separabilidade',10,10)
plot07(ggplot(means[cenario!='Base'],aes(cenario,familia,fill=concordancia_sinal))+geom_tile()+facet_wrap(~formacao_focal)+scale_fill_viridis_c(limits=c(0,1),na.value='grey90')+labs(title='Robustez do sinal das tendencias F-P',subtitle='Comparacao nos mesmos grupos elegiveis; cinza = sem estimativa',x=NULL,y=NULL,fill='Concordancia')+theme(axis.text.x=element_text(angle=65,hjust=1)),'B_sensibilidade',17,9)
plot07(ggplot(means[cenario%in%c('Base','Chuva30','Chuva90','Bruto','Sazonal','Chuva_quadratica')],aes(cenario,beta,colour=cenario))+geom_point()+facet_grid(familia~formacao_focal,scales='free_y')+labs(title='Dependencia do ajuste climatico',x=NULL,y='Tendencia F-P / ano',colour=NULL)+theme(axis.text.x=element_blank()),'C_clima_tendencias',12,20)
sp<-su[cenario=='Base'&metrica!='Media'];plot07(ggplot(sp,aes(formacao_focal,coluna,fill=efeito))+geom_tile()+scale_fill_gradient2(low='#b47742',mid='white',high='#267d9b')+facet_grid(metrica~.,scales='free_y',space='free_y')+labs(title='Metricas espaciais: diferenciacao das referencias',x=NULL,y=NULL,fill='Efeito'),'D_metricas_espaciais',9,18)
ff<-merge(rbindlist(fen,fill=TRUE),f[,.(grupo_id,formacao_focal)],by='grupo_id');write07(ff,'03_fenologia_todos');fs<-ff[,.(p10=med(p10),p50=med(p50),p90=med(p90),amplitude=med(amplitude),n_grupos=uniqueN(grupo_id)),by=.(formacao_focal,coluna,tipo)];write07(fs,'03_fenologia_sintese');plot07(ggplot(fs[coluna%in%d[metrica=='Media',coluna]],aes(tipo,p50,colour=tipo))+geom_linerange(aes(ymin=p10,ymax=p90))+geom_point()+facet_grid(coluna~formacao_focal,scales='free_y')+labs(title='Microdimensoes temporais dos indices',subtitle='P10-P90 anuais; medianas dos grupos-ano, nao intervalos de confianca',x=NULL,y='Valor',colour=NULL),'E_fenologia',10,20)
cl<-merge(rbindlist(clim,fill=TRUE),f[,.(grupo_id,formacao_focal)],by='grupo_id');write07(cl,'04_resposta_chuva');plot07(ggplot(cl[coluna%in%d[metrica=='Media',coluna]],aes(tipo,beta_chuva,colour=tipo))+geom_boxplot(outlier.alpha=.2)+facet_grid(coluna~formacao_focal,scales='free_y')+labs(title='Resposta parcial a chuva antecedente',subtitle='Coeficientes de log(1+P60), controlando mes e tendencia; nao causal',x=NULL,y='Coeficiente',colour=NULL),'F_resposta_chuva',10,20)
ss<-merge(rbindlist(saz,fill=TRUE),f[,.(grupo_id,formacao_focal)],by='grupo_id');write07(ss,'05_separacao_seco_umido');st<-ss[,.(efeito=med(efeito),n=.N),by=.(formacao_focal,coluna,cond)];plot07(ggplot(st[coluna%in%d[metrica=='Media',coluna]],aes(formacao_focal,coluna,fill=efeito))+geom_tile()+facet_wrap(~cond)+scale_fill_gradient2(low='#b47742',mid='white',high='#267d9b')+labs(title='Diferenciacao em tercis locais de chuva',x=NULL,y=NULL,fill='Efeito'),'G_seco_umido',12,10)
rr<-merge(rbindlist(resid,fill=TRUE),f[,.(grupo_id,formacao_focal)],by='grupo_id');ww<-dcast(rr,formacao_focal+grupo_id+tipo+year+month~coluna,value.var='resid');cc<-rbindlist(lapply(unique(ww$formacao_focal),function(form){a<-ww[formacao_focal==form];v<-intersect(d$coluna,names(a));mat<-as.matrix(a[,..v]);co<-suppressWarnings(cor(mat,use='pairwise.complete.obs',method='spearman'));nn<-crossprod(is.finite(mat));data.table(formacao_focal=form,i=rep(v,times=length(v)),j=rep(v,each=length(v)),rho=as.vector(co),n=as.vector(nn))}));write07(cc,'06_complementaridade_residual');core<-d[metrica=='Media',coluna];plot07(ggplot(cc[i%in%core&j%in%core],aes(i,j,fill=rho))+geom_tile()+facet_wrap(~formacao_focal)+scale_fill_gradient2(low='#b47742',mid='white',high='#267d9b',limits=c(-1,1))+labs(title='Complementaridade residual de todos os indices medios',x=NULL,y=NULL,fill='Spearman')+theme(axis.text.x=element_text(angle=90,hjust=1)),'H_complementaridade',16,7)
# Contexto: associacoes continuas, sem inferencia causal.
env<-r[cenario=='Base'&metrica=='Media'];em<-melt(env,id.vars=c('grupo_id','formacao_focal','coluna','beta_fp'),measure.vars=c('latitude','longitude','altitude_m','chuva_media_anual_mm','pureza_focal','ano_inicio_vs'),variable.name='contexto',value.name='valor');ec<-em[,.(rho=corv(valor,beta_fp),n=sum(is.finite(valor)&is.finite(beta_fp))),by=.(formacao_focal,coluna,contexto)];write07(ec,'07_contexto');plot07(ggplot(ec,aes(contexto,coluna,fill=rho))+geom_tile()+facet_wrap(~formacao_focal)+scale_fill_gradient2(low='#b47742',mid='white',high='#267d9b',limits=c(-1,1))+labs(title='Associacoes ambientais com tendencias ajustadas',subtitle='Spearman descritivo; sem controle simultaneo',x=NULL,y=NULL,fill='rho')+theme(axis.text.x=element_text(angle=55,hjust=1)),'I_contexto',15,10)
# Texto automatico: evidencia numerica e suporte, sem impor ranking ecologico.
sel<-means[cenario=='Base'&familia%in%c('NDVI','EVI','NBR','NBR2','BSI','VH','RVI')];setorder(sel,formacao_focal,familia)
lin<-sprintf('%s | %s: efeito mediano %.3f (n=%d); tendencia F-P %.5f/ano (n=%d).',sel$formacao_focal,sel$familia,sel$efeito,sel$n_sep,sel$beta,sel$n_traj)
rob<-means[cenario!='Base'&familia%in%c('NDVI','EVI','NBR2','VH'),.(menor_concordancia=if(any(is.finite(concordancia_sinal)))min(concordancia_sinal,na.rm=TRUE) else NA_real_,n_cenarios=sum(is.finite(concordancia_sinal))),by=.(formacao_focal,familia)]
writeLines(c('LEITURA AUTOMATICA - 07A','1. Separabilidade e trajetoria na configuracao base:',lin,'2. Menor concordancia de sinal entre cenarios com estimativa (ver n e cobertura nas tabelas):',sprintf('%s | %s: %.1f%% em %d cenarios.',rob$formacao_focal,rob$familia,100*rob$menor_concordancia,rob$n_cenarios),'3. Complementaridade, clima e ambiente: consulte as tabelas 04-07. As associacoes sao descritivas, e a direcao do contraste nao equivale a recuperacao.'),file.path(saida,'SINTESE_automatica.txt'))
writeLines(c('07A: resultados descritivos, nao validacao ecologica.','Cada cenario altera um fator. Compare grupos comuns e cobertura. Sinal de beta F-P nao equivale a convergencia; af/ap sao distancias absolutas normalizadas por contraste local.','Correlacoes residuais nao demonstram independencia ou causalidade. n de registros nao e n independente.','Pureza filtra a campanha existente, nao reconstroi a amostra.','PALSAR fica fora desta comparacao operacional por suporte/frequencia distintos.'),file.path(saida,'LEITURA.txt'))
message('07A concluido: ',saida)

}); invisible(gc())
local({
# ===== V10 | APRENDENDO COM O PIXEL =====
# Leitura, qualidade, pareamento, tendencias e eventos. Mantem IDs antigos; normalizacao nao representa percentual de recuperacao.
# Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
# Campos legados sao preservados para compatibilidade.
# Funcoes compartilhadas. R >=4.1; data.table, ggplot2, glmnet (07B).
suppressPackageStartupMessages({library(data.table);library(ggplot2)})
med <- function(x) if(any(is.finite(x))) median(x[is.finite(x)]) else NA_real_
av <- function(x) if(any(is.finite(x))) mean(x[is.finite(x)]) else NA_real_
sdv <- function(x) if(sum(is.finite(x))>1) sd(x[is.finite(x)]) else NA_real_
qt <- function(x,p) if(any(is.finite(x))) unname(quantile(x[is.finite(x)],p)) else NA_real_
corv <- function(x,y) {ok<-is.finite(x)&is.finite(y);if(sum(ok)<5 || sd(x[ok])==0 || sd(y[ok])==0) return(NA_real_);cor(x[ok],y[ok],method='spearman')}
write07 <- function(x,n) fwrite(x,file.path(saida,paste0(n,'.csv')),na='')
plot07 <- function(p,n,w=12,h=7) {if(is.data.frame(p$data)&&!nrow(p$data)){message('Sem dados para ',n);return(invisible(NULL))};ggsave(file.path(saida,paste0(n,'.png')),p,width=w,height=h,dpi=160,bg='white')}
theme_set(theme_minimal(base_size=11)+theme(panel.grid.minor=element_blank(),legend.position='bottom',plot.title.position='plot'))
read07 <- function(entrada) {
 f<-list.files(entrada,pattern='^caatinga_m3_mensal_.*atlas_v10_completo.*\\.csv$',full.names=TRUE)
 if(!length(f)) stop('Banco mensal V10 completo ausente em ',entrada)
 b<-rbindlist(lapply(f,fread,na.strings=c('','NA','NaN','-9999')),use.names=TRUE,fill=TRUE)
 k<-c('grupo_id','unidade_id','date'); if(anyNA(b[,..k])||anyDuplicated(b[,..k]))stop('Chaves ausentes/duplicadas; retire exportacoes sobrepostas')
 b[,date:=as.IDate(date)]; if(anyNA(b$date))stop('Datas invalidas')
 b[,`:=`(year=as.integer(format(date,'%Y')),month=as.integer(format(date,'%m')))]
 b[,tempo:=year+(month-1)/12]
 expected<-as.IDate(seq(as.Date('2017-01-01'),as.Date('2026-11-01'),by='month'));if(length(unique(b$date))!=length(expected)||!all(expected%in%b$date)||any(b[, .N,by=.(grupo_id,unidade_id)]$N!=length(expected)))stop('Campanha incompleta: use todos os meses jan/2017-nov/2026, sem diagnosticos')
 b[,orbita_unica:=NA_real_]
 if(all(c('orbit_s1_min_min','orbit_s1_max_max')%in%names(b))) b[is.finite(orbit_s1_min_min)&orbit_s1_min_min==orbit_s1_max_max,orbita_unica:=orbit_s1_min_min]
 b[,tipo:=fcase(unidade_tipo=='focal_recuperacao','F',unidade_tipo=='controle_pasto','P',unidade_tipo=='controle_vegetacao','V',default=NA_character_)]
 if(anyNA(b$tipo)||anyNA(b$local_id))stop('Tipo ou local_id ausente')
 for(i in c('NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI','PSRI','MTCI','VH','VV','VH_VV_ratio','VH_minus_VV','RVI')){nm<-paste0(i,c('_p10','_p50','_p90','_count'));if(all(nm%in%names(b))){for(j in nm[1:3])set(b,i=which(is.na(b[[nm[4]]])|b[[nm[4]]]<10),j=j,value=NA_real_);b[,(paste0(i,'_amp_esp')):=get(nm[3])-get(nm[1])]}}
 b
}
dict07 <- function(b) {
 opt<-c('NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI','PSRI','MTCI'); sar<-c('VV','VH','VH_VV_ratio','VH_minus_VV','RVI'); all<-c(opt,sar)
 d<-rbindlist(list(data.table(coluna=paste0(all,'_mean'),familia=all,metrica='Media'),data.table(coluna=paste0(all,'_stdDev'),familia=all,metrica='DP espacial'),data.table(coluna=paste0(all,'_spatial_sd_mean'),familia=all,metrica='Textura local'),rbindlist(lapply(c('p10','p50','p90','amp_esp'),function(m)data.table(coluna=paste0(all,'_',m),familia=all,metrica=m)))))
 d<-d[coluna%in%names(b)];d[,sensor:=ifelse(familia%in%sar,'SAR','OPT')];d
}
meta07 <- function(b) {m<-unique(b[,.(grupo_id,unidade_id,local_id,tipo,formacao_focal,ano_inicio_vs,latitude,longitude,altitude_m,chuva_media_anual_mm,declividade_graus,pureza_focal,pureza_controle,persistencia_controle,rank_controle)]);if(anyDuplicated(m[,.(grupo_id,unidade_id)]))stop('Metadados variam no tempo');m}
# O mesmo conjunto de meses para referencias e focal nas trajetorias; separabilidade usa P/V.
pair07 <- function(z,minref=2L,alvo=NULL,excluir=NULL){
 if(!is.null(excluir))z<-z[!local_id%in%excluir]
 if(!is.null(alvo)){ # pseudofocal: remove focal original e retira o local alvo das referencias
  z<-z[tipo!='F'];z[tipo!='F' & local_id==alvo,tipo:='F']
 }
 a<-z[,.(v=av(v),rain=av(rain),nr=uniqueN(local_id)),by=.(grupo_id,year,month,tempo,tipo)]
 a<-a[tipo=='F'|nr>=minref]
 if(!nrow(a))return(data.table())
 w<-dcast(a,grupo_id+year+month+tempo~tipo,value.var=c('v','rain','nr'))
 for(n in as.vector(outer(c('v','rain','nr'),c('F','P','V'),paste,sep='_')))if(!n%in%names(w))w[,(n):=NA_real_]
 w[,`:=`(sep=v_V-v_P,dp=abs(v_F-v_P),dv=abs(v_F-v_V),contraste=v_F-v_P)]
 w
}
# Regressao por grupo: coeficiente anual. Mes e chuva antecedente por categoria.
fit07 <- function(w,y,modo='chuva',minn=36L){
 x<-w[is.finite(get(y))];rc<-c('rain_F','rain_P','rain_V')
 if(modo%in%c('chuva','quadratico'))x<-x[is.finite(rain_F)&rain_F>=0&is.finite(rain_P)&rain_P>=0&is.finite(rain_V)&rain_V>=0]
 if(nrow(x)<minn||uniqueN(x$year)<3|| (modo!='bruto'&&uniqueN(x$month)<6))return(NA_real_)
 X<-cbind(1,x$tempo)
 if(modo!='bruto')X<-cbind(X,model.matrix(~factor(month),data=x)[,-1,drop=FALSE])
 if(modo%in%c('chuva','quadratico')){rr<-log1p(as.matrix(x[,..rc]));rr<-rr[,apply(rr,2,sd)>1e-9,drop=FALSE];if(ncol(rr)){X<-cbind(X,rr);if(modo=='quadratico')X<-cbind(X,rr^2)}}
 if(nrow(X)<=ncol(X)+3)return(NA_real_)
 unname(lm.fit(X,x[[y]])$coefficients[2])
}
summary07 <- function(w,modo='chuva',minn=36L){
 a<-w[is.finite(sep)];t<-a[is.finite(v_F)];gap<-med(abs(t$sep));scale<-sdv(c(a$v_P,a$v_V));dir<-med(t$sep);cons<-if(nrow(t))max(mean(t$sep>0),mean(t$sep<0)) else NA_real_;efeito<-if(nrow(a)>=minn&&uniqueN(a$year)>=3&&is.finite(scale)&&scale>0)av(a$sep)/scale else NA_real_;esc<-sdv(c(t$v_P,t$v_V));eftri<-if(is.finite(esc)&&esc>0)abs(dir)/esc else NA_real_
 ok<-nrow(t)>=minn&&is.finite(gap)&&gap>1e-8&&is.finite(cons)&&cons>=.70&&is.finite(eftri)&&eftri>=.25
 bp<-fit07(t,'dp',modo,minn);bv<-fit07(t,'dv',modo,minn);bc<-fit07(t,'contraste',modo,minn)
 recent<-t[year%in%2023:2025]; nr<-if(uniqueN(recent$year)>=2)nrow(recent) else 0L
 data.table(n_sep=nrow(a),n_traj=nrow(t),efeito=efeito,delta=av(a$sep),gap=gap,consistencia=cons,ref_ok=ok,beta_fp=bc,beta_dp=bp,beta_dv=bv,af=if(ok)4*bp/gap else NA_real_,ap=if(ok)-4*bv/gap else NA_real_,dp_rec=if(ok)med(recent$dp)/gap else NA_real_,dv_rec=if(ok)med(recent$dv)/gap else NA_real_,n_rec=nr)
}
getz07 <- function(b,d,q=.7,raincol='P_pre60d',inicio=2019L,fim=2025L){
 qcol<-if(d$sensor=='SAR')'frac_valida_s1_mean' else 'frac_valida_s2_mean'; vcol<-d$coluna
 vq<-paste0('valid_',d$familia,if(d$metrica=='Textura local')'_spatial_sd' else '', '_mean');if(vq%in%names(b))qcol<-vq
 b[year>=inicio & year<=fim & is.finite(get(vcol)) & get(qcol)>=q,.(grupo_id,unidade_id,local_id,tipo,year,month,tempo,v=get(vcol),rain=get(raincol),pureza_controle,persistencia_controle,rank_controle,orbita_unica)]
}

# EVENTO CARTOGRAFICO: compara anos relativos com os mesmos meses validos.
# A deteccao anual nao e uma data de intervencao nem inicio ecologico.
# Ajuste remove sazonalidade e chuva estimadas na serie inteira, preserva tendencia.
# Referencias fixam a escala em 2019+, sem pressupor monotonicidade do indice.
event07 <- function(w,ano,minmes=6L,modo='chuva') {
 if(!nrow(w) || !is.finite(ano))return(data.table())
 x<-copy(w[is.finite(v_F)&is.finite(v_P)&is.finite(v_V)])
 if(!nrow(x))return(data.table())
 a<-x[year>=2019 & year<=2025];gap<-med(abs(a$sep));dir<-med(a$sep);esc<-sdv(c(a$v_P,a$v_V))
 cons<-if(nrow(a))max(mean(a$sep>0),mean(a$sep<0))else NA_real_
 ok<-nrow(a)>=36&&is.finite(gap)&&gap>1e-8&&is.finite(esc)&&esc>0&&abs(dir)/esc>=.25&&is.finite(cons)&&cons>=.70
 x[,rel:=year-ano];x[,`:=`(dp_n=if(ok)dp/gap else NA_real_,dv_n=if(ok)dv/gap else NA_real_,pos=if(ok)(dp-dv)/gap else NA_real_)]
 # Ajuste do contraste/distancia; nao calcula distancia de uma curva ja ajustada.
 adj<-function(y){
  z<-rep(NA_real_,nrow(x)); good<-is.finite(x[[y]])
  if(modo=='chuva')good<-good&is.finite(x$rain_F)&x$rain_F>=0&is.finite(x$rain_P)&x$rain_P>=0&is.finite(x$rain_V)&x$rain_V>=0
  if(sum(good)<36||uniqueN(x$year[good])<3||uniqueN(x$month[good])<6)return(z)
  a<-x[good];X<-cbind(1,a$tempo)
  if(modo!='bruto')X<-cbind(X,model.matrix(~factor(month),a)[,-1,drop=FALSE])
  if(modo=='chuva'){R<-log1p(as.matrix(a[,.(rain_F,rain_P,rain_V)]));R<-R[,apply(R,2,sd)>1e-9,drop=FALSE];if(ncol(R))X<-cbind(X,R)}
  if(nrow(X)<=ncol(X)+3)return(z)
  fit<-lm.fit(X,a[[y]]);if(!is.finite(fit$coefficients[2]))return(z)
  z[good]<-fit$residuals+fit$coefficients[2]*(a$tempo-mean(a$tempo))+mean(a[[y]])
  z
 }
 x[,excesso:=v_F-(v_P+v_V)/2]; x[,`:=`(dp_adj=adj('dp_n'),dv_adj=adj('dv_n'),excesso_adj=adj('excesso'))]
 # Ano 0 excluido: data intra-anual da mudanca nao conhecida.
 windows<-list(c(-3L,-2L),c(-2L,-1L),c(-1L,1L),c(1L,2L),c(2L,3L),c(-2L,2L))
 rbindlist(lapply(windows,function(ab){
  u<-x[rel==ab[1],.(month,dp0=dp_n,dv0=dv_n,pa0=dp_adj,va0=dv_adj,fp0=contraste,e0=excesso,ea0=excesso_adj,F0=v_F,P0=v_P,V0=v_V)]
  v<-x[rel==ab[2],.(month,dp1=dp_n,dv1=dv_n,pa1=dp_adj,va1=dv_adj,fp1=contraste,e1=excesso,ea1=excesso_adj,F1=v_F,P1=v_P,V1=v_V)]
  z<-merge(u,v,by='month');n<-nrow(z);nc<-sum(is.finite(z$pa0)&is.finite(z$pa1)&is.finite(z$va0)&is.finite(z$va1))
  zc<-z[is.finite(pa0)&is.finite(pa1)&is.finite(va0)&is.finite(va1)]
  amp<-function(v)qt(v,.9)-qt(v,.1)
  da<-if(n>=9)(amp(z$F1)-amp(z$F0))-((amp(z$P1)-amp(z$P0))+(amp(z$V1)-amp(z$V0)))/2 else NA_real_
  data.table(delta_amplitude_temporal=da,inicio=ab[1],fim=ab[2],janela=paste(ab,collapse=' a '),n_meses=n,n_ajustados=nc,ref_ok=ok,gap=gap,delta_excesso=if(n>=minmes)med(z$e1-z$e0)else NA_real_,delta_excesso_adj=if(sum(is.finite(z$ea1-z$ea0))>=minmes)med(z$ea1-z$ea0)else NA_real_,delta_fp=if(n>=minmes)med(z$fp1-z$fp0)else NA_real_,af=if(ok&&n>=minmes)med(z$dp1-z$dp0)else NA_real_,ap=if(ok&&n>=minmes)med(z$dv0-z$dv1)else NA_real_,af_adj=if(ok&&nc>=minmes)med(zc$pa1-zc$pa0)else NA_real_,ap_adj=if(ok&&nc>=minmes)med(zc$va0-zc$va1)else NA_real_)
 }))
}

readhist07 <- function(entrada,b){
 f<-list.files(entrada,pattern='^caatinga_historico_mapbiomas_.*atlas_v10.*\\.csv$',full.names=TRUE)
 if(!length(f))return(NULL)
 x<-rbindlist(lapply(f,fread),use.names=TRUE,fill=TRUE)
 k<-c('grupo_id','unidade_id','year');req<-c(k,'mb_valid','mb_pasto','mb_vs');if(!all(req%in%names(x))||anyNA(x[,..k])||anyDuplicated(x[,..k]))stop('Historico MapBiomas invalido ou duplicado')
 u<-unique(b[,.(grupo_id,unidade_id,tipo,ano_inicio_vs,formacao_focal)])
 if(nrow(x[!u,on=.(grupo_id,unidade_id)]))stop('Historico MapBiomas pertence a outra campanha')
 x<-x[,.(grupo_id,unidade_id,year,mb_valid,mb_pasto,mb_vs)]
 x<-merge(x,u,by=c('grupo_id','unidade_id'));x[,rel:=year-ano_inicio_vs];x
}

# ===== V10 | APRENDENDO COM O PIXEL =====
# Discriminacao cartografica 2019-2025 com blocos espaciais e controles retirados. Eventos ate nov/2026. Nao valida sucesso ecologico.
# Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
# Campos legados sao preservados para compatibilidade.
# Fase B interna: discriminacao e controles.

if(!requireNamespace('glmnet',quietly=TRUE))stop('Instale glmnet: install.packages("glmnet")')
args<-commandArgs(TRUE);entrada<-if(length(args))args[1] else 'dados';saida<-'resultados_07B'
dir.create(saida,recursive=TRUE,showWarnings=FALSE)
b<-read07(entrada);d<-dict07(b);m<-meta07(b);f<-m[tipo=='F'];write07(d,'00_dicionario')
# Comparacao justa: mesmos meses validos de todos os preditores e mesmas unidades em todos os modelos.
# Um registro por unidade atribuida ao grupo. Reuso de local_id tem peso inverso no treino/teste.
sets<-list(NDVI='NDVI_mean',EVI='EVI_mean',NDVI_EVI=c('NDVI_mean','EVI_mean'),NDVI_BSI=c('NDVI_mean','BSI_mean'),NDVI_NBR=c('NDVI_mean','NBR_mean'),NDVI_NBR2=c('NDVI_mean','NBR2_mean'),NDVI_VH=c('NDVI_mean','VH_mean'),Radar=c('VH_mean','RVI_mean'),Optico=c('NDVI_mean','BSI_mean','NBR2_mean'),Multi=c('NDVI_mean','BSI_mean','NBR2_mean','VH_mean'),Multi_amplo=c('NDVI_mean','EVI_mean','BSI_mean','NBR_mean','NBR2_mean','VH_mean','RVI_mean','VH_stdDev'))
# TRUE: amplia os modelos concorrentes para cada indice medio isolado e NDVI + indice.
# A amostra comum sera recalculada; nao compare diretamente com outra rodada.
# Comparacoes adicionais em amostra comum. Se faltar cobertura, examine 01_amostra_comum.
sets<-c(sets,list(NDVI_VV=c('NDVI_mean','VV_mean'),NDVI_NDRE=c('NDVI_mean','NDRE_mean'),NDVI_PSRI=c('NDVI_mean','PSRI_mean'),NDVI_DP_VH=c('NDVI_mean','VH_stdDev'),NDVI_VH_DP_VH=c('NDVI_mean','VH_mean','VH_stdDev'),NDVI_DP_PSRI=c('NDVI_mean','PSRI_stdDev'),NDVI_DP_NBR2=c('NDVI_mean','NBR2_stdDev')))
TESTAR_TODAS_MEDIAS <- TRUE
if(TESTAR_TODAS_MEDIAS)for(v in setdiff(d[metrica=='Media',coluna],'NDVI_mean')){nm<-sub('_mean$','',v);if(!nm%in%names(sets))sets[[nm]]<-v;if(!paste0('NDVI_',nm)%in%names(sets))sets[[paste0('NDVI_',nm)]]<-c('NDVI_mean',v)}
sets<-c(sets,list(Nucleo=c('NDVI_mean','NBR2_mean','VH_mean'),Nucleo_DP=c('NDVI_mean','NBR2_mean','VH_mean','VH_stdDev'),Todos12=d[metrica=='Media',coluna],Todos12_DP=c(d[metrica=='Media',coluna],intersect(c('VH_stdDev','VV_stdDev','NDVI_stdDev','NBR2_stdDev','PSRI_stdDev'),d$coluna))));
vars<-unique(unlist(sets));if(!all(vars%in%names(b)))stop('Colunas faltantes: ',paste(setdiff(vars,names(b)),collapse=', '))
# Verifica suporte especifico de cada preditor, inclusive texturas.
keep<-rep(TRUE,nrow(b));for(v in vars){di<-d[coluna==v];if(nrow(di)){qv<-paste0('valid_',di$familia,if(di$metrica=='Textura local')'_spatial_sd' else '', '_mean');if(qv%in%names(b))keep<-keep&is.finite(b[[qv]])&b[[qv]]>=.70}}
zz<-b[keep & tipo!='F' & year>=2019 & year<=2025 & frac_valida_s1_mean>=.70 & frac_valida_s2_mean>=.70,c('grupo_id','unidade_id','local_id','tipo','year','month','tempo','P_pre60d',vars),with=FALSE]
zz<-zz[complete.cases(zz[,..vars])&is.finite(P_pre60d)&P_pre60d>=0];zz<-zz[Reduce(`&`,lapply(zz[,..vars],is.finite))]
# Meses comuns de P e V dentro do grupo (>=2 locais por categoria).
months<-zz[,.(nP=uniqueN(local_id[tipo=='P']),nV=uniqueN(local_id[tipo=='V'])),by=.(grupo_id,year,month)][nP>=2&nV>=2,.(grupo_id,year,month)];zz<-zz[months,on=.(grupo_id,year,month),nomatch=0]
# Mesmo tratamento temporal para cada indice. Inclui nivel, amplitude, tendencia ajustada, resposta a chuva.
ft<-function(v,tempo,month,rain,year){be<-NA_real_;bc<-NA_real_;if(length(v)>=36&&uniqueN(year)>=3&&uniqueN(month)>=6){co<-coef(lm(v~tempo+factor(month)+log1p(rain)));be<-unname(co['tempo']);bc<-unname(co['log1p(rain)'])};c(p10=qt(v,.1),p50=med(v),p90=qt(v,.9),amp=qt(v,.9)-qt(v,.1),tend=be,chuva=bc)}
# Construir por unidade. Exige janela comum de pelo menos 36 meses.
a<-zz[, {out<-unlist(lapply(vars,function(v)setNames(ft(.SD[[v]],tempo,month,P_pre60d,year),paste(v,c('p10','p50','p90','amp','tend','chuva'),sep='__'))));as.list(c(n_mes=.N,out))},by=.(grupo_id,unidade_id,local_id,tipo)]
feat<-setdiff(names(a),c('grupo_id','unidade_id','local_id','tipo','n_mes'));a<-a[n_mes>=36];a<-a[Reduce(`&`,lapply(a[,..feat],is.finite))];a<-merge(a,f[,.(grupo_id,formacao_focal,ano_inicio_vs,latitude,longitude)],by='grupo_id');a[,y:=as.integer(tipo=='V')];write07(a[,.(grupo_id,unidade_id,local_id,tipo,formacao_focal,n_mes)],'01_amostra_comum')
if(nrow(a)<30)stop('Poucas unidades comuns; revise cobertura e dicionario')
# Bloco aproximado em km, grupos completos no mesmo bloco. Expurgo de locais reutilizados
# e grupos com qualquer unidade a menos de 25 km das unidades teste. Nao representa toda a Caatinga.
# Ridge fixo (lambda=0.05), padronizacao no treino glmnet. Nao otimizar no teste.
auc07<-function(y,p,w){if(!all(c(0,1)%in%y))return(NA_real_);ip<-which(y==1);in0<-which(y==0);dd<-outer(p[ip],p[in0],'-');ww<-outer(w[ip],w[in0]);sum(ww*((dd>0)+.5*(dd==0)))/sum(ww)}
metrics<-function(x){w<-1/ave(rep(1,nrow(x)),x$local_id,FUN=sum);sens<-weighted.mean(x$pred[x$y==1]>=.5,w[x$y==1]);esp<-weighted.mean(x$pred[x$y==0]<.5,w[x$y==0]);data.table(n=nrow(x),n_locais=uniqueN(x$local_id),n_grupos=uniqueN(x$grupo_id),auc=auc07(x$y,x$pred,w),sens=sens,esp=esp,bal=(sens+esp)/2)}
prs<-list();folds<-list();k<-0L;kk<-0L
for(tam in c(50,100)){
 a[,bloco:=paste(floor(longitude*111*cos(-9*pi/180)/tam),floor(latitude*111/tam),sep=':')]
 for(bl in unique(a$bloco)){
  te<-a[bloco==bl];gtest<-unique(te$grupo_id);testloc<-m[grupo_id%in%gtest,local_id];bad<-unique(m[local_id%in%testloc,grupo_id]);# Expurgo por todas as unidades geograficas dos grupos, nao apenas centros focais.
  mm<-m[is.finite(latitude)&is.finite(longitude)];ff<-mm[grupo_id%in%gtest];near<-mm[vapply(seq_len(nrow(mm)),function(i)any(sqrt((111*(mm$latitude[i]-ff$latitude))^2+(111*cos(-9*pi/180)*(mm$longitude[i]-ff$longitude))^2)<25),logical(1)),grupo_id]
  tr<-a[!grupo_id%in%c(bad,near)];kk<-kk+1L;folds[[kk]]<-data.table(tam=tam,bloco=bl,n_treino=nrow(tr),n_teste=nrow(te),grupos_treino=uniqueN(tr$grupo_id),grupos_teste=uniqueN(te$grupo_id),locais_compartilhados=length(intersect(tr$local_id,te$local_id)))
  if(nrow(tr)<30||uniqueN(tr$y)<2)next
  wt<-1/ave(rep(1,nrow(tr)),tr$local_id,FUN=sum)
  for(nm in names(sets)){
   vv<-feat[sub('__.*$','',feat)%in%sets[[nm]]];ok<-vapply(tr[,..vv],function(x)sd(x)>1e-10,logical(1));vv<-vv[ok];if(!length(vv))next
   X<-as.matrix(tr[,..vv]);T<-as.matrix(te[,..vv]);if(ncol(X)==1){X<-cbind(X,zero=0);T<-cbind(T,zero=0)}
   fit<-glmnet::glmnet(X,tr$y,family='binomial',alpha=0,lambda=.05,weights=wt,standardize=TRUE);pred<-as.numeric(predict(fit,newx=T,s=.05,type='response'))
   k<-k+1L;prs[[k]]<-te[,.(grupo_id,unidade_id,local_id,formacao_focal,ano_inicio_vs,y,tam=tam,bloco=bl,modelo=nm,pred=pred)]
  }
 }
}
write07(rbindlist(folds),'02_blocos_auditoria');if(!length(prs))stop('Nenhum bloco avaliavel');p<-rbindlist(prs);write07(p,'03_predicoes_fora_treino')
# Garantir comparacao dos modelos apenas nas unidades com predicao de todos os modelos.
common<-p[,.(n=uniqueN(modelo)),by=.(tam,bloco,grupo_id,unidade_id)][n==length(sets)];p<-p[common,on=.(tam,bloco,grupo_id,unidade_id),nomatch=0];if(!nrow(p))stop('Nenhuma predicao comum')
perf<-p[,metrics(.SD),by=.(tam,formacao_focal,modelo)];write07(perf,'04_desempenho_formacao');p[,campanha:=ifelse(ano_inicio_vs<=2019,'deteccao_2017_2019','deteccao_2020_2023')];write07(p[,metrics(.SD),by=.(tam,formacao_focal,campanha,modelo)],'04_desempenho_campanha');write07(p[,metrics(.SD),by=.(tam,formacao_focal,ano_inicio_vs,modelo)],'04_desempenho_ano_deteccao');overall<-p[,metrics(.SD),by=.(tam,modelo)];write07(overall,'04_desempenho_geral')
base<-perf[modelo=='NDVI',.(tam,formacao_focal,auc0=auc,bal0=bal)];gain<-merge(perf,base,by=c('tam','formacao_focal'));gain[,`:=`(ganho_auc=auc-auc0,ganho_bal=bal-bal0)];write07(gain,'05_ganho_vs_NDVI')
plot07(ggplot(gain,aes(reorder(modelo,ganho_bal),ganho_bal,colour=factor(tam)))+geom_hline(yintercept=0,linetype=2)+geom_point(position=position_dodge(width=.4),size=2.5)+facet_wrap(~formacao_focal)+coord_flip()+labs(title='O que ganhamos alem do NDVI?',subtitle='Diferenca de acuracia balanceada; predicoes fora do treino, mesmos casos',x=NULL,y='Ganho absoluto',colour='Bloco km'),'A_ganho_incremental',13,7)
plot07(ggplot(perf,aes(modelo,auc,colour=factor(tam)))+geom_point(position=position_dodge(width=.4),size=2.5)+facet_wrap(~formacao_focal)+coord_flip()+labs(title='Discriminacao cartografica fora do treino',x=NULL,y='AUC',colour='Bloco km'),'B_discriminacao',13,7)
# Resultados por bloco (variabilidade espacial; nao IC de observacoes independentes).
bp<-p[,metrics(.SD),by=.(tam,bloco,modelo)];write07(bp,'06_desempenho_bloco');plot07(ggplot(bp,aes(modelo,bal,colour=factor(tam)))+geom_boxplot(outlier.alpha=.4)+coord_flip()+labs(title='Variabilidade do desempenho entre blocos',x=NULL,y='Acuracia balanceada',colour='Bloco km'),'C_transferibilidade',12,7)
# Controles negativos: cada referencia vira alvo, removendo seu local_id das referencias.
# Mesmas regras da focal real. Nao chamar de falso positivo confirmado: classes cartograficas estaveis.
# Todas as medias e texturas/ amplitudes espaciais. DP e percentis ja examinados no 07A.
dc<-d;outs<-list();evouts<-list();ke<-0L;k<-0L
# Para controlar tempo, evento em pseudofocais usa todas as medias, DP e texturas selecionadas.
EVENTO_METRICAS <- d$coluna
for(i in seq_len(nrow(dc))){di<-dc[i];message('07B controles: ',di$coluna);z<-getz07(b,di);ze<-if(di$coluna%in%EVENTO_METRICAS)getz07(b,di,inicio=2017L,fim=2026L)else NULL;for(id in unique(z$grupo_id)){
 zg<-z[grupo_id==id];targets<-m[grupo_id==id,.(local_id,tipo,unidade_id)];
 for(j in seq_len(nrow(targets))){tt<-targets[j];w<-if(tt$tipo=='F')pair07(copy(zg)) else pair07(copy(zg),alvo=tt$local_id);if(!nrow(w))next
  u<-summary07(w);u[,`:=`(grupo_id=id,unidade_id=tt$unidade_id,local_id=tt$local_id,tipo=tt$tipo,coluna=di$coluna)];k<-k+1L;outs[[k]]<-u
  if(!is.null(ze)){zeg<-ze[grupo_id==id];we<-if(tt$tipo=='F')pair07(copy(zeg))else pair07(copy(zeg),alvo=tt$local_id);if(nrow(we)){ev<-event07(we,f[grupo_id==id,ano_inicio_vs]);if(nrow(ev)){ev[,`:=`(grupo_id=id,unidade_id=tt$unidade_id,local_id=tt$local_id,tipo=tt$tipo,coluna=di$coluna)];ke<-ke+1L;evouts[[ke]]<-ev}}}
 }
}}
c0<-merge(rbindlist(outs),f[,.(grupo_id,formacao_focal)],by='grupo_id');write07(c0,'07_controles_tendencias')
if(length(evouts)){eev<-merge(rbindlist(evouts,fill=TRUE),f[,.(grupo_id,formacao_focal,ano_inicio_vs)],by='grupo_id');write07(eev,'10_evento_controles');eev[,mudanca:=af_adj+ap_adj];es<-eev[,.(n=sum(is.finite(mudanca)),n_locais=uniqueN(local_id[is.finite(mudanca)]),mediana=med(mudanca),p10=qt(mudanca,.1),p90=qt(mudanca,.9),af=med(af_adj),ap=med(ap_adj)),by=.(formacao_focal,ano_inicio_vs,tipo,coluna,janela)];write07(es,'10_evento_controles_sintese');
 # Pareamento no grupo; compara focal e mediana de >=2 pseudofocais por categoria.
 g0<-eev[is.finite(mudanca),.(mudanca=med(mudanca),nr=uniqueN(local_id)),by=.(grupo_id,formacao_focal,ano_inicio_vs,coluna,janela,tipo)][tipo=='F'|nr>=2];
 if(nrow(g0)){gw<-dcast(g0,grupo_id+formacao_focal+ano_inicio_vs+coluna+janela~tipo,value.var='mudanca');for(v in c('F','P','V'))if(!v%in%names(gw))gw[,(v):=NA_real_];gw[,`:=`(focal_menos_pasto=F-P,focal_menos_vegetacao=F-V)];write07(gw,'11_evento_diferencas_grupo');gs<-gw[is.finite(F)&is.finite(P)&is.finite(V),.(n=.N,dif_P=med(focal_menos_pasto),dif_V=med(focal_menos_vegetacao),focal_supera_ambas=av(as.numeric(F>P&F>V))),by=.(formacao_focal,ano_inicio_vs,coluna,janela)];write07(gs,'11_evento_diferencas_sintese')}
 plot07(ggplot(eev[coluna%in%c('NDVI_mean','EVI_mean','NBR2_mean','VH_mean','PSRI_mean','VH_stdDev')&janela%in%c('-2 a -1','-1 a 1','1 a 2')&is.finite(mudanca)],aes(tipo,mudanca,colour=tipo))+geom_hline(yintercept=0,linetype=2)+geom_boxplot(outlier.alpha=.2)+facet_grid(coluna~formacao_focal+janela,scales='free_y')+labs(title='Transformacao nas janelas de deteccao versus controles',subtitle='Mesmo calendario de meses e escala local; controle recebe ano da focal',x=NULL,y='Mudanca de posicao relativa ajustada',colour=NULL),'F_evento_controles',19,14)}
# Distribuicoes, limiares descritivos e cobertura. Sem calibrar/validar no mesmo conjunto.
c0[,mudanca:=af+ap];cs<-c0[,.(n=.N,n_validos=sum(is.finite(mudanca)),n_locais=uniqueN(local_id[is.finite(mudanca)]),p10=qt(mudanca,.1),mediana=med(mudanca),p90=qt(mudanca,.9),convergencia=av(as.numeric(af>.25&ap>.25))),by=.(formacao_focal,tipo,coluna)];write07(cs,'08_controles_sintese')
plot07(ggplot(c0[is.finite(mudanca)&coluna%in%d[metrica=='Media',coluna]],aes(tipo,mudanca,colour=tipo))+geom_hline(yintercept=0,linetype=2)+geom_boxplot(outlier.alpha=.25)+facet_grid(coluna~formacao_focal,scales='free_y')+labs(title='Regeneracao versus controles cartograficamente estaveis',subtitle='af + ap: mudanca relativa em quatro anos; nao nota ecologica',x=NULL,y='Mudanca normalizada',colour=NULL),'D_controles',11,20)
# Estabilidade do farol: regras do 04B em focal real, variacao de limiar apenas.
# Sem reotimizar; finalidade secundaria. Os demais parametros ficam fixos.
CALCULAR_FAROL <- FALSE # secundario; TRUE reativa a regra exploratoria original
if(CALCULAR_FAROL){
core<-data.table(coluna=c('EVI_mean','BSI_mean','NBR2_mean','VH_mean','VH_amp_esp'),dim=c('Atividade','Cobertura','Cobertura','Radar','Organizacao'))
class07<-function(ok,n,dp,dv,af,ap,L){if(!isTRUE(ok)||!is.finite(n)||n<18||!all(is.finite(c(dp,dv,af,ap))))return('Inconclusivo');if(af<=-L&&ap<=-L)return('Preocupante');if(dv<=.75&&dp-dv>=.20&&af> -L&&ap> -L)return('Favoravel');if(af>=L&&ap>=L&&dv<=1.5)return('Favoravel');if(dp<=.75&&dv-dp>=.20&&!(af>=L&&ap>=L))return('Preocupante');'Atencao'}
cons<-function(v){v<-v[v!='Inconclusivo'];if(!length(v))'Inconclusivo' else if(all(v=='Favoravel'))'Favoravel' else if(all(v=='Preocupante'))'Preocupante' else 'Atencao'}
far<-rbindlist(lapply(c(.10,.25,.50),function(L){grid<-merge(f[,.(grupo_id,formacao_focal,aux=1L)],core[,.(coluna,dim,aux=1L)],by='aux',allow.cartesian=TRUE)[,aux:=NULL];x<-merge(grid,c0[tipo=='F'],by=c('grupo_id','formacao_focal','coluna'),all.x=TRUE);x[,classe:=mapply(class07,ref_ok,n_rec,dp_rec,dv_rec,af,ap,MoreArgs=list(L=L))];q<-x[,.(classe=cons(classe)),by=.(grupo_id,formacao_focal,dim)];g<-q[,.(fav=sum(classe=='Favoravel'),alerta=sum(classe=='Preocupante'),avaliaveis=sum(classe!='Inconclusivo')),by=.(grupo_id,formacao_focal)];g[,`:=`(limiar=L,farol=fcase(avaliaveis<3,'Inconclusivo',alerta>0,'Preocupante',fav>=3&avaliaveis==4,'Favoravel',default='Atencao'))];g}));write07(far,'09_farol_sensibilidade');fs<-far[,.(n=.N),by=.(formacao_focal,limiar,farol)];plot07(ggplot(fs,aes(factor(limiar),n,fill=farol))+geom_col()+facet_wrap(~formacao_focal)+scale_fill_manual(values=c(Favoravel='#27845C',Atencao='#D9A329',Preocupante='#B64040',Inconclusivo='#BFC3C6'))+labs(title='Sensibilidade do farol ao limiar de mudanca',subtitle='Teste secundario; nao e avaliacao de acuracia',x='Limiar',y='Focais',fill=NULL),'E_farol',11,5)
}
setorder(gain,tam,formacao_focal,modelo)
writeLines(c('LEITURA AUTOMATICA - 07B','1. Ganho em relacao ao NDVI (mesmas unidades, predicoes fora do treino):',sprintf('%d km | %s | %s: AUC %.3f, bal %.3f, ganho bal %+.3f (n=%d).',gain$tam,gain$formacao_focal,gain$modelo,gain$auc,gain$bal,gain$ganho_bal,gain$n),'2. Controles: veja 08_controles_sintese; proporcao de convergencia e descritiva, nao taxa de erro confirmada.','3. Janelas relativas: 10_evento_controles e 11_evento_diferencas; a comparacao dentro de grupo reduz dependencia ambiental.','4. Farol: opcional, desativado por padrao; nao otimiza nem valida limiares.'),file.path(saida,'SINTESE_automatica.txt'))
writeLines(c('07B: classificacao das referencias cartograficas, nao sucesso ecologico.','Mesmo conjunto de casos e atributos temporais nos modelos. Ridge lambda fixo 0.05; padronizacao no treino.','Blocos aproximados 50/100 km, expurgo de grupos com local reutilizado e unidades a menos de 25 km; nao elimina toda dependencia espacial.','AUC e acuracia balanceada ponderadas pelo inverso do reuso do local dentro do conjunto avaliado.','Pseudofocais cartograficamente estaveis podem mudar de fato; sinais de convergencia nao sao falsos positivos confirmados.','Farol: altera apenas limiar de magnitude; nao calibra nem valida.'),file.path(saida,'LEITURA.txt'))
message('07B concluido: ',saida)


# Escala empirica da variabilidade dos controles, independente do contraste V-P.
# Padronizacao por formacao/metrica/janela; nao representa sucesso nem probabilidade.
if(exists('eev')&&nrow(eev)){
 for(vv in c('delta_excesso','delta_excesso_adj','delta_amplitude_temporal')){
  xx<-eev[is.finite(get(vv))];if(!nrow(xx))next
  sc0<-xx[tipo!='F',.(sd_controles=sdv(get(vv)),n_controles=uniqueN(local_id)),by=.(formacao_focal,coluna,janela)]
  xx<-merge(xx,sc0,by=c('formacao_focal','coluna','janela'));xx[,pad:=ifelse(sd_controles>1e-9,get(vv)/sd_controles,NA_real_)]
  res<-xx[,.(n=.N,n_locais=uniqueN(local_id),mediana=med(pad),p25=qt(pad,.25),p75=qt(pad,.75),mudanca_raw=med(get(vv)),n_controles=first(n_controles)),by=.(formacao_focal,coluna,janela,tipo)]
  write07(res,paste0('12_transformacao_',vv))
 }
}

}); invisible(gc())
local({
# ===== V10 | Matriz de evidencias quantitativas =====
# Executar depois de 07A e 07B. Nao atribui nota nem classifica sucesso.
# Se mudou as pastas de saida de 07A/B, ajuste as tres linhas abaixo.
library(data.table)
pastaA <- 'resultados_07A'; pastaB <- 'resultados_07B'; pastaM <- 'resultados_matriz'
dir.create(pastaM,recursive=TRUE,showWarnings=FALSE)
ler <- function(p,n) {f<-file.path(p,paste0(n,'.csv'));if(!file.exists(f))stop('Execute os modulos 07A/B antes: ',f);fread(f)}
s <- ler(pastaA,'02_sensibilidade_sintese')
# Uma linha por formacao e metrica na configuracao base. O sinal do efeito e preservado.
k <- c('formacao_focal','coluna'); base<-s[cenario=='Base',.(formacao_focal,coluna,familia,metrica,n_sep,n_traj,efeito,beta,af,ap)]
min_ok<-function(x)if(any(is.finite(x)))min(x[is.finite(x)])else NA_real_
max_ok<-function(x)if(any(is.finite(x)))max(x[is.finite(x)])else NA_real_
# Resumo de cenarios; sem combinar escalas. Ver a tabela 02 original para n por cenario.
rob<-s[cenario!='Base' & n_comum>=5,.(cenarios_comuns=sum(is.finite(concordancia_sinal)),menor_concordancia=min_ok(concordancia_sinal),min_efeito=min_ok(efeito),max_efeito=max_ok(efeito)),by=k]
mat<-merge(base,rob,by=k,all.x=TRUE)
# Ganho de adicionar UMA metrica ao NDVI em blocos de 100 km. Nao atribuir
# o ganho de um modelo com varios indices a uma metrica isolada.
g<-ler(pastaB,'05_ganho_vs_NDVI')
map<-data.table(modelo=c('NDVI','NDVI_EVI','NDVI_BSI','NDVI_NBR','NDVI_NBR2','NDVI_VH','NDVI_VV','NDVI_NDRE','NDVI_PSRI','NDVI_DP_VH','NDVI_DP_PSRI','NDVI_DP_NBR2'),coluna=c('NDVI_mean','EVI_mean','BSI_mean','NBR_mean','NBR2_mean','VH_mean','VV_mean','NDRE_mean','PSRI_mean','VH_stdDev','PSRI_stdDev','NBR2_stdDev'))
gg<-merge(g[tam==100,.(formacao_focal,modelo,n,auc,bal,ganho_auc,ganho_bal)],map,by='modelo')
setnames(gg,'n','n_referencias_modelo');mat<-merge(mat,gg,by=k,all.x=TRUE)
# Correlacao residual com NDVI: redundancia exploratoria, nao independencia.
r<-ler(pastaA,'06_complementaridade_residual');r<-r[i=='NDVI_mean',.(formacao_focal,coluna=j,rho_residual_ndvi=rho,n_pares_residuais=n)]
mat<-merge(mat,r,by=k,all.x=TRUE)
mat[,avaliacao_externa:='Pendente (07C)'];mat[,literatura:='Ver FUNDAMENTACAO.md; nao e nota formal']
fwrite(mat,file.path(pastaM,'01_matriz_sinal_robustez.csv'),na='')
# Trajetoria: manter cada janela e ano de deteccao separadamente; nao reduzir
# a uma media que mistura fases, nem forcar uma classe do quadrante.
e<-ler(pastaB,'11_evento_diferencas_sintese');fwrite(merge(e,mat[,.(formacao_focal,coluna,familia,metrica,efeito,n_sep,menor_concordancia)],by=k,all.x=TRUE),file.path(pastaM,'02_matriz_trajetoria_por_janela.csv'),na='')
for(variavel in c('delta_excesso','delta_excesso_adj','delta_amplitude_temporal')){arq<-file.path(pastaB,paste0('12_transformacao_',variavel,'.csv'));if(file.exists(arq)){tt<-fread(arq);fwrite(merge(tt,mat,by=k,all.x=TRUE),file.path(pastaM,paste0('03_matriz_',variavel,'.csv')),na='')}}
message('Matriz: ',pastaM,' | NA = nao avaliado ou sem suporte; nao equivale a zero.')

})
