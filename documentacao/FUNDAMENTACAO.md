# Matriz de fundamentação: dimensão de interesse × sinal remoto

A literatura sustenta a investigação de proxies, não equivalência direta a atributos biofísicos. A matriz deve ser confrontada com as duas capacidades independentes (discriminação cartográfica e sensibilidade temporal) e, posteriormente, avaliação independente. Não se trata de revisão sistemática nem avaliação formal da qualidade da evidência.

| Interesse ecológico | Família observável | Indicadores candidatos | Limite |
|---|---|---|---|
| Atividade vegetativa e fenologia | Contraste vermelho/NIR, ajuste de solo, red-edge e distribuição temporal | NDVI, EVI, EVI2, SAVI, MSAVI, NIRv, NDRE; P10/P90/amplitude/duração | Sensível a verdor; não mede biomassa, cobertura física ou diversidade diretamente. |
| Pigmentos e senescência | Contraste de pigmentos/red-edge | PSRI, MTCI, NDRE | PSRI é candidato exploratório; não é medida de NPV, lignina ou biomassa lenhosa. MTCI é sensível a denominador pequeno. |
| Exposição espectral e condição da cobertura | Contraste visível/NIR/SWIR | BSI, NBR, NBR2, NDMI | Mistura de material verde/seco, solo e umidade. NBR2 tem mesma fórmula do NDTI; literatura de resíduos é apoio indireto, não validação na Caatinga. |
| Resposta associada à estrutura e umidade | Intensidade e composição do retroespalhamento | VH, VV, RVI, razão VH/VV, diferença VH−VV | Dependência de umidade, topografia, ângulo, biomassa herbácea e geometria. RVI e razão estão matematicamente ligados. Não mede densidade ou altura diretamente. |
| Organização espacial da resposta | Dispersão e contraste local | DP espacial, P90−P10, texturas locais dos índices | Descreve sinal, não complexidade/heterogeneidade ecológica; pode sofrer efeito de entorno, speckle e suporte. Menor dispersão não significa necessariamente melhor condição. |

## Referências de partida já discutidas

- Remote Sensing Phenology of the Brazilian Caatinga and Its Environmental Drivers (2022): https://doi.org/10.3390/rs14112637 — fenologia e contexto ambiental.
- Constraints and Opportunities for Detecting Land Surface Phenology in Drylands (2021): https://doi.org/10.34133/2021/9859103 — interpretação de séries em terras secas.
- Gao (1996): https://doi.org/10.1016/S0034-4257(96)00067-3 — base física de índices de água no infravermelho; formulação original não é idêntica ao NDMI Sentinel-2.
- Spectral Indices to Improve Crop Residue Cover Estimation under Varying Moisture Conditions (2016): https://doi.org/10.3390/rs8080660 — influência de umidade em índices SWIR/resíduos.
- A Comparison of Estimating Crop Residue Cover from Sentinel-2 Data Using Empirical Regressions and Machine Learning Methods (2020): https://doi.org/10.3390/rs12091470 — NDTI/resíduos em contexto agrícola.
- Jesus et al. (2023): https://doi.org/10.1007/s40333-023-0017-4 — atributos SAR e inventário florestal na Caatinga; evidência para modelos combinados, não validação de VH isolado.
- Thijssen et al. (2025): https://doi.org/10.1002/rse2.70006 — relações VH com volume de copas, área basal e biomassa herbácea em savanas; extrapolação à Caatinga deve ser testada.
- Olofsson et al. (2014): https://doi.org/10.1016/j.rse.2014.02.015 — referência independente e avaliação de classificação; a campanha atual não é uma amostra probabilística de todo o bioma.

## Regra de seleção científica (não um índice composto)
Registrar, por formação e por métrica: magnitude e direção de separabilidade; ganho sobre NDVI em blocos reservados; redundância residual; estabilidade perante cenários; magnitude e direção da transformação nas janelas de detecção comparada aos controles; cobertura válida; interpretação física e lacunas. Um sinal pode ser útil somente para condição, somente para trajetória, para ambas, ou para nenhuma das duas no desenho atual. Não somar esses critérios em uma nota ecológica. A validação externa permanece pendente.
