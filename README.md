# Aprendendo com o pixel
### Trajetórias de recuperação da vegetação na Caatinga

> Como distinguir sinais de recuperação da vegetação das oscilações naturais da paisagem semiárida?

Este projeto explora o potencial do sensoriamento remoto para compreender trajetórias de recuperação da vegetação na Caatinga. A proposta combina o histórico de uso e cobertura da terra com imagens de satélite, referências locais e informações de precipitação, buscando identificar indicadores que possam subsidiar o aprimoramento de estratégias de monitoramento.

## A ideia: comparar trajetórias, não apenas pixels

Uma área em regeneração é analisada em relação a duas referências próximas: uma pastagem persistente e uma área de vegetação nativa cartograficamente estável, preferencialmente da mesma formação vegetal. A proximidade e a similaridade ambiental orientam a seleção, sem pressupor que as áreas sejam ecologicamente equivalentes.

![Esquema de busca e pareamento](figuras/pareamento.svg)

A busca considera o histórico de cobertura, a homogeneidade dos polígonos, a persistência das classes, a distância e características ambientais como relevo e precipitação. Mais de uma referência candidata pode ser mantida para revisão visual.

## Da paisagem à série temporal

```mermaid
flowchart LR
    B[Base histórica<br/>MapBiomas] --> M1[1. Prospectar<br/>e parear áreas]
    M1 --> A[(Áreas candidatas)]
    A --> M2[2. Inspecionar<br/>e revisar]
    M2 --> C[(Áreas revisadas)]
    C --> M3[3. Extrair<br/>séries temporais]
    M3 --> R[Análises no R]
```

| Etapa | O que buscamos | Resultado |
| --- | --- | --- |
| **1 · Prospecção** | Identificar trajetórias de regeneração e referências locais comparáveis a partir do MapBiomas. | Polígonos candidatos e grupos pareados. |
| **2 · Curadoria** | Examinar o histórico visual das áreas com imagens Planet, composições RGB, infravermelho, NDVI e GIFs. | Grupos revisados, com decisões documentadas. |
| **3 · Séries temporais** | Explorar respostas espectrais, radar e precipitação nas mesmas unidades espaciais. | Dados tabulares para análises no R. |

## O que podemos aprender?

![Trajetórias conceituais de recuperação](figuras/trajetorias.svg)

- Quais indicadores ajudam a distinguir regeneração, pastagem e vegetação de referência?
- Como a sazonalidade e a chuva influenciam esses sinais?
- Quando uma trajetória começa a se diferenciar da condição inicial?
- Quais sinais são consistentes entre sensores, formações vegetais e contextos ambientais?

O objetivo é explorar essas perguntas e identificar caminhos promissores para o monitoramento — não estabelecer, nesta etapa, um protocolo definitivo ou um limiar universal de recuperação.

## Dados e ferramentas

| Fonte | Papel na análise |
| --- | --- |
| [MapBiomas Brasil](https://brasil.mapbiomas.org/) | Histórico de cobertura, transições e seleção de áreas. |
| [Planet-NICFI](https://developers.google.com/earth-engine/datasets/catalog/projects_planet-nicfi_assets_basemaps_americas) | Inspeção visual de maior detalhe, conforme disponibilidade e acesso. |
| [Sentinel-2](https://developers.google.com/earth-engine/datasets/catalog/COPERNICUS_S2_SR_HARMONIZED) | Índices espectrais de vegetação, umidade e exposição do solo. |
| [Sentinel-1](https://developers.google.com/earth-engine/datasets/catalog/COPERNICUS_S1_GRD) | Resposta radar e indicadores complementares ao óptico. |
| [CHIRPS](https://developers.google.com/earth-engine/datasets/catalog/UCSB-CHG_CHIRPS_DAILY) | Contexto pluviométrico e sazonalidade. |
| [SRTM](https://developers.google.com/earth-engine/datasets/catalog/USGS_SRTMGL1_003) | Relevo para apoiar o pareamento. |

Processamento no Google Earth Engine e análise de séries temporais no R.

## Organização dos scripts

- `00_caatinga_base_mapbiomas.txt` — biblioteca cartográfica compartilhada.
- `01_caatinga_prospeccao_pareamento.txt` — seleção e pareamento.
- `02_caatinga_inspecao_planet.txt` — inspeção visual e curadoria.
- `03_caatinga_series_temporais.txt` — extração e exportação dos indicadores.

Para execução, configurações, critérios e detalhes das saídas, consulte o [guia técnico](LEIA_ME_caatinga.txt).

## Uma ferramenta em desenvolvimento

Esta é uma abordagem exploratória, aberta à revisão dos critérios, indicadores e escalas de análise. As referências cartográficas não comprovam conservação ecológica; os sinais remotos não substituem a avaliação de campo. A comparabilidade ambiental e a independência espacial das amostras devem ser avaliadas antes de inferências mais amplas. Os scripts foram revisados sintaticamente, mas ainda requerem testes de execução no Earth Engine.

**Contribuições são bem-vindas**, especialmente para aproximar os sinais observados por satélite das dimensões ecológicas avaliadas em campo e identificar contextos em que a abordagem pode ser útil.
