// Mensagens fixas publicadas pelo setup. Regras e Código Penal vêm dos documentos públicos do repositório.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import type { ContentKey } from './layout.js';
import { docToEmbeds, type EmbedData } from './markdown.js';

const DOCS = join(import.meta.dirname, '..', '..', '..', '..', 'docs', 'sp-capital-rp', 'publico');
const doc = (file: string) => readFileSync(join(DOCS, file), 'utf8');

const POLICE_STEPS = [
  '**Requisitos:** 20 h de cidade · sem ban nos últimos 30 dias · ficha limpa do personagem.',
  '**Etapas:** inscrição → prova teórica (regulamento, código penal, Código Q) → academia → estágio probatório de 14 dias.',
];

/** Empregos livres e com requisito (docs/sp-capital-rp/04-empregos.md). */
const JOBS: [string, string, string, string][] = [
  ['🛵', 'entregador', 'nenhum (moto alugada)', 'Rotas de entrega com tempo; pedidos de comida de jogadores dão bônus.'],
  ['🧹', 'gari', 'nenhum', 'Caminhão com 2 a 4 pessoas, coleta por ponto e bônus por equipe.'],
  ['🚌', 'motorista・de・ônibus', 'CNH D (linha curta com CNH B no nível 1)', 'Linhas fixas da CapTrans; NPCs e jogadores pagam passagem.'],
  ['🚕', 'taxista・app', 'CNH B', 'Corridas de NPC e chamadas de jogadores pelo app Leva.'],
  ['🚛', 'caminhoneiro', 'CNH C/E', 'Cargas entre o Porto e o interior — com risco de roubo de carga.'],
  ['🎣', 'pesca', 'licença de pesca', 'Minigame de pesca e venda no mercado de peixe (preço dinâmico).'],
  ['🪓', 'lenhador', 'nenhum', 'Cortar, transportar e vender à serraria.'],
  ['⛏️', 'minerador', 'nenhum', 'Minérios levados à fundição; viram insumo de crafting.'],
  ['🌽', 'agricultor', 'nenhum', 'Plantio e colheita que abastecem os restaurantes.'],
  ['💡', 'eletricista', 'curso', 'Reparos pela cidade e religar a energia após apagões (CapEnergia).'],
  ['🛡️', 'segurança', 'curso + porte', 'Escolta de carro-forte e segurança de eventos.'],
  ['🪝', 'guincho', 'CNH C', 'Chamadas de jogadores e remoção para o pátio do DETRAN.'],
  ['📰', 'jornalista', 'contratação pelo jornal', 'Matérias e fotos; pago por publicação aprovada.'],
];

export const COLORS ={ brand: 0xffcc33, info: 0x4aa3ff, ok: 0x2ecc71, danger: 0xe74c3c } as const;

/** `ch(nome)` devolve a menção do canal (<#id>) para links entre canais. */
export function contentFor(key: ContentKey, ch: (name: string) => string): EmbedData[] {
  switch (key) {
    case 'boas-vindas': return [{
      title: 'Bem-vindo(a) à SP Capital RP',
      description: [
        'Uma São Paulo fictícia no GTA V, com **roleplay sério**, economia controlada e instituições que funcionam de verdade:',
        'polícia, hospital, DETRAN, justiça e prefeitura.',
        '',
        `📜 Leia o ${ch('regras')} e o ${ch('código-penal')}.`,
        `🎫 Faça a whitelist em ${ch('formulário')} — o passo a passo está em ${ch('como-entrar')}.`,
        `❓ Dúvidas: ${ch('faq')} · Suporte: ${ch('abrir-ticket')}.`,
        '',
        'Plataforma: **FiveM for GTAV Enhanced**. Idade mínima: **16 anos**. Microfone obrigatório.',
      ].join('\n'),
    }];
    case 'regras': return docToEmbeds(doc('regulamento-geral.md'));
    case 'codigo-penal': return docToEmbeds(doc('codigo-penal.md'));
    case 'como-entrar': return [{
      title: 'Como entrar na cidade',
      description: [
        `**1.** Leia o ${ch('regras')} inteiro. A prova é sobre ele.`,
        `**2.** Em ${ch('formulário')}, clique em **Fazer whitelist**.`,
        '**3.** Faça a **prova**: 10 perguntas de múltipla escolha, 3 min por pergunta e 15 min no total.',
        '   • Para passar: **8 acertos** e no máximo **1 erro** nas perguntas essenciais (marcadas pela staff como as mais importantes).',
        '   • Reprovou: nova tentativa em **24 h**. Tempo esgotado: nova tentativa em **1 h**.',
        '**4.** Passou? Preencha o **formulário curto** (idade, experiência, personagem) em até 30 min.',
        '**5.** Um **admin** analisa. Aprovado → você recebe o cargo **Cidadão** e uma mensagem direta.',
        '**6.** Abra o **Discord (aplicativo)** e depois o **FiveM for GTAV Enhanced**, e conecte na cidade.',
        '',
        'Sua conta do jogo é ligada ao seu Discord automaticamente — você **não** precisa mandar ID pra ninguém.',
        'Deixe as mensagens diretas abertas para receber o resultado.',
      ].join('\n'),
    }];
    case 'faq': return [{
      title: 'Perguntas frequentes',
      description: [
        '**Preciso do GTA V Enhanced?** Sim. A cidade roda no FiveM for GTAV Enhanced; o FiveM antigo (Legacy) não conecta.',
        '**Apareceu "Abra o Discord antes do FiveM".** Abra o aplicativo do Discord, logado na mesma conta da whitelist, e reinicie o FiveM.',
        '**Apareceu "Seu ID: N".** Sua whitelist ainda não foi aprovada. Faça a prova no canal de whitelist.',
        '**Posso ter duas contas?** Não. Uma pessoa = uma conta (Regulamento 1.1).',
        '**Doação dá vantagem?** Não. Só cosméticos, cargo de apoiador e fila prioritária limitada (Regulamento 8).',
        `**Fui punido injustamente.** Abra um ticket de revisão em ${ch('abrir-ticket')}. Nunca discuta punição em canal público.`,
      ].join('\n\n'),
    }];
    case 'golpes': return [{
      title: '⚠️ Cuidado com golpes',
      description: [
        '• A staff **nunca** pede sua senha, código de verificação, token ou Pix por mensagem direta.',
        '• **Não existe** venda de dinheiro, itens, carros ou contas do jogo. Quem oferecer está te golpeando — e quem compra leva **ban permanente** (Regulamento 5.4).',
        '• Links "de brinde", "Nitro grátis" ou "verificação" fora dos canais oficiais são golpe.',
        '• Doações só pela **loja oficial**, anunciada pela diretoria em 📢┊anúncios.',
        `• Recebeu algo suspeito? Mande print em ${ch('abrir-ticket')}.`,
      ].join('\n'),
    }];
    case 'seja-staff': return [{
      title: '👑 Seja staff',
      description: [
        'A equipe da SP Capital cuida do suporte, da whitelist e do cumprimento das regras.',
        '',
        '**Requisitos:** 18+ anos · 30+ horas de cidade · nenhuma punição grave nos últimos 60 dias · microfone · disponibilidade semanal.',
        '**Cargos:** Helper → Moderador → Admin. Todo staff começa como Helper, em período de experiência.',
        `**Como se candidatar:** as inscrições abrem por anúncio em ${ch('anúncios')}. Fique de olho.`,
        '',
        'Staff não joga com vantagem: não usa comandos em benefício próprio e é punido em dobro se quebrar regra.',
      ].join('\n'),
    }];
    case 'boosters': return [{
      title: '🚀 Boosters',
      description: [
        'Quem impulsiona o servidor do Discord ganha o cargo **Booster** (cor e destaque na lista) e nosso muito obrigado. 💜',
        'Benefícios são **só visuais no Discord** — nenhum item ou vantagem dentro da cidade.',
      ].join('\n'),
    }];
    case 'streamers': return [{
      title: '🎬 Streamers',
      description: [
        'Faz live na SP Capital? Peça o cargo **Streamer** por ticket (canal ativo e com RP de qualidade).',
        'Regras: proibido usar live de outra pessoa para metagaming; você pode assistir à **sua** cena depois (Regulamento 6.3).',
      ].join('\n'),
    }];
    case 'vip': return [{
      title: '💎 Apoie a cidade',
      description: [
        'A SP Capital é mantida por quem apoia. A loja oficial abre em breve.',
        '',
        '**O que o apoio dá:** cosméticos, cargo de apoiador (Bronze/Prata/Ouro) e fila prioritária limitada.',
        '**O que o apoio NUNCA dá:** dinheiro, armas, carros, casas, itens ou qualquer vantagem no jogo (Regulamento 8.1).',
        'Apoio não isenta de regras nem de punições (Regulamento 8.2).',
      ].join('\n'),
    }];
    case 'comandos-rp': return [{
      title: '📌 COMANDOS DA CIDADE',
      description: [
        'Cada grupo de comandos vai ganhar a sua postagem aqui (casas, animações, veículos, celular...).',
        'Os sistemas estão em construção: as postagens entram junto com cada sistema na cidade.',
        '',
        `Dúvida sobre um comando? ${ch('abrir-ticket')}.`,
      ].join('\n'),
    }];
    case 'tutorial-empregos': return [
      { title: '📌 COMO FUNCIONAM OS EMPREGOS', description: [
        'Empregos livres: qualquer um pega na **Agência de Empregos** (prédio no Centro ou app do celular).',
        'Empregos com requisito pedem licença ou curso; os de governo têm processo seletivo (veja 💼 RECRUTAMENTOS).',
        '',
        '• Você sobe de **nível** trabalhando, e o nível aumenta o ganho.',
        '• Pagamento no banco da cidade. Farm automatizado/macro = punição (Regulamento 5.1).',
        '• Os empregos entram na cidade aos poucos; os valores finais saem no 📢┊atualizações.',
      ].join('\n') },
      ...JOBS.map(([emoji, name, req, how]) => ({ title: `${emoji}・emprego・${name}`, description: `**Requisito:** ${req}\n**Como funciona:** ${how}` })),
    ];
    case 'atualizacoes': return [{
      title: '🛠️ Cidade em construção — fase de testes',
      description: [
        'A SP Capital está em **teste fechado**. O que já existe:',
        '• Whitelist com prova automática + aprovação da staff (este Discord).',
        '• Conta ligada ao Discord, personagens, banco, HUD, fome/sede e inventário (em teste).',
        '• Painel de staff no jogo.',
        '',
        '**Próximos:** empregos, veículos e DETRAN, polícia (MDT), hospital e celular.',
        'Cada novidade é publicada aqui quando entrar na cidade.',
      ].join('\n'),
    }];
    case 'sugestoes': return [{
      title: '📌 Como sugerir',
      description: [
        '**Uma sugestão por postagem**, com título claro. Explique: o que é, por que melhora o RP e como funcionaria.',
        'Vote com 👍 / 👎. A staff marca o status: em análise, aprovada ou implementada.',
        '',
        'Pedidos de vantagem (dinheiro, itens, armas) e reclamação de punição não são sugestão: use um ticket.',
      ].join('\n'),
    }];
    case 'rec-policia': return [
      { title: '🚓┊PMC — POLÍCIA MILITAR DA CAPITAL', description: [
        'Patrulhamento ostensivo, atendimento 190, abordagens e flagrantes.',
        'Divisões: **GTI** (alto risco), **BPTran** (trânsito), **GRPAe "Águia"** (helicóptero).',
        '',
        '**Carreira:** Soldado 2ª Classe → Soldado → Cabo → Sargento → Subtenente → Tenente/Capitão → Major/Ten.-Coronel → Coronel.',
        '', ...POLICE_STEPS, '', '**Situação:** 🔒 edital fechado. A abertura sai aqui e no 📢┊anúncios.',
      ].join('\n') },
      { title: '🕵️┊PCIV — POLÍCIA CIVIL DA CAPITAL', description: [
        'Investigação, inquéritos, mandados, delegacias e perícia (**IC**).',
        '',
        '**Carreira:** Investigador → Escrivão → Perito → Delegado → Delegado-Geral.',
        '', ...POLICE_STEPS, '', '**Situação:** 🔒 edital fechado.',
      ].join('\n') },
      { title: '🛣️┊PRC — POLÍCIA RODOVIÁRIA DA CAPITAL', description: [
        'Rodovias, interior e fiscalização de cargas.', '', ...POLICE_STEPS, '', '**Situação:** 🔒 edital fechado.',
      ].join('\n') },
    ];
    case 'rec-hospital': return [
      { title: '❤️┊Recrutamento', description: [
        'Hospital Central da Capital (Centro), UPA Litoral Sul, Posto Serra Verde, **SAMU 192** e **Bombeiros 193**.',
        '',
        '**Carreira:** Estagiário → Socorrista → Enfermeiro → Médico Residente → Médico → Especialista → Chefe de Plantão → Diretor Clínico → Diretor-Geral.',
        '**Requisitos:** 15 h de cidade · prova de protocolos · curso prático · estágio de 7 dias.',
        'Médicos são **neutros**: atendem todos e não podem ser roubados em serviço (Regulamento 3.4).',
        '', '**Situação:** 🔒 seleção fechada.',
      ].join('\n') },
      { title: '💸┊valores-hospital', description: [
        'Tabela de referência (pode mudar no balanceamento):',
        '• Consulta: R$ 800 · Reanimação no local: R$ 3.000',
        '• Tratamento de tiro: R$ 6.000 · Cirurgia: R$ 12.000',
        '• Internação (a cada 10 min): R$ 2.000',
        '• Atestado/exame de aptidão: R$ 1.500 · Avaliação psicológica (porte): R$ 2.500',
        '', 'Plano de saúde semanal: Básico R$ 3.000 · Premium R$ 8.000 (descontos de 40–70%).',
      ].join('\n') },
      { title: '🚑┊teste-psicotécnico', description: [
        'A avaliação psicológica é feita no hospital e é exigida para **porte de arma** (e para a polícia).',
        'Agende pelo celular da cidade quando o hospital estiver com equipe em serviço.',
      ].join('\n') },
    ];
    case 'rec-detran': return [{ title: '📋┊DETRAN DA CAPITAL', description: [
      'CNH (provas teórica e prática), emplacamento, IPVA e licenciamento, multas, pátio e vistoria.',
      'Vagas: **examinadores** e **atendentes**. Sem atendente em serviço, o totem de autoatendimento funciona (taxas 20% maiores).',
      '', '**Situação:** 🔒 seleção fechada. A abertura sai aqui e no 📢┊anúncios.',
    ].join('\n') }];
    case 'rec-prefeitura': return [
      { title: '🏛️┊PREFEITURA', description: 'Gestão da cidade, impostos e eventos públicos.\n\n**Situação:** 🔒 seleção fechada.' },
      { title: '⚖️┊JUSTIÇA', description: 'Juízes, promotores e defensores: audiências e julgamentos.\n\n**Situação:** 🔒 seleção fechada.' },
    ];
    case 'staff-guia': return [{
      title: '🛡️ Guia rápido da staff',
      description: [
        '**Whitelist:** os cartões chegam em 📝┊revisão・whitelist. Aprovar libera o ID na hora; reprovar pede o motivo (vai por DM).',
        '**Comandos:** `/liberar id` · `/negar id motivo` · `/wl id` (consultar) · `/status`.',
        '**Tickets:** cada ticket é um canal privado em 🎫 TICKETS. Clique em **Assumir** antes de responder; ao fechar, a transcrição vai para 🎫┊logs・tickets.',
        '**Revisão de punição:** sempre por um staff **diferente** de quem aplicou.',
        '',
        'Staff não usa comando em benefício próprio e é punido em dobro se quebrar regra.',
      ].join('\n'),
    }];
  }
}
