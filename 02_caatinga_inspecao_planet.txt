// ============================================================
// MODULO 2 - INSPECAO VISUAL PLANET-NICFI
// CAATINGA
//
// Entrada:
// asset exportado pelo Modulo 1.
//
// Objetivo:
// revisar focal, pastos e referencias de vegetacao
// antes de calcular as series Sentinel-2 e Sentinel-1.
// ============================================================


// ============================================================
// 0. CONFIGURACAO
// ============================================================

var CONFIG = {

  assetGrupos:
    'projects/ee-leosbarbosas2/assets/' +
    'caatinga_m1_candidatos_teste',

  inicioPlanet: '2016-01-01',

  fimPlanet: '2026-11-01', // limite de consulta, nao garantia de mosaicos disponiveis
  assetRevisados: 'projects/ee-leosbarbosas2/assets/caatinga_m2_revisados_teste',

  cadence: 'todos',

  margemVisualizacao_m: 300,

  dimensoesGif: 700,

  quadrosPorSegundo: 1,

  ndviMin: 0,

  ndviMax: 0.8
};


// ============================================================
// 1. ENTRADAS
// ============================================================

var grupos = ee.FeatureCollection(
  CONFIG.assetGrupos
);

var planet = ee.ImageCollection(
  'projects/planet-nicfi/assets/' +
  'basemaps/americas'
)
  .filterDate(
    CONFIG.inicioPlanet,
    CONFIG.fimPlanet
  )
;
if (CONFIG.cadence !== 'todos') planet = planet.filter(ee.Filter.eq('cadence',CONFIG.cadence));

print(
  'Unidades carregadas',
  grupos.size()
);

print(
  'Unidades por tipo',
  grupos.aggregate_histogram(
    'unidade_tipo'
  )
);

print(
  'Mosaicos Planet disponíveis',
  planet.size()
);

print(
  'Primeiro mosaico Planet',
  planet.first()
);


// ============================================================
// 2. PREPARAR PLANET
// ============================================================

// A coleção já possui reflectância de superfície
// escalada por 10000.
//
// Bandas:
// B = azul
// G = verde
// R = vermelho
// N = infravermelho próximo

function prepararPlanet(img) {

  var refl = img
    .select(['B', 'G', 'R', 'N'])
    .multiply(0.0001)
    .toFloat();

  var ndvi = refl
    .select('N')
    .subtract(
      refl.select('R')
    )
    .divide(
      refl.select('N')
        .add(refl.select('R'))
    )
    .rename('NDVI');

  return refl
    .addBands(ndvi)
    .copyProperties(
      img,
      [
        'system:time_start',
        'system:time_end',
        'cadence'
      ]
    );
}

var planetPreparado = planet.map(
  prepararPlanet
);


// ============================================================
// 3. LISTAS PARA A INTERFACE
// ============================================================

var idsGrupos = grupos
  .aggregate_array('grupo_id')
  .distinct()
  .sort();




// ============================================================
// 4. PAINEIS
// ============================================================

var painel = ui.Panel({
  style: {
    width: '420px',
    padding: '10px'
  }
});

var titulo = ui.Label(
  'Inspeção Planet-NICFI',
  {
    fontWeight: 'bold',
    fontSize: '18px'
  }
);

var explicacao = ui.Label(
  'Selecione um grupo e uma unidade. ' +
  'Revise a focal, os controles de pastagem ' +
  'e as referências de vegetação.'
);

var grupoSelect = ui.Select({
  placeholder:
    'Carregando grupos...'
});

var unidadeSelect = ui.Select({
  placeholder:
    'Selecione uma unidade'
});

var visualSelect = ui.Select({
  items: [
    'RGB natural',
    'Falso colorido NIR',
    'NDVI'
  ],
  value: 'RGB natural'
});

var dataLabel = ui.Label(
  'Mosaico: não selecionado'
);

var atributosLabel = ui.Label(
  'Atributos da unidade'
);

var transicaoLabel = ui.Label(
  'Transição cartográfica: não informada',
  {
    color: '555555'
  }
);

var slider = ui.Slider({
  min: 0,
  max: 1,
  value: 0,
  step: 1,
  style: {
    stretch: 'horizontal'
  }
});

var botaoGif = ui.Button({
  label: 'Gerar GIF da unidade'
});

var botaoGrupo = ui.Button({
  label: 'Mostrar grupo completo'
});

var botaoAntesDepois = ui.Button({
  label: 'Mostrar anos estratégicos'
});

painel.add(titulo);
painel.add(explicacao);
painel.add(
  ui.Label('Grupo')
);
painel.add(grupoSelect);
painel.add(
  ui.Label('Unidade')
);
painel.add(unidadeSelect);
painel.add(
  ui.Label('Visualização')
);
painel.add(visualSelect);
painel.add(dataLabel);
painel.add(transicaoLabel);
painel.add(slider);
painel.add(botaoGrupo);
painel.add(botaoAntesDepois);
painel.add(botaoGif);
painel.add(atributosLabel);

ui.root.insert(0, painel);


// ============================================================
// 5. ESTADO DA INTERFACE
// ============================================================

var estado = {

  grupoId: null,

  grupo: null,

  unidade: null,

  colecaoLocal: null,

  listaImagens: null,

  numeroImagens: 0,

  datas: []

};


// ============================================================
// 6. ESTILOS DAS UNIDADES
// ============================================================

function camadaGrupo(grupo) {

  var focais = grupo.filter(
    ee.Filter.eq(
      'unidade_tipo',
      'focal_recuperacao'
    )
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

  Map.addLayer(
    focais.style({
      color: '00BFFF',
      fillColor: '00BFFF22',
      width: 3
    }),
    {},
    'Focal',
    true
  );

  Map.addLayer(
    pastos.style({
      color: 'FFA500',
      fillColor: 'FFA50022',
      width: 2
    }),
    {},
    'Pastagens',
    true
  );

  Map.addLayer(
    vegetacoes.style({
      color: '00A000',
      fillColor: '00A00022',
      width: 2
    }),
    {},
    'Vegetação',
    true
  );
}


// ============================================================
// 7. VISUALIZACAO PLANET
// ============================================================

function visualizarImagem(
  img,
  nomeVisual
) {

  var visual;

  if (
    nomeVisual === 'RGB natural'
  ) {

    visual = img.visualize({
      bands: ['R', 'G', 'B'],
      min: 0.02,
      max: 0.35,
      gamma: 1.15
    });

  } else if (
    nomeVisual ===
    'Falso colorido NIR'
  ) {

    visual = img.visualize({
      bands: ['N', 'R', 'G'],
      min: 0.02,
      max: 0.45,
      gamma: 1.1
    });

  } else {

    visual = img
      .select('NDVI')
      .visualize({
        min: CONFIG.ndviMin,
        max: CONFIG.ndviMax,
        palette: [
          '8C510A',
          'DFC27D',
          'F6E8C3',
          'C7EAE5',
          '5AB4AC',
          '01665E'
        ]
      });
  }

  return visual;
}

// ============================================================
// 8. ATUALIZAR MOSAICO
// ============================================================

function atualizarMosaico(indice) {

  indice = Number(indice);
  indice = Math.min(indice, estado.numeroImagens - 1);

  if (
    !estado.listaImagens ||
    estado.numeroImagens === 0
  ) {
    return;
  }

  var img = ee.Image(
    estado.listaImagens.get(indice)
  );

  var data = estado.datas[indice] ||
    'data não disponível';

  dataLabel.setValue(
    'Mosaico: ' + data +
    ' | quadro ' +
    (indice + 1) +
    ' de ' +
    estado.numeroImagens
  );

  var visual = visualizarImagem(
    img,
    visualSelect.getValue()
  );

  Map.layers().set(
    0,
    ui.Map.Layer(
      visual,
      {},
      'Planet ' + data,
      true
    )
  );
}

// ============================================================
// 9. CARREGAR UNIDADE
// ============================================================

function carregarUnidade(unidadeId) {

  if (!unidadeId || !estado.grupo) {
    return;
  }

  var unidade = ee.Feature(
    estado.grupo
      .filter(
        ee.Filter.eq(
          'unidade_id',
          unidadeId
        )
      )
      .first()
  );

  estado.unidade = unidade;
  unidade.get('ano_inicio_vs')
  .evaluate(function(ano) {

    transicaoLabel.setValue(
      ano
        ? 'Transição cartográfica MapBiomas: ' +
          ano
        : 'Transição cartográfica: não aplicável'
    );
  });

  var areaVisual = unidade.geometry()
    .centroid(1)
    .buffer(
      CONFIG.margemVisualizacao_m
    )
    .bounds();

  Map.centerObject(areaVisual, 16);

  var colecaoLocal = planetPreparado
    .filterBounds(areaVisual)
    .sort('system:time_start');

  estado.colecaoLocal = colecaoLocal;

  var numeroImagens = colecaoLocal.size();

  estado.numeroImagens = 0;
  estado.listaImagens = colecaoLocal.toList(numeroImagens.max(1));

  // Datas permanecem ordenadas como a coleção.
  var listaDatas = colecaoLocal
    .aggregate_array('system:time_start');

  numeroImagens.evaluate(function(n) {

    if (estado.unidade !== unidade) return;
    estado.numeroImagens = n || 0;
    if (!n || n === 0) {

      estado.datas = [];

      dataLabel.setValue(
        'Nenhum mosaico Planet encontrado'
      );

      slider.setMin(0);
      slider.setMax(1);
      slider.setValue(0);

      return;
    }

    listaDatas.evaluate(function(datasMillis) {
      if (estado.unidade !== unidade) return;

      estado.datas = datasMillis.map(
        function(ms) {

          var data = new Date(ms);

          return (
            data.getUTCFullYear() +
            '-' +
            String(
              data.getUTCMonth() + 1
            ).padStart(2, '0')
          );
        }
      );

      slider.setMin(0);
      slider.setMax(Math.max(1,n - 1));
      slider.setValue(0, false);

      atualizarMosaico(0);
    });
  });

  unidade.toDictionary([
    'grupo_id',
    'unidade_id',
    'unidade_tipo',
    'rank_controle',
    'ano_inicio_vs',
    'idade_vs_cartografica',
    'formacao',
    'pureza_focal',
    'pureza_controle',
    'persistencia_controle',
    'distancia_focal_m',
    'diferenca_altitude_m',
    'diferenca_declividade_graus',
    'diferenca_chuva_mm',
    'score_pareamento',
    'confianca_focal'
  ]).evaluate(function(dic) {

    if (!dic) {
      atributosLabel.setValue(
        'Atributos não disponíveis'
      );
      return;
    }

    var ordem = [
      'unidade_tipo',
      'rank_controle',
      'ano_inicio_vs',
      'idade_vs_cartografica',
      'formacao',
      'confianca_focal',
      'pureza_focal',
      'pureza_controle',
      'persistencia_controle',
      'distancia_focal_m',
      'diferenca_altitude_m',
      'diferenca_declividade_graus',
      'diferenca_chuva_mm',
      'score_pareamento',
      'grupo_id',
      'unidade_id'
    ];

    var linhas = ordem
      .filter(function(chave) {
        return dic[chave] !== undefined &&
          dic[chave] !== null;
      })
      .map(function(chave) {

        var valor = dic[chave];

        if (
          typeof valor === 'number' &&
          !Number.isInteger(valor)
        ) {
          valor = valor.toFixed(3);
        }

        return chave + ': ' + valor;
      })
      .join('\n');

    atributosLabel.setValue(linhas);
  });

  Map.layers().reset([]);

  Map.addLayer(ee.Image(0).selfMask(), {}, 'Planet');

  camadaGrupo(estado.grupo);

  Map.addLayer(
    ee.FeatureCollection([
      unidade
    ]).style({
      color: 'FFFFFF',
      fillColor: 'FFFFFF00',
      width: 4
    }),
    {},
    'Unidade selecionada',
    true
  );
}

// ============================================================
// 10. CARREGAR GRUPO
// ============================================================

function carregarGrupo(grupoId) {

  if (!grupoId) {
    return;
  }

  estado.grupoId = grupoId;

  estado.grupo = grupos
    .filter(
      ee.Filter.eq(
        'grupo_id',
        grupoId
      )
    )
    .map(function(f) {

      f = ee.Feature(f);

      var tipo = ee.String(
        f.get('unidade_tipo')
      );

      var codigoTipo = ee.Number(
        ee.Algorithms.If(
          tipo.equals(
            'focal_recuperacao'
          ),
          0,
          ee.Algorithms.If(
            tipo.equals(
              'controle_pasto'
            ),
            10,
            20
          )
        )
      );

      var rank = ee.Number(
        ee.Algorithms.If(
          f.propertyNames().contains(
            'rank_controle'
          ),
          f.get('rank_controle'),
          0
        )
      );

      return f.set(
        'ordem_interface',
        codigoTipo.add(rank)
      );
    })
    .sort('ordem_interface');

  estado.grupo
    .aggregate_array('unidade_id')
    .evaluate(function(ids) {

      unidadeSelect.items().reset(ids);

      if (ids && ids.length > 0) {
        unidadeSelect.setValue(
          ids[0],
          true
        );
      }
    });
}


// ============================================================
// 11. EVENTOS DA INTERFACE
// ============================================================

grupoSelect.onChange(
  function(valor) {

    carregarGrupo(valor);
  }
);

unidadeSelect.onChange(
  function(valor) {

    carregarUnidade(valor);
  }
);

slider.onChange(
  function(valor) {

    atualizarMosaico(valor);
  }
);

visualSelect.onChange(
  function() {

    atualizarMosaico(
      slider.getValue()
    );
  }
);

botaoGrupo.onClick(
  function() {

    if (!estado.grupo) {
      return;
    }

    Map.centerObject(
  estado.grupo.geometry().bounds()
);
  }
);


// ============================================================
// 12. PAINEL DE ANOS ESTRATEGICOS
// ============================================================

botaoAntesDepois.onClick(function() {

  if (!estado.unidade) {
    return;
  }

  var anoInicio = ee.Number(
    estado.unidade.get(
      'ano_inicio_vs'
    )
  );

  var anoFinalPlanet = ee.Number.parse(
    CONFIG.fimPlanet.slice(0, 4)
  );

  var anosAlvo = ee.List([
    anoInicio.subtract(1),
    anoInicio,
    anoInicio.add(2)
      .min(anoFinalPlanet),
    anoFinalPlanet
  ])
    .distinct()
    .sort();

  print(
    'Anos estratégicos da unidade',
    anosAlvo
  );

  anosAlvo.evaluate(function(anos) {

    anos.forEach(function(ano) {

      ano = Number(ano);

      var colecaoAno = planetPreparado
        .filter(
          ee.Filter.calendarRange(
            ano,
            ano,
            'year'
          )
        );

      var img = ee.Image(
        ee.Algorithms.If(
          colecaoAno.size().gt(0),
          colecaoAno.median(),
          ee.Image.constant([
            0, 0, 0, 0, 0
          ])
            .rename([
              'B',
              'G',
              'R',
              'N',
              'NDVI'
            ])
            .updateMask(ee.Image(0))
        )
      );

      Map.addLayer(
        visualizarImagem(
          img,
          'RGB natural'
        ),
        {},
        'Planet RGB ' + ano,
        false
      );
    });
  });
});

// ============================================================
// 13. GIF DA UNIDADE
// ============================================================

botaoGif.onClick(
  function() {

    if (
      !estado.unidade ||
      !estado.colecaoLocal || !estado.numeroImagens
    ) {
      return;
    }

    var regiaoGif =
      estado.unidade.geometry()
        .centroid(1)
        .buffer(
          CONFIG.margemVisualizacao_m
        )
        .bounds();

    var nomeVisual =
      visualSelect.getValue();

    var frames =
      estado.colecaoLocal.map(
        function(img) {

          img = ee.Image(img);

          return visualizarImagem(
            img,
            nomeVisual
          )
            .clip(regiaoGif)
            .set(
              'system:time_start',
              img.get(
                'system:time_start'
              )
            );
        }
      );

    var parametros = {

      region: regiaoGif,

      dimensions:
        CONFIG.dimensoesGif,

      framesPerSecond:
        CONFIG.quadrosPorSegundo,

      crs: 'EPSG:3857',

      format: 'gif'
    };

    print(
      'GIF Planet da unidade',
      ui.Thumbnail({
        image: frames,
        params: parametros,
        style: {
          width: '700px'
        }
      })
    );

    print(
      'URL do GIF Planet',
      frames.getVideoThumbURL(
        parametros
      )
    );
  }
);


// ============================================================
// 14. INICIALIZAR
// ============================================================

idsGrupos.evaluate(
  function(ids) {
    if (!ids) {print("Falha ao carregar grupos");return;}

    grupoSelect.items()
      .reset(ids);

    if (ids.length > 0) {

      grupoSelect.setValue(
        ids[0],
        true
      );
    }
  }
);
// CURADORIA: decisoes mantidas nesta sessao. Antes de fechar, imprima e copie
// o JSON para DECISOES_SALVAS; execute novamente para retomar.
var DECISOES_SALVAS = {}; // exemplo: {"F_..._focal": {status:"aprovado", nota:"..."}}
var decisoes = DECISOES_SALVAS;
var nota = ui.Textbox({placeholder:'Observacao da unidade'});
painel.add(nota);
['aprovado','rejeitado','duvidoso'].forEach(function(status){
  painel.add(ui.Button(status, function(){
    var id=unidadeSelect.getValue(); if(!id) return;
    decisoes[id]={status:status,nota:nota.getValue()};
    print('Decisao registrada',id,status);
  }));
});
painel.add(ui.Button('Imprimir decisoes para salvar',function(){print(JSON.stringify(decisoes));}));
painel.add(ui.Button('Criar tarefa de exportacao dos aprovados',function(){
  var ids=Object.keys(decisoes).filter(function(id){return decisoes[id].status==='aprovado';});
  if(!ids.length){print('Nenhuma unidade aprovada.');return;}
  var notas={}; ids.forEach(function(id){notas[id]=decisoes[id].nota || '';});
  var aprovados=grupos.filter(ee.Filter.inList('unidade_id',ids)).map(function(f){
    return f.set({status_planet:'aprovado',observacao_planet:ee.Dictionary(notas).get(f.get('unidade_id'))});
  });
  var gruposIds=aprovados.aggregate_array('grupo_id').distinct();
  var completos=ee.FeatureCollection(gruposIds.map(function(id){
    var g=aprovados.filter(ee.Filter.eq('grupo_id',id));
    var h=ee.Dictionary(g.aggregate_histogram('unidade_tipo'));
    return ee.Feature(null,{grupo_id:id,ok:ee.Number(h.get('focal_recuperacao',0)).eq(1).and(ee.Number(h.get('controle_pasto',0)).gt(0)).and(ee.Number(h.get('controle_vegetacao',0)).gt(0))});
  })).filter(ee.Filter.eq('ok',1));
  var saida=aprovados.filter(ee.Filter.inList('grupo_id',completos.aggregate_array('grupo_id')));
  print('Unidades aprovadas em grupos completos',saida.size());
  Export.table.toAsset({collection:saida,description:'caatinga_m2_revisados',assetId:CONFIG.assetRevisados});
}));
