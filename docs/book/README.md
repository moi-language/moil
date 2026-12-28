# Aprenda Moi · Roteiro de estudo

[Comece pelo Hello, world!](linguagem/programas/hello-world.md) ou escolha no mapa a primeira tarefa que você ainda não consegue resolver. Ao longo do livro, você vai construir uma bilheteria, descobrir como ela pode vender mais lugares do que tem e levar a regra de venda até um módulo WebAssembly.

[Índice alfabético](indice.md) · [Erros frequentes](#encontrar-um-erro-pelo-sintoma) · [Biblioteca padrão](https://moi-language.github.io/moidoks/pt-br/reference/)

```mermaid
flowchart LR
    A["Programas e variáveis"] --> B["Posse e empréstimos"] --> C["Decisões e funções"]
    C --> D["Dados e algoritmos"] --> E["Tipos e contratos"]
    E --> F["Erros e testes"] --> G["Concorrência e execução"]
```

As pastas agrupam assuntos. Os números indicam a ordem de leitura sugerida. Em cada página, **●** marca o capítulo aberto dentro da pasta. Salve a página nos favoritos para voltar ao mesmo ponto.

## Como estudar

1. Abra uma pasta vazia e use um único arquivo `Main.moi`. Use o programa de cada capítulo como novo ponto de partida. O laboratório de importação MON também cria um contrato em arquivo.
2. Antes de executar, cubra a saída esperada e tente prevê-la. Use `moil check Main.moi` para verificar o arquivo e `moil run Main.moi` para observar seu comportamento.
3. Faça uma alteração por vez. Quando aparecer um erro, procure o código, a posição em `Main.moi` e a expressão destacada. Desfaça a alteração, confirme a saída e resolva a pergunta antes de abrir a resposta.
4. Ao concluir cada pasta, faça a tarefa de revisão do índice local. Se travar, volte ao capítulo indicado e tente novamente com outros valores.

## Índice por assunto

### 📁 [Linguagem](linguagem/README.md)

- 📁 [Programas e variáveis](linguagem/programas/README.md)
  - [01 · Hello, world!](linguagem/programas/hello-world.md)
  - [02 · O primeiro ingresso](linguagem/programas/terminal.md)
  - [03 · O que muda depois de uma venda?](linguagem/programas/variaveis.md)
- 📁 [Posse e empréstimos](linguagem/memoria/README.md)
  - [04 · Transferir a posse com SoloPointer](linguagem/memoria/posse.md)
  - [05 · Empréstimos e exclusividade](linguagem/memoria/emprestimos.md)
- 📁 [Decisões e funções](linguagem/decisoes/README.md)
  - [06 · Vender o último lugar](linguagem/decisoes/condicoes.md)
  - [07 · Uma regra que pode ser testada](linguagem/decisoes/funcoes.md)
  - [08 · Decisões com enum e match](linguagem/decisoes/match.md)

### 📁 [Dados e algoritmos](dados/README.md)

- 📁 [Arrays e percursos](dados/percursos/README.md)
  - [09 · Percorrer uma fila de pedidos](dados/percursos/fila.md)
  - [10 · Quando interromper uma fila](dados/percursos/for.md)
  - [11 · Quando uma função altera o array](dados/percursos/mutacao.md)
- 📁 [Registros e classes](dados/modelagem/README.md)
  - [12 · Um recibo com campos nomeados](dados/modelagem/registros.md)
  - [13 · Quem pode alterar o saldo?](dados/modelagem/classes.md)
    - [Propriedades obrigatórias e opcionais no construtor](dados/modelagem/inicializacao.md)
- 📁 [Recursão e pilha](dados/recursao/README.md)
  - [14 · Reconstituir o saldo por recursão](dados/recursao/recursao.md)

### 📁 [Tipos e contratos](abstracoes/README.md)

- 📁 [Genéricos, interfaces e traits](abstracoes/genericos/README.md)
  - [15 · O que uma função genérica pode prometer?](abstracoes/genericos/genericos.md)
  - [16 · Políticas de preço com interfaces](abstracoes/genericos/interfaces.md)
  - [17 · Implementar um contrato com impl](abstracoes/genericos/trait.md)
- 📁 [Funções como valores](abstracoes/funcoes/README.md)
  - [18 · Passar comportamento e capturar valores](abstracoes/funcoes/funcoes-valores.md)

### 📁 [Erros e testes](confiabilidade/README.md)

- 📁 [Ausência e falha](confiabilidade/resultados/README.md)
  - [19 · Distinguir zero de ausência](confiabilidade/resultados/option.md)
  - [20 · Propagar um erro sem perder sua posição](confiabilidade/resultados/result.md)
- 📁 [Testes e limpeza](confiabilidade/verificacao/README.md)
  - [21 · Testar propriedades de uma venda](confiabilidade/verificacao/testes.md)
  - [22 · Encerrar operações com defer](confiabilidade/verificacao/defer.md)

### 📁 [Tipos compostos e extensões](tipos/README.md)

- 📁 [Uniões discriminadas](tipos/unioes/README.md)
  - [23 · Enum como união discriminada](tipos/unioes/unioes.md)
  - [24 · Variantes genéricas e argumentos variádicos](tipos/unioes/lotes.md)
- 📁 [Funções de extensão](tipos/extensoes/README.md)
  - [25 · Funções de extensão e resolução de chamadas](tipos/extensoes/extensoes.md)

### 📁 [Metaprogramação](metaprogramacao/README.md)

- 📁 [Reflexão e tipos](metaprogramacao/reflexao/README.md)
  - [26 · Reflexão e referências de membros](metaprogramacao/reflexao/referencias.md)
- 📁 [Geração de código](metaprogramacao/geracao/README.md)
  - [27 · Gerar uma declaração como texto](metaprogramacao/geracao/fontes.md)
  - [28 · Macros, processadores e templates](metaprogramacao/geracao/processadores.md)
  - [29 · Conversões entre modelos com @From](metaprogramacao/geracao/conversoes.md)

### 📁 [Serialização e MON](serializacao/README.md)

- 📁 [JSON e CSV](serializacao/formatos/README.md)
  - [30 · Serializar e restaurar um recibo JSON](serializacao/formatos/json.md)
  - [31 · CSV com vírgulas, aspas e campos vazios](serializacao/formatos/csv.md)
- 📁 [MON · Moi Object Notation](serializacao/mon/README.md)
  - [32 · MON · Moi Object Notation](serializacao/mon/objetos.md)
  - [33 · Importar um contrato MON como tipo](serializacao/mon/contratos.md)

### 📁 [Concorrência e execução](sistemas/README.md)

- 📁 [Tarefas e isolamento](sistemas/tarefas/README.md)
  - [34 · Concorrência e isolamento com pulsar](sistemas/tarefas/concorrencia.md)
- 📁 [Integração com WebAssembly](sistemas/webassembly/README.md)
  - [35 · Projeto final · Da Moi ao WebAssembly](sistemas/webassembly/wasm.md)

## Encontrar um erro pelo sintoma

| O que aconteceu | Por onde começar |
| --- | --- |
| O texto não termina ou falta uma importação | [Aspas](linguagem/programas/hello-world.md) e [Console](linguagem/programas/terminal.md) |
| O tipo inicial diverge ou o nome não aceita atribuição | [MOISL4001 e MOISL4005](linguagem/programas/variaveis.md) |
| A condição não é booleana | [MOISL4010](linguagem/decisoes/condicoes.md) |
| Faltam argumentos ou o tipo de entrada ou saída diverge | [MOISL4006, MOISL4007 e MOISL4011](linguagem/decisoes/funcoes.md) |
| O programa compila e a venda acontece duas vezes | [Métodos com efeitos](dados/modelagem/classes.md) |
| Uma propriedade pode ficar sem valor durante a construção | [MOISL4055 e Option](dados/modelagem/inicializacao.md) |
| O compilador detectou uso após transferência ou empréstimos incompatíveis | [MOISL5001](linguagem/memoria/posse.md) e [MOISL5005](linguagem/memoria/emprestimos.md) |
| O compilador não conseguiu provar o isolamento | [MOISL5003](sistemas/tarefas/concorrencia.md) |
| Falta uma variante ou um tipo não atende a um contrato | [MOISL4004](linguagem/decisoes/match.md) e [MOISL4016](abstracoes/genericos/trait.md) |
| Um padrão pede dados que a variante não possui | [MOISL4051](tipos/unioes/unioes.md) |
| Falta informação para inferir o tipo do lote | [MOISL4031](tipos/unioes/lotes.md) |
| O compilador rejeita uma referência de membro | [MOISL4038](metaprogramacao/reflexao/referencias.md) |
| A geração de um método ou conversão falha | [MOISL4046](metaprogramacao/geracao/processadores.md) |
| O editor destaca `extension`, mas o compilador rejeita a declaração | [MOISL2001 e roadmap](tipos/extensoes/extensoes.md) |

## Sobre esta edição

Os exemplos usam `moil 0.1.0-preview.13` na VM. O último capítulo também usa o alvo WebAssembly e Node.js. Diagnósticos e recursos podem variar entre versões e alvos. Consulte a [matriz de suporte](../roadmap/subset.md), a [biblioteca padrão](../stdlib.md) e o [MoiDoks em português](https://moi-language.github.io/moidoks/pt-br/) para aprofundar cada tema.

A sequência de projetos, experimentos e correções se inspira em [The Rust Programming Language](https://doc.rust-lang.org/book/), em especial no [capítulo sobre variáveis e mutabilidade](https://doc.rust-lang.org/book/ch03-01-variables-and-mutability.html). Os programas e as regras aqui apresentados são da Moi.
