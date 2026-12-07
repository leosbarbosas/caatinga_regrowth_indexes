import pandas as pd,numpy as np,matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from pathlib import Path
P=Path('/mnt/data/Caatinga_V10/documentacao'); P.mkdir(exist_ok=True)
plt.rcParams.update({'font.size':10,'axes.spines.top':False,'axes.spines.right':False,'axes.labelcolor':'#293d42','text.color':'#293d42','axes.titleweight':'bold','figure.facecolor':'white','axes.facecolor':'white'})
colors=['#b58a42','#267d9b','#4b8058']; fs=['floresta','savana','herbaceo_arbustiva']; labels=['Florestal','Savânica','Herbáceo-arbustiva']; inds=['NDVI','EVI','NBR','NBR2','NDMI','BSI','NDRE','PSRI','SAVI','VH','VV','RVI']
def save(fig,n): fig.savefig(P/(n+'.png'),dpi=160,bbox_inches='tight',pad_inches=.12);plt.close(fig)
# Actual panel trajectories using fixed support: same six years and months, local reference scale.
cs=['grupo_id','unidade_id','unidade_tipo','formacao_focal','ano_inicio_vs','year','month','frac_valida_s1_mean','frac_valida_s2_mean']+sum(([i+'_mean','valid_'+i+'_mean'] for i in ['NDVI','NBR','NBR2','VH','VV','RVI']),[])
f=pd.read_csv('/mnt/data/caatinga_m3_mensal_2017_2026_atlas_v9_1_completo.zip',usecols=cs,low_memory=False)
rows=[]
for i in ['NDVI','NBR','NBR2','VH','VV','RVI']:
 v=i+'_mean'; d=f.loc[(f['valid_'+i+'_mean']>=.7)&f[v].notna(),['grupo_id','formacao_focal','ano_inicio_vs','year','month','unidade_tipo',v]]
 a=d.groupby(['grupo_id','formacao_focal','ano_inicio_vs','year','month','unidade_tipo'])[v].agg(['mean','count']).reset_index();a=a[(a.unidade_tipo=='focal_recuperacao')|(a['count']>=2)];w=a.pivot(index=['grupo_id','formacao_focal','ano_inicio_vs','year','month'],columns='unidade_tipo',values='mean').reset_index();w.columns.name=None
 F,P0,V='focal_recuperacao','controle_pasto','controle_vegetacao';w['rel']=w.year-w.ano_inicio_vs
 for gid,g in w.groupby('grupo_id'):
  b=g[g.year.between(2019,2025)].dropna(subset=[P0,V]); gap=b[V].median()-b[P0].median(); scale=np.std(np.r_[b[P0],b[V]],ddof=1); s=b[V]-b[P0]
  if len(b)<36 or not np.isfinite(scale) or scale<=0 or abs(gap)/scale<.25 or max((s>0).mean(),(s<0).mean())<.7:continue
  x=g[g.rel.between(-2,3)&(g.month<=11)].dropna(subset=[F,P0,V]); mo=x.groupby('month').rel.nunique(); x=x[x.month.isin(mo[mo==6].index)]
  if x.month.nunique()<6:continue
  for rel,gg in x.groupby('rel'):
   for t in [P0,F,V]: rows.append([gid,g.formacao_focal.iloc[0],i,rel,t,((gg[t]-b[P0].median())/gap).median(),x.month.nunique()])
res=pd.DataFrame(rows,columns=['grupo_id','formacao','indicador','rel','tipo','posicao','n_meses']);res.to_csv('/mnt/data/Caatinga_V10/evidencias_V9_1/prancha_A_painel_fixo.csv',index=False)
fig,ax=plt.subplots(2,3,figsize=(10,5.8),sharex=True)
for r,i in enumerate(['NDVI','VH']):
 for c,form in enumerate(fs):
  a=ax[r,c];z=res[(res.formacao==form)&(res.indicador==i)]; n=z.grupo_id.nunique();a.set_title(f'{labels[c]} · {i} (n={n})',fontsize=10);a.axvline(0,ls='--',color='#999999',lw=1);a.axhline(0,color='#ddd',lw=.8);a.axhline(1,color='#ddd',lw=.8)
  for t,col,lab in zip(['controle_pasto','focal_recuperacao','controle_vegetacao'],colors,['Pastagem','Focal','Vegetação']):
   g=z[z.tipo==t].groupby('rel').posicao.agg(m='median',lo=lambda x:x.quantile(.25),hi=lambda x:x.quantile(.75));
   if len(g):a.plot(g.index,g.m,'o-',color=col,label=lab,ms=3);a.fill_between(g.index,g.lo.to_numpy(),g.hi.to_numpy(),color=col,alpha=.12)
  a.set_xticks(range(-2,4));a.grid(axis='y',alpha=.15);a.set_ylabel('Posição relativa' if c==0 else '')
handles,lab=ax[0,0].get_legend_handles_labels();fig.legend(handles,lab,loc='lower center',ncol=3,frameon=False);fig.supxlabel('Anos relativos à detecção MapBiomas',y=.075);fig.tight_layout(rect=(0,.12,1,1));save(fig,'prancha_A')
# velocities from earlier files (read multiindex)
fig,ax=plt.subplots(1,2,figsize=(10,3.6))
for a,fn,fo,ii in [(ax[0],'velocidades_optico.csv','floresta',['NDVI_mean','NBR_mean','NBR2_mean']),(ax[1],'velocidades_radar.csv','savana',['VH_mean','VV_mean'])]:
 z=pd.read_csv('/mnt/data/v91_final/'+fn,header=[0,1],index_col=[0,1,2]);z=z[z.index.get_level_values(1)==fo]; cols=[('-2:-1'),('-1:1'),('1:2'),('2:3')];zz=z.loc[:,[(j,i) for j in cols for i in ii]].dropna();
 for k,i in enumerate(ii):
  y=[zz[(j,i)].median() for j in cols];a.plot(range(4),y,'o-',label=i.replace('_mean',''),color=['#267d9b','#4b8058','#b58a42'][k]);
 a.set_xticks(range(4),['−2→−1','−1→+1','+1→+2','+2→+3']);a.axhline(0,color='#aaa',lw=.8);a.set_title(('Floresta' if fo=='floresta' else 'Savana')+f' · n={len(zz)}');a.set_ylabel('Índice/ano' if fo=='floresta' else 'dB/ano');a.legend(frameon=False);a.grid(axis='y',alpha=.15)
fig.tight_layout();save(fig,'prancha_B')
# separation all selected + DP heatmap
s=pd.read_csv('/mnt/data/v91_analise/separabilidade_grupo.csv');s=s.groupby('formacao_focal').median(numeric_only=True).reindex(fs)
T=pd.read_csv('/mnt/data/v91_final/transformacao.csv');T=T[(T.janela=='-1:1')&(T.cenario=='raw')&(T.subamostra=='all')];print('T',T.shape,T[['cenario','subamostra']].drop_duplicates());
fig,ax=plt.subplots(1,2,figsize=(10,5.8));
for a,mat,title in [(ax[0],s[[i+'_mean' for i in inds]].T.values,'Condição · V−P / DP'),(ax[1],T.pivot(index='indicador',columns='formacao',values='delta_sd_controles').reindex(index=[i+'_mean' for i in inds],columns=fs).values,'Transformação · −1 a +1')]:
 im=a.imshow(mat,cmap='RdBu',vmin=-1.4 if a==ax[0] else -.8,vmax=1.4 if a==ax[0] else .8,aspect='auto');a.set_xticks(range(3),['F','S','H']);a.set_yticks(range(len(inds)),inds);a.set_title(title);a.tick_params(length=0)
 for i in range(mat.shape[0]):
  for j in range(3):a.text(j,i,'—' if np.isnan(mat[i,j]) else f'{mat[i,j]:.2f}',ha='center',va='center',fontsize=9,color='white' if abs(mat[i,j])>(.9 if a==ax[0] else .5) else '#21383c')
fig.tight_layout();save(fig,'condicao_transformacao')
# historical chart
h=pd.read_csv('/mnt/data/v91_final/historico.csv');fig,ax=plt.subplots(1,3,figsize=(10,3.1),sharey=True)
for a,fo,la in zip(ax,fs,labels):
 z=h[(h.formacao_focal==fo)&h.anos_relativos_deteccao.between(-3,3)];
 for var,col,l in [('mb_pasto','#b58a42','Pastagem'),('mb_savana','#4b8058','Savânica'),('mb_herb','#85a593','Herb.-arb.'),('mb_floresta','#267d9b','Florestal')]:a.plot(z.anos_relativos_deteccao,z[var]*100,'o-',color=col,label=l,ms=3)
 a.axvline(0,ls='--',color='#999');a.set_title(la);a.set_ylim(0,100);a.set_xticks(range(-3,4));a.grid(axis='y',alpha=.15)
ax[0].set_ylabel('% cartográfico');fig.legend(*ax[0].get_legend_handles_labels(),loc='lower center',ncol=4,frameon=False);fig.tight_layout(rect=(0,.14,1,1));save(fig,'historico')
# AUC chart from table
z=pd.read_csv('/mnt/data/v91_final/ganho_complementar.csv');print(z.modelo.unique());
fig,ax=plt.subplots(figsize=(9.5,3.5));sel=['NDVI','NDVI+VH','NDVI+VH+NBR2'];
for j,m in enumerate(sel):
 d=z[z.modelo==m].set_index('formacao').reindex(fs);ax.bar(np.arange(3)+(j-1)*.23,d.auc,.21,label=m,color=['#b58a42','#79a69b','#267d9b'][j]);
ax.set_xticks(range(3),labels);ax.set_ylim(.45,1.02);ax.set_ylabel('AUC');ax.axhline(.5,ls='--',lw=.8,color='#999');ax.legend(frameon=False,ncol=3,loc='lower center');ax.grid(axis='y',alpha=.15);fig.tight_layout();save(fig,'ganho')
# geometry/flow illustrative diagrams
from matplotlib.patches import Circle,Rectangle,FancyBboxPatch
fig,ax=plt.subplots(figsize=(10,3.7));ax.set_xlim(0,10);ax.set_ylim(0,3.7);ax.axis('off');rng=np.random.default_rng(42)
for k in range(110):
 x,y=rng.uniform(.1,6.3),rng.uniform(.1,3.6);ax.add_patch(Circle((x,y),rng.uniform(.08,.28),color='#84a78a',alpha=.11))
for x,y,t,c in [(3,1.8,'Focal','#267d9b'),(1,2.8,'P1','#b58a42'),(1,1.1,'P2','#b58a42'),(2,0.5,'P3','#b58a42'),(5,3,'V1','#4b8058'),(5,1.9,'V2','#4b8058'),(5.4,.7,'V3','#4b8058')]:
 if t!='Focal':ax.plot([3,x],[1.8,y],ls='--',lw=.9,color='#9ba9a5')
 ax.add_patch(Circle((x,y),.27,facecolor=c,alpha=.85));ax.text(x,y,t,ha='center',va='center',color='white',fontsize=9,fontweight='bold')
ax.add_patch(Circle((3,1.8),1.45,fill=False,ls=':',lw=1.2,color='#9ba9a5'));ax.text(6.6,3.0,'Seleção local',fontweight='bold',fontsize=13);ax.text(6.6,2.45,'Raio de 50 m · 0,785 ha\nBusca: 0,5–15 km\nPreferência: 5 km\nPureza ≥55%; persistência ≥70%\nAltitude, declividade, chuva\nAté 3 controles por tipo',va='top',linespacing=1.5);save(fig,'pareamento')
fig,ax=plt.subplots(1,4,figsize=(10,2.5));x=np.arange(12); v=.35+.2*np.sin(x*np.pi/6)+.02*x
ax[0].plot(x,v,'o-',color='#267d9b');ax[0].axhline(v.mean(),color='#b58a42',ls='--');ax[0].set_title('Intensidade');ax[0].set_xlabel('Meses');ax[0].set_ylabel('Índice')
for j in [1,2]:
 a=ax[j];grid=rng.random((6,6));a.imshow(grid,cmap='YlGn',vmin=0,vmax=1);a.set_xticks([]);a.set_yticks([]);a.set_title('DP espacial' if j==1 else 'Percentis espaciais');
 if j==2:a.text(2.5,6.1,'P10 · P50 · P90',ha='center',fontsize=9)
ax[3].plot(x,v,'o-',color='#267d9b');p10,p90=np.quantile(v,[.1,.9]);ax[3].axhline(p10,color='#b58a42',ls='--');ax[3].axhline(p90,color='#b58a42',ls='--');ax[3].set_title('Amplitude temporal');ax[3].set_xlabel('Meses');fig.tight_layout();save(fig,'metricas')
