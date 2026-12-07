# Aprendendo com o pixel: captando sinais vitais da vegetação na Caatinga

**Atlas de indicadores de sensoriamento remoto para monitoramento da regeneração**

O objetivo é identificar quais sinais remotos, sobretudo a partir de imagens orbitais gratuitas, de fácil acesso e ampla disponibilidade, são capazes de distinguir coberturas de referência e quais acompanham sua transformação, em cada formação vegetal. A seleção final decorre do diagnóstico e dos testes de robustez, não de uma pontuação de sucesso ecológico.

## O que pretendemos responder?

![Quatro eixos da investigação: condição, transformação, heterogeneidade e complementaridade](documentacao/quatro_eixos.svg)

## 1. Como construímos a comparação?

![Focais e referências locais](documentacao/pareamento.png)

Cada focal é comparada com referências próximas de pastagem persistente e vegetação nativa estável (até três de cada). A V10 prevê dez focais por combinação de formação e ano de detecção da regeneração a partir do MapBiomas, Coleção 11 (2017–2023), totalizando até 210 grupos. As cotas, pureza, referências faltantes e locais reutilizados são auditados.

## 2. O que o pixel informa?

![Intensidade, dispersão e amplitude](documentacao/metricas.png)

| Família de sinais | Indicadores | Interpretação possível | Referências científicas (DOI) |
|---|---|---|---|
| Verdor e fenologia | NDVI, EVI | Verdor, atividade vegetativa espectral e sazonalidade | [Huete et al. (2002)](https://doi.org/10.1016/S0034-4257(02)00096-2); [Cunha et al. (2022) — Caatinga](https://doi.org/10.3390/rs14112637) |
| Verdor e influência do solo | SAVI | Atividade vegetativa espectral com ajuste para influência do fundo de solo | [Huete (1988)](https://doi.org/10.1016/0034-4257(88)90106-X) |
| Red edge e pigmentos | NDRE | Sensibilidade à clorofila e às propriedades do dossel | [Delegido et al. (2011)](https://doi.org/10.3390/s110707063) |
| Resposta NIR/SWIR | NBR | Contraste espectral sensível a perturbações, mudanças da cobertura e recuperação pós-fogo | [Estudo de recuperação pós-fogo (2019)](https://doi.org/10.1088/1748-9326/ab083d); [Estudo em gradiente semiárido (2023)](https://doi.org/10.1016/j.ecoinf.2023.102304) |
| Resposta SWIR/SWIR | NBR2 | Sensibilidade à umidade e à composição espectral de solo e material vegetal seco | [Estudo sobre resíduos vegetais e umidade (2016)](https://doi.org/10.3390/rs8080660) (mesma formulação do NDTI) |
| Resposta NIR/SWIR | NDMI | Sensibilidade à água na vegetação e à condição espectral da cobertura | [Gao (1996)](https://doi.org/10.1016/S0034-4257(96)00067-3) (fundamentação física; bandas distintas do NDMI utilizado) |
| Exposição espectral do solo | BSI | Contraste associado ao solo exposto; não equivale à sua fração de cobertura | [Revisão sobre identificação de solo exposto (2025)](https://doi.org/10.3390/rs17040630) |
| Pigmentos e senescência | PSRI | Contraste espectral associado a mudanças de pigmentos durante a senescência | [Merzlyak et al. (1999)](https://doi.org/10.1034/j.1399-3054.1999.106119.x); [Sims & Gamon (2002)](https://doi.org/10.1016/S0034-4257(02)00010-X) |
| Radar — polarização cruzada | VH | Sensibilidade à dispersão volumétrica, elementos vegetais e umidade | [Thijssen et al. (2025) — savanas](https://doi.org/10.1002/rse2.70006); [Jesus et al. (2023) — Caatinga](https://doi.org/10.1007/s40333-023-0017-4) |
| Radar — copolarização | VV | Sensibilidade à superfície, rugosidade, umidade e interação solo–vegetação | [Thijssen et al. (2025)](https://doi.org/10.1002/rse2.70006); [Jesus et al. (2023)](https://doi.org/10.1007/s40333-023-0017-4) |
| Radar — resposta relativa | RVI | Contribuição relativa das polarizações; derivado de VH e VV em escala linear | [Estudo comparativo de índices radar (2025)](https://doi.org/10.1111/plb.70036) (distingue RVI dual-pol de DpRVI) |
| Dispersão e dinâmica | DP, percentis, amplitudes, velocidades | Variabilidade espacial e temporal dos sinais anteriores | Métricas descritivas do atlas; contexto fenológico: [Cunha et al. (2022)](https://doi.org/10.3390/rs14112637) |

As referências fundamentam a interpretação física dos sinais ou documentam aplicações relacionadas, não validam automaticamente os índices como medidas de regeneração na Caatinga. As adaptações às bandas Sentinel-2 (especialmente PSRI e NDMI) e a transferência de resultados de outros ecossistemas exigem cautela.

Média, DP e P10/P50/P90 espaciais são extraídos no GEE. A amplitude P90−P10 e as métricas temporais são calculadas no R. DP descreve dispersão, não configuração espacial. Nenhum desses sinais mede diretamente densidade, biomassa ou diversidade.

## 3. Duas capacidades distintas

![Condição e transformação](documentacao/condicao_transformacao.png)

Um indicador pode distinguir muito bem as referências e ainda assim não captar mudanças durante a regeneração. Por isso, as duas capacidades são avaliadas separadamente, por formação.

![Janelas relativas à detecção MapBiomas](documentacao/janelas.png)

O ano zero é o estabelecimento identificado pelo MapBiomas, não necessariamente o início ecológico. Comparamos meses equivalentes antes e depois, descontando mudanças contemporâneas dos controles. Para comparar velocidades, dividimos a mudança pelo intervalo em anos. Usamos também painéis fixos e escalas constantes, quando há suporte suficiente.

## 4. Hipóteses e testes

![Grafo de hipóteses, testes e decisões](documentacao/grafo_decisao.svg)

| Hipótese | O que pode explicar o resultado alternativamente? | Como testar? |
|---|---|---|
| Radar acrescenta informação ao NDVI | Solo, chuva, geometria, diferenças regionais | Ganho incremental em blocos espaciais; ajuste climático e orbital |
| Sinais mudam mais perto da detecção | Seleção MapBiomas, sazonalidade, mudança das referências | Janelas equivalentes, painel fixo, pseudofocais, velocidades |
| Heterogeneidade acrescenta informação | Speckle, bordas, mistura de pixels | Comparar DP, amplitude e evidências históricas de textura; testar ganho incremental |
| Herbáceo-arbustiva tem resposta própria | Classe 77 beta, histórico misto, vegetação baixa | Histórico anterior por classe; subconjunto com pastagem consistente |
| PALSAR corrobora o radar Sentinel-1 | Datas e condições de umidade diferentes | Comparação de mudanças nas mesmas áreas; ajuste por data de aquisição como teste adicional |

## 5. Do diagnóstico à recomendação

| Etapa | Procedimento | Resultado |
|---|---|---|
| Atlas (03) | Analisar todos os 12 índices e métricas disponíveis | Condição, trajetória, fenologia, heterogeneidade e clima |
| Robustez (04) | Variar qualidade, pureza, referências, chuva e órbita; comparar controles e modelos | Estabilidade, complementaridade e ganho sobre NDVI |
| Síntese (04) | Confrontar literatura, condição, transformação e robustez | Matriz de evidências por formação e finalidade |
| Avaliação externa (futura) | Polígonos independentes, interpretação cega e campo quando disponível | Concordância e limites de aplicação |

![Matriz condição e transformação](documentacao/quadrantes.png)

**Regras de decisão:** manter no núcleo se houver contribuição útil e razoavelmente robusta; manter como complementar se informar uma propriedade relevante ou contexto específico; retirar da extração padrão se o ganho não justificar a redundância ou o custo; declarar inconclusivo quando faltar suporte ou os sinais divergirem. Não somar evidências redundantes nem impor uma direção universal de melhoria.

## 6. Exemplos de evidência já obtida (V9.1)

![Ganho incremental V9.1](documentacao/ganho.png)

A combinação NDVI + VH + NBR2 apresentou AUC 0,961 na savana e 0,789 na herbáceo-arbustiva, contra 0,905 e 0,702 do NDVI isolado. Isso demonstra ganho de discriminação cartográfica no desenho testado, não sucesso ecológico.

![Prancha A — trajetórias empíricas V9.1](documentacao/prancha_A.png)

![Prancha B — velocidades empíricas V9.1](documentacao/prancha_B.png)

A posição relativa 0–1 representa as referências locais, não percentual de recuperação. As velocidades descrevem mudanças excedentes às referências. Os resultados sugerem desaceleração de alguns sinais florestais, mas não demonstram estabilização ecológica.

## 7. Como reproduzir?

![Fluxo dos módulos](documentacao/fluxo.png)

O fluxo utiliza dois scripts no Google Earth Engine e dois no R/RStudio:

| Ambiente | Módulo | Função |
|---|---|---|
| GEE | `01_amostragem_integrada.js` | Base, focais e referências em lotes automáticos |
| GEE | `02_extracao_integrada.js` | Auditoria, união dos lotes e extração Sentinel/CHIRPS, MapBiomas e PALSAR opcional |
| R | `03_atlas.R` | Diagnóstico científico e trajetórias |
| R | `04_robustez.R` | Sensibilidade, controles, ganho incremental e matriz de evidências |

A série mensal abrange janeiro de 2017 a novembro de 2026. No GEE, finalize as tarefas de cada etapa antes de avançar. Para produção, use `DIAGNOSTICO=false` no módulo 02; se o diagnóstico já funcionou, não o repita.

Consulte o [guia detalhado de execução](EXECUCAO.md) para configurações, dependências, arquivos e localização dos resultados, e as tabelas de evidências da V9.1 em `evidencias_V9_1/`. Os resultados V10 ainda precisam ser produzidos e confrontados com os da V9.1. Os testes anteriores são exploratórios, sem intervalos de confiança formais nem validação ecológica independente.

> **Princípio central:** observar → comparar → testar explicações alternativas → revisar → recomendar. Uma conclusão pode ser reaberta se mudar a escala, a amostra ou a evidência independente.

Inspirado conceitualmente em Besta et al. (2024), [Graph of Thoughts](https://doi.org/10.1609/aaai.v38i16.29720). Trata-se de um protocolo científico explícito, não de uma implementação computacional do algoritmo.
