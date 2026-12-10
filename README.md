# Vanta Natives

Catálogo de natives do GTA VI (build Xbox Series `1.0.2.1`) para escrita de mods.

**6.829 natives** com nome canônico, hash 64-bit e RVA do handler verificada no binário.

> **Estado dos parâmetros**: nenhum parâmetro está documentado ainda — não existe fonte
> pública de assinaturas para este build. Cada native é chamável por nome, mas a
> aridade e os tipos precisam ser descobertos e verificados. O catálogo marca isso
> explicitamente com `params: null` em vez de chutar.

## O que tem aqui

| Arquivo | Descrição |
|---|---|
| `data/vise-1.0.2.1.json` | dados vendorizados do VISE (MIT), verbatim |
| `schema/catalog.schema.json` | JSON Schema do catálogo |
| `docs/` | site estático navegável (busca, filtro por namespace) |
| `tools/build.py` | valida os dados e gera `docs/data.json` |
| `tools/validate.py` | checa invariantes e a procedência |

## Uso

```
python -I tools/build.py       # valida e regenera site/data.json
python -I tools/validate.py    # confere invariantes
```

Abra `docs/index.html` no navegador. Não precisa de servidor.

## Como chamar uma native

Com o runtime do VISE carregado em Luau:

```lua
-- nome -> hash -> handler, resolvido em runtime
local ped = PLAYER.PLAYER_PED_ID()
local coords = ENTITY.GET_ENTITY_COORDS(ped, true)
```

A documentação de assinatura de cada função ainda não existe; comece pelos nomes
autoexplicativos e valide o comportamento em jogo.

## Procedência e licença

Os dados vêm do [VISE](https://github.com/letilav0/VISE), sob licença MIT
(ver `NOTICE.md`). Nenhum build vazado, dump proprietário ou material obtido
contornando proteção foi usado para produzir este catálogo.

O código deste repositório é MIT (ver `LICENSE`).
