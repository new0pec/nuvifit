# Brisa Fit

App de treino e alimentação saudável para mulheres (protótipo web estilo iOS, PT/EN, tema claro/escuro).

- **Site:** `index.html` (gerado), servido pelo Vercel.
- **Fonte:** `src/template.html` + imagens em `src/img` e GIFs em `src/gif`. Para gerar o site: `cd src && python3 build.py`.
- **Base de dados:** Supabase (projeto `brisa-fit`, Frankfurt). Esquema e dados iniciais em `supabase/migrations/`.

## Tabelas
| Tabela | Conteúdo |
|---|---|
| `profiles` | Perfil da utilizadora: objetivo, nível, rotina, medidas, idioma, tema, subscrição |
| `food_preferences` | Alergias, alimentos que não gosta, que gosta e outros excluídos |
| `weight_entries` | Registo semanal de peso |
| `workout_sessions` | Treinos concluídos |
| `exercises` | Biblioteca de exercícios (PT/EN) |
| `recipes` | Receitas com macros, objetivos e alergénios |

Todas as tabelas têm Row Level Security: cada conta só lê e altera os seus dados; exercícios e receitas são só de leitura.

A chave usada no site é a chave pública (publishable) do Supabase, pensada para estar no navegador.
