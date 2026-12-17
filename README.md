```
███████╗ ██╗  ██╗  █████╗   ██████╗  ██████╗
██╔════╝ ██║  ██║ ██╔══██╗ ██╔════╝ ██╔═══██╗
███████╗ ███████║ ███████║ ██║      ██║   ██║
╚════██║ ██╔══██║ ██╔══██║ ██║      ██║   ██║
███████║ ██║  ██║ ██║  ██║ ╚██████╗ ╚██████╔╝
╚══════╝ ╚═╝  ╚═╝ ╚═╝  ╚═╝  ╚═════╝  ╚═════╝
```

# [SHACO] Otimizador de PC

Script para Windows que analisa o PC, mostra o que está pesando e, se você quiser, faz uma limpeza **segura**, pedindo sua aprovação antes de cada item. Tudo numa interface de terminal no estilo CLI, com menus por setas.

> Esse script foi desenvolvido por **SHACO**.

## Como usar

1. Baixe o arquivo **`Otimizar-PC.bat`**.
2. Dê dois cliques nele.
3. Clique em **Sim** no aviso do Windows (ele precisa de administrador para o scan completo).
4. Escolha no menu com **↑/↓** e **Enter**:
   - **Scan + limpeza guiada**: analisa e depois pergunta, item por item, o que limpar.
   - **Só scan**: só analisa, não altera nada.

No fim, um relatório `Relatorio-Otimizacao-AAAA-MM-DD_HHMM.txt` é salvo na sua Área de Trabalho.

Prefere rodar o PowerShell direto? Abra o PowerShell como administrador na pasta do script:

```powershell
powershell -ExecutionPolicy Bypass -File .\Otimizar-PC.ps1
powershell -ExecutionPolicy Bypass -File .\Otimizar-PC.ps1 -SomenteScan
```

## O que o scan mostra

| Seção | O que verifica |
|---|---|
| Sistema | Versão do Windows, processador, uso de RAM, tempo ligado, reinicialização pendente |
| Discos | Espaço livre de cada unidade, saúde dos discos físicos, TRIM do SSD |
| Espaço recuperável | Quanto dá para liberar em temporários e caches, e o tamanho da Lixeira |
| Inicialização | Programas que abrem junto com o Windows |
| Memória | Os 10 programas que mais usam RAM agora |
| Pastas do perfil | As maiores pastas do seu usuário (só informativo) |
| Segurança e energia | Windows Defender, definições de vírus, última verificação, plano de energia |

No fim, ele junta tudo numa lista de **recomendações**.

## O que a limpeza pode apagar

Só arquivos que o Windows e os programas recriam sozinhos, e **sempre perguntando antes**:

- Temporários do usuário e do Windows (arquivos com menos de 1 dia são mantidos)
- Cache de miniaturas e de ícones
- Relatórios de erro do Windows
- Downloads do Windows Update já instalados
- Cache de Otimização de Entrega
- Cache dos navegadores (Chrome, Edge, Brave, Opera, Firefox): **só o cache**
- Cache de shaders do DirectX, NVIDIA e AMD
- Lixeira (pede confirmação **duas vezes**)
- Cache de DNS e componentes antigos do Windows (DISM)

Arquivos em uso são pulados.

## O que ele NUNCA apaga

Documentos, Área de Trabalho, Downloads, Imagens, Vídeos, Músicas, jogos, saves, senhas, favoritos, histórico, logins ou perfis de navegador.

## Arquivos

| Arquivo | Para quê |
|---|---|
| `Otimizar-PC.bat` | O que você executa. Pede administrador sozinho e já traz o script dentro. |
| `Otimizar-PC.ps1` | O código-fonte em PowerShell. |
| `build-bat.ps1` | Gera o `.bat` de novo a partir do `.ps1` depois de uma alteração. |

### Alterou o script?

Edite o `Otimizar-PC.ps1` e rode:

```powershell
powershell -ExecutionPolicy Bypass -File .\build-bat.ps1
```

Isso atualiza o `Otimizar-PC.bat` com o código novo.

## Requisitos

- Windows 10 ou 11
- Windows PowerShell 5.1 (já vem no Windows)

## Licença

[MIT](LICENSE) © SHACO
