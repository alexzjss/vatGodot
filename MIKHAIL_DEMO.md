# Demo jogável do Mikhail — Unity 6 URP

1. Abra a raiz do repositório no Unity 6 (`6000.0.32f1`). Aguarde a importação dos pacotes e dos clipes da demo.
2. Abra `Assets/_Project/Scenes/MikhailDemoArena.unity` e pressione **Play**. O menu **VAT → Abrir Demo Jogável do Mikhail** abre a cena, valida os clipes e atualiza as referências do modelo e da katana.
3. Clique na aba **Game** para dar foco ao teclado. O Dummy Test começa à frente de Mikhail.

| Entrada | Ação |
| --- | --- |
| WASD / Alt + WASD | Correr / andar |
| Shift / Espaço | Esquiva de vento / pular |
| J ou botão esquerdo | Quatro cortes leves em sequência; no ar, corte aéreo |
| K ou botão direito | Corte pesado; no ar, corte aéreo |
| 1–6 | Passo do Cão-de-Caça, Lâmina de Vento, Wakaze, Canhão de Aura, Tornado Cinético, Forma Prateada |
| R | Restaurar posição, vida, postura e contadores do Dummy Test |

Para conferir a demo, encadeie quatro toques em **J**, aperte **4** para ver o corte de câmera e o escurecimento de 1,2 s e use **6** para ativar o bônus temporário de forma prateada. O alvo não revida. Os golpes consomem postura; quando ela quebra, o alvo cambaleia. O DPS mostra o dano dos últimos cinco segundos dividido por cinco.

Os 17 clipes Humanoid foram autorados por curvas de músculos retargetáveis, não por captura de movimento. O Editor materializa as curvas e os Animation Events como subassets de `VAT_MikhailDemo.controller` quando o controlador ainda não está completo. O menu prefere `Art/Models/Trio/Mikhail.fbx` com Avatar Humanoid válido, depois `Art/Models/Mikhail.fbx`; na ausência dos dois, usa o rig de contingência. A katana usa o FBX existente ou uma versão geométrica de contingência.

Teste do Core:

```sh
dotnet test Tests/VAT.Core.Tests/VAT.Core.Tests.csproj
```
