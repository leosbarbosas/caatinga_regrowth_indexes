// APRENDENDO COM O PIXEL — V10 | CONFIGURACAO COMUM
// Ajustar ROOT e CAMPANHA igualmente nos dois scripts. Usar nova tag para novo sorteio.
var ROOT_V10 = 'projects/ee-leosbarbosas2/assets/';
var CAMPANHA = 'atlas_v10';
var PASTA_DRIVE = 'GEE_exports';
var TAM_LOTE = 21;
// Code Editor: as tarefas sao criadas automaticamente, mas precisam de Run na aba Tasks.
function existe(id) { try { return !!ee.data.getAsset(id); } catch(e) { return false; } }
function exigir(id) { if (!existe(id)) throw new Error('Asset ausente/inacessivel: '+id+'; confira Tasks e permissoes.'); }
var ID_BASE=ROOT_V10+'caatinga_m1a_base_'+CAMPANHA;
var ID_ROI=ROOT_V10+'caatinga_m1a_roi_'+CAMPANHA;
var ID_FOCAIS=ROOT_V10+'caatinga_m1b_focais_'+CAMPANHA;
var ID_GRUPOS=ROOT_V10+'caatinga_m1_candidatos_'+CAMPANHA;
function bibliotecaMapBiomas(){
var exports={};
var anoInicialMapBiomas = 1987;
var anoFinalMapBiomas = 2025;

var anoInicialMonitoramento = 2018;
var anoFinalMonitoramento = 2025;

// ============================================================
// MAPBIOMAS COLECAO 11 - 30 M
// Base para trajetorias historicas
// ============================================================

var lulc30 = ee.Image(
  'projects/mapbiomas-public/assets/brazil/lulc/' +
  'collection11/mapbiomas_brazil_collection11_coverage_v3'
);

// Produto anual de desmatamento e vegetacao secundaria.
//
// Codigos:
// 0 = sem dado
// 1 = antropico
// 2 = vegetacao primaria
// 3 = vegetacao secundaria
// 4 = supressao de vegetacao primaria
// 5 = inicio/recuperacao para vegetacao secundaria
// 6 = supressao de vegetacao secundaria
// 7 = outras transicoes

var dinamicaVS = ee.Image(
  'projects/mapbiomas-public/assets/brazil/lulc/' +
  'collection11/' +
  'mapbiomas_brazil_collection11_' +
  'deforestation_secondary_vegetation_v5'
);

// ============================================================
// FUNCOES DE FILTRO ESPACIAL
// ============================================================

function filtrarManchas(mask, minimoPixels) {

  mask = ee.Image(mask)
    .unmask(0)
    .gt(0);

  var conectados = mask
    .selfMask()
    .connectedPixelCount({
      maxSize: minimoPixels,
      eightConnected: true
    });

  return mask
    .updateMask(
      conectados.gte(minimoPixels)
    )
    .unmask(0)
    .rename('mask');
}

function removerBorda(mask, raioMetros) {

  mask = ee.Image(mask)
    .unmask(0)
    .gt(0);

  return mask
    .focal_min({
      radius: raioMetros,
      units: 'meters',
      kernelType: 'circle'
    })
    .gt(0)
    .unmask(0)
    .rename('mask');
}



function classeAno(ano) {
  ano = ee.Number(ano);

  var banda = ee.String('classification_')
    .cat(ano.format('%d'));

  return lulc30
    .select(banda)
    .rename('classe');
}

function dinamicaAno(ano) {
  ano = ee.Number(ano);

  var banda = ee.String('classification_')
    .cat(ano.format('%d'));

  return dinamicaVS
    .select(banda)
    .rename('dinamica_vs');
}

function florestaAno(ano) {
  return classeAno(ano)
    .eq(3)
    .rename('presenca');
}

function savanaAno(ano) {
  return classeAno(ano)
    .eq(4)
    .rename('presenca');
}

function campestreAno(ano) {
  return classeAno(ano)
    .eq(12)
    .rename('presenca');
}

function herbaceoArbustivaAno(ano) {
  return classeAno(ano)
    .eq(77)
    .rename('presenca');
}

function pastagemAno(ano) {
  return classeAno(ano)
    .eq(15)
    .rename('presenca');
}

function vegetacaoNativaAno(ano) {
  var classe = classeAno(ano);

  return classe.eq(3)
    .or(classe.eq(4))
    .or(classe.eq(12))
    .or(classe.eq(77))
    .rename('presenca');
}

function antropicoAno(ano) {
  return dinamicaAno(ano)
    .eq(1)
    .rename('presenca');
}

function secundariaAno(ano) {
  var dinamica = dinamicaAno(ano);

  return dinamica.eq(3)
    .or(dinamica.eq(5))
    .rename('presenca');
}

function primariaAno(ano) {
  return dinamicaAno(ano)
    .eq(2)
    .rename('presenca');
}


// funçao de persisntecia
function persistenciaMascara(anos, funcaoMascara) {

  var imagens = ee.ImageCollection.fromImages(
    anos.map(function(ano) {

      var mascaraAno = funcaoMascara(ano);

      return mascaraAno
        .unmask(0)
        .rename('presenca')
        .toByte();
    })
  );

  return imagens
    .mean().setDefaultProjection(lulc30.select(0).projection())
    .rename('proporcao_persistencia');
}


// Anos referencia

var anosReferencia = ee.List.sequence(
  2000,
  anoFinalMapBiomas
);

var propPastagem = persistenciaMascara(
  anosReferencia,
  pastagemAno
);

var propFloresta = persistenciaMascara(
  anosReferencia,
  florestaAno
);

var propSavana = persistenciaMascara(
  anosReferencia,
  savanaAno
);

var propHerbArb = persistenciaMascara(
  anosReferencia,
  herbaceoArbustivaAno
);

var coberturaFinal = classeAno(
  anoFinalMapBiomas
);

// Imagem-base para preservar projeção e resolução do MapBiomas.
var baseMapBiomas = coberturaFinal
  .multiply(0)
  .rename('base')
  .toByte();
  
var primariaFinal = primariaAno(
  anoFinalMapBiomas
);

var pastagemFinal = coberturaFinal.eq(15);
var florestaFinal = coberturaFinal.eq(3);
var savanaFinal = coberturaFinal.eq(4);
var herbArbFinal = coberturaFinal.eq(77);

var pastagemPersistente = propPastagem
  .gte(0.90)
  .and(pastagemFinal);

var florestaEstavel = propFloresta
  .gte(0.90)
  .and(florestaFinal)
  .and(primariaFinal);

var savanaEstavel = propSavana
  .gte(0.90)
  .and(savanaFinal)
  .and(primariaFinal);

var herbArbEstavel = propHerbArb
  .gte(0.90)
  .and(herbArbFinal)
  .and(primariaFinal);



// ============================================================
// ANO DE ESTABELECIMENTO DA VEGETACAO SECUNDARIA
// ============================================================

var anosVS = ee.List.sequence(
  anoInicialMapBiomas,
  anoFinalMapBiomas
);

var candidatosAnoRecuperacao =
  ee.ImageCollection.fromImages(
    anosVS.map(function(ano) {

      ano = ee.Number(ano);

      var recuperacao = dinamicaAno(ano)
        .eq(5);

    return coberturaFinal
  .multiply(0)
  .add(ano)
  .toInt16()
  .updateMask(recuperacao)
  .rename('ano_inicio_vs');
    })
  );

// Último evento de recuperação registrado.
var anoInicioVS = candidatosAnoRecuperacao
  .max().setDefaultProjection(lulc30.select(0).projection())
  .rename('ano_inicio_vs')
  .toInt16();

var secundariaFinal = secundariaAno(
  anoFinalMapBiomas
);

// Mantém apenas pixels que permanecem como VS no ano final.
anoInicioVS = anoInicioVS
  .updateMask(secundariaFinal);

// Idade cartográfica da trajetória atual.
var idadeVSCartografica = coberturaFinal
  .multiply(0)
  .add(anoFinalMapBiomas + 1)
  .subtract(anoInicioVS)
  .rename('idade_vs_cartografica')
  .toInt16();

var anosClasseAnterior = ee.List.sequence(
  anoInicialMapBiomas + 1,
  anoFinalMapBiomas
);

var classeAnteriorVSAtual =
  ee.ImageCollection.fromImages(
    anosClasseAnterior.map(function(ano) {

      ano = ee.Number(ano);

      var correspondeAoInicio = anoInicioVS
        .eq(ano);

      return classeAno(ano.subtract(1))
        .updateMask(correspondeAoInicio)
        .rename('classe_anterior_vs');
    })
  )
  .mosaic().setDefaultProjection(lulc30.select(0).projection())
  .rename('classe_anterior_vs');



// Continuidade da VS desde o ultimo evento (inclusive).
var continuidadeVS = ee.ImageCollection.fromImages(anosVS.map(function(y) {
  y=ee.Number(y); return secundariaAno(y).unmask(0).or(anoInicioVS.gt(y)).rename("ok");
})).min().setDefaultProjection(lulc30.select(0).projection()).updateMask(anoInicioVS.mask());
exports.anoInicialMapBiomas = anoInicialMapBiomas;
exports.anoFinalMapBiomas = anoFinalMapBiomas;
exports.lulc30 = lulc30;
exports.classeAno = classeAno;
exports.dinamicaAno = dinamicaAno;
exports.secundariaAno = secundariaAno;
exports.primariaAno = primariaAno;
exports.vegetacaoNativaAno = vegetacaoNativaAno;
exports.persistenciaMascara = persistenciaMascara;
exports.baseMapBiomas = baseMapBiomas;
exports.secundariaFinal = secundariaFinal;
exports.anoInicioVS = anoInicioVS;
exports.idadeVSCartografica = idadeVSCartografica;
exports.classeAnteriorVSAtual = classeAnteriorVSAtual;
exports.florestaFinal = florestaFinal;
exports.savanaFinal = savanaFinal;
exports.herbArbFinal = herbArbFinal;
exports.pastagemPersistente = pastagemPersistente;
exports.florestaEstavel = florestaEstavel;
exports.savanaEstavel = savanaEstavel;
exports.herbArbEstavel = herbArbEstavel;
exports.filtrarManchas = filtrarManchas;
exports.removerBorda = removerBorda;
exports.continuidadeVS = continuidadeVS;

return exports;
}
// 02: consolidacao dos lotes + exportacoes mensais e anuais.
// Execute apenas quando todos os lotes de 01 estiverem concluidos.
var DIAGNOSTICO=true; // false para gerar automaticamente as 10 tarefas anuais e complementos
var MES_TESTE='2026-11-01';
var EXPORTAR_PALSAR=true;
exigir(ID_FOCAIS);
var focaisV10=ee.FeatureCollection(ID_FOCAIS);
var nFocaisV10=focaisV10.size().getInfo();
if(nFocaisV10===0)throw new Error('Nenhuma focal.');
var unidadesV10=ee.FeatureCollection([]);
for(var i=0;i<nFocaisV10;i+=TAM_LOTE){var id=ID_GRUPOS+'_lote_'+i;exigir(id);unidadesV10=unidadesV10.merge(ee.FeatureCollection(id));}
var foc=unidadesV10.filter(ee.Filter.eq('unidade_tipo','focal_recuperacao'));
var auditoria=ee.Dictionary({n:unidadesV10.size(),ids:unidadesV10.aggregate_count_distinct('unidade_id'),focais:foc.size(),grupos:unidadesV10.aggregate_count_distinct('grupo_id'),focais_ids:foc.aggregate_count_distinct('grupo_id'),faltantes:focaisV10.filter(ee.Filter.inList('grupo_id',foc.aggregate_array('grupo_id')).not()).size(),estratos:foc.aggregate_histogram('estrato_focal'),completude:foc.aggregate_histogram('grupo_completo')}).getInfo();
print('Auditoria dos lotes',auditoria);
if(auditoria.n!==auditoria.ids || auditoria.focais!==nFocaisV10 || auditoria.grupos!==nFocaisV10 || auditoria.focais_ids!==nFocaisV10 || auditoria.faltantes!==0) throw new Error('Lotes incompletos/duplicados. Corrija antes de exportar.');
// Grupos com menos de 3 controles sao preservados, sinalizados e filtrados no R por suporte.
// Exporta asset final apenas se ainda nao existir. As tabelas leem diretamente a uniao verificada;
// nao precisam aguardar a materializacao do asset final.
if(!DIAGNOSTICO&&!existe(ID_GRUPOS))Export.table.toAsset({collection:unidadesV10,description:'V10_unidades_consolidadas',assetId:ID_GRUPOS});

(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Extracao mensal V10, jan/2017 a nov/2026. Diagnostico antes da producao; valores ausentes permanecem mascarados. Media/DP/percentis de pixels nao equivalem a atributos ecologicos.
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// MODULO 3 - Banco de trajetorias observadas
var CONFIG = {

  asset: ID_GRUPOS,
  pasta: PASTA_DRIVE,

  // Serie temporal completa
  primeiroAno: 2017,
  ultimoAno: 2026,
  ultimoMes: 11, // novembro inclusive; dezembro incompleto fica fora

  escala: 20,
  crs: 'EPSG:3857',

  // Sentinel-1
  orbita: 'DESCENDING',
  orbitaRelativa: null,

  // Todas as unidades
  limiteTeste: DIAGNOSTICO ? 6 : 0,

  textura: false,

  // Producao, nao diagnostico
  modoDiagnostico: DIAGNOSTICO, // teste inicial; false para producao
  mesDiagnostico: MES_TESTE,

  // Uma tarefa por ano
  exportacaoUnica: false, // anual por seguranca; true = uma tarefa

  // Todos os grupos
  inicioGrupo: 0,
  tamanhoLoteGrupos: 0,

  tagSaida: CAMPANHA, // nova extracao, campanha V10
  somenteComplementos: false, // manter false: banco completo
  percentisEspaciais: true,
  texturaOptica: false,
  texturaCompleta: false, // texturas desativadas nesta versao
  percentisCompletos: true, // todos os 12 indices
  anosPorTarefa: 1 // 1 = anual; 2 ou 3 = lotes de anos
};




var PROJ = ee.Projection(CONFIG.crs).atScale(CONFIG.escala);
print('Projecao de processamento', PROJ);
var amostras = unidadesV10;
if(CONFIG.tamanhoLoteGrupos > 0) {
  var loteIds=amostras.aggregate_array('grupo_id').distinct().sort().slice(CONFIG.inicioGrupo, CONFIG.inicioGrupo+CONFIG.tamanhoLoteGrupos);
  amostras=amostras.filter(ee.Filter.inList('grupo_id',loteIds));
}
if(CONFIG.limiteTeste > 0) {
  var ids=amostras.aggregate_array('grupo_id').distinct().sort().slice(0,CONFIG.limiteTeste);
  amostras=amostras.filter(ee.Filter.inList('grupo_id',ids));
}
var roi = amostras.geometry(10);
print('Unidades',amostras.size());
print('Grupos',amostras.aggregate_array('grupo_id').distinct().size());
Map.addLayer(amostras,{},'Unidades');
print('Focais por formacao', amostras.filter(ee.Filter.eq('unidade_tipo','focal_recuperacao')).aggregate_histogram('formacao'));
function addIndices(img){

  // Sentinel-2 SR vem escalado por 10000.
  // Para índices com constantes, como EVI, SAVI e MSAVI,
  // é melhor converter as bandas para reflectância 0-1.
  var refl = img.select([
    'B2',  // blue
    'B3',  // green
    'B4',  // red
    'B5',  // red edge 1
    'B6',  // red edge 2 (740 nm)
    'B8',  // nir
    'B8A',
    'B11', // swir1
    'B12'  // swir2
  ]).multiply(0.0001);

  var blue  = refl.select('B2');
  var green = refl.select('B3');
  var red   = refl.select('B4');
  var re1   = refl.select('B5');
  var re2 = refl.select('B6');
  var nir   = refl.select('B8');
  var nirNarrow = refl.select('B8A');
  var swir1 = refl.select('B11');
  var swir2 = refl.select('B12');

  var ndvi = nir.subtract(red)
    .divide(nir.add(red))
    .rename('NDVI');

  var denEVI=nir.add(red.multiply(6)).subtract(blue.multiply(7.5)).add(1);
  var evi=nir.subtract(red).multiply(2.5).divide(denEVI).updateMask(denEVI.gt(0.05)).rename('EVI');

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

  // PSRI: resposta de pigmentos/senescencia; nao mede madeira ou NPV.
  var psri = red.subtract(blue).divide(re2).updateMask(re2.gt(0.005)).rename('PSRI');
  // MTCI: resposta red-edge; denominador pequeno torna o indice instavel.
  var den = re1.subtract(red);
  var mtci = re2.subtract(re1).divide(den).updateMask(den.gt(0.005)).rename('MTCI');
  return img.addBands(refl.rename(["REF_B2","REF_B3","REF_B4","REF_B5","REF_B6","REF_B8","REF_B8A","REF_B11","REF_B12"])).addBands([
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
    bsi, psri, mtci
  ]).toFloat();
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

  var valid=vvDb.mask().and(vhDb.mask());
  var doy=vvDb.multiply(0).add(ee.Date(img.get('system:time_start')).getRelative('day','year')).add(1).rename('doy_s1').updateMask(valid);
  var orbit=vvDb.multiply(0).add(ee.Number(img.get('relativeOrbitNumber_start'))).rename('orbit_s1').updateMask(valid);
  return img.addBands([vhVvRatio,vhMinusVv,rvi,doy,orbit]).toFloat();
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



var opticalBands=['NDVI','EVI','SAVI','NDMI','NBR','NBR2','NDRE','BSI','PSRI'];
var sarBaseBands=['VV','VH','RVI','angle'];
var optIndices=['NDVI','EVI','SAVI','NDMI','NBR','NBR2','NDRE','BSI','PSRI'];
var sarIndices=['VV','VH','RVI'];
var optTextureIndices=[];
var sarTextureIndices=[];
var optTextBands=optTextureIndices.map(function(b){return b+'_spatial_sd';});
var sarBands=sarBaseBands.concat(sarTextureIndices.map(function(b){return b+'_spatial_sd';}));
var percentilBands=optIndices.concat(sarIndices);
var validIndices=optIndices.concat(sarIndices,optTextBands,sarTextureIndices.map(function(b){return b+'_spatial_sd';}));
var validBands=validIndices.map(function(b){return 'valid_'+b;});
var aqBands=['doy_s1_med','doy_s1_min','doy_s1_max','orbit_s1_min','orbit_s1_max','orbit_s1_n_distintas'];
var complementBands=['REF_B6','PSRI','MTCI','angle'].concat(optTextBands);
var rainBands=['P_month','P_15d','P_30d','P_60d','P_90d','P_pre30d','P_pre60d','P_pre90d'];
var obsBands=['n_obs_s2','n_obs_s1','frac_valida_s2','frac_valida_s1'];
var start=ee.Date.fromYMD(CONFIG.primeiroAno,1,1);
// O fim e exclusivo: 01/12/2026 para a configuracao padrao.
var end=ee.Date.fromYMD(CONFIG.ultimoAno,CONFIG.ultimoMes,1).advance(1,'month');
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
// Diagnostico de ingestao: datas maximas sobre ROI (S1/S2) e globais (CHIRPS).
// Nao garantem cobertura de cada unidade; confira as mascaras no CSV.
function ultimaData(c){return ee.Algorithms.If(c.size().gt(0),ee.Date(c.aggregate_max('system:time_start')).format('yyyy-MM-dd'),'sem cenas');}
print('Fim exclusivo da serie',end.format('yyyy-MM-dd'));
print('Ultima cena S2 filtrada',ultimaData(s2));
print('Ultima cena S1 filtrada',ultimaData(s1));
print('Ultimo dia CHIRPS global',ultimaData(chirps.filterDate(start,end)));
var PROJ_CHIRPS = ee.Image(chirps.first()).select('precipitation').projection();
// Imagens vazias totalmente mascaradas: nunca introduzem zeros na mediana.
function vazio(bands) {
  return ee.Image.constant(ee.List.repeat(0, bands.length))
    .rename(bands).toFloat().updateMask(ee.Image(0));
}
function colecaoHomogenea(col, bands) {
  return col.select(bands).map(function(img) {
    return ee.Image(img).toFloat();
  }).merge(ee.ImageCollection.fromImages([vazio(bands)]));
}
function mediana(col, bands) {
  return colecaoHomogenea(col, bands).median().toFloat();
}
function contagem(col, band, nome) {
  return colecaoHomogenea(col, [band]).count()
    .unmask(0, false).rename(nome).toFloat();
}
function chuva(ini, fim, nome) {
  var col = chirps.filterDate(ini, fim);
  var expected=fim.difference(ini,'day');
  var days=colecaoHomogenea(col,['precipitation']).count().unmask(0,false).rename(nome+'_dias_validos').setDefaultProjection(PROJ_CHIRPS);
  var total=ee.Image(ee.Algorithms.If(col.size().eq(expected),col.sum().rename(nome),vazio([nome]))).setDefaultProjection(PROJ_CHIRPS).updateMask(days.eq(expected));
  return total.addBands(days).addBands(ee.Image.constant(expected).rename(nome+'_dias_esperados')).toFloat().setDefaultProjection(PROJ_CHIRPS);
}
function mes(ini){
  ini=ee.Date(ini); var fim=ini.advance(1,'month');
  var o=s2.filterDate(ini,fim), r=s1.filterDate(ini,fim);
  var opt=mediana(o,opticalBands).setDefaultProjection(PROJ);
  var sar=mediana(r,sarBaseBands).setDefaultProjection(PROJ);
  var acq=colecaoHomogenea(r,['doy_s1','orbit_s1']);
  var acqImg=acq.select('doy_s1').median().rename('doy_s1_med')
    .addBands(acq.select('doy_s1').min().rename('doy_s1_min'))
    .addBands(acq.select('doy_s1').max().rename('doy_s1_max'))
    .addBands(acq.select('orbit_s1').min().rename('orbit_s1_min'))
    .addBands(acq.select('orbit_s1').max().rename('orbit_s1_max'))
    .addBands(acq.select('orbit_s1').reduce(ee.Reducer.countDistinct()).rename('orbit_s1_n_distintas'))
    .toFloat().setDefaultProjection(PROJ);
  var n2=contagem(o,'NDVI','n_obs_s2'), n1=contagem(r,'VV','n_obs_s1');
  var imagem=opt.addBands(sar).addBands(n2).addBands(n1)
    .addBands(n2.gt(0).rename('frac_valida_s2')).addBands(n1.gt(0).rename('frac_valida_s1'));
  validIndices.forEach(function(b){imagem=imagem.addBands(imagem.select(b).mask().unmask(0,false).rename('valid_'+b));});
  imagem=imagem.addBands(acqImg);
  // CHIRPS separado, na grade nativa (~5 km); evita pseudo-resolucao de 20 m.
  var rain=chuva(ini,fim,'P_month');
  [15,30,60,90].forEach(function(d){rain=rain.addBands(chuva(fim.advance(-d,'day'),fim,'P_'+d+'d'));});
  [30,60,90].forEach(function(d){rain=rain.addBands(chuva(ini.advance(-d,'day'),ini,'P_pre'+d+'d'));});
  var stats=imagem.select(CONFIG.somenteComplementos ? complementBands : opticalBands.concat(optTextBands,sarBands,obsBands,validBands,aqBands)).reduceRegions({collection:amostras,reducer:ee.Reducer.mean().combine({reducer2:ee.Reducer.stdDev(),sharedInputs:true}),crs:PROJ,tileScale:4});
  if(CONFIG.percentisEspaciais){
    stats=imagem.select(percentilBands).reduceRegions({collection:stats,
      reducer:ee.Reducer.percentile([10,50,90]).combine({reducer2:ee.Reducer.count(),sharedInputs:true}),crs:PROJ,tileScale:4});
  }
  // Extremos da geometria realmente observada dentro da unidade.
  stats=acqImg.select(['doy_s1_min','doy_s1_max','orbit_s1_min','orbit_s1_max']).reduceRegions({collection:stats,reducer:ee.Reducer.minMax(),crs:PROJ,tileScale:4});
  // Chuva no centro: valor da celula CHIRPS, nao medida local de campo.
  return stats.map(function(f){
    var p=CONFIG.somenteComplementos ? ee.Dictionary({}) : rain.reduceRegion({reducer:ee.Reducer.first(),geometry:f.geometry().centroid(1),crs:PROJ_CHIRPS,maxPixels:100});
    // Idade atribuida a FOCAL do grupo (inclusive nas linhas de controle).
    // Antes da deteccao: idade ausente; anos relativos permanecem negativos.
    var anoDeteccao=ee.Number(f.get('ano_inicio_vs'));
    var relativo=ee.Number(ini.get('year')).subtract(anoDeteccao);
    return f.set(p).set({year:ini.get('year'),month:ini.get('month'),date:ini.format('yyyy-MM-dd'),
      anos_relativos_coorte:ee.Number(ini.get('year')).subtract(anoDeteccao),
      ano_deteccao_vs:anoDeteccao,idade_regeneracao_mapbiomas:ee.Algorithms.If(relativo.gte(0),relativo,null),ano_parcial:ee.Number(ini.get('year')).eq(CONFIG.ultimoAno).and(ee.Number(CONFIG.ultimoMes).lt(12)),anos_relativos_deteccao:ee.Number(ini.get('year')).subtract(anoDeteccao),
      n_images_month:o.size(),n_images_sar_month:r.size()}).setGeometry(null);
  });
}
var atributos=['campanha_amostral','local_id','grupo_completo','n_pastos','n_vegetacoes','formacao_focal','celula_amostral','tag_base','tag_grupos','altitude_m','declividade_graus','chuva_media_anual_mm','diferenca_altitude_m','diferenca_declividade_graus','diferenca_chuva_mm','classe_anterior_vs','idade_buffer_sd','score_selecao_focal','grupo_id','unidade_id','unidade_tipo','rank_controle','formacao','formacao_codigo','estrato_focal','ano_inicio_vs','idade_vs_cartografica','pureza_focal','pureza_controle','persistencia_controle','confianca_focal','distancia_focal_m','score_pareamento','longitude','latitude','raio_m','status_planet','observacao_planet','status_curadoria','observacao_curadoria','fonte_curadoria','janela_curadoria','year','month','date','anos_relativos_coorte','ano_deteccao_vs','idade_regeneracao_mapbiomas','ano_parcial','anos_relativos_deteccao','n_images_month','n_images_sar_month'];
var colunas=CONFIG.somenteComplementos ? ['grupo_id','unidade_id','year','month','date'] : atributos.concat(rainBands);
if(!CONFIG.somenteComplementos)rainBands.forEach(function(b){colunas.push(b+'_dias_validos',b+'_dias_esperados');});
(CONFIG.somenteComplementos ? complementBands : opticalBands.concat(optTextBands,sarBands,obsBands,validBands,aqBands)).forEach(function(b){colunas.push(b+'_mean',b+'_stdDev');});
['doy_s1_min','doy_s1_max','orbit_s1_min','orbit_s1_max'].forEach(function(b){colunas.push(b+'_min',b+'_max');});
if(CONFIG.percentisEspaciais) percentilBands.forEach(function(b){colunas.push(b+'_p10',b+'_p50',b+'_p90',b+'_count');});
// ============================================================
// EXPORTACAO: diagnostico mensal, CSV unico ou arquivos anuais.
// ============================================================
var sufixo = '_' + CONFIG.tagSaida + (CONFIG.orbitaRelativa!==null ? '_orbita_'+CONFIG.orbitaRelativa : '') + (CONFIG.somenteComplementos ? '_complementos' : '_completo') + (CONFIG.tamanhoLoteGrupos > 0 ? '_lote_'+CONFIG.inicioGrupo : '') + (CONFIG.limiteTeste>0?'_teste':'');
function exportar(tabela, nome) {
  Export.table.toDrive({
    collection: tabela, description: nome, folder: CONFIG.pasta,
    fileNamePrefix: nome, fileFormat: 'CSV', selectors: colunas
  });
}
function exportarPeriodo(anoInicial, anoFinal) {
  var inicio = ee.Date.fromYMD(anoInicial, 1, 1);
  // Ultimo ano pode ser parcial; gera somente meses completos solicitados.
  var nMeses = (anoFinal - anoInicial) * 12 + (anoFinal===CONFIG.ultimoAno ? CONFIG.ultimoMes : 12);
  var tabela = ee.FeatureCollection(ee.List.sequence(0, nMeses - 1)
    .map(function(m) { return mes(inicio.advance(ee.Number(m), 'month')); })).flatten();
  exportar(tabela, 'caatinga_m3_mensal_' + anoInicial + '_' + anoFinal + sufixo);
}
if (CONFIG.modoDiagnostico) {
  exportar(mes(ee.Date(CONFIG.mesDiagnostico)), 'caatinga_m3_diagnostico_' + CONFIG.mesDiagnostico.slice(0,7).replace('-', '_') + sufixo);
} else if (CONFIG.exportacaoUnica) {
  exportarPeriodo(CONFIG.primeiroAno, CONFIG.ultimoAno);
} else {
  for (var y = CONFIG.primeiroAno; y <= CONFIG.ultimoAno; y+=CONFIG.anosPorTarefa) {
    exportarPeriodo(y, Math.min(CONFIG.ultimoAno,y+CONFIG.anosPorTarefa-1));
  }
}
print('Tarefas criadas. Execute na aba Tasks.');

})();
if(!DIAGNOSTICO){
(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Historico anual 2014-2025, sem supor classe de 2026. Proporcoes cartograficas de pixels, nao fracoes biofisicas.
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// Historico cartografico anual (2014-2025), independente do M3 mensal.
// Fracoes de PIXELS CARTOGRAFICOS por poligono; nao fracoes fisicas intrapixel.
var ROOT=ROOT_V10;
var a=unidadesV10;
var mod=bibliotecaMapBiomas();
var proj=mod.lulc30.select(0).projection();
var inicio=2014,fim=2025;
var bands=['mb_pasto','mb_vs','mb_primaria','mb_floresta','mb_savana','mb_herb','mb_campestre','mb_evento_vs','mb_mosaico','mb_agricultura','mb_outros_antropicos'];
function anual(y){
 y=ee.Number(y);
 var c=mod.classeAno(y),d=mod.dinamicaAno(y);
 var valid=c.mask().and(d.mask()).and(c.gt(0)).and(d.gt(0));
 var im=ee.Image.cat([c.eq(15),mod.secundariaAno(y),mod.primariaAno(y),c.eq(3),c.eq(4),c.eq(77),c.eq(12),d.eq(5),c.eq(21),c.remap([19,20,39,40,41,46,47,48,62,35,36,9],[1,1,1,1,1,1,1,1,1,1,1,1],0),d.eq(1).or(d.eq(4)).or(d.eq(6)).and(c.neq(15)).and(c.neq(21)).and(c.remap([19,20,39,40,41,46,47,48,62,35,36,9],[1,1,1,1,1,1,1,1,1,1,1,1],0).eq(0))]).rename(bands).updateMask(valid).toFloat();
 im=im.addBands(valid.unmask(0,false).rename('mb_valid').toFloat());
 return im.reduceRegions({collection:a,reducer:ee.Reducer.mean(),crs:proj,tileScale:4}).map(function(f){return f.set({year:y,anos_relativos_deteccao:y.subtract(ee.Number(f.get('ano_inicio_vs')))}).setGeometry(null);});
}
var tab=ee.FeatureCollection(ee.List.sequence(inicio,fim).map(anual)).flatten();
var cols=['grupo_id','unidade_id','local_id','unidade_tipo','formacao_focal','ano_inicio_vs','campanha_amostral','year','anos_relativos_deteccao','mb_valid'].concat(bands);
Export.table.toDrive({collection:tab,description:'caatinga_historico_mapbiomas_2014_2025_'+CAMPANHA,folder:PASTA_DRIVE,fileFormat:'CSV',selectors:cols});
print('Unidades',a.size());

})();
if(EXPORTAR_PALSAR){(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Complemento historico anual, sem interpolacao mensal. Mantido ate 2025; anos sem mosaico ficam ausentes.
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// PALSAR anual: mesma amostra, sem recalcular M3.
var C={asset:ID_GRUPOS,pasta:PASTA_DRIVE,inicio:2015,fim:2025,diagnostico:false,anoTeste:2023,tag:CAMPANHA};
var a=unidadesV10;
var ic=ee.ImageCollection('JAXA/ALOS/PALSAR/YEARLY/SAR_EPOCH');
var bands=['L_HH_dB','L_HV_dB','L_HV_HH','L_HV_minus_HH','L_RVI_dual','L_angle','L_doy'];
var proj=ee.Projection('EPSG:3857').atScale(25);
function prep(im){
  var hh=im.select('HH').toDouble(),hv=im.select('HV').toDouble();
  var mask=im.select('qa').eq(255).and(hh.gt(0)).and(hv.gt(0));
  var h=hh.log10().multiply(20).subtract(83),v=hv.log10().multiply(20).subtract(83);
  var ratio=hv.divide(hh).pow(2);
  var year=ee.Date(im.get('system:time_start')).get('year');
  var doy=im.select('epoch').toDouble().subtract(ee.Date.fromYMD(year,1,1).millis()).divide(86400000).add(1);
  return ee.Image.cat([h,v,ratio,v.subtract(h),ratio.multiply(4).divide(ratio.add(1)),im.select('angle'),doy]).rename(bands).updateMask(mask).toFloat();
}
function anual(y){
  y=ee.Number(y); var d=ee.Date.fromYMD(y,1,1);
  var c=ic.filterDate(d,d.advance(1,'year'));
  var empty=ee.Image.constant(ee.List.repeat(0,bands.length)).rename(bands).toFloat().updateMask(ee.Image(0));
  var im=c.map(prep).merge(ee.ImageCollection.fromImages([empty])).median().setDefaultProjection(proj);
  im=im.addBands(im.select('L_HV_dB').mask().unmask(0,false).rename('L_valid'));
  return im.reduceRegions({collection:a,crs:proj,tileScale:4,reducer:ee.Reducer.mean().combine({reducer2:ee.Reducer.stdDev(),sharedInputs:true}).combine({reducer2:ee.Reducer.count(),sharedInputs:true})}).map(function(f){return f.set({year:y,L_n_mosaicos:c.size()}).setGeometry(null);});
}
var cols=['grupo_id','unidade_id','year','L_n_mosaicos','L_valid_mean'];
bands.forEach(function(b){cols.push(b+'_mean',b+'_stdDev',b+'_count');});
print('Unidades',a.size());print('Anos presentes no catalogo',ic.aggregate_array('system:time_start').map(function(t){return ee.Date(t).get('year');}).distinct().sort());
var years=C.diagnostico?ee.List([C.anoTeste]):ee.List.sequence(C.inicio,C.fim);
Export.table.toDrive({collection:ee.FeatureCollection(years.map(anual)).flatten(),description:'caatinga_palsar_'+(C.diagnostico?'teste':'anual')+'_'+C.tag,folder:C.pasta,fileFormat:'CSV',selectors:cols});

})();}
}
