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

// Etapas dependentes: reexecute ESTE arquivo apos terminar cada conjunto de tarefas.
if(!existe(ID_BASE)||!existe(ID_ROI)){
(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Prepara as mascaras e estratos de candidatos. Base nova da propria campanha; nao depende de V4/V9.
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// 01A | CAATINGA - PREPARACAO RASTER
// Execute uma vez por ROI e configuracao cartografica. Importe/desenhe geometry.
// Aguarde as duas tarefas (raster e ROI) antes do 01B.
// Os nomes dos assets derivam da tag CAMPANHA.
var ROOT=ROOT_V10;
var TAG_BASE=CAMPANHA; // opcional, apenas se precisar reconstruir a base
var ASSET_BASE = ROOT + 'caatinga_m1a_base_' + TAG_BASE;
var ASSET_ROI = ROOT + 'caatinga_m1a_roi_' + TAG_BASE;
var mod=bibliotecaMapBiomas();

// ROI padrao: bioma inteiro. Os buffers devem caber no ROI.
var bioma = ee.FeatureCollection('projects/mapbiomas-territories/assets/TERRITORIES-OLD/LULC/BRAZIL/COLLECTION9/WORKSPACE/BIOMES').filter(ee.Filter.eq('LEVEL_2','Caatinga')).geometry();
var roi = bioma; // bioma integral; opcional: geometry.intersection(bioma,1)
var baseMapBiomas = mod.baseMapBiomas;
var secundariaFinal = mod.secundariaFinal;
var anoInicioVS = mod.anoInicioVS;
var idadeVSCartografica = mod.idadeVSCartografica;
var classeAnteriorVSAtual = mod.classeAnteriorVSAtual;

var florestaFinal = mod.florestaFinal;
var savanaFinal = mod.savanaFinal;
var herbArbFinal = mod.herbArbFinal;

var filtrarManchas = mod.filtrarManchas;
var removerBorda = mod.removerBorda;
var CONFIG = {
  anoFinalMapBiomas: mod.anoFinalMapBiomas,
  anoInicialEstabilidade: 2016,
  anoPrimeiraCoorte: 2017, anoUltimaCoorte: 2023,
  raioUnidade_m: 50,
  minimoPixelsManchaFocal: 3, minimoPixelsManchaControle: 3,
  erosaoFocal_m: 0, erosaoControle_m: 0,
  persistenciaMinima: 0.70
};
var proj = mod.lulc30.select(0).projection();
var classeAno = mod.classeAno;

function mascaraClasseAno(ano, codigo) {
  return classeAno(ano)
    .eq(codigo)
    .rename('presenca');
}

function pastagemAno(ano) {
  return mascaraClasseAno(ano, 15);
}

function florestaAno(ano) {
  return mascaraClasseAno(ano, 3);
}

function savanaAno(ano) {
  return mascaraClasseAno(ano, 4);
}

function herbArbAno(ano) {
  return mascaraClasseAno(ano, 77);
}

var persistenciaMascara = mod.persistenciaMascara;

var anosEstabilidade = ee.List.sequence(
  CONFIG.anoInicialEstabilidade,
  CONFIG.anoFinalMapBiomas
);

var persistenciaPasto = persistenciaMascara(
  anosEstabilidade,
  pastagemAno
).rename('persistencia_pasto');

var persistenciaFloresta = persistenciaMascara(
  anosEstabilidade,
  florestaAno
).rename('persistencia_floresta');

var persistenciaSavana = persistenciaMascara(
  anosEstabilidade,
  savanaAno
).rename('persistencia_savana');

var persistenciaHerbArb = persistenciaMascara(
  anosEstabilidade,
  herbArbAno
).rename('persistencia_herb_arb');

var classeFinal = classeAno(
  CONFIG.anoFinalMapBiomas
);


// ============================================================
// 3. FORMACAO FINAL
// ============================================================
//
// 1 = floresta
// 2 = savana
// 3 = herbaceo-arbustiva
// ============================================================

var formacaoFinalCodigo = baseMapBiomas
  .multiply(0)
  .where(florestaFinal, 1)
  .where(savanaFinal, 2)
  .where(herbArbFinal, 3)
  .rename('formacao_codigo')
  .toByte();
var pastoCandidato = persistenciaPasto
  .gte(CONFIG.persistenciaMinima)
  .and(classeFinal.eq(15))
  .rename('candidato_pasto');

var florestaCandidata = persistenciaFloresta
  .gte(CONFIG.persistenciaMinima)
  .and(classeFinal.eq(3)).and(mod.primariaAno(CONFIG.anoFinalMapBiomas))
  .rename('candidato_floresta');

var savanaCandidata = persistenciaSavana
  .gte(CONFIG.persistenciaMinima)
  .and(classeFinal.eq(4)).and(mod.primariaAno(CONFIG.anoFinalMapBiomas))
  .rename('candidato_savana');

var herbArbCandidata = persistenciaHerbArb
  .gte(CONFIG.persistenciaMinima)
  .and(classeFinal.eq(77)).and(mod.primariaAno(CONFIG.anoFinalMapBiomas))
  .rename('candidato_herb_arb');

var pastoBruto = pastoCandidato;
var florestaBruta = florestaCandidata;
var savanaBruta = savanaCandidata;
var herbArbBruta = herbArbCandidata;
// Limpeza leve de manchas.
// Não exige interior completo de 50 m.

pastoCandidato = filtrarManchas(pastoCandidato, CONFIG.minimoPixelsManchaControle);
if (CONFIG.erosaoControle_m > 0) pastoCandidato = removerBorda(pastoCandidato, CONFIG.erosaoControle_m);

florestaCandidata = filtrarManchas(florestaCandidata, CONFIG.minimoPixelsManchaControle);
if (CONFIG.erosaoControle_m > 0) florestaCandidata = removerBorda(florestaCandidata, CONFIG.erosaoControle_m);

savanaCandidata = filtrarManchas(savanaCandidata, CONFIG.minimoPixelsManchaControle);
if (CONFIG.erosaoControle_m > 0) savanaCandidata = removerBorda(savanaCandidata, CONFIG.erosaoControle_m);

herbArbCandidata = filtrarManchas(herbArbCandidata, CONFIG.minimoPixelsManchaControle);
if (CONFIG.erosaoControle_m > 0) herbArbCandidata = removerBorda(herbArbCandidata, CONFIG.erosaoControle_m);
var dem = ee.Image('USGS/SRTMGL1_003')
  .select('elevation')
  .rename('altitude_m');

var declividade = ee.Terrain
  .slope(dem)
  .rename('declividade_graus');

// Chuva média anual de 2016 a 2025.
// A soma diária é dividida pelos dez anos completos.

var chuvaMediaAnual = ee.ImageCollection(
  'UCSB-CHG/CHIRPS/DAILY'
)
  .filterDate(
    CONFIG.anoInicialEstabilidade + '-01-01',
    (CONFIG.anoFinalMapBiomas + 1) + '-01-01'
  )
  .sum()
  .divide(
    CONFIG.anoFinalMapBiomas -
    CONFIG.anoInicialEstabilidade + 1
  )
  .rename('chuva_media_anual_mm');

var candidatosFocais = secundariaFinal.and(mod.continuidadeVS)
  .and(
    anoInicioVS.gte(
      CONFIG.anoPrimeiraCoorte
    )
  )
  .and(
    anoInicioVS.lte(
      CONFIG.anoUltimaCoorte
    )
  )
  .and(
    formacaoFinalCodigo.gt(0)
  )
  .and(
    classeAnteriorVSAtual.eq(15)
  )
  .rename('candidato_focal');
// Mascara bruta: inclui todos os criterios da trajetoria, antes da erosao.
var focalBruta = candidatosFocais.unmask(0, false).rename('focal_bruta');
candidatosFocais = filtrarManchas(candidatosFocais, CONFIG.minimoPixelsManchaFocal);
if (CONFIG.erosaoFocal_m > 0) candidatosFocais = removerBorda(candidatosFocais, CONFIG.erosaoFocal_m);
// Calcula a pureza de cada tipo de referencia uma unica vez na grade MapBiomas.
function purezaLocal(mask, nome) {
  return mask.unmask(0, false).toFloat().setDefaultProjection(proj)
    .reduceNeighborhood({reducer: ee.Reducer.mean(),
      kernel: ee.Kernel.circle({radius: CONFIG.raioUnidade_m, units: 'meters', normalize: false})})
    .rename(nome);
}
var estratoFocal = anoInicioVS.multiply(10).add(formacaoFinalCodigo)
  .updateMask(candidatosFocais).rename('estrato_focal');
// Forca a agregacao CHIRPS na grade nativa antes de replicar valores a 30 m.
var chuvaProj = ee.Image(ee.ImageCollection('UCSB-CHG/CHIRPS/DAILY').first()).projection();
chuvaMediaAnual = chuvaMediaAnual.reproject(chuvaProj);
var raster = ee.Image.cat([
  estratoFocal, anoInicioVS, idadeVSCartografica, classeAnteriorVSAtual,
  formacaoFinalCodigo, focalBruta, classeFinal.rename('classe_final'),
  pastoCandidato.rename('mask_pasto'), florestaCandidata.rename('mask_floresta'),
  savanaCandidata.rename('mask_savana'), herbArbCandidata.rename('mask_herb'),
  persistenciaPasto, persistenciaFloresta, persistenciaSavana, persistenciaHerbArb,
  purezaLocal(pastoBruto, 'pureza_pasto'), purezaLocal(florestaBruta, 'pureza_floresta'),
  purezaLocal(savanaBruta, 'pureza_savana'), purezaLocal(herbArbBruta, 'pureza_herb'),
  dem, declividade, chuvaMediaAnual
]).toFloat().clip(roi).set({
  raio_m: CONFIG.raioUnidade_m, ano_final: CONFIG.anoFinalMapBiomas,
  ano_primeira_coorte: CONFIG.anoPrimeiraCoorte, ano_ultima_coorte: CONFIG.anoUltimaCoorte,
  persistencia_minima: CONFIG.persistenciaMinima, tag: TAG_BASE
});
// Consulta apenas os metadados da grade, nao o raster.
var grade = proj.getInfo();
if(!existe(ASSET_BASE)) Export.image.toAsset({image: raster, description: 'M1A_base_' + TAG_BASE,
  assetId: ASSET_BASE, region: roi.bounds(1), crs: grade.crs,
  crsTransform: grade.transform, maxPixels: 1e13,
  pyramidingPolicy: {'.default': 'sample'}});
if(!existe(ASSET_ROI)) Export.table.toAsset({collection: ee.FeatureCollection([ee.Feature(roi, {tag: TAG_BASE})]),
  description: 'M1A_roi_' + TAG_BASE, assetId: ASSET_ROI});
print('Tarefas M1A criadas. Execute ambas na aba Tasks.');

})();
}else if(!existe(ID_FOCAIS)){
(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Sorteia ate 10 focais por estrato (21 estratos).
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// 01B | CAATINGA - SELECAO DE FOCAIS
// Entrada: raster e ROI materializados no 01A. Nenhum require da biblioteca.
// Modo teste reduz candidatos ANTES dos calculos de qualidade.
// Os nomes dos assets derivam da tag CAMPANHA.
var ROOT=ROOT_V10;
var TAG_BASE=CAMPANHA;
var TAG_FOCAIS=CAMPANHA;
var ASSET_BASE = ROOT + 'caatinga_m1a_base_' + TAG_BASE;
var ASSET_ROI = ROOT + 'caatinga_m1a_roi_' + TAG_BASE;
var ASSET_FOCAIS = ROOT + 'caatinga_m1b_focais_' + TAG_FOCAIS;
var base = ee.Image(ASSET_BASE);
var roi = ee.FeatureCollection(ASSET_ROI).geometry();
var proj = base.select('estrato_focal').projection();
var CONFIG = {
  anoPrimeiraCoorte: 2017, anoUltimaCoorte: 2023,
  candidatosFocaisPorEstrato: 160, focaisFinaisPorEstrato: 10,
  raioUnidade_m: 50, purezaMinima: 0.55,
  purezaAlta: 0.85, purezaMedia: 0.70, idadeSdAlta: 2, idadeSdMedia: 4,
  escala: 30, seedFocais: 1042, modoTeste: false, limiteFocaisTeste: 6,
  gradeEspacialGraus: 0.01 // uma focal por celula, nao garante distancia minima
};
// Verificacao leve: apenas metadados do asset, sem processar pixels.
var meta = base.toDictionary(['raio_m','ano_primeira_coorte','ano_ultima_coorte']).getInfo();
if (CONFIG.raioUnidade_m !== meta.raio_m ||
    CONFIG.anoPrimeiraCoorte < meta.ano_primeira_coorte ||
    CONFIG.anoUltimaCoorte > meta.ano_ultima_coorte ||
    CONFIG.anoPrimeiraCoorte > CONFIG.anoUltimaCoorte) {
  throw new Error('Raio/coortes incompativeis com M1A. Ajuste CONFIG ou refaca a base.');
}
var anoInicioVS = base.select('ano_inicio_vs');
var idadeVSCartografica = base.select('idade_vs_cartografica');
var classeAnteriorVSAtual = base.select('classe_anterior_vs');
var formacaoFinalCodigo = base.select('formacao_codigo');
var estratoFocal = base.select('estrato_focal').toInt32()
  .updateMask(anoInicioVS.gte(CONFIG.anoPrimeiraCoorte).and(anoInicioVS.lte(CONFIG.anoUltimaCoorte)));
var covariaveisAmbiente = base.select(['altitude_m','declividade_graus','chuva_media_anual_mm']);
function nomeFormacao(codigo) {

  codigo = ee.Number(codigo)
    .toDouble();

  return ee.String(
    ee.Algorithms.If(
      codigo.eq(1),
      'floresta',
      ee.Algorithms.If(
        codigo.eq(2),
        'savana',
        ee.Algorithms.If(
          codigo.eq(3),
          'herbaceo_arbustiva',
          'nao_informada'
        )
      )
    )
  );
}

var anosInicioAmostragem = ee.List.sequence(
  CONFIG.anoPrimeiraCoorte,
  CONFIG.anoUltimaCoorte
);

var codigosEstratos = anosInicioAmostragem
  .map(function(ano) {

    ano = ee.Number(ano);

    return ee.List([
      ano.multiply(10).add(1),
      ano.multiply(10).add(2),
      ano.multiply(10).add(3)
    ]);
  })
  .flatten();

// A função de ee.List.map precisa receber um argumento.
var pontosPorEstrato = codigosEstratos.map(
  function(codigoEstrato) {
    return CONFIG.modoTeste ? Math.min(CONFIG.candidatosFocaisPorEstrato, 15) : CONFIG.candidatosFocaisPorEstrato;
  }
);
var imagemAmostragemFocal = estratoFocal
  .addBands(anoInicioVS)
  .addBands(idadeVSCartografica)
  .addBands(formacaoFinalCodigo)
  .addBands(classeAnteriorVSAtual)
  .addBands(covariaveisAmbiente);

var focaisPonto = imagemAmostragemFocal
  .stratifiedSample({

    numPoints: 0,

    classBand: 'estrato_focal',

    classValues: codigosEstratos,

    classPoints: pontosPorEstrato,

    region: roi,

    projection: proj,

    seed: CONFIG.seedFocais,

    geometries: true,

    dropNulls: true,

    tileScale: 8
  });


// ============================================================
// 9. IDENTIFICACAO E BUFFER DAS FOCAIS
// ============================================================

focaisPonto = focaisPonto.map(function(f) {

  f = ee.Feature(f);

  var anoInicio = ee.Number(
    f.get('ano_inicio_vs')
  );

  var formacaoCodigo = ee.Number(
    f.get('formacao_codigo')
  );

  var formacao = nomeFormacao(
    formacaoCodigo
  );

  var coordenadas = f.geometry()
    .coordinates();

  var longitude = ee.Number(
    coordenadas.get(0)
  );

  var latitude = ee.Number(
    coordenadas.get(1)
  );

  var grupoId = ee.String('F_')
    .cat(anoInicio.format('%d'))
    .cat('_')
    .cat(formacao)
    .cat('_')
    .cat(longitude.format('%.5f'))
    .cat('_')
    .cat(latitude.format('%.5f'));

  return f.set({

    grupo_id: grupoId,

    unidade_id: grupoId.cat('_focal'),

    unidade_tipo: 'focal_recuperacao',

    formacao: formacao,

    origem_cartografica: 'pastagem',

    longitude: longitude,

    latitude: latitude
  });
});

var focaisBuffer = focaisPonto.map(function(f) {

  f = ee.Feature(f);

  return ee.Feature(
    f.geometry().buffer(
      CONFIG.raioUnidade_m,
      1
    )
  )
    .copyProperties(f)
    .set({
      raio_m: CONFIG.raioUnidade_m
    });
});

// ============================================================
// 10. PUREZA E HOMOGENEIDADE DAS FOCAIS
// ============================================================

focaisBuffer = focaisBuffer.map(function(f) {

  f = ee.Feature(f);

  // Valores provenientes de bandas Int16/Byte mantêm tipos
  // Short/Byte no stratifiedSample. Convertemos para Double
  // antes de utilizá-los em comparações com imagens.

  var anoInicio = ee.Number(
    f.get('ano_inicio_vs')
  ).toDouble();

  var formacaoCodigo = ee.Number(
    f.get('formacao_codigo')
  ).toDouble();

  var mascaraMesmoAno = anoInicioVS
    .toDouble()
    .eq(anoInicio);

  var mascaraMesmaFormacao =
    formacaoFinalCodigo
      .toDouble()
      .eq(formacaoCodigo);

  var mascaraFocal = mascaraMesmoAno.and(mascaraMesmaFormacao)
    .and(base.select('focal_bruta').eq(1))
    .unmask(0, false).rename('mask').toByte();

  // Um unico reduceRegion; o reducer de uma entrada opera banda a banda.
  var idadeStats = mascaraFocal.addBands(idadeVSCartografica.toFloat())
    .reduceRegion({
      reducer: ee.Reducer.mean()
        .combine({reducer2: ee.Reducer.stdDev(), sharedInputs: true})
        .combine({reducer2: ee.Reducer.minMax(), sharedInputs: true}),
      geometry: f.geometry(), crs: proj, maxPixels: 1e5, tileScale: 4
    });
  var pureza = idadeStats.get('mask_mean');

  return f.set({
    dentro_roi: roi.contains(f.geometry(), 1),

    // Padroniza propriedades que serão usadas mais adiante.
    ano_inicio_vs: anoInicio,
    formacao_codigo: formacaoCodigo,

    pureza_focal: pureza,

    idade_buffer_media:
      idadeStats.get(
        'idade_vs_cartografica_mean'
      ),

    idade_buffer_sd:
      idadeStats.get(
        'idade_vs_cartografica_stdDev'
      ),

    idade_buffer_min:
      idadeStats.get(
        'idade_vs_cartografica_min'
      ),

    idade_buffer_max:
      idadeStats.get(
        'idade_vs_cartografica_max'
      )
  });
});

// ============================================================
// 11. CLASSES DE CONFIANCA DAS FOCAIS
// ============================================================

focaisBuffer = focaisBuffer
  .filter(ee.Filter.eq('dentro_roi', true))
  .filter(
    ee.Filter.notNull([
      'pureza_focal',
      'idade_buffer_sd'
    ])
  )
  .filter(
    ee.Filter.gte(
      'pureza_focal',
      CONFIG.purezaMinima
    )
  )
  .map(function(f) {

    f = ee.Feature(f);

    var pureza = ee.Number(
      f.get('pureza_focal')
    );

    var idadeSd = ee.Number(
      f.get('idade_buffer_sd')
    );

    var classePureza = ee.String(
      ee.Algorithms.If(
        pureza.gte(CONFIG.purezaAlta),
        'alta',
        ee.Algorithms.If(
          pureza.gte(CONFIG.purezaMedia),
          'media',
          'baixa'
        )
      )
    );

    var classeHomogeneidade = ee.String(
      ee.Algorithms.If(
        idadeSd.lte(CONFIG.idadeSdAlta),
        'alta',
        ee.Algorithms.If(
          idadeSd.lte(CONFIG.idadeSdMedia),
          'media',
          'baixa'
        )
      )
    );

    var confiancaFocal = ee.String(
      ee.Algorithms.If(
        pureza.gte(CONFIG.purezaAlta)
          .and(
            idadeSd.lte(CONFIG.idadeSdAlta)
          ),
        'A_alta',
        ee.Algorithms.If(
          pureza.gte(CONFIG.purezaMedia)
            .and(
              idadeSd.lte(
                CONFIG.idadeSdMedia
              )
            ),
          'B_media',
          'C_exploratoria'
        )
      )
    );

    return f.set({

      classe_pureza: classePureza,

      classe_homogeneidade:
        classeHomogeneidade,

      confianca_focal:
        confiancaFocal
    });
  });


// ============================================================
// 12. LIMITAR FOCAIS POR ESTRATO
// ============================================================

// Mantém diversidade por ano e formação.
// Seleção aleatória após mínimos cartográficos; score mantido para diagnóstico.

focaisBuffer = focaisBuffer
  .randomColumn(
    'sorteio_focal',
    1921,
    'uniform',
    ['grupo_id']
  );

focaisBuffer = focaisBuffer.map(function(f) {

  f = ee.Feature(f);

  var pureza = ee.Number(
    f.get('pureza_focal')
  );

  var idadeSd = ee.Number(
    f.get('idade_buffer_sd')
  );

  // Penalidade de heterogeneidade limitada a 1.
  var penalidadeIdade = idadeSd
    .divide(5)
    .min(1);

  // Maior score = melhor focal.
  // 75% pureza, 20% homogeneidade e 5% sorteio.
  var scoreFocal = pureza
    .multiply(0.75)
    .add(
      ee.Number(1)
        .subtract(penalidadeIdade)
        .multiply(0.20)
    )
    .add(
      ee.Number(
        f.get('sorteio_focal')
      ).multiply(0.05)
    );

  return f.set({
    score_selecao_focal: scoreFocal
  });
});

// Sorteio independente da pureza acima do minimo; grade para dispersao espacial.
// Retem uma focal por celula globalmente antes das cotas por estrato.
focaisBuffer = focaisBuffer.map(function(f) {
  var x = ee.Number(f.get('longitude')).divide(CONFIG.gradeEspacialGraus).floor();
  var y = ee.Number(f.get('latitude')).divide(CONFIG.gradeEspacialGraus).floor();
  return f.set('celula_amostral', x.format('%d').cat('_').cat(y.format('%d')));
}).sort('sorteio_focal').distinct(['celula_amostral']);
// Campanha inteiramente nova; nenhuma dependencia de areas anteriores.
var focaisSelecionados = ee.FeatureCollection(
  codigosEstratos.map(function(codigo) {

    codigo = ee.Number(codigo);

    var estrato = focaisBuffer
      .filter(
        ee.Filter.eq(
          'estrato_focal',
          codigo
        )
      )
      .sort('sorteio_focal')
      .limit(
        CONFIG.focaisFinaisPorEstrato
      );

    return CONFIG.modoTeste ? estrato.sort('sorteio_focal').limit(1) : estrato;
  })
).flatten();

if (CONFIG.modoTeste) {

  focaisSelecionados = focaisSelecionados.sort('sorteio_focal')
    .limit(CONFIG.limiteFocaisTeste);
}

// Evite prints que reexecutam a amostragem. Diagnostique o asset concluido.
Export.table.toAsset({collection: focaisSelecionados.map(function(f) {return f.set('tag_base', TAG_BASE);}),
  description: 'M1B_focais_' + TAG_FOCAIS, assetId: ASSET_FOCAIS});
print('Tarefa M1B criada. Execute na aba Tasks.');

})();
}else{
(function(){
// ===== V10 | APRENDENDO COM O PIXEL =====
// Seleciona referencias locais de pastagem e vegetacao; executar por lotes. Conferir grupos completos e reuso de local_id.
// Terminologia: ano de deteccao MapBiomas; idade da regeneracao MapBiomas = ano observado - ano de deteccao (quando >=0).
// Campos legados sao preservados para compatibilidade.
// 01C | CAATINGA - PAREAMENTO LOCAL
// Entradas: raster 01A e focais 01B. Busca local em raster ja materializado.
// Pode executar em lotes, sem recalcular o MapBiomas ou qualificar focais.
// Os nomes dos assets derivam da tag CAMPANHA.
var ROOT=ROOT_V10;
var TAG_BASE=CAMPANHA;
var TAG_FOCAIS=CAMPANHA;
var TAG_GRUPOS=CAMPANHA;
var ASSET_BASE = ROOT + 'caatinga_m1a_base_' + TAG_BASE;
var ASSET_ROI = ROOT + 'caatinga_m1a_roi_' + TAG_BASE;
var ASSET_FOCAIS = ROOT + 'caatinga_m1b_focais_' + TAG_FOCAIS;
var ASSET_GRUPOS = ROOT + 'caatinga_m1_candidatos_' + TAG_GRUPOS;
var base = ee.Image(ASSET_BASE);
var roi = ee.FeatureCollection(ASSET_ROI).geometry();
var proj = base.select('mask_pasto').projection();
var CONFIG = {
  raioUnidade_m: 50, purezaMinima: 0.55, persistenciaMinima: 0.70,
  distanciaMinima_m: 500, distanciaPreferencial_m: 5000, distanciaMaxima_m: 15000,
  candidatosPorClasse: 40, controlesMantidosPorClasse: 3,
  escala: 30, seedPasto: 303, seedVegetacao: 404,
  // Lotes automaticos de TAM_LOTE; nao altere o tamanho apos iniciar a campanha.
  usarLotes: true, inicioLote: 0, tamanhoLote: TAM_LOTE
};
// Verifique a compatibilidade antes de iniciar a tarefa.
var meta = base.toDictionary(['raio_m','persistencia_minima']).getInfo();
if (CONFIG.raioUnidade_m !== meta.raio_m || CONFIG.persistenciaMinima < meta.persistencia_minima) {
  throw new Error('Raio ou persistencia incompativel com M1A. Ajuste CONFIG ou refaca a base.');
}
var todasFocais = ee.FeatureCollection(ASSET_FOCAIS).sort('grupo_id');
var nFocais = todasFocais.size().getInfo();
if (!nFocais) throw new Error('M1B sem focais: confira ROI e criterios antes de parear.');
var infoFocal = ee.Feature(todasFocais.first()).toDictionary(['raio_m','tag_base']).getInfo();
if (infoFocal.raio_m !== CONFIG.raioUnidade_m || infoFocal.tag_base !== TAG_BASE) {
  throw new Error('Asset de focais incompativel com a base raster ou o raio.');
}

var pastoCandidato = base.select('mask_pasto');
var florestaCandidata = base.select('mask_floresta');
var savanaCandidata = base.select('mask_savana');
var herbArbCandidata = base.select('mask_herb');
var persistenciaPasto = base.select('persistencia_pasto');
var persistenciaFloresta = base.select('persistencia_floresta');
var persistenciaSavana = base.select('persistencia_savana');
var persistenciaHerbArb = base.select('persistencia_herb_arb');
var covariaveisAmbiente = base.select(['altitude_m','declividade_graus','chuva_media_anual_mm']);
function nomeFormacao(codigo) {

  codigo = ee.Number(codigo)
    .toDouble();

  return ee.String(
    ee.Algorithms.If(
      codigo.eq(1),
      'floresta',
      ee.Algorithms.If(
        codigo.eq(2),
        'savana',
        ee.Algorithms.If(
          codigo.eq(3),
          'herbaceo_arbustiva',
          'nao_informada'
        )
      )
    )
  );
}

function persistenciaVegetacaoPorFormacao(
  formacaoCodigo
) {

  formacaoCodigo = ee.Number(
    formacaoCodigo
  ).toDouble();

  return ee.Image(
    ee.Algorithms.If(
      formacaoCodigo.eq(1),
      persistenciaFloresta,
      ee.Algorithms.If(
        formacaoCodigo.eq(2),
        persistenciaSavana,
        persistenciaHerbArb
      )
    )
  )
    .toFloat()
    .rename('persistencia_classe');
}

function mascaraReferenciaPorFormacao(
  formacaoCodigo
) {

  formacaoCodigo = ee.Number(
    formacaoCodigo
  ).toDouble();

  return ee.Image(
    ee.Algorithms.If(
      formacaoCodigo.eq(1),
      florestaCandidata,
      ee.Algorithms.If(
        formacaoCodigo.eq(2),
        savanaCandidata,
        herbArbCandidata
      )
    )
  )
    .toByte()
    .rename('mascara_referencia');
}


// ============================================================
// 14. GERAR E RANQUEAR CONTROLES
// ============================================================

function gerarControles(
  focal,
  tipoControle
) {

  focal = ee.Feature(focal);

  var centroFocal = focal.geometry()
    .centroid(1);

var formacaoCodigo = ee.Number(
  focal.get('formacao_codigo')
).toDouble();

  var grupoId = ee.String(
    focal.get('grupo_id')
  );

  var anelBusca = centroFocal
    .buffer(
      CONFIG.distanciaMaxima_m,
      1
    )
    .difference(
      centroFocal.buffer(
        CONFIG.distanciaMinima_m,
        1
      ),
      ee.ErrorMargin(1)
    ).intersection(roi, 1);

  var ehPasto = ee.String(tipoControle)
    .compareTo('pasto')
    .eq(0);

  var mascara = ee.Image(
    ee.Algorithms.If(
      ehPasto,
      pastoCandidato,
      mascaraReferenciaPorFormacao(
        formacaoCodigo
      )
    )
  );
// Pureza da classe em uma janela equivalente à unidade.
// Calculada como imagem, evitando reduceRegion por candidato.

var purezaLocalImagem = ee.Image(ee.Algorithms.If(ehPasto,
    base.select('pureza_pasto'), ee.Algorithms.If(formacaoCodigo.eq(1),
    base.select('pureza_floresta'), ee.Algorithms.If(formacaoCodigo.eq(2),
    base.select('pureza_savana'), base.select('pureza_herb')))))
    .rename('pureza_local');

  var persistencia = ee.Image(
    ee.Algorithms.If(
      ehPasto,
      persistenciaPasto,
      persistenciaVegetacaoPorFormacao(
        formacaoCodigo
      )
    )
  ).rename('persistencia_classe');

  var codigoAmostra = ee.Number(
    ee.Algorithms.If(
      ehPasto,
      1,
      2
    )
  );

var imagemCandidatos = mascara
  .selfMask().multiply(codigoAmostra).toInt32()
  .updateMask(purezaLocalImagem.gte(CONFIG.purezaMinima))
  .updateMask(persistencia.gte(CONFIG.persistenciaMinima))
  .rename('classe_controle')
  .addBands(persistencia)
  .addBands(purezaLocalImagem)
  .addBands(covariaveisAmbiente);

  var seed = ee.Number(
    ee.Algorithms.If(
      ehPasto,
      CONFIG.seedPasto,
      CONFIG.seedVegetacao
    )
  );

  var candidatos = imagemCandidatos
    .stratifiedSample({

      region: anelBusca,

      projection: proj,
      classBand: 'classe_controle',
      numPoints:
        CONFIG.candidatosPorClasse,

      seed: tipoControle === 'pasto' ? CONFIG.seedPasto : CONFIG.seedVegetacao,

      geometries: true,

      dropNulls: true,

      tileScale: 4
    });

  return candidatos.map(function(c) {

    c = ee.Feature(c);

    var ponto = c.geometry();

    var buffer = ponto.buffer(
      CONFIG.raioUnidade_m,
      1
    );

    var distancia = ponto.distance(
      centroFocal,
      1
    );

    var diferencaAltitude = ee.Number(
      c.get('altitude_m')
    )
      .subtract(
        ee.Number(
          focal.get('altitude_m')
        )
      )
      .abs();

    var diferencaDeclividade = ee.Number(
      c.get('declividade_graus')
    )
      .subtract(
        ee.Number(
          focal.get(
            'declividade_graus'
          )
        )
      )
      .abs();

    var diferencaChuva = ee.Number(
      c.get('chuva_media_anual_mm')
    )
      .subtract(
        ee.Number(
          focal.get(
            'chuva_media_anual_mm'
          )
        )
      )
      .abs();

var pureza = ee.Number(
  c.get('pureza_local')
);

    var persist = ee.Number(
      c.get('persistencia_classe')
    );

    // Componentes normalizados aproximadamente.
    // Menor score = melhor controle.

    var scoreDistancia = distancia
      .divide(
        CONFIG.distanciaPreferencial_m
      )
      .min(3);

    var scoreAltitude = diferencaAltitude
      .divide(200)
      .min(3);

    var scoreDeclividade =
      diferencaDeclividade
        .divide(10)
        .min(3);

    var scoreChuva = diferencaChuva
      .divide(300)
      .min(3);

    var scorePersistencia = ee.Number(1)
      .subtract(persist);

    var scorePureza = ee.Number(1)
      .subtract(pureza);

    var scoreTotal = scoreDistancia
      .multiply(0.30)
      .add(
        scoreAltitude.multiply(0.20)
      )
      .add(
        scoreDeclividade.multiply(0.15)
      )
      .add(
        scoreChuva.multiply(0.15)
      )
      .add(
        scorePersistencia.multiply(0.10)
      )
      .add(
        scorePureza.multiply(0.10)
      );

    var faixaDistancia = ee.String(
      ee.Algorithms.If(
        distancia.lte(
          CONFIG.distanciaPreferencial_m
        ),
        'preferencial_0_5km',
        'expandida_5_15km'
      )
    );

    var formacaoControle = ee.String(
      ee.Algorithms.If(
        ehPasto,
        'pastagem',
        nomeFormacao(formacaoCodigo)
      )
    );

    var prefixoTipo = ee.String(
      ee.Algorithms.If(
        ehPasto,
        'controle_pasto',
        'controle_vegetacao'
      )
    );

    var coordenadas = ponto.coordinates();

    var unidadeId = grupoId
      .cat('_')
      .cat(prefixoTipo)
      .cat('_')
      .cat(
        ee.Number(
          coordenadas.get(0)
        ).format('%.5f')
      )
      .cat('_')
      .cat(
        ee.Number(
          coordenadas.get(1)
        ).format('%.5f')
      );

    return ee.Feature(buffer)
      .set({

        dentro_roi: roi.contains(buffer, 1),
        grupo_id: grupoId,

        unidade_id: unidadeId,

        unidade_tipo: prefixoTipo,

        controle_classe: tipoControle,

        formacao:
          formacaoControle,

        formacao_codigo:
          ee.Algorithms.If(
            ehPasto,
            0,
            formacaoCodigo
          ),

        raio_m:
          CONFIG.raioUnidade_m,

        distancia_focal_m:
          distancia,

        faixa_distancia:
          faixaDistancia,

        altitude_m:
          c.get('altitude_m'),

        declividade_graus:
          c.get(
            'declividade_graus'
          ),

        chuva_media_anual_mm:
          c.get(
            'chuva_media_anual_mm'
          ),

        diferenca_altitude_m:
          diferencaAltitude,

        diferenca_declividade_graus:
          diferencaDeclividade,

        diferenca_chuva_mm:
          diferencaChuva,

        persistencia_controle:
          persist,

        pureza_controle:
          pureza,

        score_distancia:
          scoreDistancia,

        score_altitude:
          scoreAltitude,

        score_declividade:
          scoreDeclividade,

        score_chuva:
          scoreChuva,

        score_persistencia:
          scorePersistencia,

        score_pureza:
          scorePureza,

        score_pareamento:
          scoreTotal,

        longitude:
          coordenadas.get(0),

        latitude:
          coordenadas.get(1),

        ano_inicio_vs:
          focal.get('ano_inicio_vs'),

        estrato_focal:
          focal.get('estrato_focal'),

        confianca_focal:
          focal.get('confianca_focal')
      });
  })
    .filter(ee.Filter.eq('dentro_roi', true))
    .filter(ee.Filter.gte('distancia_focal_m', CONFIG.distanciaMinima_m))
    .filter(ee.Filter.lte('distancia_focal_m', CONFIG.distanciaMaxima_m))
    .filter(
      ee.Filter.gte(
        'pureza_controle',
        CONFIG.purezaMinima
      )
    )
    .filter(
      ee.Filter.gte(
        'persistencia_controle',
        CONFIG.persistenciaMinima
      )
    )
    .sort('score_pareamento')
    .limit(CONFIG.controlesMantidosPorClasse);
}

// ============================================================
// 15. MONTAR GRUPOS
// ============================================================

function montarGrupo(focal) {

  focal = ee.Feature(focal);

  var pastos = gerarControles(
    focal,
    'pasto'
  );

  var vegetacoes = gerarControles(
    focal,
    'vegetacao'
  );

  var focalSaida = focal.set({
    controle_classe: 'focal',
    distancia_focal_m: 0,
    score_pareamento: 0,

    // Evita propriedades explicitamente nulas.
    persistencia_controle: -9999,

    pureza_controle:
      focal.get('pureza_focal')
  });

  return ee.FeatureCollection([
    focalSaida
  ])
    .merge(pastos)
    .merge(vegetacoes);
}

function adicionarRank(fc) {
  fc = ee.FeatureCollection(fc).sort('score_pareamento');
  var n = fc.size(); var lista = fc.toList(n.max(1));
  return ee.FeatureCollection(ee.List.sequence(0, n.max(1).subtract(1)).slice(0,n).map(function(i) {
    return ee.Feature(lista.get(i)).set('rank_controle',ee.Number(i).add(1));
  }));
}
function exportarLote(offset){
var focaisSelecionados=ee.FeatureCollection(todasFocais.toList(TAM_LOTE,offset));
var gruposComRank = ee.FeatureCollection(focaisSelecionados.toList(focaisSelecionados.size().max(1)).map(function(f) {
  f=ee.Feature(f);
  var grupo=montarGrupo(f);
  var p = grupo.filter(ee.Filter.eq('unidade_tipo','controle_pasto'));
  var v = grupo.filter(ee.Filter.eq('unidade_tipo','controle_vegetacao'));
  var completo = p.size().eq(3).and(v.size().eq(3));
  return grupo.filter(ee.Filter.eq('unidade_tipo','focal_recuperacao')).map(function(x){return x.set('rank_controle',0);})
    .merge(adicionarRank(p)).merge(adicionarRank(v)).map(function(x){
      var chave = ee.Number(x.get('longitude')).format('%.5f').cat('_').cat(ee.Number(x.get('latitude')).format('%.5f'));
      return x.set({grupo_completo:completo, n_pastos:p.size(), n_vegetacoes:v.size(),
        formacao_focal:f.get('formacao'), celula_amostral:f.get('celula_amostral'),
        local_id:chave, tag_base:TAG_BASE, tag_grupos:TAG_GRUPOS, status_curadoria:'nao_revisado'});
    });
})).flatten().map(function(f){return f.set('status_planet','nao_revisado');});

// Cada lote tem identificador deterministico; nao recria assets ja existentes.
var lote='_lote_'+offset;
Export.table.toAsset({collection:gruposComRank.map(function(f){return f.set('campanha_amostral',CAMPANHA);}),description:'V10_pareamento'+lote,assetId:ASSET_GRUPOS+lote});
}
print('Focais efetivamente obtidas:',nFocais,'Estratos',todasFocais.aggregate_histogram('estrato_focal'));
for(var i=0;i<nFocais;i+=TAM_LOTE){if(!existe(ASSET_GRUPOS+'_lote_'+i)) exportarLote(i);}
print('Execute os lotes pendentes. Apos todos concluidos, abra 02. Nao altere TAM_LOTE nesta campanha.');

})();
}
