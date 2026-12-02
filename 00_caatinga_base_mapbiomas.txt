// 00 - Biblioteca MapBiomas. Salvar como caatinga_base_mapbiomas.
// Sem Map, Export, geometria importada ou assets de amostras.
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
