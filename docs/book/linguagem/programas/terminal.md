# O primeiro ingresso

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Programas e variáveis](README.md)

**Capítulo 2 de 35** · [Índice alfabético](../../indice.md)

[01 · Hello, world!](hello-world.md) · **● 02 · O primeiro ingresso** · [03 · O que muda depois de uma venda?](variaveis.md)

Você já tem um programa que escreve no terminal. Agora vamos construir uma bilheteria para uma sala com cinco lugares. Antes de vender o primeiro ingresso, faça o terminal mostrar quantos lugares estão livres. Substitua o conteúdo de `Main.moi` pelo programa abaixo.

```moi
package tickets

import moilang.library.io.Console

func main(): int {
    Console.printline(5)
    return 0
}
```

**Saída esperada**

```text
5
```

Execute os dois comandos na pasta do arquivo.

```sh
moil check Main.moi
moil run Main.moi
```

O primeiro verifica o programa. O segundo o executa na máquina virtual. Só o segundo deve imprimir a quantidade.

## Por que há dois números?

`package tickets` dá nome ao pacote. O `import` permite usar o nome curto `Console`. Em `func main(): int`, os parênteses vazios indicam que a função de entrada não recebe parâmetros e `int` declara o tipo do retorno. As chaves delimitam o corpo.

`Console.printline(5)` escreve uma linha para a pessoa no terminal. Já `return 0` encerra a função e informa sucesso ao processo que chamou o programa. Se devolver 5 no lugar de imprimir 5, uma ferramenta de automação poderá interpretar a execução como falha.

## Faça o compilador apontar o problema

Apague a linha do `import` e repita `moil check Main.moi`. Na prévia testada, a mensagem começa assim:

```text
error[MOISL4025]: missing import moilang.library.io.Console for console I/O
```

A posição aponta para o uso de `Console`, onde o compilador percebeu a falta. A correção fica acima de `main`. Restaure a linha e rode o programa novamente. Guarde esse hábito de localizar o uso e depois conferir a declaração.

## Confira o que aprendeu

Como imprimir o nome da sala antes do número?

<details>
<summary>Ver resposta</summary>

Acrescente `Console.printline("Sala A")` antes da chamada existente. As aspas delimitam o texto. Cada chamada termina uma linha.

</details>

---

← [01 · Hello, world!](hello-world.md) · [Índice da pasta](README.md) · [03 · O que muda depois de uma venda?](variaveis.md) →
