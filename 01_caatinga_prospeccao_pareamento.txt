// ============================================================
// MODULO 1 - PROSPECCAO E AMOSTRAGEM PAREADA
// CAATINGA
//
// 1. Prospecta focais de vegetacao secundaria no MapBiomas.
// 2. Atribui niveis de confianca, sem exigir perfeicao.
// 3. Busca pastagem e vegetacao estavel localmente.
// 4. Rankeia controles por similaridade ambiental.
// 5. Exporta unidades para validacao com Planet-NICFI.
//
// ============================================================


// ============================================================
// 0. MODULO-BASE
// ============================================================

var mod = require(
  'users/leosbarbosas/wri:00_caatinga_base_mapbiomas'
);

// Desenhe/importe geometry. Os buffers devem caber integralmente no ROI e bioma.
var bioma = ee.FeatureCollection('projects/mapbiomas-territories/assets/TERRITORIES-OLD/LULC/BRAZIL/COLLECTION9/WORKSPACE/BIOMES').filter(ee.Filter.eq('LEVEL_2','Caatinga')).geometry();
var roi = geometry.intersection(bioma, 1);
Map.centerObject(roi);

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


// ============================================================
// 1. CONFIGURACOES
// ============================================================

var CONFIG = {

  // MapBiomas.
  anoInicialMapBiomas: mod.anoInicialMapBiomas,
  anoFinalMapBiomas: mod.anoFinalMapBiomas,

  // Coortes candidatas.
  anoPrimeiraCoorte: 2018,
  anoUltimaCoorte: 2025,

  // Estabilidade recente dos controles.
  anoInicialEstabilidade: 2016,

  // Focais.
  candidatosFocaisPorEstrato: 120,
  focaisFinaisPorEstrato: 30,

  // Controles.
  candidatosPorClasse: 40,
  controlesMantidosPorClasse: 3,

  // Geometrias.
  raioUnidade_m: 50,
  distanciaMinima_m: 500,
  distanciaPreferencial_m: 5000,
  distanciaMaxima_m: 15000,

  // Critérios mínimos inclusivos.
  minimoPixelsManchaFocal: 6,
  minimoPixelsManchaControle: 6,
  erosaoFocal_m: 15,
  erosaoControle_m: 15,

  purezaMinima: 0.55,
  persistenciaMinima: 0.70,

  // Níveis de confiança.
  purezaAlta: 0.85,
  purezaMedia: 0.70,

  persistenciaAlta: 0.90,
  persistenciaMedia: 0.80,

  idadeSdAlta: 2,
  idadeSdMedia: 4,

  // Escala.
  escala: 30,

  // Sementes.
  seedFocais: 72,
  seedPasto: 303,
  seedVegetacao: 404,

  // Teste.
  modoTeste: true,
  limiteFocaisTeste: 12,

  // Saídas.
  pastaDrive: 'GEE_exports',

  assetFocais:
    'projects/ee-leosbarbosas2/assets/' +
    'caatinga_m1_focais',

  assetGrupos:
    'projects/ee-leosbarbosas2/assets/' +
    'caatinga_m1_candidatos',

  assetResumo:
    'projects/ee-leosbarbosas2/assets/' +
    'caatinga_m1_resumo'
};


// ============================================================
// 2. MAPBIOMAS PARA ESTABILIDADE RECENTE
// ============================================================

// Reabre somente a cobertura anual.
// Isso permite recalcular estabilidade entre 2016 e 2025,
// sem depender das máscaras rígidas do módulo-base.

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


// ============================================================
// 4. MASCARAS CANDIDATAS DOS CONTROLES
// ============================================================

// São máscaras inclusivas.
// Persistência e pureza ainda serão usadas no ranking.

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

pastoCandidato = removerBorda(
  filtrarManchas(
    pastoCandidato,
    CONFIG.minimoPixelsManchaControle
  ),
  CONFIG.erosaoControle_m
);

florestaCandidata = removerBorda(
  filtrarManchas(
    florestaCandidata,
    CONFIG.minimoPixelsManchaControle
  ),
  CONFIG.erosaoControle_m
);

savanaCandidata = removerBorda(
  filtrarManchas(
    savanaCandidata,
    CONFIG.minimoPixelsManchaControle
  ),
  CONFIG.erosaoControle_m
);

herbArbCandidata = removerBorda(
  filtrarManchas(
    herbArbCandidata,
    CONFIG.minimoPixelsManchaControle
  ),
  CONFIG.erosaoControle_m
);

// Código das referências positivas.

var referenciaCodigo = baseMapBiomas
  .multiply(0)
  .where(florestaCandidata, 1)
  .where(savanaCandidata, 2)
  .where(herbArbCandidata, 3)
  .rename('referencia_codigo')
  .toByte();


// ============================================================
// 5. COVARIAVEIS PARA PAREAMENTO
// ============================================================

// Altitude e declividade.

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

var covariaveisAmbiente = dem
  .addBands(declividade)
  .addBands(chuvaMediaAnual);


// ============================================================
// 6. CANDIDATAS FOCAIS
// ============================================================

// Regras:
// 1. vegetação secundária no ano final;
// 2. início entre 2018 e 2025;
// 3. formação final conhecida;
// 4. classe imediatamente anterior = pastagem.
//
// São candidatas cartográficas de recuperação,
// não áreas restauradas confirmadas.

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

// Limpeza mais inclusiva que no script anterior.

candidatosFocais = removerBorda(
  filtrarManchas(
    candidatosFocais,
    CONFIG.minimoPixelsManchaFocal
  ),
  CONFIG.erosaoFocal_m
);


// ============================================================
// 7. ESTRATOS DAS FOCAIS
// ============================================================
//
// ano de início * 10 + formação
//
// 20181 = floresta, início em 2018
// 20212 = savana, início em 2021
// 20253 = herbáceo-arbustiva, início em 2025
// ============================================================

var estratoFocal = anoInicioVS
  .multiply(10)
  .add(formacaoFinalCodigo)
  .updateMask(candidatosFocais)
  .rename('estrato_focal')
  .toInt32();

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
    return CONFIG.candidatosFocaisPorEstrato;
  }
);



// ============================================================
// 8. AMOSTRAGEM DAS FOCAIS
// ============================================================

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

    scale: CONFIG.escala,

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

  var mascaraFocal = mascaraMesmoAno
    .and(mascaraMesmaFormacao)
    .and(secundariaFinal).and(mod.continuidadeVS).and(classeAnteriorVSAtual.eq(15))
    .unmask(0, false)
    .rename('mask')
    .toByte();

  var pureza = mascaraFocal.reduceRegion({

    reducer: ee.Reducer.mean(),

    geometry: f.geometry(),

    scale: CONFIG.escala,

    maxPixels: 1e5,

    tileScale: 4
  }).get('mask');

  var idadeStats = idadeVSCartografica
    .toFloat()
    .reduceRegion({

      reducer: ee.Reducer.mean()
        .combine({
          reducer2: ee.Reducer.stdDev(),
          sharedInputs: true
        })
        .combine({
          reducer2: ee.Reducer.minMax(),
          sharedInputs: true
        }),

      geometry: f.geometry(),

      scale: CONFIG.escala,

      maxPixels: 1e5,

      tileScale: 4
    });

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
// A seleção privilegia melhor pureza, mas preserva sorteio
// reproduzível dentro dos candidatos semelhantes.

focaisBuffer = focaisBuffer
  .randomColumn(
    'sorteio_focal',
    909,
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
      .sort('score_selecao_focal', false)
      .limit(
        CONFIG.focaisFinaisPorEstrato
      );

    return estrato;
  })
).flatten();

if (CONFIG.modoTeste) {

  // Seleciona uma focal por estrato para que o teste
  // represente diferentes anos e formações.

  var estratosDisponiveis = focaisSelecionados
    .aggregate_array('estrato_focal')
    .distinct()
    .sort();

  var focaisTesteDiversas = ee.FeatureCollection(
    estratosDisponiveis.map(function(codigo) {

      codigo = ee.Number(codigo);

      return focaisSelecionados
        .filter(
          ee.Filter.eq(
            'estrato_focal',
            codigo
          )
        )
        .sort('sorteio_focal')
        .limit(1);
    })
  ).flatten();

  focaisSelecionados = focaisTesteDiversas
    .sort('sorteio_focal')
    .limit(CONFIG.limiteFocaisTeste);
}


// ============================================================
// 13. OBTER PERSISTENCIA CORRETA PELA FORMACAO
// ============================================================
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

var mascaraBruta = ee.Image(ee.Algorithms.If(ehPasto, pastoBruto, ee.Algorithms.If(formacaoCodigo.eq(1), florestaBruta, ee.Algorithms.If(formacaoCodigo.eq(2), savanaBruta, herbArbBruta))));
var purezaLocalImagem = mascaraBruta
  .unmask(0)
  .toFloat()
  .reduceNeighborhood({
    reducer: ee.Reducer.mean(),
    kernel: ee.Kernel.circle({
      radius: CONFIG.raioUnidade_m,
      units: 'meters',
      normalize: false
    })
  })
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
  .selfMask()
  .multiply(codigoAmostra)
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
    .sample({

      region: anelBusca,

      scale: CONFIG.escala,

      numPixels:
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
var idsFocais = focaisSelecionados.aggregate_array('grupo_id');
var gruposComRank = ee.FeatureCollection(focaisSelecionados.toList(focaisSelecionados.size().max(1)).map(function(f) {
  f=ee.Feature(f);
  var grupo=montarGrupo(f);
  return grupo.filter(ee.Filter.eq('unidade_tipo','focal_recuperacao')).map(function(x){return x.set('rank_controle',0);})
    .merge(adicionarRank(grupo.filter(ee.Filter.eq('unidade_tipo','controle_pasto'))))
    .merge(adicionarRank(grupo.filter(ee.Filter.eq('unidade_tipo','controle_vegetacao'))));
})).flatten().map(function(f){return f.set('status_planet','nao_revisado');});

// ============================================================
// 17. RESUMO E QUALIDADE DOS GRUPOS
// ============================================================

var resumoGrupos = ee.FeatureCollection(
  idsFocais.map(function(id) {

    id = ee.String(id);

    var grupo = gruposComRank.filter(
      ee.Filter.eq('grupo_id', id)
    );

    var focal = ee.Feature(
      grupo.filter(
        ee.Filter.eq(
          'unidade_tipo',
          'focal_recuperacao'
        )
      ).first()
    );

    var pastos = grupo.filter(
      ee.Filter.eq(
        'unidade_tipo',
        'controle_pasto'
      )
    );

    var vegetacoes = grupo.filter(
      ee.Filter.eq(
        'unidade_tipo',
        'controle_vegetacao'
      )
    );

    var temPasto = pastos.size().gt(0);

    var temVegetacao =
      vegetacoes.size().gt(0);

    var grupoCompleto = temPasto
      .and(temVegetacao);

    var scorePasto = ee.Number(
      ee.Algorithms.If(
        temPasto,
        pastos.aggregate_min(
          'score_pareamento'
        ),
        999
      )
    );

    var scoreVegetacao = ee.Number(
      ee.Algorithms.If(
        temVegetacao,
        vegetacoes.aggregate_min(
          'score_pareamento'
        ),
        999
      )
    );

    var piorScore = scorePasto.max(
      scoreVegetacao
    );

    var qualidadeGrupo = ee.String(
      ee.Algorithms.If(
        grupoCompleto.not(),
        'D_incompleto',
        ee.Algorithms.If(
          piorScore.lte(0.65),
          'A_forte',
          ee.Algorithms.If(
            piorScore.lte(1.10),
            'B_utilizavel',
            'C_exploratorio'
          )
        )
      )
    );

    return ee.Feature(
      focal.geometry()
    ).set({

      grupo_id: id,

      estrato_focal:
        focal.get('estrato_focal'),

      ano_inicio_vs:
        focal.get('ano_inicio_vs'),

      idade_vs_cartografica:
        focal.get(
          'idade_vs_cartografica'
        ),

      formacao:
        focal.get('formacao'),

      formacao_codigo:
        focal.get('formacao_codigo'),

      pureza_focal:
        focal.get('pureza_focal'),

      idade_buffer_sd:
        focal.get('idade_buffer_sd'),

      confianca_focal:
        focal.get('confianca_focal'),

      n_pastos:
        pastos.size(),

      n_vegetacoes:
        vegetacoes.size(),

      tem_pasto:
        temPasto,

      tem_vegetacao:
        temVegetacao,

      grupo_completo:
        grupoCompleto,

      melhor_score_pasto:
        scorePasto,

      melhor_score_vegetacao:
        scoreVegetacao,

      pior_score_melhores_controles:
        piorScore,

      qualidade_grupo:
        qualidadeGrupo,

      status_planet:
        'nao_revisado',

      observacao_planet:
        ''
    });
  })
);


// ============================================================
// 18. DIAGNOSTICOS
// ============================================================

print(
  'Focais amostradas antes da qualidade',
  focaisPonto.size()
);

print(
  'Focais após pureza mínima',
  focaisBuffer.size()
);

print(
  'Focais selecionadas',
  focaisSelecionados.size()
);

print(
  'Focais por estrato',
  focaisSelecionados.aggregate_histogram(
    'estrato_focal'
  )
);

print(
  'Confiança das focais',
  focaisSelecionados.aggregate_histogram(
    'confianca_focal'
  )
);

print(
  'Unidades por tipo',
  gruposComRank.aggregate_histogram(
    'unidade_tipo'
  )
);

print(
  'Qualidade dos grupos',
  resumoGrupos.aggregate_histogram(
    'qualidade_grupo'
  )
);

print(
  'Primeiro resumo',
  resumoGrupos.first()
);


// ============================================================
// 19. VISUALIZACAO
// ============================================================

var focaisMapa = gruposComRank.filter(
  ee.Filter.eq(
    'unidade_tipo',
    'focal_recuperacao'
  )
);

var pastosMapa = gruposComRank.filter(
  ee.Filter.eq(
    'unidade_tipo',
    'controle_pasto'
  )
);

var vegetacaoMapa = gruposComRank.filter(
  ee.Filter.eq(
    'unidade_tipo',
    'controle_vegetacao'
  )
);

Map.addLayer(
  focaisMapa,
  {
    color: '00BFFF'
  },
  'Focais candidatas',
  true
);

Map.addLayer(
  pastosMapa,
  {
    color: 'E6A44E'
  },
  'Controles de pastagem',
  false
);

Map.addLayer(
  vegetacaoMapa,
  {
    color: '006400'
  },
  'Controles de vegetacao',
  false
);

Map.addLayer(
  candidatosFocais.selfMask(),
  {
    palette: ['00BFFF']
  },
  'Mascara de focais candidatas',
  false
);

Map.addLayer(
  pastoCandidato.selfMask(),
  {
    palette: ['E6A44E']
  },
  'Mascara de pastagem candidata',
  false
);

Map.addLayer(
  referenciaCodigo.selfMask(),
  {
    min: 1,
    max: 3,
    palette: [
      '006400',
      '7FFF00',
      'D9EF8B'
    ]
  },
  'Referencias candidatas por formacao',
  false
);


// ============================================================
// 20. EXPORTACOES
// ============================================================

// Use nomes distintos no teste para evitar sobrescrever assets de producao.
var sufixo = CONFIG.modoTeste ? '_teste' : '';
Export.table.toAsset({collection: gruposComRank, description:'caatinga_m1_candidatos'+sufixo, assetId:CONFIG.assetGrupos+sufixo});
Export.table.toDrive({collection: resumoGrupos, description:'caatinga_m1_resumo'+sufixo, folder:CONFIG.pastaDrive, fileFormat:'CSV'});
