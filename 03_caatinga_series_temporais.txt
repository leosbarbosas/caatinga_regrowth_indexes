// MODULO 3 - Series mensais para R. Execute apos exportar o asset do M2.
var CONFIG = {
  asset: 'projects/ee-leosbarbosas2/assets/caatinga_m2_revisados_teste',
  pasta: 'GEE_exports',
  primeiroAno: 2018, ultimoAno: 2025,
  escala: 20, crs: 'EPSG:6933',
  orbita: 'DESCENDING', // manter geometria de aquisicao comparavel
  orbitaRelativa: null, // opcional; investigar por grupo
  limiteTeste: 0, // 0 = todas; caso contrario limita grupos, nao unidades
  textura: true
};
var amostras = ee.FeatureCollection(CONFIG.asset).filter(ee.Filter.eq('status_planet','aprovado'));
if(CONFIG.limiteTeste > 0) {
  var ids=amostras.aggregate_array('grupo_id').distinct().sort().slice(0,CONFIG.limiteTeste);
  amostras=amostras.filter(ee.Filter.inList('grupo_id',ids));
}
var roi = amostras.geometry(100).bounds(100);
print('Unidades',amostras.size());
print('Grupos',amostras.aggregate_array('grupo_id').distinct().size());
Map.addLayer(amostras,{},'Unidades revisadas');
function addIndices(img){

  // Sentinel-2 SR vem escalado por 10000.
  // Para índices com constantes, como EVI, SAVI e MSAVI,
  // é melhor converter as bandas para reflectância 0-1.
  var refl = img.select([
    'B2',  // blue
    'B3',  // green
    'B4',  // red
    'B5',  // red edge 1
    'B8',  // nir
    'B8A',
    'B11', // swir1
    'B12'  // swir2
  ]).multiply(0.0001);

  var blue  = refl.select('B2');
  var green = refl.select('B3');
  var red   = refl.select('B4');
  var re1   = refl.select('B5');
  var nir   = refl.select('B8');
  var nirNarrow = refl.select('B8A');
  var swir1 = refl.select('B11');
  var swir2 = refl.select('B12');

  var ndvi = nir.subtract(red)
    .divide(nir.add(red))
    .rename('NDVI');

  var evi = nir.subtract(red).multiply(2.5)
    .divide(
      nir.add(red.multiply(6))
        .subtract(blue.multiply(7.5))
        .add(1)
    )
    .rename('EVI');

  // EVI2: versão sem banda azul, frequentemente mais estável.
  var evi2 = nir.subtract(red).multiply(2.5)
    .divide(
      nir.add(red.multiply(2.4)).add(1)
    )
    .rename('EVI2');

  var savi = nir.subtract(red).multiply(1.5)
    .divide(nir.add(red).add(0.5))
    .rename('SAVI');

  // MSAVI: útil em vegetação esparsa, reduz efeito do solo.
var radicando = nir.multiply(2)
  .add(1)
  .pow(2)
  .subtract(
    nir.subtract(red).multiply(8)
  )
  .max(0);

var msavi = nir.multiply(2)
  .add(1)
  .subtract(radicando.sqrt())
  .divide(2)
  .rename('MSAVI');
  
  
  var ndmi = nir.subtract(swir1)
    .divide(nir.add(swir1))
    .rename('NDMI');

  var nbr = nir.subtract(swir2)
    .divide(nir.add(swir2))
    .rename('NBR');

  // NBR2 usa SWIR1 e SWIR2; pode ajudar com umidade, vegetação seca e material não verde.
  var nbr2 = swir1.subtract(swir2)
    .divide(swir1.add(swir2))
    .rename('NBR2');

  // NDRE: red-edge. Pode responder a estrutura/atividade vegetativa melhor que NDVI em alguns casos.
var ndre = nirNarrow
  .subtract(re1)
  .divide(nirNarrow.add(re1))
  .rename('NDRE');

  // NIRv: NDVI * NIR reflectância.
  // Proxy simples de produtividade/fotossíntese relativa.
  var nirv = ndvi.multiply(nir)
    .rename('NIRv');

  // BSI: Bare Soil Index.
  // Proxy simples de solo exposto.
  var bsi = swir1.add(red)
    .subtract(nir.add(blue))
    .divide(
      swir1.add(red).add(nir).add(blue)
    )
    .rename('BSI');

  return img.addBands([
    ndvi,
    evi,
    evi2,
    savi,
    msavi,
    ndmi,
    nbr,
    nbr2,
    ndre,
    nirv,
    bsi
  ]);
}


function addSAR(img) {

  var vvDb = img.select('VV');
  var vhDb = img.select('VH');

  var vvLin = ee.Image(10)
    .pow(vvDb.divide(10));

  var vhLin = ee.Image(10)
    .pow(vhDb.divide(10));

  var vhVvRatio = vhLin
    .divide(vvLin)
    .rename('VH_VV_ratio');

  var vhMinusVv = vhDb
    .subtract(vvDb)
    .rename('VH_minus_VV');

  var rvi = vhLin.multiply(4)
    .divide(vvLin.add(vhLin))
    .rename('RVI');

  return img.addBands([
    vhVvRatio,
    vhMinusVv,
    rvi
  ]);
}

function maskS2(img) {

  var scl = img.select('SCL');

  var mask = scl.neq(0)
    .and(scl.neq(1))
    .and(scl.neq(3))
    .and(scl.neq(8))
    .and(scl.neq(9))
    .and(scl.neq(10))
    .and(scl.neq(11));

  return img.updateMask(mask)
    .copyProperties(
      img,
      ['system:time_start']
    );
}



var opticalBands=['NDVI','EVI','EVI2','SAVI','MSAVI','NDMI','NBR','NBR2','NDRE','NIRv','BSI'];
var sarBaseBands=['VV','VH','VH_VV_ratio','VH_minus_VV','RVI'];
var sarBands=sarBaseBands.concat(CONFIG.textura ? ['VH_spatial_sd','RVI_spatial_sd']:[]);
var rainBands=['P_month','P_15d','P_30d','P_60d','P_90d'];
var obsBands=['n_obs_s2','n_obs_s1','frac_valida_s2','frac_valida_s1'];
var start=ee.Date.fromYMD(CONFIG.primeiroAno,1,1);
var end=ee.Date.fromYMD(CONFIG.ultimoAno+1,1,1);
var s2=ee.ImageCollection('COPERNICUS/S2_SR_HARMONIZED').filterBounds(roi).filterDate(start,end)
  .filter(ee.Filter.lt('CLOUDY_PIXEL_PERCENTAGE',60)).map(maskS2).map(addIndices);
var s1=ee.ImageCollection('COPERNICUS/S1_GRD').filterBounds(roi).filterDate(start,end)
  .filter(ee.Filter.eq('instrumentMode','IW'))
  .filter(ee.Filter.listContains('transmitterReceiverPolarisation','VV'))
  .filter(ee.Filter.listContains('transmitterReceiverPolarisation','VH'))
  .filter(ee.Filter.eq('orbitProperties_pass',CONFIG.orbita));
if(CONFIG.orbitaRelativa !== null) s1=s1.filter(ee.Filter.eq('relativeOrbitNumber_start',CONFIG.orbitaRelativa));
s1=s1.map(addSAR);
var chirps=ee.ImageCollection('UCSB-CHG/CHIRPS/DAILY');
function vazio(bands){return ee.Image.constant(ee.List.repeat(0,bands.length)).rename(bands).toFloat().updateMask(ee.Image(0));}
function mediana(col,bands){return col.select(bands).merge(ee.ImageCollection.fromImages([vazio(bands)])).median();}
function contagem(col,band,nome){return col.select([band]).merge(ee.ImageCollection.fromImages([vazio([band])])).count().unmask(0,false).rename(nome);}
function chuva(ini,fim,nome){
  var col=chirps.filterDate(ini,fim);
  // nao confundir chuva ausente com zero; exige todos os dias.
  return ee.Image(ee.Algorithms.If(col.size().eq(fim.difference(ini,'day')),col.sum().rename(nome),vazio([nome])));
}
function mes(ini){
  ini=ee.Date(ini); var fim=ini.advance(1,'month');
  var o=s2.filterDate(ini,fim), r=s1.filterDate(ini,fim);
  var opt=mediana(o,opticalBands);
  var sar=mediana(r,sarBaseBands).setDefaultProjection(CONFIG.crs,null,CONFIG.escala);
  if(CONFIG.textura){
    var kernel=ee.Kernel.square({radius:1,units:'pixels'});
    sar=sar.addBands(sar.select('VH').reduceNeighborhood({reducer:ee.Reducer.stdDev(),kernel:kernel}).rename('VH_spatial_sd'))
      .addBands(sar.select('RVI').reduceNeighborhood({reducer:ee.Reducer.stdDev(),kernel:kernel}).rename('RVI_spatial_sd'));
  }
  var n2=contagem(o,'NDVI','n_obs_s2'), n1=contagem(r,'VV','n_obs_s1');
  var imagem=opt.addBands(sar).addBands(n2).addBands(n1)
    .addBands(n2.gt(0).rename('frac_valida_s2')).addBands(n1.gt(0).rename('frac_valida_s1'));
  // CHIRPS separado, na grade nativa (~5 km); evita pseudo-resolucao de 20 m.
  var rain=chuva(ini,fim,'P_month');
  [15,30,60,90].forEach(function(d){rain=rain.addBands(chuva(fim.advance(-d,'day'),fim,'P_'+d+'d'));});
  var stats=imagem.reduceRegions({collection:amostras,reducer:ee.Reducer.mean().combine({reducer2:ee.Reducer.stdDev(),sharedInputs:true}),scale:CONFIG.escala,crs:CONFIG.crs,tileScale:4});
  // Chuva no centro: valor da celula CHIRPS, nao medida local de campo.
  return stats.map(function(f){
    var p=rain.reduceRegion({reducer:ee.Reducer.first(),geometry:f.geometry().centroid(1),crs:chirps.first().projection(),scale:5566,maxPixels:100});
    var coorte=ee.Number(f.get('ano_inicio_vs'));
    return f.set(p).set({year:ini.get('year'),month:ini.get('month'),date:ini.format('yyyy-MM-dd'),
      anos_relativos_coorte:ee.Number(ini.get('year')).subtract(coorte),
      n_images_month:o.size(),n_images_sar_month:r.size()}).setGeometry(null);
  });
}
var atributos=['grupo_id','unidade_id','unidade_tipo','rank_controle','formacao','formacao_codigo','estrato_focal','ano_inicio_vs','idade_vs_cartografica','pureza_focal','pureza_controle','persistencia_controle','confianca_focal','distancia_focal_m','score_pareamento','longitude','latitude','raio_m','status_planet','observacao_planet','year','month','date','anos_relativos_coorte','n_images_month','n_images_sar_month'];
var colunas=atributos.concat(rainBands);
opticalBands.concat(sarBands,obsBands).forEach(function(b){colunas.push(b+'_mean',b+'_stdDev');});
// Uma tarefa por ano: menor grafo e possibilidade de repetir somente o ano falho.
for(var y=CONFIG.primeiroAno;y<=CONFIG.ultimoAno;y++){
  var tabela=ee.FeatureCollection(ee.List.sequence(1,12).map(function(m){return mes(ee.Date.fromYMD(y,m,1));})).flatten();
  Export.table.toDrive({collection:tabela,description:'caatinga_m3_mensal_'+y+(CONFIG.asset.slice(-6)==='_teste'?'_teste':''),folder:CONFIG.pasta,fileFormat:'CSV',selectors:colunas});
}
