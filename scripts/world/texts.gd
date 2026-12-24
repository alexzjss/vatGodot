class_name WorldTexts
extends RefCounted
# every word the open world shows, in Portuguese

const PLACES := {"start": "O Mirante", "farm": "Fazenda Snape", "castle": "Castelo Salazar", "snow": "A Cidade Soterrada",
	"city": "A Cidade Murada", "tree": "O Cemitério Dourado", "tower": "A Torre do Feiticeiro", "oak": "A Árvore Antiga", "shrine": "A Pedra Azul"}
const LINES := {"start": "Onde a estrada acaba", "farm": "Ninguém trouxe a colheita", "castle": "Algo sob ele está acordado", "snow": "Caiu numa única noite",
	"city": "Recebe um e manda dois embora", "tree": "Tudo isto já foi um só jardim", "tower": "Ele compra, ele vende, ele não desce", "oak": "Nada cresce perto, e nada se aproxima", "shrine": "A porta está na luz"}
const CAMPS := {"start": "Acampamento na Montanha", "farm": "Portão leste da Fazenda Snape", "castle": "Ao pé do Castelo Salazar", "snow": "Estrada oeste da Cidade Soterrada",
	"city": "Diante da Cidade Murada", "tree": "O Portão Fechado", "tower": "Diante da Torre do Feiticeiro", "hunt": "A Fogueira dos Caçadores", "shrine": "O Círculo de Pedra"}
const NOTES := {
	"start": ["Pregado no banco", "Quem acendeu esta forja pretendia voltar. \"A árvore já estava aqui antes dos túmulos. Enterramos todos em volta para que ela tivesse companhia.\""],
	"farm1": ["Uma página do almanaque dos Snape", "\"Terceira semana. As vacas não chegam perto do celeiro. Meu pai diz que uma porta é uma porta. Olhei pela fresta e lá dentro já era noite.\""],
	"farm2": ["A lousa de uma criança", "\"Devemos ficar dentro de casa quando o fogo não solta fumaça. Não é o nosso fogo.\""],
	"castle": ["Ordens para a casa das máquinas", "\"O SINO primeiro, para que escute. A ENGRENAGEM depois, para que gire. O OLHO por último, para que veja quem o acordou. Fora de ordem, ele manda alguém perguntar.\""],
	"castle2": ["Um relatório que ninguém recolheu", "\"O elevador desce onze andares. Construímos nove. Corte a força, disse Salazar, e desceu sozinho para explicar a eles o motivo.\""],
	"snow": ["Congelado num batente", "\"Quatro fogueiras nos quatro cantos, e o poço do meio volta a correr. Deixe uma se apagar e o frio vem ver.\""],
	"city": ["Pintado no muro de fora", "\"ELA RECEBE UM E MANDA DOIS EMBORA. NÃO SABE O QUE FAZER COM TRÊS.\""],
	"ring": ["Um marco quebrado", "\"Até a Árvore, a pé, uma hora.\" A hora foi riscada, e depois o pé."],
	"wood": ["Casca arranhada por dentro", "\"Tem galhada. Fica onde ficam as árvores. Conte as árvores, depois conte de novo.\""],
	"tower": ["Uma lista de preços, muito corrigida", "\"Aço pelo peso, osso pela peça. Corações de gelo quando houver. Compro o que vocês carregam. Não pergunto onde estava, e vocês não perguntam o que há lá em cima.\""],
	"oak": ["Talhado numa raiz baixa", "\"Um corte. Quem o fez não terminou a árvore, e não tentou duas vezes. Desde então caçamos ao redor dela e nada se aproxima.\""],
	"hunt": ["O registro de um caçador", "\"Nove lobos. Dois do outro tipo. O outro tipo caminha até a pedra azul à noite, como se alguém tocasse o sino do jantar.\""],
	"shrine": ["Cinzelado no anel de fora", "\"HÁ UMA PORTA E NÃO HÁ LADO DE FORA. ESTÃO ESPERANDO DESDE A PRIMEIRA SALA. NÃO ENTRE COM FOME, E NÃO ENTRE SOZINHO.\""],
}
const RELICS := {"Snape wedding ring": "Aliança dos Snape", "Brass eyelid": "Pálpebra de latão", "Frozen lark": "Cotovia congelada", "Cracked halo": "Auréola rachada",
	"Golden splinter": "Farpa dourada", "Coin from the still pool": "Moeda do lago parado"}
const MATS := {"steel": "aço", "bone": "osso", "frost": "gelo", "horn": "chifre", "amber": "âmbar"}
## spots of the web game worth stopping at
const SPOTS := {
	"forge": ["A forja fria", "As brasas ainda estão mornas. Alguém pretendia voltar."],
	"lookout": ["O banco do mirante", "Daqui se vê a terra inteira. Os lugares ficam marcados no seu mapa."],
	"stone": ["A pedra azul", "Ela zumbe baixinho, como um sino ao longe."],
	"fire": ["Um fogo sem fumaça", "Não é o seu fogo. Ele não esquenta."],
	"barn": ["O celeiro dos Snape", "A porta está trancada. Do outro lado já é noite."],
}
