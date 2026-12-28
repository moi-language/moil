# Transferir a posse com SoloPointer

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Posse e empréstimos](README.md)

**Capítulo 4 de 35** · [Índice alfabético](../../indice.md)

**● 04 · Transferir a posse com SoloPointer** · [05 · Empréstimos e exclusividade](emprestimos.md)

Um ponteiro permite acessar um valor por meio de outra referência. O proprietário é quem tem o direito de administrar esse recurso. Em Moi, o tipo do ponteiro determina as regras desse acesso.

Vamos representar um único comprovante que passa de um atendente a outro. A operação importante é a transferência do direito de usar o valor. Para observá-la, use um tipo de ponteiro com essa regra explícita.

```moi
package tickets

import moilang.library.io.Console
import moilang.library.memory.pointer.SoloPointer

func main(): int {
    var first = SoloPointer.new(5)
    let old = first.replace(3)
    let second = first
    Console.printline(old)
    Console.printline(second.read())
    return 0
}
```

**Saída esperada**

```text
5
3
```

Na escrita `first.replace(3)`, o ponto seleciona uma operação do objeto e o número entre parênteses é o argumento.

A construção `SoloPointer.new(5)` cria o proprietário. A troca com `replace(3)` devolve o inteiro anterior. Quando `let second = first` transfere o ponteiro, o inteiro já extraído continua disponível.

## Experimento de uso após transferência

Troque `second.read()` por `first.read()`. O diagnóstico `MOISL5001` aponta para o uso posterior. Procure acima a linha em que o proprietário foi movido. A correção mais direta é ler pelo novo proprietário.

Se os dois atendentes só precisam conferir o número, leia o inteiro antes da transferência. Não deduza que a atribuição de todo tipo em Moi transfere posse. Compare com a cópia do inteiro no capítulo 3 e a escrita no array do capítulo 11.

## Confira o que aprendeu

Declaração com var permite voltar a ler o valor movido?

<details>
<summary>Ver resposta</summary>

O primeiro nome já usa `var` neste exemplo. A permissão de reatribuir um nome não restaura a posse transferida.

</details>

---

← [03 · O que muda depois de uma venda?](../programas/variaveis.md) · [Índice da pasta](README.md) · [05 · Empréstimos e exclusividade](emprestimos.md) →
