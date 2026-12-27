# Testar propriedades de uma venda

[Índice geral](../../README.md) › [Erros e testes](../README.md) › [Testes e limpeza](README.md)

**Capítulo 21 de 35** · [Índice alfabético](../../indice.md)

**● 21 · Testar propriedades de uma venda** · [22 · Encerrar operações com defer](defer.md)

Até aqui comparamos saídas à mão. Agora vamos escrever um programa que denuncia o primeiro erro sozinho. Para cada combinação de saldo e pedido, que propriedades devem continuar verdadeiras?

```moi
package tickets

import moilang.library.io.Console

func after(available: int, order: int): int {
    if order <= 0 || order > available { return available }
    return available - order
}

func main(): int {
    var seats = 0
    while seats <= 5 {
        var order = -1
        while order <= 6 {
            let result = after(seats, order)
            if result < 0 || result > seats { return 1 }
            if order <= 0 || order > seats {
                if result != seats { return 2 }
            } else {
                if result + order != seats { return 3 }
            }
            order = order + 1
        }
        seats = seats + 1
    }
    Console.printline("48 OK")
    return 0
}
```

**Saída esperada**

```text
48 OK
```

Há seis saldos e oito pedidos por saldo. O laço interno recomeça em -1 para cada sala. O código 1 denuncia um saldo impossível, 2 indica que uma recusa alterou a sala e 3 significa que a conta de uma venda válida não fechou.

## Verifique se o teste consegue falhar

Mude apenas o primeiro `order > available` para `order >= available`. Com um lugar e pedido de um, o resultado incorreto é 1. O teste soma o ingresso vendido e encontra 2 em vez de 1. O programa termina com código 3 antes da impressão final. Restaure o operador.

A faixa é finita. Passar nas 48 combinações não prova o comportamento para todo inteiro. Para manter testes separados por nome, consulte o [guia de testes do Moil](../../../architecture/library-foundations.md#running-tests).

## Confira o que aprendeu

Uma função que sempre devolve o saldo original passaria?

<details>
<summary>Ver resposta</summary>

Ela respeitaria os limites e as recusas. O terceiro teste a detecta quando há uma venda válida. Cada propriedade cobre uma falha diferente.

</details>

---

← [20 · Propagar um erro sem perder sua posição](../resultados/result.md) · [Índice da pasta](README.md) · [22 · Encerrar operações com defer](defer.md) →
