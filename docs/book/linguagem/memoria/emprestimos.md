# Empréstimos e exclusividade

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Posse e empréstimos](README.md)

**Capítulo 5 de 35** · [Índice alfabético](../../indice.md)

[04 · Transferir a posse com SoloPointer](posse.md) · **● 05 · Empréstimos e exclusividade**

Um auditor quer observar o saldo sem assumir a posse. Vamos examinar o empréstimo dentro de `main`. Preveja o que muda se uma escrita for solicitada enquanto a leitura ainda será usada.

```moi
package tickets

import moilang.library.io.Console
import moilang.library.memory.pointer.SoloPointer

func main(): int {
    var owner = SoloPointer.new(5)
    let view = owner.borrow()
    Console.printline(*view)
    return 0
}
```

**Saída esperada**

```text
5
```

Pense em duas ações da bilheteria. Entregar o comprovante transfere a posse. Deixar alguém consultá-lo por um momento é emprestar. Aqui a visão só precisa existir até a leitura.

O empréstimo de leitura é obtido com `borrow()`. O asterisco em `*view` acessa o valor observado. O proprietário continua sendo `owner`.

## Construa dois acessos incompatíveis

Insira `let other = owner.borrowMut()` imediatamente **antes** da impressão. A solicitação de acesso mutável acontece enquanto `view` ainda precisa ser lida. O compilador aponta `MOISL5005` nesse segundo empréstimo. Mesmo que você não escreva por `other`, a solicitação já cria o conflito.

Remova o segundo empréstimo. Quando o objetivo for apenas guardar o saldo antigo, prefira ler o inteiro com `owner.read()` e depois chamar `owner.replace(3)`. Isso separa o valor histórico da visão sobre a memória.

O [caso de sobreposição](../../../../bootstrap/fixtures/memory/PointerOverlap.moi) e os [testes de memória](../../../../bootstrap/fixtures/memory/manifest) permitem estudar outros limites dessa verificação.

## Confira o que aprendeu

O que distingue uma visão de um registro histórico?

<details>
<summary>Ver resposta</summary>

Uma visão ainda depende da validade do acesso ao proprietário. Um inteiro já lido registra o valor de um instante e pode ser consultado após a troca.

</details>

---

← [04 · Transferir a posse com SoloPointer](posse.md) · [Índice da pasta](README.md) · [06 · Vender o último lugar](../decisoes/condicoes.md) →
