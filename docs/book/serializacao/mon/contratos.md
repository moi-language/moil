# Importar um contrato MON como tipo

[Índice geral](../../README.md) › [Serialização e MON](../README.md) › [MON · Moi Object Notation](README.md)

**Capítulo 33 de 35** · [Índice alfabético](../../indice.md)

[32 · MON · Moi Object Notation](objetos.md) · **● 33 · Importar um contrato MON como tipo**

Agora o consumidor conhecerá a assinatura de `Fare.total` durante a compilação. Vamos usar os mesmos bytes do [capítulo anterior](objetos.md) para descobrir o que muda em relação a `invoke`.

## Prepare o produtor

Em uma pasta nova, salve o programa anterior como `Export.moi`. Acrescente `import moilang.library.io.FileSystem` às importações. Logo após `let bytes = encoded.valueOr([])`, acrescente a linha abaixo dentro de `main`.

```text
FileSystem().writeBytes("app/contracts/Fare.mon", bytes)
```

Em Bash ou Zsh, execute na pasta do produtor.

```sh
mkdir -p app/contracts
printf 'root.package=tickets\n' > app/moislang.properties
moil run Export.moi
```

O produtor imprime 700 e `false` e cria o contrato. Verifique se o nome do arquivo é `Fare.mon`, com a mesma capitalização do nome dentro do objeto.

## Escreva o consumidor

Salve o programa seguinte em `app/Main.moi` e execute `moil run app/Main.moi` a partir da pasta do produtor.

```moi
package tickets
import tickets.contracts.Fare
import moilang.library.io.Console

func main(): int {
    let fare = Fare()
    Console.printline(fare.total(2).valueOr(-1))
    Console.printline(fare.total(100).isSuccess())
    return 0
}
```

**Saída esperada**

```text
700
false
```

## O contrato precisa estar presente na execução?

```sh
moil build app/Main.moi -o linked.mlbc
moil linked.mlbc run
```

Copie apenas `linked.mlbc` para uma pasta vazia e repita o segundo comando nela. A saída permanece igual. O compilador usou o contrato para emitir as operações. Se você modificar o preço dentro do produtor, precisa gerar o contrato e compilar novamente o consumidor.

## Como a assinatura é escolhida?

A multiplicação pode ultrapassar o intervalo permitido. Por isso `fare.total(2)` devolve um resultado verificável mesmo quando a chamada em questão cabe no intervalo. A análise considera o conjunto das entradas possíveis. Uma expressão como multiplicar por uma constante 1 pode permitir retorno direto. Veja os [critérios de retorno](../../../mon.md#direct-and-checked-methods).

## Nem todo arquivo .mon é um objeto escalar

| O que você recebeu | Como consumir |
| --- | --- |
| Um objeto como `Fare` | Leitura dinâmica com `Mon.decode` ou importação explícita pelo nome |
| Um arquivo de fontes criado com `moil mon pack` | O compilador recupera e analisa as unidades Moi |
| Um dicionário gerado por `moil build --emit-mon` | Instale o par MON e MlBC com um cliente compatível e use o fluxo de bibliotecas compiladas |

O leitor de objetos rejeita os arquivos de biblioteca. Para bibliotecas vinculadas, consulte [distribuição, instalação e limites](../../../mon.md#distribute-a-compiled-library). O comando `moil run` deste exercício vale para o objeto escalar.

## Confira o que aprendeu

Por que uma mudança no contrato pode não aparecer depois de recompilar?

<details>
<summary>Ver resposta</summary>

Confira se há um arquivo `Fare.moi` no mesmo caminho. O arquivo fonte tem precedência sobre o objeto homônimo. Verifique também se o produtor escreveu os bytes na pasta usada pelo consumidor.

</details>

---

← [32 · MON · Moi Object Notation](objetos.md) · [Índice da pasta](README.md) · [34 · Concorrência e isolamento com pulsar](../../sistemas/tarefas/concorrencia.md) →
