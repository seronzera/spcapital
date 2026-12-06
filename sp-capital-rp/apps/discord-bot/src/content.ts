// Mensagens fixas publicadas pelo setup. Regras e Código Penal vêm dos documentos públicos do repositório.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import type { ContentKey } from './layout.js';
import { docToEmbeds, type EmbedData } from './markdown.js';

const DOCS = join(import.meta.dirname, '..', '..', '..', '..', 'docs', 'sp-capital-rp', 'publico');
const doc = (file: string) => readFileSync(join(DOCS, file), 'utf8');

export const COLORS = { brand: 0xffcc33, info: 0x4aa3ff, ok: 0x2ecc71, danger: 0xe74c3c } as const;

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
    case 'abrir-ticket': return [{
      title: 'Suporte',
      description: [
        'O sistema de tickets (Dúvida · Denúncia · Bug · Revisão de punição · Doação · Facção/Empresa) está chegando.',
        'Enquanto isso, chame um membro da staff por mensagem direta, com print e horário do ocorrido.',
        '',
        '**Bugs** reportados (em vez de explorados) rendem recompensa — Regulamento 5.2.',
      ].join('\n'),
    }];
    case 'status-servidor': return [{
      title: 'Status da cidade',
      description: 'Use `/status` em qualquer canal para ver quantas pessoas estão na cidade agora.\nReinícios programados e manutenções são avisados aqui.',
    }];
  }
}
