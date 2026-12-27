# Implementar um contrato com impl

[Índice geral](../../README.md) › [Tipos e contratos](../README.md) › [Genéricos, interfaces e traits](README.md)

**Capítulo 17 de 35** · [Índice alfabético](../../indice.md)

[15 · O que uma função genérica pode prometer?](genericos.md) · [16 · Políticas de preço com interfaces](interfaces.md) · **● 17 · Implementar um contrato com impl**

Você já possui um tipo que guarda o preço de um ingresso. Agora quer uma função que calcule o preço de um par de quaisquer itens com preço em centavos. O que ela precisa saber sobre o tipo recebido?

```moi
package tickets
import moilang.library.io.Console

trait Priced {
    method cents(): int
}

class Ticket {
    public var price: int
}

impl Priced for Ticket {
    method cents(): int { return this.price }
}

func pair<T: Priced>(item: T): int {
    return item.cents() * 2
}

func main(): int {
    Console.printline(pair(Ticket(350)))
    return 0
}
```

**Saída esperada**

```text
700
```

## Conectar o tipo à operação

O `trait` declara a operação exigida. O bloco `impl Priced for Ticket` informa como um ingresso a executa. Dentro dele, `this.price` lê o campo da instância recebida. A relação fica explícita fora da declaração da classe.

Em `pair<T: Priced>`, a restrição após os dois pontos permite chamar `cents()` no parâmetro. Compare com a função que escolhe o primeiro elemento de uma lista. Aquela função só devolve um valor e não exige conhecer suas operações.

## Um número também tem preço?

Troque `pair(Ticket(350))` por `pair(350)`. O argumento inteiro não satisfaz a restrição e produz `MOISL4016`. O número representa centavos para você, mas o contrato exige uma implementação de `Priced`. Restaure a construção do ingresso. Veja também [duas implementações para um contrato](../../../../bootstrap/fixtures/TraitDispatch.moi).

## Confira o que aprendeu

Como incluir um passe com preço fixo sem editar pair?

<details>
<summary>Ver resposta</summary>

Declare uma classe de passe e implemente Priced para ela. Faça cents devolver o preço fixo. Execute a mesma função com as duas classes e compare os totais.

</details>

---

← [16 · Políticas de preço com interfaces](interfaces.md) · [Índice da pasta](README.md) · [18 · Passar comportamento e capturar valores](../funcoes/funcoes-valores.md) →
