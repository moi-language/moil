# Hello, world!

[Índice geral](../../README.md) › [Linguagem](../README.md) › [Programas e variáveis](README.md)

**Capítulo 1 de 35** · [Índice alfabético](../../indice.md)

**● 01 · Hello, world!** · [02 · O primeiro ingresso](terminal.md) · [03 · O que muda depois de uma venda?](variaveis.md)

Vamos fazer a Moi escrever uma linha no terminal. Instale o [SDK](https://github.com/moi-language/packaging/blob/main/desktop.md), abra um terminal e digite `moil --version`. Se o comando não for encontrado, confira se a pasta `moi/bin` está no `PATH` e abra outro terminal.

Crie uma pasta vazia. Nela, salve o texto abaixo em `Main.moi`. Use aspas retas e confira se o editor não acrescentou a extensão `.txt`.

```moi
package tickets

import moilang.library.io.Console

func main(): int {
    Console.printline("Hello, world!")
    return 0
}
```

**Saída esperada**

```text
Hello, world!
```

No terminal, entre na pasta do arquivo e execute `moil run Main.moi`. Compare a linha impressa com a saída acima. O texto entre aspas é uma **string**. As aspas indicam onde ela começa e termina e ficam de fora da impressão.

## Da frase ao programa

Localize `main`. É por ali que a execução começa. O par de chaves delimita as instruções que pertencem a essa função. Em `Console.printline(...)`, o ponto indica qual operação de `Console` você quer usar. Os parênteses contêm aquilo que você entrega à operação.

Remova apenas a aspa de fechamento e rode `moil check Main.moi`. O compilador deixa de reconhecer o fim do texto. Quando um erro de leitura surgir perto de uma expressão aparentemente correta, confira também onde o trecho anterior começou. Reponha a aspa antes de seguir.

## Confira o que aprendeu

Como colocar a saudação e o nome em linhas separadas?

<details>
<summary>Ver resposta</summary>

Use duas chamadas em sequência, primeiro `Console.printline("Olá,")` e depois `Console.printline("Moi!")`, ambas dentro de `main` e antes de `return 0`.

</details>

---

[Índice da pasta](README.md) · [02 · O primeiro ingresso](terminal.md) →
