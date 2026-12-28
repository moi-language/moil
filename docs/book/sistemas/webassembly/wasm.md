# Projeto final · Da Moi ao WebAssembly

[Índice geral](../../README.md) › [Concorrência e execução](../README.md) › [Integração com WebAssembly](README.md)

**Capítulo 35 de 35** · [Índice alfabético](../../indice.md)

**● 35 · Projeto final · Da Moi ao WebAssembly**

Chegou a hora de reutilizar a regra de venda em outro ambiente. Separe a decisão do terminal e da classe. O módulo receberá dois inteiros e devolverá o novo saldo. Escolha -1 para indicar uma recusa e preserve zero para a venda do último lugar.

```moi
package tickets

public func reserve(seats: int, order: int): int {
    if seats < 0 || order <= 0 || order > seats { return -1 }
    return seats - order
}

func main(): int {
    if reserve(5, 5) != 0 { return 1 }
    if reserve(5, 6) != -1 { return 2 }
    return 0
}
```

Aqui `main` executa duas verificações silenciosas. Com Node.js instalado, compile o arquivo e chame a função exportada pelo módulo.

```sh
moil build Main.moi --wasm -o tickets.wasm
node -e "const fs=require('node:fs'); const m=new WebAssembly.Module(fs.readFileSync('tickets.wasm')); const api=new WebAssembly.Instance(m).exports; console.log(api.main(), api.reserve(5,2), api.reserve(3,4), api.reserve(3,3))"
```

A saída é `0 3 -1 0`. O primeiro zero indica que os testes internos passaram. O último significa que a sala lotou. O módulo não guarda o saldo. Após a recusa, o chamador precisa manter os três lugares.

## A fronteira entre linguagens

A função de topo marcada `public` vira uma exportação. Nesta [prévia escalar](../../../webassembly.md), os inteiros atravessam a fronteira como `i32`. Valide os argumentos no ambiente chamador antes da conversão. Por exemplo, 4294967297 perde os bits altos e chega como 1. Uma verificação feita apenas em Moi já recebe outro número.

Evite importar o terminal neste módulo. O alvo verifica até funções incluídas que você não pretende chamar. Mantenha a apresentação no programa hospedeiro.

## Desafio de conclusão

Execute os 48 pares do capítulo 21 na VM e no módulo. Para comparar com `after`, transforme cada recusa em saldo anterior. Confira também se houve recusa quando deveria. Comparar só os saldos esconderia uma aprovação indevida de um pedido de zero.

<details>
<summary>Ver uma solução com teste diferencial</summary>

Mantenha `reserve` e substitua apenas `main` pelo trecho abaixo. Calcule o resultado esperado por um caminho diferente. Comece pela recusa e aceite somente se as duas condições positivas forem satisfeitas.

```moi
func main(): int {
    var seats = 0
    while seats <= 5 {
        var order = -1
        while order <= 6 {
            var expected = -1
            if order > 0 && order <= seats {
                expected = seats - order
            }
            if reserve(seats, order) != expected {
                return seats * 8 + order + 2
            }
            order = order + 1
        }
        seats = seats + 1
    }
    return 0
}
```

Rode `moil run Main.moi` e confira o status no terminal com `echo $?` em Bash ou Zsh. Recompile o módulo e repita o comando do Node.js. O status da VM e o primeiro número impresso pelo Node.js devem ser zero. Sem recompilar, você testa a versão anterior do módulo.

Cada falha recebe um número de 1 a 48. Para decodificar o número, subtraia um, divida por oito e use o quociente inteiro como saldo. O resto menos um é o pedido. Experimente trocar `order > seats` por `order >= seats` em `reserve`. O primeiro erro deve ser 11, com saldo 1 e pedido 1.

Se os ambientes divergirem, você tem uma entrada pequena para investigar. Se concordarem, ainda podem compartilhar um erro na especificação. Por isso vale manter também a tabela de exemplos do [capítulo 6](../../linguagem/decisoes/condicoes.md).

</details>

## Confira o que aprendeu

Como impedir que duas abas vendam o último ingresso?

<details>
<summary>Ver resposta</summary>

O módulo só calcula uma proposta para os dados recebidos. A autoridade que guarda o saldo deve validar e registrar a venda em uma operação indivisível, por exemplo com uma atualização condicionada à versão esperada. Se a versão mudou, releia o saldo e recalcule.

</details>

---

← [34 · Concorrência e isolamento com pulsar](../tarefas/concorrencia.md) · [Índice da pasta](README.md) · [Biblioteca padrão](https://moi-language.github.io/moidoks/pt-br/reference/)
