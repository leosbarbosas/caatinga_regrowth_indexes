# Aprendendo com o pixel — Caatinga V10

Atlas científico de sinais remotos da regeneração da vegetação. **V10: código consolidado para teste operacional; resultados empíricos documentados pertencem à V9.1.** Nova campanha, sem dependência de assets V4/V9. O monitoramento de sinais não constitui validação de recuperação ecológica, biomassa, densidade ou diversidade.

## Como investigamos

O [guia visual de hipóteses, testes e decisões](PROTOCOLO.md) detalha o desenho científico e os critérios de interpretação.

![Pareamento local](documentacao/pareamento.png)

![Propriedades dos sinais](documentacao/metricas.png)

## Arquitetura

```mermaid
flowchart TD
  subgraph GEE[Google Earth Engine — Code Editor]
    A[01 Amostragem integrada] --> A1[Base raster + ROI]
    A1 --> A2[210 focais como meta: 10 por estrato]
    A2 --> A3[Lotes de pareamento criados automaticamente]
    A3 --> B[02 Extração integrada: auditoria + união]
    B --> C[Sentinel-1/2 + CHIRPS mensal]
    B --> D[Histórico MapBiomas anual]
    B --> E[PALSAR anual opcional]
  end
  subgraph R[R / RStudio]
    C --> F[03 Atlas científico]
    D --> F
    E --> F
    C --> H[04 Robustez científica]
    D --> H
    F --> I[Condição e trajetória: interpretação]
    H --> I
    I --> J[Matriz de evidências e recomendações]
  end
  J -. etapa futura .-> K[05 Áreas externas e avaliação independente]
```

![Arquitetura ilustrada](documentacao/fluxo.png)

## Antes de executar

- Ambiente: Code Editor do Earth Engine e projeto habilitado; R >= 4.1 e pacotes `tidyverse`, `data.table`, `ggplot2`, `glmnet`.
- `ROOT_V10`, `CAMPANHA`, `PASTA_DRIVE` e `TAM_LOTE` estão no topo dos dois scripts GEE. A configuração padrão utiliza `projects/ee-leosbarbosas2/assets/`, `atlas_v10`, `GEE_exports` e 21 focais por lote. Os dois scripts devem compartilhar ROOT, tag e tamanho de lote. Para uma nova realização, use nova tag e semente; os leitores R procuram a tag `atlas_v10`, portanto adapte os padrões de leitura se trocar a tag.
- Não apague os assets V9.1; não são entradas da V10. As fontes públicas MapBiomas C11 e a delimitação do bioma são incorporadas nos dois arquivos, sem `require()` de repositórios pessoais.
- Desenho: três formações (floresta, savana, herbácea-arbustiva classe 77 beta), sete anos de detecção 2017–2023, dez focais por estrato, meta de 210. Raio 50 m, pureza mínima 0,55, até três referências de pastagem e três de vegetação estável, persistência mínima 0,70, busca 500 m–15 km. A semente 1042 é reprodutível; uma nova semente não garante ausência de sobreposição com a V9.1. Cotas e completude devem ser auditadas, não pressupostas.

## 1. Amostragem — `GEE/01_amostragem_integrada.js`

Copie o arquivo para o Code Editor. O mesmo arquivo identifica a etapa pelo estado dos assets da campanha:

1. Primeira execução: gera tarefas de base raster e ROI. Acione as duas na aba Tasks. Aguarde ambas concluídas.
2. Segunda execução: cria a tarefa de sorteio das focais. Acione e aguarde. O sorteio é estratificado, com sobreamostragem de candidatos e filtro espacial/pureza.
3. Terceira execução: consulta o total efetivo de focais e cria todos os lotes de pareamento (21 por lote, 10 tarefas se 210 focais). Não precisa editar offsets. Acione as tarefas. Uma nova execução após a conclusão gera somente lotes cujo asset esteja ausente. Não reexecute enquanto tarefas equivalentes estiverem em andamento.

O script não consegue iniciar automaticamente as exportações na interface Code Editor; o usuário deve acionar cada Task. As etapas intermediárias preservam a materialização computacional para reduzir risco de timeout. Se houver cotas abaixo da meta, registre os estratos; não redistribua sem revisão metodológica. Não mude o tamanho de lote durante uma campanha. A extensão espacial padrão é o bioma integral.

## 2. Extração — `GEE/02_extracao_integrada.js`

Execute apenas após a conclusão dos lotes do primeiro módulo. O código verifica existência, número de focais, chaves, completude e união dos lotes; grupos com referências faltantes são registrados e preservados para filtros no R. Confirme o diagnóstico de estratos e completude no Console. Em produção, cria também o asset consolidado, se ausente.

- Opcionalmente, para testar uma nova instalação, rode com `DIAGNOSTICO=true` e `MES_TESTE='2026-11-01'` (seis grupos). Confira o CSV de diagnóstico: qualidade, colunas, datas, órbita e chuva. Se necessário, teste março de 2025. O diagnóstico não substitui a auditoria da amostra completa.
- Para produção, use `DIAGNOSTICO=false` (se o diagnóstico já funcionou, não precisa repeti-lo) para gerar as 10 exportações anuais mensais (119 meses: jan/2017–nov/2026), histórico MapBiomas 2014–2025 e PALSAR anual 2015–2025 se `EXPORTAR_PALSAR=true`. Acione todas as tarefas. A união dos lotes é usada diretamente e não depende da finalização do asset consolidado. O código não deve ser executado novamente enquanto tarefas equivalentes estiverem pendentes, nem misturar arquivos anuais com exportação única.
- O PALSAR pode ter anos sem observações (como 2025 na V9.1). Ausências são preservadas, não interpoladas. 2026 é parcial; não extrapolar classes MapBiomas para 2026.

### Dados exportados

| Arquivo | Escala temporal | Função |
|---|---|---|
| `caatinga_m3_mensal_*_atlas_v10_completo.csv` | Mensal, jan/2017–nov/2026 | 12 índices, média, DP, P10/P50/P90, contagem de pixels, qualidade por índice, metadados S1, CHIRPS |
| `caatinga_historico_mapbiomas_2014_2025_atlas_v10.csv` | Anual | Pastagem, primária, secundária, formações, evento VS e usos antrópicos; proporções de pixels cartográficos, não frações biofísicas |
| `caatinga_palsar_anual_atlas_v10.csv` | Anual (opcional) | Banda L, HH/HV, métricas relativas, data/ângulo e qualidade |

O núcleo é NDVI, EVI, NBR, NBR2, VH, VV, RVI. Complementares: BSI, NDMI, NDRE, PSRI, SAVI. A amplitude espacial P90−P10, as amplitudes temporais, tendências e velocidades são derivadas no R. Texturas, EVI2, MSAVI, NIRv, MTCI, razão VH/VV e diferença VH−VV não são exportados por padrão. Dynamic World e EMIT saem da arquitetura. Os cálculos legados de índices não selecionados no código não entram nos redutores/seletores de produção. Não interprete NBR, NBR2, VH ou RVI como medidas diretas de madeira ou biomassa.

## 3. Atlas e 4. Robustez — R

Extraia o ZIP; use a pasta `R/` como diretório de trabalho. Copie os CSVs de produção para `R/dados/`, uma única campanha. Não inclua arquivos de diagnóstico, nem sobreponha CSVs anuais e um CSV completo. Os leitores verificam chaves, duplicidades e os 119 meses nominais; não exigem dados válidos em todos os meses. Descompacte o CSV se recebeu ZIP.

```r
install.packages(c('tidyverse','data.table','ggplot2','glmnet'))
source('03_atlas.R')
source('04_robustez.R')
```

O primeiro módulo gera `resultados_atlas/` (tabelas, figuras, síntese textual); o segundo contém três fases internas (sensibilidade, ganho incremental/controles, matriz), gerando `resultados_07A/`, `resultados_07B/` e `resultados_matriz/`. Os nomes de saída 07A/B foram preservados para compatibilidade; não são scripts externos. Para CLI a partir da pasta R: `Rscript 03_atlas.R dados resultados_atlas` e `Rscript 04_robustez.R dados`. O módulo 04 é computacionalmente mais custoso, sobretudo por avaliar controles e múltiplas janelas para as 72 métricas. `SENS_ESPACIAL_COMPLETA` controla a expansão de cenários espaciais.

## Localizador de resultados

| Pergunta | Produto |
|---|---|
| Quais índices distinguem coberturas? | 03 `03_separabilidade_*`; 04 `02_sensibilidade_sintese` |
| Quais captam transformação? | 03 `28_prancha_A_*`, `27_velocidade_*`; 04 `12_transformacao_*` |
| Quando ocorre a mudança? | 03 `23_envelopes_por_ano_deteccao` e Pranchas A/B |
| Como são fenologia e heterogeneidade? | 03 `07_fenologia_anual`; 04 `03_fenologia_todos` |
| Resultados resistem a chuva, pureza, qualidade, referências e órbita? | 04 `00_cenarios`, `02_sensibilidade_*`, `08_evento_*` |
| O que acrescenta ao NDVI em áreas reservadas? | 04 `05_ganho_vs_NDVI`, `06_desempenho_bloco` |
| As mudanças excedem controles? | 04 `10_evento_controles`, `11_evento_diferencas`, `12_transformacao_*` |
| Quais indicadores manter? | `resultados_matriz/` + `evidencias_V9_1/matriz_decisao_V10.csv` |

## Evidência e interpretação

A nota técnica PDF apresenta os métodos antes dos resultados, diagramas didáticos, resultados V9.1 e a seleção V10. A Prancha A empírica foi recalculada para painel fixo −2 a +3 anos com pelo menos seis meses comuns e escala local fixa; 0 e 1 são medianas locais de referência, não porcentagem de restauração. A Prancha B mostra velocidade da mudança excedente comparada aos controles. O tamanho amostral varia e deve aparecer junto às estimativas.

As tabelas em `evidencias_V9_1/` são evidências exploratórias da campanha anterior, não resultados V10. `matriz_todas_metricas.csv` preserva a investigação ampliada das 119 métricas; `matriz_decisao_V10.csv` registra as 18 famílias, decisões e magnitudes por formação. A avaliação independente fica para depois; não há semáforo validado. O script de reprodução de figuras em Python é auxiliar histórico (requer adaptar os caminhos dos bancos originais; CSV mensal de ~557 MB não acompanha o pacote).

## Estado da versão

Scripts JavaScript submetidos a `node --check` e PDF renderizado para inspeção. Não foi possível testar o grafo do Earth Engine nem executar R nesta preparação. A meta de 210 focais, a disponibilidade efetiva dos sensores e o desempenho computacional devem ser confirmados no ambiente real. Os testes exploratórios V9.1 são descritivos; sem IC formais e sem validação independente. A V10 não é uma versão já operacionalmente homologada.
