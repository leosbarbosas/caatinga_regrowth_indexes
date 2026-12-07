# ===== V10 | APRENDENDO COM O PIXEL =====
# Atlas descritivo. Base 2019-2025; extensao 2026 comparada com jan-nov/2025 nos meses comuns. Anos relativos negativos nao sao idades ecologicas.
# Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
# Campos legados sao preservados para compatibilidade.
# CAATINGA | Atlas cientifico V10 (modulo 03)
# R >= 4.1; install.packages('tidyverse')
# Rscript 03_atlas.R dados resultados_atlas
# No RStudio: ajuste entrada/saida abaixo e execute Source.
# Coloque apenas uma campanha de cada fonte em dados. Diagnosticos sao aceitos
# separadamente; nunca sao extrapolados para meses/anos nao observados.
library(tidyverse)
a <- commandArgs(TRUE)
entrada <- if(length(a)) a[1] else 'R/dados'
saida <- if(length(a)>1) a[2] else 'resultados_atlas'
Q <- 0.70; MINPIX <- 10; MINMESES <- 36; MINANO <- 9; MINREF <- 2
ANO_DETECCAO <- 2021; INICIO_OPT <- 2019; QUEBRA <- 2023
# TRUE grava tabelas longas potencialmente grandes
GRAVAR_LONGO <- FALSE
dir.create(saida,recursive=TRUE,showWarnings=FALSE)
fig <- file.path(saida,'figuras'); dir.create(fig,showWarnings=FALSE)
write <- function(x,n) write_csv(x,file.path(saida,paste0(n,'.csv')))
save <- function(p,n,w=12,h=7) {if(is.data.frame(p$data)&&!nrow(p$data)){message('Sem dados para ',n);return(invisible(NULL))};ggsave(file.path(fig,paste0(n,'.png')),p,width=w,height=h,dpi=180,bg='white')}
cores <- c(Pastagem='#B58A42',Focal='#267D9B',Vegetacao='#4B8058')
theme_set(theme_minimal(base_size=12)+theme(panel.grid.minor=element_blank(),legend.position='bottom',plot.title.position='plot',strip.text=element_text(face='bold')))
med <- function(x) if(any(is.finite(x))) median(x[is.finite(x)]) else NA_real_
av <- function(x) if(any(is.finite(x))) mean(x[is.finite(x)]) else NA_real_
qt <- function(x,p) if(any(is.finite(x))) unname(quantile(x[is.finite(x)],p)) else NA_real_
sdv <- function(x) if(sum(is.finite(x))>1) sd(x[is.finite(x)]) else NA_real_
files <- list.files(entrada,pattern='\\.csv$',full.names=TRUE)
readset <- function(f,k) {
  if(!length(f)) return(NULL)
  x <- map_dfr(f,~read_csv(.x,show_col_types=FALSE,na=c('','NA','NaN','-9999'),guess_max=10000,col_types=if('date' %in% k) cols(date=col_character(),.default=col_guess()) else cols(.default=col_guess())))
  if(!all(k %in% names(x))) stop('Chaves ausentes: ',paste(f,collapse=', '))
  if(anyNA(x[k]) || anyDuplicated(x[k])) stop('Chaves ausentes/duplicadas: ',paste(f,collapse=', '),' — retire exportacoes sobrepostas.')
  x
}
k <- c('grupo_id','unidade_id','date'); ka <- c('grupo_id','unidade_id','year')
findf <- function(p) files[grepl(p,basename(files))]
prefer <- function(prod,teste) {f<-findf(prod); if(length(f)) f else findf(teste)}
f <- prefer('^caatinga_m3_mensal_.*atlas_v10_completo.*\\.csv$','^$')
if(!length(f)) stop('Banco mensal V10 completo nao encontrado em ',entrada)
b <- readset(f,k)
expected<-format(seq(as.Date('2017-01-01'),as.Date('2026-11-01'),by='month'),'%Y-%m-%d');if(!setequal(unique(b$date),expected)||any((b |> count(grupo_id,unidade_id))$n!=length(expected)))stop('Campanha incompleta: use todos os meses jan/2017-nov/2026; nao misture diagnosticos e producao')
cf <- character() # V10 ja contem complementos
c <- readset(cf,k)
if(!is.null(c)) {
  if(nrow(anti_join(c,b,by=k))) stop('Complementos com chaves fora do banco mensal')
  b <- left_join(b,select(c,all_of(k),any_of(setdiff(names(c),names(b)))),by=k)
}
for(i in c('NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI','PSRI','MTCI','VH','VV','VH_VV_ratio','VH_minus_VV','RVI')) {
  p<-paste0(i,c('_p10','_p50','_p90','_count'))
  if(all(p %in% names(b))) {
    for(j in p[1:3]) b[[j]] <- ifelse(b[[p[4]]]>=MINPIX,b[[j]],NA_real_)
    b[[paste0(i,'_amplitude_espacial')]] <- b[[p[3]]]-b[[p[1]]]
  }
}
meta <- b |> distinct(grupo_id,unidade_id,unidade_tipo,formacao_focal,ano_inicio_vs,local_id,longitude,latitude,altitude_m,declividade_graus,chuva_media_anual_mm,pureza_focal) |> mutate(tipo=recode(unidade_tipo,focal_recuperacao='Focal',controle_pasto='Pastagem',controle_vegetacao='Vegetacao'),tipo=factor(tipo,levels=names(cores)),formacao=recode(formacao_focal,floresta='Florestal',savana='Savanica',herbaceo_arbustiva='Herb.-arb.'))
if(anyDuplicated(meta[c('grupo_id','unidade_id')])) stop('Metadados inconsistentes')
foc <- meta |> filter(tipo=='Focal')
if(anyDuplicated(foc$grupo_id)) stop('Mais de uma focal por grupo')
write(meta,'00_unidades'); write(meta |> count(local_id,name='n') |> filter(n>1),'00_reuso')
write(foc |> count(formacao,ano_inicio_vs),'00_estratos')
b <- b |> select(-any_of(setdiff(names(meta),c('grupo_id','unidade_id')))) |> left_join(meta,by=c('grupo_id','unidade_id')) |> mutate(date=as.Date(date),year=as.integer(format(date,'%Y')),month=as.integer(format(date,'%m')),tempo=year+(month-1)/12,idade=year-ano_inicio_vs,idade_regeneracao_mapbiomas=if_else(idade>=0L,idade,NA_integer_))
chuva <- if('P_pre60d' %in% names(b) && any(is.finite(b$P_pre60d))) 'P_pre60d' else 'P_60d'
b$rain <- b[[chuva]]
write(b |> group_by(year,tipo,formacao) |> summarise(n=n(),opt=mean(frac_valida_s2_mean>=Q,na.rm=TRUE),sar=mean(frac_valida_s1_mean>=Q,na.rm=TRUE),.groups='drop'),'01_qualidade')
write(tibble(fonte=c('Mensal','Complementos'),arquivos=c(paste(basename(f),collapse='; '),paste(basename(cf),collapse='; ')),n_periodos=c(n_distinct(b$date),if(is.null(c)) 0 else n_distinct(c$date))),'00_fontes')
# Dicionario: BSI invertido apenas na media; texturas mantem sinal original.
opt0 <- c('NDVI','EVI','SAVI','NDMI','NBR','NBR2','NDRE','BSI','PSRI')
sar0 <- c('VV','VH','RVI')
opt<-c(opt0,paste0(opt0,'_spatial_sd'));sar<-c(sar0,paste0(sar0,'_spatial_sd'))
# Atlas principal preserva todas as medias, DP, texturas e amplitudes; 07A examina todos os percentis.
cols<-intersect(unlist(lapply(c(opt0,sar0),function(i)paste0(i,c('_mean','_stdDev','_p10','_p50','_p90','_amplitude_espacial')))),names(b))
fam<-vapply(cols,function(v){a<-c(opt0,sar0);a<-a[startsWith(v,paste0(a,'_'))];if(!length(a))return('');a[which.max(nchar(a))]},character(1))
# PSRI e MTCI: pigmentos/senescencia e red-edge, nao material lenhoso.
dic<-tibble(coluna=cols,familia=fam,indicador=sub('_mean$','',cols),sensor=if_else(fam%in%sar0,'SAR','OPT')) |> mutate(indicador=if_else(coluna=='BSI_mean','-BSI',indicador),dimensao=case_when(grepl('spatial_sd|stdDev|amplitude_espacial',coluna)~'Heterogeneidade do sinal',grepl('_(p10|p90)$',coluna)~'Extremos espaciais do sinal',familia%in%sar0~'Resposta radar',familia=='BSI'~'Exposicao espectral do solo',familia%in%c('NDMI','NBR','NBR2')~'Resposta NIR/SWIR e agua',familia%in%c('PSRI','MTCI','NDRE')~'Pigmentos / red-edge',TRUE~'Atividade vegetativa'))
# Filtra por mascara especifica de cada indice, quando disponivel.
for(i in seq_len(nrow(dic))){q<-paste0('valid_',dic$familia[i],if(grepl('spatial_sd',dic$coluna[i]))'_spatial_sd' else '', '_mean');if(q%in%names(b))b[[dic$coluna[i]]]<-ifelse(b[[q]]>=Q,b[[dic$coluna[i]]],NA_real_)}
write(dic,'00_dicionario')
# Agregacao por indicador para limitar pico de RAM; mesma regra de referencias.
g <- map_dfr(seq_len(nrow(dic)),function(i){di<-dic[i,]; q<-if(di$sensor=='SAR') b$frac_valida_s1_mean else b$frac_valida_s2_mean; qname<-paste0('valid_',di$familia,if(grepl('spatial_sd',di$coluna))'_spatial_sd' else '', '_mean');if(qname%in%names(b))q<-b[[qname]]
b |> transmute(grupo_id,unidade_id,tipo,formacao,ano_inicio_vs,date,year,month,tempo,idade,rain,valor=if(di$indicador=='-BSI')-.data[[di$coluna]] else .data[[di$coluna]],qual=q) |> filter(is.finite(valor),qual>=Q) |> group_by(grupo_id,formacao,ano_inicio_vs,date,year,month,tempo,idade,tipo) |> summarise(valor=mean(valor),rain=av(rain),n_ref=n_distinct(unidade_id),.groups='drop') |> filter(tipo=='Focal'|n_ref>=MINREF) |> mutate(indicador=di$indicador,sensor=di$sensor,dimensao=di$dimensao)
})
if(GRAVAR_LONGO) write(g,'02_grupo_mes')
wide <- function(g,keys) {
  w<-g |> select(all_of(keys),tipo,valor,rain) |> pivot_wider(names_from=tipo,values_from=c(valor,rain))
  for(t in names(cores)) for(v in c('valor','rain')) {n<-paste(v,t,sep='_');if(!n %in% names(w)) w[[n]]<-NA_real_}
  w
}
p <- wide(g,c('grupo_id','formacao','ano_inicio_vs','date','year','month','tempo','idade','indicador','sensor','dimensao')) |> mutate(dp=valor_Focal-valor_Pastagem,dv=valor_Focal-valor_Vegetacao,sep=valor_Vegetacao-valor_Pastagem,dist_p=abs(dp),dist_v=abs(dv))
# Periodos comparaveis, sem exigir terceira categoria na separabilidade.
p19 <- p |> filter(year>=INICIO_OPT,year<=2025) # janela principal completa; extensao 2026 abaixo
sep <- p19 |> group_by(formacao,grupo_id,indicador,dimensao) |> summarise(delta=av(sep),escala=sdv(c(valor_Pastagem[is.finite(sep)],valor_Vegetacao[is.finite(sep)])),n=sum(is.finite(sep)),.groups='drop') |> filter(n>0) |> mutate(efeito=if_else(escala>0,delta/escala,NA_real_))
write(sep,'03_separabilidade_grupo')
ss <- sep |> group_by(formacao,indicador,dimensao) |> summarise(efeito=med(efeito),positivos=mean(delta>0),n=n(),.groups='drop');write(ss,'03_separabilidade_sintese')
heat <- function(x,var,titulo,sub,nome,facet=FALSE) {
  x <- x |> filter(is.finite(.data[[var]])); if(!nrow(x)) return(invisible(NULL))
  z<-ggplot(x,aes(formacao,indicador,fill=.data[[var]]))+geom_tile(color='white')+geom_text(aes(label=sprintf('%.2f\n(n=%s)',.data[[var]],n)),size=3)+scale_fill_gradient2(low='#B47742',mid='white',high='#267D9B',midpoint=0)+labs(title=titulo,subtitle=sub,x=NULL,y=NULL,fill=NULL)
  if(facet) z<-z+facet_wrap(~condicao)
  save(z,nome,if(facet) 13 else 9,max(5,.32*n_distinct(x$indicador)+2))
}
heat(ss,'efeito','Separabilidade das referencias','Vegetacao - pastagem / DP conjunto; mediana dos grupos, 2019+','A_separabilidade')
# Chuva relativa ao proprio grupo, definida a partir da focal, nao do indice.
clima <- b |> filter(tipo=='Focal',year<=2025) |> distinct(grupo_id,date,rain) |> group_by(grupo_id) |> mutate(lo=qt(rain,1/3),hi=qt(rain,2/3),condicao=case_when(lo<hi & rain<=lo~'Seco',lo<hi & rain>=hi~'Umido',TRUE~'Intermediario')) |> ungroup() |> select(grupo_id,date,condicao)
saz <- p19 |> left_join(clima,by=c('grupo_id','date')) |> filter(condicao %in% c('Seco','Umido'),is.finite(sep)) |> group_by(formacao,grupo_id,indicador,condicao) |> summarise(delta=mean(sep),.groups='drop') |> group_by(formacao,indicador,condicao) |> summarise(positivos=mean(delta>0),n=n(),.groups='drop')
write(saz,'04_separacao_sazonal');heat(saz,'positivos','Quando as referencias se diferenciam?','Fracao de grupos com vegetacao > pastagem; tercis locais da chuva','B_separacao_sazonal',TRUE)
# Modelos por grupo/indicador. Mes fixo e chuva de ambas as categorias.
fit <- function(z,y,r1,r2,minn=MINMESES) {
  z<-z |> filter(is.finite(.data[[y]]),is.finite(.data[[r1]]),is.finite(.data[[r2]]),.data[[r1]]>=0,.data[[r2]]>=0) |> mutate(a=log1p(.data[[r1]]),bb=log1p(.data[[r2]]))
  out<-tibble(n=nrow(z),beta=NA_real_,beta_sazonal=NA_real_,r2=NA_real_)
  if(nrow(z)<minn || n_distinct(z$year)<3 || n_distinct(z$month)<6) return(out)
  z$comum<-(z$a+z$bb)/2;z$dif<-z$a-z$bb
  vars<-c('tempo','factor(month)'); rv<-c('comum','dif');rv<-rv[vapply(z[rv],function(x) sdv(x)>1e-9,logical(1))]
  m0<-lm(reformulate(vars,y),z);m1<-lm(reformulate(c(vars,rv),y),z)
  out$beta<-unname(coef(m1)['tempo']);out$beta_sazonal<-unname(coef(m0)['tempo']);out$r2<-summary(m1)$r.squared;out
}
# O radar inclui 2017; comparacao principal comum usa 2019+.
modelos <- p19 |> group_by(grupo_id,formacao,ano_inicio_vs,indicador,dimensao) |> group_modify(~bind_rows(fit(.x,'dp','rain_Focal','rain_Pastagem') |> mutate(contraste='F-P'),fit(.x,'dv','rain_Focal','rain_Vegetacao') |> mutate(contraste='F-V'),fit(.x,'dist_p','rain_Focal','rain_Pastagem') |> mutate(contraste='Dist P'),fit(.x,'dist_v','rain_Focal','rain_Vegetacao') |> mutate(contraste='Dist V'))) |> ungroup()
write(modelos,'05_tendencias')
core <- c('NDVI','EVI','-BSI','NBR','NBR2','NDMI','NDRE','SAVI','VH','VV','RVI','PSRI','VH_stdDev','VV_stdDev')
mt <- modelos |> filter(is.finite(beta)) |> group_by(formacao,indicador,contraste) |> summarise(beta=med(beta),n=n(),positivos=mean(beta>0),.groups='drop')
write(mt,'05_tendencias_sintese')
heat(mt |> filter(contraste=='F-P'),'positivos','Consistencia das tendencias ajustadas','Fracao de grupos com contraste F-P crescente; nao significa sucesso','C_tendencias')
cv <- modelos |> filter(contraste %in% c('Dist P','Dist V')) |> select(grupo_id,formacao,indicador,contraste,beta) |> pivot_wider(names_from=contraste,values_from=beta) |> mutate(afastamento=`Dist P`,aproximacao=-`Dist V`,quadrante=case_when(!is.finite(afastamento)|!is.finite(aproximacao)~NA_character_,afastamento>0 & aproximacao>0~'Afasta P / aproxima V',afastamento<0 & aproximacao<0~'Aproxima P / afasta V',afastamento>0 & aproximacao<0~'Afasta ambas',afastamento<0 & aproximacao>0~'Aproxima ambas',TRUE~'Limite zero'))
write(cv,'06_convergencia')
if(any(is.finite(cv$afastamento)&is.finite(cv$aproximacao))) {
  save(ggplot(filter(cv,indicador %in% core),aes(afastamento,aproximacao,color=formacao))+geom_hline(yintercept=0,linetype=2)+geom_vline(xintercept=0,linetype=2)+geom_point(alpha=.7)+facet_wrap(~indicador,scales='free',ncol=3)+labs(title='Afastar da pastagem e aproximar da vegetacao sao processos distintos',x='Tendencia da distancia absoluta ao pasto / ano',y='- tendencia da distancia absoluta a vegetacao / ano',color='Formacao'),'D_convergencia',13,9)
  cq<-cv |> filter(!is.na(quadrante),indicador %in% core) |> count(formacao,indicador,quadrante) |> group_by(formacao,indicador) |> mutate(prop=n/sum(n)) |> ungroup()
  save(ggplot(cq,aes(indicador,prop,fill=quadrante))+geom_col()+facet_wrap(~formacao)+coord_flip()+scale_y_continuous(labels=scales::percent)+labs(title='Familias de trajetorias relativas',x=NULL,y='Fracao dos grupos elegiveis',fill=NULL),'D2_quadrantes',12,7)
}
# Envelopes anuais: somente meses com tres categorias, peso igual entre grupos.
tr <- p |> filter(year<=2025,is.finite(valor_Focal),is.finite(valor_Pastagem),is.finite(valor_Vegetacao)) |> select(grupo_id,formacao,ano_inicio_vs,year,idade,indicador,starts_with('valor_')) |> pivot_longer(starts_with('valor_'),names_to='tipo',names_prefix='valor_',values_to='valor') |> group_by(grupo_id,formacao,ano_inicio_vs,year,idade,indicador,tipo) |> summarise(n=n(),media=mean(valor),p10=qt(valor,.1),p50=qt(valor,.5),p90=qt(valor,.9),amplitude=p90-p10,.groups='drop') |> filter(n>=MINANO)
write(tr,'07_fenologia_anual')
env <- function(x,tempo,metrica,nome,titulo) {
  e <- x |> group_by(formacao,indicador,tipo,.data[[tempo]]) |> summarise(n=n_distinct(grupo_id),m=med(.data[[metrica]]),lo=qt(.data[[metrica]],.25),hi=qt(.data[[metrica]],.75),.groups='drop')
  write(e,nome);e<-e |> filter(n>=3,indicador %in% core)
  if(nrow(e)) save(ggplot(e,aes(.data[[tempo]],m,color=tipo,fill=tipo,group=tipo))+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.12,color=NA)+geom_line()+geom_point(size=1)+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title=titulo,subtitle='Mediana e P25-P75; minimo 3 grupos por ponto (n na tabela)',x=if(tempo=='idade')'Anos relativos a deteccao' else tempo,y=metrica,color=NULL,fill=NULL),nome,12,13)
}
env(tr,'idade','media','E_envelope_idade','Trajetorias por anos relativos a deteccao (nao idade ecologica)')
env(filter(tr,ano_inicio_vs==ANO_DETECCAO),'year','media','E2_deteccao_2021','Deteccao 2021: antes e depois da transicao cartografica')
for(m in c('p10','p90','amplitude')) env(tr,'year',m,paste0('F_',m),paste('Fenologia anual:',m))
fen <- tr |> filter(indicador %in% core) |> group_by(formacao,indicador,tipo) |> summarise(p10=med(p10),p50=med(p50),p90=med(p90),amplitude=med(amplitude),n=n_distinct(grupo_id),.groups='drop')
write(fen,'08_perfil_fenologico')
save(ggplot(fen,aes(tipo,p50,color=tipo))+geom_linerange(aes(ymin=p10,ymax=p90),linewidth=2)+geom_point(size=2)+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=cores)+labs(title='Niveis inferiores, medianos e superiores',subtitle='Medianas dos percentis temporais anuais; nao percentis espaciais',x=NULL,y='Indicador',color=NULL)+theme(axis.text.x=element_text(angle=30,hjust=1)),'F2_perfis',12,13)
# Duracao relativa: limiar fixo local, referencia reunida no periodo 2019+.
evi <- p19 |> filter(indicador=='EVI',is.finite(valor_Focal),is.finite(valor_Pastagem),is.finite(valor_Vegetacao))
if(nrow(evi)) {
  dur<-evi |> group_by(grupo_id) |> mutate(limiar=(qt(c(valor_Pastagem,valor_Vegetacao),.1)+qt(c(valor_Pastagem,valor_Vegetacao),.9))/2) |> ungroup() |> pivot_longer(starts_with('valor_'),names_to='tipo',names_prefix='valor_',values_to='valor') |> group_by(grupo_id,formacao,year,tipo) |> summarise(n=n(),prop=mean(valor>limiar),.groups='drop') |> filter(n>=MINANO)
  write(dur,'09_duracao_verde');save(ggplot(dur,aes(tipo,prop,fill=tipo))+geom_boxplot(outlier.alpha=.2)+facet_wrap(~formacao)+scale_fill_manual(values=cores)+scale_y_continuous(labels=scales::percent)+labs(title='Duracao relativa da atividade vegetativa',subtitle='Proporcao de meses observados acima de limiar local; nao dias de periodo verde',x=NULL,y=NULL,fill=NULL),'F3_duracao')
}
# Desaceleracao exploratoria: dois periodos fixos; nao estima ponto de quebra.
est <- p19 |> filter(ano_inicio_vs==ANO_DETECCAO,indicador %in% core) |> mutate(periodo=if_else(year<QUEBRA,'2019-2022','2023-2025')) |> group_by(grupo_id,formacao,indicador,periodo) |> group_modify(~fit(.x,'dp','rain_Focal','rain_Pastagem',18)) |> ungroup();write(est,'10_desaceleracao')
if(any(is.finite(est$beta))) save(ggplot(filter(est,is.finite(beta)),aes(periodo,beta,color=formacao))+geom_hline(yintercept=0,linetype=2)+geom_boxplot()+facet_wrap(~indicador,scales='free_y')+labs(title='Mudanca de velocidade do contraste focal-pastagem',subtitle='Deteccao 2021; corte fixo exploratorio, nao teste de estabilizacao',x=NULL,y='Tendencia ajustada / ano',color=NULL),'G_desaceleracao',12,8)
# Contexto ambiental: pontos e associacoes, sem inferencia causal.
amb <- modelos |> filter(contraste=='F-P',indicador %in% core,is.finite(beta)) |> left_join(foc |> select(grupo_id,latitude,longitude,altitude_m,chuva_media_anual_mm,declividade_graus,pureza_focal),by='grupo_id')
write(amb,'11_ambiente')
if(nrow(amb)) {
  save(ggplot(filter(amb,indicador=='VH'),aes(longitude,latitude,color=beta))+geom_point(size=2.8)+coord_equal()+facet_wrap(~formacao)+scale_color_gradient2(low='#B47742',mid='grey90',high='#267D9B')+labs(title='Distribuicao espacial das tendencias VH',subtitle='Coordenadas das focais; sem limite do bioma',color='dB/ano'),'H_mapa_VH',12,6)
  am <- amb |> pivot_longer(c(latitude,altitude_m,chuva_media_anual_mm,declividade_graus,pureza_focal),names_to='contexto',values_to='x')
  save(ggplot(filter(am,indicador %in% c('EVI','VH','NBR2')),aes(x,beta,color=formacao))+geom_point(alpha=.6)+geom_smooth(method='lm',se=FALSE,linewidth=.7)+facet_grid(indicador~contexto,scales='free')+labs(title='Contexto ambiental e tendencias',subtitle='Associacoes bivariadas exploratorias; nao efeitos causais',x=NULL,y='Tendencia / ano',color=NULL),'H2_contexto',15,9)
}
# Resposta a chuva: bins locais e curvas observadas, nao efeito causal.
cr <- g |> filter(indicador %in% core,is.finite(rain),rain>=0,year>=2019,year<=2025) |> group_by(grupo_id,indicador,tipo) |> mutate(bin=cut(rain,breaks=c(-Inf,25,50,100,200,Inf),labels=c('0-25','25-50','50-100','100-200','>200'))) |> group_by(grupo_id,formacao,indicador,tipo,bin) |> summarise(v=mean(valor),.groups='drop') |> group_by(formacao,indicador,tipo,bin) |> summarise(v=med(v),n=n(),.groups='drop');write(cr,'12_resposta_chuva')
save(ggplot(filter(cr,n>=3),aes(bin,v,color=tipo,group=tipo))+geom_line()+geom_point()+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=cores)+labs(title='Resposta observada em classes de chuva antecedente',subtitle='Medianas de grupos; nao ajustada por sazonalidade ou composicao amostral',x='mm',y=NULL,color=NULL),'I_chuva',12,13)
# Correlacao residual por grupo-tipo (referencias agregadas), sem pseudoprecisao.
res <- g |> filter(indicador %in% core,year>=2019,year<=2025,is.finite(rain),rain>=0) |> group_by(grupo_id,indicador,tipo) |> group_modify(~{z<-.x;z$res<-NA_real_;if(nrow(z)>=MINMESES && n_distinct(z$month)>=6 && n_distinct(z$year)>=3) z$res<-residuals(lm(valor~tempo+factor(month)+log1p(rain),z));z}) |> ungroup() |> select(grupo_id,formacao,tipo,date,indicador,res) |> pivot_wider(names_from=indicador,values_from=res)
co <- map_dfr(unique(res$formacao),function(f){z<-res |> filter(formacao==f) |> select(any_of(core)); if(ncol(z)<2) return(tibble()); m<-suppressWarnings(cor(z,use='pairwise.complete.obs')); n<-crossprod(!is.na(as.matrix(z)));as.data.frame(as.table(m)) |> as_tibble() |> rename(i=Var1,j=Var2,r=Freq) |> mutate(formacao=f,n=as.vector(n))});write(co,'13_correlacao_residual')
if(nrow(co)) save(ggplot(co,aes(i,j,fill=r))+geom_tile(color='white')+geom_text(aes(label=sprintf('%.2f',r)),size=3)+facet_wrap(~formacao)+scale_fill_gradient2(low='#B47742',mid='white',high='#267D9B',limits=c(-1,1))+labs(title='Complementaridade residual',subtitle='Apos retirar tendencia, mes e chuva; n de pares na tabela',x=NULL,y=NULL,fill='r')+theme(axis.text.x=element_text(angle=45,hjust=1)),'J_complementaridade',13,6)
# Complementos independentes: nunca repetir um ano PALSAR em 12 meses.
# Comparacao pareada e envelopes em sua frequencia original; 1 periodo = fotografia.
extra <- function(files,keys,prefix,valid,vars,periodo) {
  x<-readset(files,keys);if(is.null(x)) {message(prefix,': sem arquivos');return(NULL)}
  if(nrow(anti_join(x,meta,by=c('grupo_id','unidade_id')))) stop(prefix,': unidades fora da campanha')
  x<-x |> select(-any_of(setdiff(names(meta),c('grupo_id','unidade_id')))) |> left_join(meta,by=c('grupo_id','unidade_id'))
  vars<-intersect(vars,names(x));if(!length(vars)) return(NULL)
  x<-x |> mutate(periodo=as.character(.data[[periodo]]))
  write(x |> group_by(formacao,tipo,periodo) |> summarise(n=n(),validos=sum(.data[[valid]]>=Q,na.rm=TRUE),.groups='drop'),paste0(prefix,'_qualidade'))
  z<-x |> filter(.data[[valid]]>=Q) |> select(grupo_id,unidade_id,formacao,tipo,periodo,all_of(vars)) |> pivot_longer(all_of(vars),names_to='indicador',values_to='valor') |> filter(is.finite(valor)) |> group_by(grupo_id,formacao,tipo,periodo,indicador) |> summarise(valor=mean(valor),n_ref=n_distinct(unidade_id),.groups='drop') |> filter(tipo=='Focal'|n_ref>=MINREF)
  write(z,paste0(prefix,'_grupo_periodo'))
  if(!nrow(z)) return(NULL)
  w<-z |> select(-n_ref) |> pivot_wider(names_from=tipo,values_from=valor)
  for(t in names(cores)) if(!t %in% names(w)) w[[t]]<-NA_real_
  w<-w |> mutate(dp=Focal-Pastagem,dv=Focal-Vegetacao,sep=Vegetacao-Pastagem)
  write(w,paste0(prefix,'_contrastes'))
  e<-w |> group_by(formacao,indicador,grupo_id) |> summarise(delta=av(sep),escala=sdv(c(Pastagem[is.finite(sep)],Vegetacao[is.finite(sep)])),.groups='drop') |> filter(is.finite(delta)) |> mutate(efeito=if_else(escala>0,delta/escala,NA_real_)) |> group_by(formacao,indicador) |> summarise(efeito=med(efeito),positivos=mean(delta>0),n=n(),.groups='drop')
  write(e,paste0(prefix,'_separabilidade'))
  if('date_end' %in% names(x)) write(x |> distinct(periodo,date_end),paste0(prefix,'_intervalos'))
  heat(e,'positivos',paste(prefix,'— separabilidade das referencias'),'Fracao dos grupos com vegetacao > pastagem; periodos disponiveis',paste0(prefix,'_separabilidade'))
  nperiod<-n_distinct(z$periodo)
  if(nperiod==1) {
    save(ggplot(z,aes(tipo,valor,fill=tipo))+geom_boxplot(outlier.alpha=.25)+facet_grid(indicador~formacao,scales='free_y')+scale_fill_manual(values=cores)+labs(title=paste(prefix,'— fotografia de',unique(z$periodo)),subtitle='Um periodo de diagnostico: nao demonstra tendencia',x=NULL,y=NULL,fill=NULL)+theme(axis.text.x=element_text(angle=30,hjust=1)),paste0(prefix,'_fotografia'),12,max(6,2.1*n_distinct(z$indicador)))
  } else {
    e<-z |> group_by(formacao,indicador,tipo,periodo) |> summarise(m=med(valor),lo=qt(valor,.25),hi=qt(valor,.75),n=n_distinct(grupo_id),.groups='drop') |> filter(n>=3)
    write(e,paste0(prefix,'_envelope'))
    if(nrow(e)) {
      e$periodo_num <- if(periodo=='year') as.numeric(e$periodo) else as.numeric(as.Date(e$periodo))
      zplot<-ggplot(e,aes(periodo_num,m,color=tipo,fill=tipo,group=tipo))+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.15,color=NA)+geom_line()+geom_point(size=1)+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title=paste(prefix,'— trajetorias observadas'),subtitle='Mediana e P25-P75; frequencia original, minimo 3 grupos',x=NULL,y=NULL,color=NULL,fill=NULL)
      if(periodo!='year') zplot<-zplot+scale_x_continuous(labels=function(v) format(as.Date(v,origin='1970-01-01'),'%Y-%m'))
      save(zplot,paste0(prefix,'_trajetorias'),12,max(6,2.1*n_distinct(z$indicador)))
    }
  }
  invisible(list(raw=x,grupo=z,pares=w))
}
# Complementos espaciais: diagnostico e serie completa passam pelo mesmo caminho.
# Quando vierem no V6 completo, as colunas ja estao no banco mensal.
spvars<-intersect(c('EVI_p10','EVI_p90','BSI_p90','EVI_amplitude_espacial','BSI_amplitude_espacial','VH_amplitude_espacial','EVI_spatial_sd_mean','BSI_spatial_sd_mean','PSRI_mean','MTCI_mean'),names(b))
if(length(spvars)) {
  for(v in spvars) {qq<-if(grepl('^VH',v)) b$frac_valida_s1_mean else b$frac_valida_s2_mean;b[[v]]<-ifelse(qq>=Q,b[[v]],NA_real_)}
  s<-b |> select(grupo_id,formacao,tipo,date,all_of(spvars)) |> pivot_longer(all_of(spvars),names_to='indicador',values_to='valor') |> filter(is.finite(valor)) |> group_by(grupo_id,formacao,tipo,date,indicador) |> summarise(valor=mean(valor),.groups='drop')
  write(s,'14_espacial_grupo_mes')
  if(nrow(s)) {
    if(n_distinct(s$date)==1) save(ggplot(s,aes(tipo,valor,fill=tipo))+geom_boxplot(outlier.alpha=.2)+facet_grid(indicador~formacao,scales='free_y')+scale_fill_manual(values=cores)+labs(title='Complementos espaciais: fotografia do diagnostico',subtitle=as.character(unique(s$date)),x=NULL,y=NULL,fill=NULL)+theme(axis.text.x=element_text(angle=30,hjust=1)),'K_espacial_diagnostico',12,18)
    else {s2<-s |> mutate(year=as.integer(format(date,'%Y'))) |> group_by(grupo_id,formacao,tipo,year,indicador) |> summarise(n=n(),v=mean(valor),.groups='drop') |> filter(n>=MINANO) |> group_by(formacao,tipo,year,indicador) |> summarise(m=med(v),lo=qt(v,.25),hi=qt(v,.75),n=n(),.groups='drop') |> filter(n>=3);write(s2,'14_espacial_envelopes');if(nrow(s2)) save(ggplot(s2,aes(year,m,color=tipo,fill=tipo))+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.15,color=NA)+geom_line()+geom_point()+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title='Evolucao da distribuicao espacial',subtitle='Medianas e intervalos interquartis; anos com suporte suficiente',x=NULL,y=NULL,color=NULL,fill=NULL),'K_espacial_trajetorias',12,18)}
  }
}
pf<-prefer('^caatinga_palsar_anual_.*atlas_v10.*\\.csv$','^$')
df<-character() # Dynamic World retirado da V10
L<-extra(pf,ka,'L_PALSAR','L_valid_mean',c('L_HH_dB_mean','L_HV_dB_mean','L_HV_HH_mean','L_RVI_dual_mean','L_HV_dB_stdDev'),'year')
DW<-NULL # fonte retirada
# Comparacao C/L no mesmo ano: agrega S1 mensal, nao replica L.
if(!is.null(L)) {
  cy<-g |> filter(indicador=='VH') |> group_by(grupo_id,formacao,tipo,year) |> summarise(C_VH=mean(valor),n_meses=n(),.groups='drop') |> filter(n_meses>=MINANO)
  ly<-L$grupo |> filter(indicador=='L_HV_dB_mean') |> transmute(grupo_id,formacao,tipo,year=as.integer(periodo),L_HV=valor)
  cl<-inner_join(cy,ly,by=c('grupo_id','formacao','tipo','year'));write(cl,'15_bandas_C_L')
  if(nrow(cl)) save(ggplot(cl,aes(C_VH,L_HV,color=tipo))+geom_point(alpha=.6)+facet_wrap(~formacao)+scale_color_manual(values=cores)+labs(title='Radar C e L: informacao complementar?',subtitle='Mesmo grupo, categoria e ano; composicao mensal C versus mosaico L',x='Sentinel-1 VH (dB), media anual',y='PALSAR HV (dB)',color=NULL),'N_radar_C_L',11,5)
}
write(tibble(fonte=c('PALSAR','Dynamic World'),arquivos=c(paste(basename(pf),collapse='; '),paste(basename(df),collapse='; ')),periodos=c(if(is.null(L)) 0 else n_distinct(L$raw$periodo),if(is.null(DW)) 0 else n_distinct(DW$raw$periodo))),'00_fontes_complementares')
# Auditoria espacial: blocos aproximados de 0.25 grau; nao equivalem a validacao.
bl<-foc |> mutate(bloco=paste(floor(longitude/.25),floor(latitude/.25),sep='_'))
write(bl |> count(formacao,bloco),'16_blocos');write(bl |> count(formacao,name='focais') |> left_join(bl |> group_by(formacao) |> summarise(blocos=n_distinct(bloco),.groups='drop'),by='formacao'),'16_suporte_espacial')
# Sensibilidade a pureza, sem excluir antecipadamente as focais.
pu<-amb |> mutate(faixa=cut(pureza_focal,c(-Inf,.70,.85,Inf),labels=c('<0.70','0.70-0.85','>0.85'))) |> group_by(formacao,indicador,faixa) |> summarise(beta=med(beta),n=n(),.groups='drop');write(pu,'17_pureza')
heat(pu |> filter(indicador %in% core) |> rename(condicao=faixa),'beta','Sensibilidade descritiva a pureza','Tendencias nas unidades originais de cada indicador; nao comparar magnitudes entre linhas','O_pureza',TRUE)
write_lines(c('ATLAS V10 — exploratorio, nao protocolo validado.',paste('Janela de chuva:',chuva),paste('Cobertura minima:',Q,'; pixels minimos para percentis espaciais:',MINPIX,'; meses minimos por ano:',MINANO,'; referencias minimas:',MINREF), 'Contrastes pareados; cada grupo tem peso igual nas sinteses. Envelopes P25-P75 nao sao intervalos de confianca.', 'Tendencias lineares por grupo, mes fixo e chuva log1p de ambas as categorias; sem correcao de autocorrelacao ou testes de significancia.', 'Ano de deteccao = estabelecimento cartografico, nao data ecologica de inicio. Selecao retrospectiva de trajetorias persistentes.', 'PALSAR anual e Dynamic World no intervalo original; diagnosticos de um periodo nao sustentam tendencias.', 'Dynamic World fornece probabilidades de classes, nao fracoes fisicas. Texturas incluem entorno e nao medem rugosidade fisica.', 'Separabilidade, convergencia, fenologia, chuva e contexto nao demonstram sucesso ecologico.', 'Blocos espaciais aproximados e reuso de referencias apenas diagnosticados, nao corrigidos nos modelos.'),file.path(saida,'METODO.txt'))
# Contrastes ajustados: remove efeitos estimados de mes e chuva, preservando
# a tendencia e o nivel medio do contraste de cada grupo.
adjust <- function(z,y,r1,r2) {
  z<-z |> filter(is.finite(.data[[y]]),is.finite(.data[[r1]]),is.finite(.data[[r2]]),.data[[r1]]>=0,.data[[r2]]>=0) |> mutate(comum=(log1p(.data[[r1]])+log1p(.data[[r2]]))/2,dif=log1p(.data[[r1]])-log1p(.data[[r2]]))
  z$ajustado<-rep(NA_real_,nrow(z))
  if(nrow(z)>=MINMESES && n_distinct(z$year)>=3 && n_distinct(z$month)>=6) {
    rv<-c('comum','dif');rv<-rv[vapply(z[rv],function(x) sdv(x)>1e-9,logical(1))]
    m<-lm(reformulate(c('tempo','factor(month)',rv),y),z);beta<-unname(coef(m)['tempo'])
    if(is.finite(beta)){nu<-fitted(m)-beta*z$tempo;z$ajustado<-z[[y]]-nu+mean(nu)}
  }
  z |> select(date,year,idade,ajustado) 
}
ac<-p19 |> filter(indicador %in% core) |> group_by(grupo_id,formacao,indicador) |> group_modify(~bind_rows(adjust(.x,'dp','rain_Focal','rain_Pastagem') |> mutate(contraste='Focal - pastagem'),adjust(.x,'dv','rain_Focal','rain_Vegetacao') |> mutate(contraste='Focal - vegetacao'))) |> ungroup()
ae<-ac |> filter(is.finite(ajustado)) |> group_by(grupo_id,formacao,indicador,contraste,year) |> summarise(n=n(),v=mean(ajustado),.groups='drop') |> filter(n>=MINANO) |> group_by(formacao,indicador,contraste,year) |> summarise(m=med(v),lo=qt(v,.25),hi=qt(v,.75),n=n(),.groups='drop') |> filter(n>=3)
write(ae,'18_contrastes_ajustados')
if(nrow(ae)) save(ggplot(ae,aes(year,m,color=contraste,fill=contraste,group=contraste))+geom_hline(yintercept=0,linetype=2)+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.15,color=NA)+geom_line()+geom_point(size=1)+facet_grid(indicador~formacao,scales='free_y')+scale_color_manual(values=c('Focal - pastagem'='#B58A42','Focal - vegetacao'='#4B8058'))+scale_fill_manual(values=c('Focal - pastagem'='#B58A42','Focal - vegetacao'='#4B8058'))+labs(title='Contrastes locais ajustados pela chuva e sazonalidade',subtitle='Zero = igualdade; medianas e P25-P75, n de grupos na tabela',x=NULL,y='Diferenca ajustada',color=NULL,fill=NULL),'P_contrastes_ajustados',12,13)
# Posicao da focal: compara distancias e intervalo local sem divisao por
# diferencas pequenas entre referencias; meses completos, media anual.
pos<-p19 |> filter(indicador %in% core,is.finite(dp),is.finite(dv)) |> mutate(posicao=case_when(valor_Focal<pmin(valor_Pastagem,valor_Vegetacao)~'Abaixo de ambas',valor_Focal>pmax(valor_Pastagem,valor_Vegetacao)~'Acima de ambas',TRUE~'Entre referencias')) |> group_by(formacao,grupo_id,indicador,year,posicao) |> summarise(n=n(),.groups='drop') |> group_by(formacao,grupo_id,indicador,year) |> mutate(prop=n/sum(n)) |> filter(sum(n)>=MINANO) |> ungroup()
write(pos,'19_posicao_relativa')
if(nrow(pos)) {
  pe<-pos |> select(-n) |> pivot_wider(names_from=posicao,values_from=prop,values_fill=0) |> pivot_longer(-c(formacao,grupo_id,indicador,year),names_to='posicao',values_to='prop') |> group_by(formacao,indicador,year,posicao) |> summarise(prop=mean(prop),n=n(),.groups='drop')
  save(ggplot(pe,aes(year,prop,fill=posicao))+geom_col()+facet_grid(indicador~formacao)+scale_y_continuous(labels=scales::percent)+labs(title='Onde a focal se encontra em relacao as referencias?',subtitle='Media das proporcoes anuais por grupo; meses com as tres categorias',x=NULL,y=NULL,fill=NULL),'Q_posicao_relativa',12,13)
}
message('Atlas principal concluido; executando complementos V8.')
# V8: auditoria de PALSAR por mes aproximado de aquisicao e bandas C/L.
# L_doy_mean e media espacial do dia do ano: nao data exata por pixel.
# Chuva CHIRPS antes do inicio do mes de aquisicao: aproximacao conservadora.
if(!is.null(L) && all(c('L_doy_mean','L_HV_dB_mean','L_angle_mean') %in% names(L$raw))) {
  lm0<-L$raw |> filter(L_valid_mean>=Q,is.finite(L_doy_mean),L_doy_mean>=1,L_doy_mean<=366,is.finite(L_HV_dB_mean)) |> mutate(data_L=as.Date(paste0(as.integer(year),'-01-01'))+round(L_doy_mean)-1,mes_L=as.Date(format(data_L,'%Y-%m-01'))) |> filter(as.integer(format(data_L,'%Y'))==year) |> select(grupo_id,unidade_id,formacao,tipo,ano_inicio_vs,year,data_L,mes_L,L_doy_mean,L_angle_mean,L_HV_dB_mean,L_valid_mean)
  # Cada unidade so e comparada com seu mes local. Sem extrapolar antes de 2017.
  sm<-b |> select(grupo_id,unidade_id,date,VH_mean,frac_valida_s1_mean,P_pre60d,P_pre90d)
  clm<-lm0 |> left_join(sm,by=c('grupo_id','unidade_id','mes_L'='date')) |> mutate(VH_mean=if_else(frac_valida_s1_mean>=Q,VH_mean,NA_real_))
  write(clm,'20_PALSAR_mes_aquisicao_aproximado')
  qaL<-clm |> group_by(year,formacao) |> summarise(n=n(),dia_med=med(L_doy_mean),dia_p10=qt(L_doy_mean,.1),dia_p90=qt(L_doy_mean,.9),chuva60=med(P_pre60d),n_C=sum(is.finite(VH_mean)),.groups='drop');write(qaL,'20_PALSAR_aquisicao_qualidade')
  if(nrow(qaL)) save(ggplot(qaL,aes(year,dia_med,color=formacao,fill=formacao))+geom_ribbon(aes(ymin=dia_p10,ymax=dia_p90),alpha=.12,color=NA)+geom_line()+geom_point()+labs(title='Quando o mosaico PALSAR observou as unidades?',subtitle='Dia mediano e P10–P90; mudanca de epoca de aquisicao pode afetar comparacoes',x='Ano',y='Dia do ano',color=NULL,fill=NULL),'R1_PALSAR_calendario',10,5)
  # Comparacao C-L em mes de aquisicao por unidade; contrastes F-P e F-V.
  zcl<-clm |> filter(is.finite(VH_mean),is.finite(L_HV_dB_mean)) |> group_by(grupo_id,formacao,ano_inicio_vs,year,tipo) |> summarise(C=mean(VH_mean),L=mean(L_HV_dB_mean),n=n_distinct(unidade_id),.groups='drop') |> filter(tipo=='Focal'|n>=MINREF) |> select(-n) |> pivot_wider(names_from=tipo,values_from=c(C,L))
  for(t in names(cores))for(v in c('C','L')){n<-paste(v,t,sep='_');if(!n %in% names(zcl))zcl[[n]]<-NA_real_}
  zcl<-zcl |> filter(if_all(all_of(c('C_Focal','C_Pastagem','C_Vegetacao','L_Focal','L_Pastagem','L_Vegetacao')),is.finite)) |> mutate(C_FP=C_Focal-C_Pastagem,L_FP=L_Focal-L_Pastagem,C_FV=C_Focal-C_Vegetacao,L_FV=L_Focal-L_Vegetacao)
  write(zcl,'21_C_L_contrastes_mes_aquisicao')
  if(nrow(zcl)) {
    zz<-bind_rows(zcl |> transmute(grupo_id,formacao,year,contraste='F-P',C=C_FP,L=L_FP),zcl |> transmute(grupo_id,formacao,year,contraste='F-V',C=C_FV,L=L_FV))
    rc<-zz |> group_by(formacao,contraste) |> summarise(n=n(),grupos=n_distinct(grupo_id),rho=if(n()>3) cor(C,L,method='spearman') else NA_real_,.groups='drop');write(rc,'21_C_L_correlacoes')
    save(ggplot(zz,aes(C,L,color=factor(year)))+geom_point(alpha=.55)+facet_grid(contraste~formacao,scales='free')+labs(title='Complementaridade C/L no mes aproximado de aquisicao',subtitle='Contrastes pareados; correlacao descritiva, nao validacao independente',x='Sentinel-1 VH (dB)',y='PALSAR HV (dB)',color='Ano'),'R2_C_L_mes_aquisicao',12,8)
  }
}
# V8: coortes PALSAR alinhadas ao ano MapBiomas, sem misturar com serie mensal.
if(!is.null(L)) {
  lp<-L$pares |> left_join(select(foc,grupo_id,ano_inicio_vs),by='grupo_id') |> mutate(year=as.integer(periodo),idade=year-ano_inicio_vs) |> filter(indicador %in% c('L_HV_dB_mean','L_HH_dB_mean','L_RVI_dual_mean'),if_all(all_of(names(cores)),is.finite))
  le<-lp |> select(grupo_id,formacao,ano_inicio_vs,idade,indicador,all_of(names(cores))) |> pivot_longer(all_of(names(cores)),names_to='tipo',values_to='v') |> group_by(formacao,ano_inicio_vs,idade,indicador,tipo) |> summarise(m=med(v),lo=qt(v,.25),hi=qt(v,.75),n=n_distinct(grupo_id),.groups='drop') |> filter(n>=3)
  write(le,'22_PALSAR_envelopes_deteccao')
  if(nrow(le)) save(ggplot(filter(le,indicador=='L_HV_dB_mean'),aes(idade,m,color=tipo,fill=tipo))+geom_vline(xintercept=0,linetype=2)+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.15,color=NA)+geom_line()+geom_point(size=1)+facet_grid(ano_inicio_vs~formacao)+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title='PALSAR HV antes e depois da transicao cartografica',subtitle='Mediana e P25-P75; anos de deteccao separados; sem ajuste climatico',x='Ano relativo ao MapBiomas',y='HV (dB)',color=NULL,fill=NULL),'R3_PALSAR_anos_deteccao',12,10)
}
message('Complementos V8 concluidos.')

# V10: trajetoria por ano de deteccao (nao mistura idades/anos sem informar composicao).
bydet<-tr |> group_by(formacao,ano_inicio_vs,idade,indicador,tipo) |> summarise(n=n_distinct(grupo_id),m=med(media),lo=qt(media,.25),hi=qt(media,.75),.groups='drop')
write(bydet,'23_envelopes_por_ano_deteccao')
for(ii in intersect(c('NDVI','EVI','NBR2','VH','VV','PSRI','VH_stdDev','VH_spatial_sd'),unique(bydet$indicador))){
  q<-bydet |> filter(indicador==ii,n>=3)
  if(nrow(q))save(ggplot(q,aes(idade,m,color=tipo,fill=tipo,group=tipo))+geom_vline(xintercept=0,linetype=2)+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.12,color=NA)+geom_line()+geom_point(size=1)+facet_grid(ano_inicio_vs~formacao,scales='free_y')+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title=paste(ii,'antes e depois da deteccao'),subtitle='Mediana e P25–P75; n >=3 por ponto; ano zero nao e data ecologica',x='Anos relativos a deteccao MapBiomas',y=ii,color=NULL,fill=NULL),paste0('S_evento_',ii),12,14)
}
# Auditoria de aquisicao e dias CHIRPS: nao usar numero da orbita como covariavel continua.
if(all(c('orbit_s1_min_min','orbit_s1_max_max')%in%names(b))){
  qa<-b |> group_by(formacao,year) |> summarise(n=n(),n_orbita_unica=sum(is.finite(orbit_s1_min_min)&orbit_s1_min_min==orbit_s1_max_max,na.rm=TRUE),n_orbita_mista=sum(is.finite(orbit_s1_min_min)&orbit_s1_min_min!=orbit_s1_max_max,na.rm=TRUE),.groups='drop');write(qa,'24_orbita_qualidade')
}
if(all(c('P_pre60d_dias_validos','P_pre60d_dias_esperados')%in%names(b)))write(b |> group_by(year,formacao) |> summarise(n=n(),incompletos=sum(P_pre60d_dias_validos!=P_pre60d_dias_esperados,na.rm=TRUE),.groups='drop'),'24_CHIRPS_qualidade')
# Sintese textual: perguntas centrais; resultados nao equivalem a validacao biofisica.
zz<-sep |> group_by(formacao,indicador) |> summarise(efeito=med(efeito),n=sum(is.finite(efeito)),.groups='drop') |> filter(indicador%in%core)
writeLines(c('ATLAS V10 - perguntas e evidencias','1. Quais sinais distinguem as referencias? Efeito mediano (V-P / DP combinado):',sprintf('%s | %s: %.3f (n=%d grupos)',zz$formacao,zz$indicador,zz$efeito,zz$n),'2. Quais sinais mudam ao longo do tempo? Veja 05_tendencias e 06_convergencia. Separabilidade nao e sensibilidade temporal.','3. As mudancas antecedem a deteccao? Veja 23_envelopes_por_ano_deteccao e S_evento. O 07 compara os mesmos meses e controles negativos.','4. O que muda com a chuva? Veja 04_separacao_sazonal, 12_resposta_chuva e P_contrastes_ajustados.','5. Fenologia e heterogeneidade: tabelas 07, 08, 14. P10/P90 temporais e espaciais sao distintos.','6. O ganho sobre NDVI e estabilidade das conclusoes sao testados no 07. Nenhum sinal mede diretamente densidade, biomassa ou sucesso ecologico.'),file.path(saida,'SINTESE_automatica.txt'))

# Historico cartografico anual, opcional mas recomendado para interpretar sinal anterior.
hf<-findf('^caatinga_historico_mapbiomas_.*atlas_v10.*\\.csv$')
if(length(hf)){
  h<-readset(hf,ka);if(nrow(anti_join(h,meta,by=c('grupo_id','unidade_id'))))stop('Historico de outra campanha')
  h<-h |> select(grupo_id,unidade_id,year,starts_with('mb_')) |> left_join(select(meta,grupo_id,unidade_id,tipo,formacao,ano_inicio_vs),by=c('grupo_id','unidade_id')) |> mutate(rel=year-ano_inicio_vs)
  write(h,'25_historico_cartografico')
  h1<-h |> filter(tipo=='Focal',mb_valid>=Q) |> pivot_longer(cols=any_of(c("mb_pasto","mb_vs","mb_primaria","mb_floresta","mb_savana","mb_herb","mb_campestre","mb_mosaico","mb_agricultura","mb_outros_antropicos")),names_to='classe',values_to='proporcao') |> group_by(formacao,ano_inicio_vs,rel,classe) |> summarise(n=sum(is.finite(proporcao)),m=med(proporcao),lo=qt(proporcao,.25),hi=qt(proporcao,.75),.groups='drop') |> filter(n>=3)
  write(h1,'25_historico_envelopes');if(nrow(h1))save(ggplot(h1,aes(rel,m,color=classe,fill=classe))+geom_vline(xintercept=0,linetype=2)+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.12,color=NA)+geom_line()+geom_point(size=1)+facet_grid(ano_inicio_vs~formacao)+scale_y_continuous(labels=scales::percent)+labs(title='Historico da composicao cartografica das focais',subtitle='Proporcao de pixels MapBiomas; nao fracao biofisica; mediana e P25-P75',x='Anos relativos a deteccao',y='Proporcao cartografica',color=NULL,fill=NULL),'T_historico_MapBiomas',12,14)
}

# EXTENSAO 2026: compara janeiro-novembro de 2025 e 2026 nos mesmos meses validos
# das tres categorias. Nao mistura ano parcial com fenologia anual de 12 meses.
jan <- p |> filter(year %in% c(2025,2026),month<=11, is.finite(valor_Focal),is.finite(valor_Pastagem),is.finite(valor_Vegetacao)) |> group_by(grupo_id,indicador,month) |> filter(n_distinct(year)==2) |> ungroup()
jan <- jan |> group_by(grupo_id,formacao,ano_inicio_vs,indicador,year) |> summarise(n=n(),Focal=av(valor_Focal),Pastagem=av(valor_Pastagem),Vegetacao=av(valor_Vegetacao),.groups='drop') |> filter(n>=6)
write(jan,'26_jan_nov_2025_2026_grupo')
js <- jan |> pivot_longer(c(Focal,Pastagem,Vegetacao),names_to='tipo',values_to='valor') |> group_by(formacao,indicador,tipo,year) |> summarise(n=n_distinct(grupo_id),m=med(valor),lo=qt(valor,.25),hi=qt(valor,.75),.groups='drop')
write(js,'26_jan_nov_2025_2026_sintese')
if(nrow(js))save(ggplot(filter(js,indicador %in% core,n>=3),aes(factor(year),m,colour=tipo,group=tipo))+geom_linerange(aes(ymin=lo,ymax=hi),position=position_dodge(width=.25))+geom_point(position=position_dodge(width=.25))+facet_grid(indicador~formacao,scales='free_y')+scale_colour_manual(values=cores)+labs(title='Extensao 2026: janeiro a novembro',subtitle='Mesmos meses validos de 2025 e 2026 por grupo; minimo 6 meses',x=NULL,y='Mediana entre grupos',colour=NULL),'U_extensao_2026',12,13)


# PRANCHA A — nivel relativo com escala FIXA por grupo (referencias 2019-2025).
# Somente painel completo -2:+3 e meses comuns em todos os anos, >=6 meses.
# 0 e 1 sao medianas locais de referencia no periodo base, nao porcentagem de recuperacao.
cal <- p19 |> filter(is.finite(valor_Pastagem),is.finite(valor_Vegetacao)) |> group_by(grupo_id,indicador) |> summarise(P0=med(valor_Pastagem),V0=med(valor_Vegetacao),sd0=sdv(c(valor_Pastagem,valor_Vegetacao)),nbase=n(),cons=max(mean(sep>0),mean(sep<0)),.groups='drop') |> filter(nbase>=36,is.finite(sd0),sd0>0,abs(V0-P0)/sd0>=.25,cons>=.70)
pa <- p |> filter(idade %in% -2:3,month<=11,is.finite(valor_Focal),is.finite(valor_Pastagem),is.finite(valor_Vegetacao)) |> inner_join(cal,by=c('grupo_id','indicador')) |> group_by(grupo_id,indicador,month) |> filter(n_distinct(idade)==6) |> ungroup() |> group_by(grupo_id,formacao,ano_inicio_vs,indicador,idade) |> summarise(nmes=n_distinct(month),Focal=med((valor_Focal-P0)/(V0-P0)),Pastagem=med((valor_Pastagem-P0)/(V0-P0)),Vegetacao=med((valor_Vegetacao-P0)/(V0-P0)),.groups='drop') |> filter(nmes>=6)
write(pa,'28_prancha_A_painel_fixo_grupo')
pae<-pa |> pivot_longer(all_of(names(cores)),names_to='tipo',values_to='posicao') |> group_by(formacao,indicador,idade,tipo) |> summarise(n=n_distinct(grupo_id),m=med(posicao),lo=qt(posicao,.25),hi=qt(posicao,.75),.groups='drop')
write(pae,'28_prancha_A_envelopes')
for(ii in unique(pae$indicador)){z<-filter(pae,indicador==ii,n>=3);if(nrow(z))save(ggplot(z,aes(idade,m,color=tipo,fill=tipo))+geom_vline(xintercept=0,linetype=2)+geom_ribbon(aes(ymin=lo,ymax=hi),alpha=.13,color=NA)+geom_line()+geom_point()+facet_wrap(~formacao)+scale_color_manual(values=cores)+scale_fill_manual(values=cores)+labs(title=paste('Prancha A |',ii),subtitle='Painel fixo -2:+3; mesmos meses; escala local fixa. N na tabela.',x='Anos relativos a deteccao MapBiomas',y='Posicao relativa',color=NULL,fill=NULL),paste0('T_prancha_A_',ii),11,5)}
# PRANCHA B — velocidades de mudanca excedente nas unidades originais, painel fixo.
# Compara a focal com a media das mudancas P e V. Nao exige separabilidade.
raw<-p |> filter(idade %in% -2:3,month<=11,is.finite(valor_Focal),is.finite(valor_Pastagem),is.finite(valor_Vegetacao)) |> mutate(excesso=valor_Focal-(valor_Pastagem+valor_Vegetacao)/2) |> group_by(grupo_id,indicador,month) |> filter(n_distinct(idade)==6) |> ungroup() |> group_by(grupo_id,formacao,ano_inicio_vs,indicador,idade) |> summarise(nmes=n_distinct(month),valor=med(excesso),.groups='drop') |> filter(nmes>=6) |> pivot_wider(names_from=idade,values_from=valor,names_prefix='r')
if(all(paste0('r',-2:3)%in%names(raw))){vel<-raw |> transmute(grupo_id,formacao,ano_inicio_vs,indicador,`-2 a -1`=`r-1`-`r-2`,`-1 a +1`=(r1-`r-1`)/2,`+1 a +2`=r2-r1,`+2 a +3`=r3-r2) |> pivot_longer(cols=-c(grupo_id,formacao,ano_inicio_vs,indicador),names_to='janela',values_to='velocidade');write(vel,'27_velocidade_painel_fixo');vs<-vel |> group_by(formacao,indicador,janela) |> summarise(n=sum(is.finite(velocidade)),m=med(velocidade),lo=qt(velocidade,.25),hi=qt(velocidade,.75),.groups='drop');write(vs,'27_velocidade_sintese');for(ii in unique(vs$indicador)){z<-filter(vs,indicador==ii,n>=3);if(nrow(z))save(ggplot(z,aes(factor(janela,levels=c('-2 a -1','-1 a +1','+1 a +2','+2 a +3')),m,group=formacao,color=formacao))+geom_hline(yintercept=0,linetype=2)+geom_line()+geom_point()+geom_errorbar(aes(ymin=lo,ymax=hi),width=.12)+labs(title=paste('Prancha B |',ii),subtitle='Mudanca excedente por ano; mesmas focais/meses; P25-P75',x='Janela relativa',y='Unidade original / ano',color=NULL),paste0('U_prancha_B_',ii),10,5)}}

