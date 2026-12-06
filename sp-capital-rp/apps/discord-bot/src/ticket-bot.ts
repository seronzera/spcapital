// Tickets no Discord (interface Components V2). Lógica pura em tickets.ts. Spec: discord-servidor-e-prova.md §5
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ActionRowBuilder, AttachmentBuilder, ButtonBuilder, ButtonStyle, ChannelType, ContainerBuilder, MessageFlags,
  ModalBuilder, PermissionFlagsBits, SeparatorSpacingSize, StringSelectMenuBuilder, TextInputBuilder, TextInputStyle,
  UserSelectMenuBuilder,
  type ButtonInteraction, type Client, type Guild, type GuildMember, type Interaction, type ModalSubmitInteraction,
  type StringSelectMenuInteraction, type TextChannel, type UserSelectMenuInteraction,
} from 'discord.js';
import type { SpcApi } from './api.js';
import type { Config } from './config.js';
import { STAFF_ROLES } from './layout.js';
import * as tk from './tickets.js';

const V2 = MessageFlags.IsComponentsV2;
const BRAND = 0xffcc33;
const STAFF = new Set(STAFF_ROLES);
const PANEL_MARK = 'tickets v2';

export function createTicketBot(client: Client, cfg: Config, api: SpcApi) {
  // ------------------------------------------------------------------ helpers
  const isStaff = (m: GuildMember | null) =>
    !!m && (m.permissions.has(PermissionFlagsBits.Administrator) || m.roles.cache.some((r) => STAFF.has(r.name)));

  /** Número sequencial do ticket (arquivo local, fora do git). */
  const SEQ_FILE = join(import.meta.dirname, '..', 'data', 'tickets.json');
  function nextNumber() {
    let n = 0;
    try { n = JSON.parse(readFileSync(SEQ_FILE, 'utf8')).last ?? 0; } catch { /* primeiro ticket */ }
    mkdirSync(join(SEQ_FILE, '..'), { recursive: true });
    writeFileSync(SEQ_FILE, JSON.stringify({ last: n + 1 }));
    return n + 1;
  }

  const ts = (ms: number, style = 'R') => `<t:${Math.floor(ms / 1000)}:${style}>`;
  const text = (c: ContainerBuilder, s: string) => c.addTextDisplayComponents((t) => t.setContent(s));
  const sep = (c: ContainerBuilder, big = false) =>
    c.addSeparatorComponents((s) => s.setDivider(true).setSpacing(big ? SeparatorSpacingSize.Large : SeparatorSpacingSize.Small));
  const logChannel = () => client.channels.fetch(cfg.CHANNEL_TICKET_LOG_ID).catch(() => null) as Promise<TextChannel | null>;

  // ------------------------------------------------------------------ painel
  function panel() {
    const c = new ContainerBuilder().setAccentColor(BRAND);
    text(c, '# 🎫 Central de atendimento\nPrecisa da staff? Escolha o assunto no menu abaixo. Abrimos um **canal privado** só entre você e a equipe.');
    sep(c);
    text(c, tk.TICKET_TYPES.map((t) => `${t.emoji} **${t.label}** — ${t.description}`).join('\n'));
    sep(c);
    text(c, [
      '**Antes de abrir**',
      '• Um ticket aberto por vez · descreva com horário e ID da cidade',
      '• Denúncia sem prova (vídeo ou print com horário) é arquivada',
      '• Punição se discute só por ticket, nunca em canal público (Regulamento 6.2)',
      '• A staff **nunca** pede senha, código ou Pix',
    ].join('\n'));
    c.addActionRowComponents((r) => r.setComponents(new StringSelectMenuBuilder().setCustomId(tk.OPEN_ID)
      .setPlaceholder('📂 Escolha o assunto do atendimento')
      .addOptions(tk.TICKET_TYPES.map((t) => ({ label: t.label, value: t.id, emoji: t.emoji, description: t.description })))));
    text(c, `-# SP Capital RP · ${PANEL_MARK}`);
    return c;
  }

  async function ensurePanel() {
    const channel = await client.channels.fetch(cfg.CHANNEL_TICKET_ID);
    if (!channel || channel.type !== ChannelType.GuildText) throw new Error('CHANNEL_TICKET_ID não é um canal de texto');
    const recent = await channel.messages.fetch({ limit: 20 });
    for (const m of recent.filter((m) => m.author.id === client.user?.id).values()) {
      if (JSON.stringify(m.components).includes(PANEL_MARK)) return;
      await m.delete().catch(() => {});
    }
    await channel.send({ flags: V2, components: [panel()] });
  }

  // ------------------------------------------------------------------ cartão do ticket
  async function card(guild: Guild, info: tk.TicketInfo) {
    const t = tk.typeOf(info.type)!;
    const p = tk.priorityOf(info.priority);
    const user = await client.users.fetch(info.discordId).catch(() => null);
    const member = await guild.members.fetch(info.discordId).catch(() => null);
    const acc = await api.getAccountByDiscord(info.discordId).catch(() => null);
    const city = acc?.ok ? `**${acc.data.id}** · ${acc.data.status === 'approved' ? '✅ liberado' : acc.data.status} · ${acc.data.characters} personagem(ns)`
      : 'sem conta na cidade ainda';
    const roles = member ? member.roles.cache.filter((r) => r.id !== guild.id).sort((a, b) => b.position - a.position)
      .first(4).map((r) => r.name).join(', ') || '—' : 'saiu do servidor';

    const c = new ContainerBuilder().setAccentColor(info.claimedBy ? p.color : BRAND);
    text(c, `## ${t.emoji} Ticket #${tk.pad(info.num)} — ${t.label}`);
    c.addSectionComponents((s) => {
      s.addTextDisplayComponents((td) => td.setContent([
        `**Aberto por:** <@${info.discordId}> · ${ts(info.openedAt)}`,
        `**ID na cidade:** ${city}`,
        `**Conta Discord:** criada ${user ? ts(user.createdTimestamp) : '—'}${member?.joinedTimestamp ? ` · no servidor desde ${ts(member.joinedTimestamp)}` : ''}`,
        `**Cargos:** ${roles}`,
      ].join('\n')));
      if (user) s.setThumbnailAccessory((th) => th.setURL(user.displayAvatarURL({ size: 128 })));
      return s;
    });
    sep(c);
    text(c, `**Status:** ${info.claimedBy ? `🟡 Em atendimento por <@${info.claimedBy}>` : '🟢 Aguardando atendimento'}`
      + `　**Prioridade:** ${p.emoji} ${p.label}`);
    c.addActionRowComponents((r) => r.setComponents(
      info.claimedBy
        ? new ButtonBuilder().setCustomId(tk.UNCLAIM_ID).setLabel('Soltar').setEmoji('↩️').setStyle(ButtonStyle.Secondary)
        : new ButtonBuilder().setCustomId(tk.CLAIM_ID).setLabel('Assumir').setEmoji('🙋').setStyle(ButtonStyle.Primary),
      new ButtonBuilder().setCustomId(tk.NOTIFY_ID).setLabel('Chamar autor').setEmoji('🔔').setStyle(ButtonStyle.Secondary),
      new ButtonBuilder().setCustomId(tk.CLOSE_ID).setLabel('Fechar').setEmoji('🔒').setStyle(ButtonStyle.Danger),
      new ButtonBuilder().setCustomId(tk.CLOSE_REASON_ID).setLabel('Fechar com motivo').setEmoji('📝').setStyle(ButtonStyle.Danger),
    ));
    c.addActionRowComponents((r) => r.setComponents(
      new ButtonBuilder().setCustomId(tk.ADD_ID).setLabel('Adicionar pessoa').setEmoji('➕').setStyle(ButtonStyle.Secondary),
      new ButtonBuilder().setCustomId(tk.REMOVE_ID).setLabel('Remover pessoa').setEmoji('➖').setStyle(ButtonStyle.Secondary),
      new ButtonBuilder().setCustomId(tk.TRANSCRIPT_ID).setLabel('Transcrição').setEmoji('📄').setStyle(ButtonStyle.Secondary),
    ));
    c.addActionRowComponents((r) => r.setComponents(new StringSelectMenuBuilder().setCustomId(tk.PRIORITY_SELECT)
      .setPlaceholder(`Prioridade: ${p.emoji} ${p.label} (staff)`)
      .addOptions(tk.PRIORITIES.map((x) => ({ label: x.label, value: x.id, emoji: x.emoji, default: x.id === info.priority })))));
    text(c, '-# Autor: mande prints e vídeos aqui. Staff: assuma antes de responder · botões de gestão são só da staff.');
    return c;
  }

  async function saveAndRender(i: ButtonInteraction | StringSelectMenuInteraction, ch: TextChannel, info: tk.TicketInfo) {
    await ch.setTopic(tk.encodeTopic(info));
    const next = await card(i.guild!, info);
    if (i.message.flags.has(V2)) return void await i.update({ components: [next] });
    // Cartão antigo (embed, antes da v2): troca por um novo
    await i.deferUpdate();
    await i.message.delete().catch(() => {});
    await ch.send({ flags: V2, components: [next], allowedMentions: { parse: [] } });
  }

  const ticketOf = (i: Interaction) => {
    const ch = i.channel as TextChannel | null;
    const info = ch && 'topic' in ch ? tk.decodeTopic(ch.topic) : null;
    return info && ch ? { ch, info } : null;
  };
  const deny = (i: ButtonInteraction | StringSelectMenuInteraction | UserSelectMenuInteraction, msg = 'Só a staff pode fazer isso.') =>
    i.reply({ content: msg, flags: MessageFlags.Ephemeral });

  // ------------------------------------------------------------------ abrir
  async function openModal(i: StringSelectMenuInteraction) {
    const type = tk.typeOf(i.values[0] ?? '');
    if (!type) return;
    await i.showModal(new ModalBuilder().setCustomId(tk.modalId(type.id)).setTitle(`${type.emoji} ${type.label}`).addComponents(
      new ActionRowBuilder<TextInputBuilder>().addComponents(new TextInputBuilder().setCustomId('desc')
        .setLabel('Descreva (com horário e ID, se tiver)').setStyle(TextInputStyle.Paragraph)
        .setPlaceholder('O que aconteceu, quando e com quem. Prints e vídeos você manda no canal do ticket.')
        .setMaxLength(tk.MAX_DESCRIPTION).setRequired(true))));
    // Volta o menu ao estado inicial para a próxima pessoa (depois do modal: limite de 3 s)
    await i.message.edit({ components: [panel()] }).catch(() => {});
  }

  async function create(i: ModalSubmitInteraction) {
    const type = tk.decodeModal(i.customId);
    if (!type || !i.guild) return i.reply({ content: 'Algo deu errado. Tente abrir o ticket de novo.', flags: MessageFlags.Ephemeral });
    const desc = i.fields.getTextInputValue('desc').trim();
    if (desc.length < tk.MIN_DESCRIPTION) {
      return i.reply({ flags: MessageFlags.Ephemeral,
        content: `Descreva um pouco mais (mínimo ${tk.MIN_DESCRIPTION} caracteres): o que aconteceu, quando e com quem.` });
    }
    await i.deferReply({ flags: MessageFlags.Ephemeral });
    const all = await i.guild.channels.fetch();
    const open = all.find((c) => c?.parentId === cfg.CATEGORY_TICKETS_ID && c.type === ChannelType.GuildText
      && tk.decodeTopic((c as TextChannel).topic)?.discordId === i.user.id);
    if (open) return i.editReply(`Você já tem um ticket aberto: <#${open.id}>. Feche ele antes de abrir outro.`);

    const t = tk.typeOf(type)!;
    const staffRoles = i.guild.roles.cache.filter((r) => STAFF.has(r.name));
    const talk = [PermissionFlagsBits.ViewChannel, PermissionFlagsBits.ReadMessageHistory, PermissionFlagsBits.SendMessages,
      PermissionFlagsBits.AttachFiles, PermissionFlagsBits.EmbedLinks];
    const info: tk.TicketInfo = { discordId: i.user.id, type, openedAt: Date.now(), num: nextNumber(), claimedBy: null, priority: 'normal' };
    const ch = await i.guild.channels.create({
      name: tk.channelName(type, info.num, i.user.username), type: ChannelType.GuildText, parent: cfg.CATEGORY_TICKETS_ID,
      topic: tk.encodeTopic(info),
      permissionOverwrites: [
        { id: i.guild.roles.everyone.id, deny: [PermissionFlagsBits.ViewChannel] },
        { id: i.user.id, allow: talk },
        ...staffRoles.map((r) => ({ id: r.id, allow: [...talk, PermissionFlagsBits.ManageMessages] })),
      ],
    });
    await ch.send({ flags: V2, components: [await card(i.guild, info)], allowedMentions: { users: [i.user.id] } });

    const pingIds = (tk.PING_ROLES[t.ping] as readonly string[]).map((n) => i.guild!.roles.cache.find((r) => r.name === n)?.id).filter(Boolean) as string[];
    const d = new ContainerBuilder().setAccentColor(0x4aa3ff);
    text(d, `### 📝 Descrição\n${desc.split('\n').map((l) => `> ${l}`).join('\n')}`);
    sep(d);
    text(d, `Olá <@${i.user.id}>! ${pingIds.length ? pingIds.map((id) => `<@&${id}>`).join(' ') + ' já foi avisada.' : 'A staff já foi avisada.'}`
      + ' Enquanto isso, mande aqui **prints, vídeos e o horário** do ocorrido.');
    await ch.send({ flags: V2, components: [d], allowedMentions: { users: [i.user.id], roles: pingIds } });

    const log = await logChannel();
    const l = new ContainerBuilder().setAccentColor(0x2ecc71);
    text(l, `🟢 **Ticket #${tk.pad(info.num)} aberto** — ${t.emoji} ${t.label} · <@${i.user.id}> · <#${ch.id}>`);
    await log?.send({ flags: V2, components: [l], allowedMentions: { parse: [] } }).catch(() => {});

    return i.editReply({ content: `✅ Ticket **#${tk.pad(info.num)}** aberto!`, components: [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Ir para o ticket').setURL(ch.url))] });
  }

  // ------------------------------------------------------------------ gestão (staff)
  async function claim(i: ButtonInteraction, take: boolean) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    const me = i.member as GuildMember;
    if (!isStaff(me)) return deny(i);
    if (!take && tkt.info.claimedBy !== i.user.id && !me.permissions.has(PermissionFlagsBits.Administrator)) {
      return deny(i, 'Só quem assumiu (ou um admin) pode soltar este ticket.');
    }
    tkt.info.claimedBy = take ? i.user.id : null;
    await saveAndRender(i, tkt.ch, tkt.info);
    await tkt.ch.send({ content: take ? `🙋 <@${i.user.id}> assumiu este atendimento.` : `↩️ <@${i.user.id}> soltou este ticket; outro staff pode assumir.`,
      allowedMentions: { parse: [] } });
    if (take) {
      const log = await logChannel();
      await log?.send({ content: `🟡 Ticket **#${tk.pad(tkt.info.num)}** assumido por <@${i.user.id}>`, allowedMentions: { parse: [] } }).catch(() => {});
    }
  }

  async function setPriority(i: StringSelectMenuInteraction) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (!isStaff(i.member as GuildMember)) return deny(i);
    tkt.info.priority = tk.priorityOf(i.values[0] ?? 'normal').id;
    await saveAndRender(i, tkt.ch, tkt.info);
  }

  async function pickUser(i: ButtonInteraction, add: boolean) {
    if (!ticketOf(i)) return;
    if (!isStaff(i.member as GuildMember)) return deny(i);
    await i.reply({ flags: MessageFlags.Ephemeral, content: add ? 'Quem entra no ticket?' : 'Quem sai do ticket?',
      components: [new ActionRowBuilder<UserSelectMenuBuilder>().addComponents(new UserSelectMenuBuilder()
        .setCustomId(add ? tk.ADD_SELECT : tk.REMOVE_SELECT).setPlaceholder('Escolha a pessoa').setMinValues(1).setMaxValues(1))] });
  }

  async function applyUser(i: UserSelectMenuInteraction, add: boolean) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (!isStaff(i.member as GuildMember)) return deny(i);
    const id = i.values[0]!;
    if (!add && id === tkt.info.discordId) return i.update({ content: 'O autor não pode ser removido do próprio ticket.', components: [] });
    if (add) {
      await tkt.ch.permissionOverwrites.edit(id, { ViewChannel: true, ReadMessageHistory: true, SendMessages: true, AttachFiles: true });
    } else {
      await tkt.ch.permissionOverwrites.delete(id).catch(() => {});
    }
    await i.update({ content: add ? `➕ <@${id}> foi adicionado(a).` : `➖ <@${id}> foi removido(a).`, components: [] });
    await tkt.ch.send({ content: add ? `➕ <@${id}> entrou no ticket (por <@${i.user.id}>).` : `➖ <@${id}> saiu do ticket (por <@${i.user.id}>).`,
      allowedMentions: { users: add ? [id] : [] } });
  }

  async function notify(i: ButtonInteraction) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (!isStaff(i.member as GuildMember)) return deny(i);
    const u = await client.users.fetch(tkt.info.discordId).catch(() => null);
    const ok = await u?.send(`🔔 A staff está te esperando no ticket **#${tk.pad(tkt.info.num)}** da SP Capital: ${tkt.ch.url}`).then(() => true, () => false);
    await i.reply({ flags: MessageFlags.Ephemeral, content: ok ? '🔔 Autor avisado por DM.' : '⚠️ Não consegui mandar DM (DMs fechadas). Mencione a pessoa no canal.' });
  }

  async function collect(ch: TextChannel) {
    const lines: tk.TranscriptLine[] = [];
    let before: string | undefined;
    for (let page = 0; page < 10; page++) {
      const batch = await ch.messages.fetch({ limit: 100, before });
      for (const m of batch.values()) {
        const v2 = m.flags.has(V2) ? JSON.stringify(m.components.map((c) => c.toJSON()))
          .match(/"content":"((?:[^"\\]|\\.)*)"/g)?.map((s) => JSON.parse(s.slice(10))).join('\n') ?? '' : '';
        lines.push({ at: m.createdTimestamp, author: m.author.tag, authorId: m.author.id, avatar: m.author.displayAvatarURL({ size: 64 }),
          bot: m.author.bot, attachments: [...m.attachments.values()].map((a) => a.url),
          content: m.content || v2 || m.embeds.map((e) => [e.title, e.description].filter(Boolean).join(' — ')).join(' | ') });
      }
      if (batch.size < 100) break;
      before = batch.last()?.id;
    }
    return lines;
  }

  async function transcriptNow(i: ButtonInteraction) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (!isStaff(i.member as GuildMember)) return deny(i);
    await i.deferReply({ flags: MessageFlags.Ephemeral });
    const html = tk.transcriptHtml(tkt.info, { channel: tkt.ch.name, closedBy: '(ainda aberto)', reason: null, closedAt: Date.now() }, await collect(tkt.ch));
    await i.editReply({ content: '📄 Transcrição até agora (abra no navegador):',
      files: [new AttachmentBuilder(Buffer.from(html, 'utf8'), { name: `ticket-${tk.pad(tkt.info.num)}.html` })] });
  }

  // ------------------------------------------------------------------ fechar
  async function askClose(i: ButtonInteraction) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (tkt.info.discordId !== i.user.id && !isStaff(i.member as GuildMember)) return deny(i, 'Sem permissão.');
    await i.reply({ flags: MessageFlags.Ephemeral, content: 'Fechar este ticket? A conversa é salva e o canal é apagado.',
      components: [new ActionRowBuilder<ButtonBuilder>().addComponents(
        new ButtonBuilder().setCustomId(tk.CLOSE_CONFIRM_ID).setLabel('Sim, fechar').setEmoji('🔒').setStyle(ButtonStyle.Danger))] });
  }

  async function askReason(i: ButtonInteraction) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    if (tkt.info.discordId !== i.user.id && !isStaff(i.member as GuildMember)) return deny(i, 'Sem permissão.');
    await i.showModal(new ModalBuilder().setCustomId(tk.CLOSE_REASON_MODAL).setTitle(`Fechar ticket #${tk.pad(tkt.info.num)}`).addComponents(
      new ActionRowBuilder<TextInputBuilder>().addComponents(new TextInputBuilder().setCustomId('reason').setLabel('Motivo (vai para o autor)')
        .setStyle(TextInputStyle.Paragraph).setMaxLength(tk.MAX_REASON).setRequired(true))));
  }

  async function close(i: ButtonInteraction | ModalSubmitInteraction, reason: string | null) {
    const tkt = ticketOf(i);
    if (!tkt) return;
    const { ch, info } = tkt;
    if (info.discordId !== i.user.id && !isStaff(i.member as GuildMember)) {
      return i.reply({ content: 'Sem permissão.', flags: MessageFlags.Ephemeral });
    }
    if (i.isButton()) await i.update({ content: '🔒 Fechando…', components: [] });
    else await i.reply({ content: '🔒 Fechando…', flags: MessageFlags.Ephemeral });
    await ch.send({ content: `🔒 Ticket fechado por <@${i.user.id}>${reason ? ` — motivo: ${reason}` : ''}. O canal será apagado em instantes.`,
      allowedMentions: { parse: [] } }).catch(() => {});

    const closedAt = Date.now();
    const lines = await collect(ch);
    const t = tk.typeOf(info.type)!;
    const fileName = `ticket-${tk.pad(info.num)}.html`;
    const html = Buffer.from(tk.transcriptHtml(info, { channel: ch.name, closedBy: i.user.tag, reason, closedAt }, lines), 'utf8');
    const people = [...new Set(lines.filter((l) => !l.bot).map((l) => `<@${l.authorId}>`))].join(' ') || '—';

    const summary = (forUser: boolean) => {
      const c = new ContainerBuilder().setAccentColor(0xe74c3c);
      text(c, `## 🔒 Ticket #${tk.pad(info.num)} fechado — ${t.emoji} ${t.label}`);
      text(c, [
        forUser ? null : `**Autor:** <@${info.discordId}>`,
        `**Atendido por:** ${info.claimedBy ? `<@${info.claimedBy}>` : '—'}　**Fechado por:** <@${i.user.id}>`,
        `**Duração:** ${tk.duration(closedAt - info.openedAt)}　**Mensagens:** ${lines.length}`,
        forUser ? null : `**Participantes:** ${people}`,
        reason ? `**Motivo:** ${reason}` : null,
      ].filter(Boolean).join('\n'));
      sep(c);
      c.addFileComponents((f) => f.setURL(`attachment://${fileName}`));
      text(c, '-# Baixe e abra a transcrição no navegador.');
      return c;
    };

    const log = await logChannel();
    await log?.send({ flags: V2, components: [summary(false)], files: [new AttachmentBuilder(html, { name: fileName })],
      allowedMentions: { parse: [] } }).catch((e) => console.error('[tickets] log', e));

    const u = await client.users.fetch(info.discordId).catch(() => null);
    const dm = summary(true);
    sep(dm);
    text(dm, '**Como foi o atendimento?**');
    dm.addActionRowComponents((r) => r.setComponents([1, 2, 3, 4, 5].map((n) =>
      new ButtonBuilder().setCustomId(tk.rateId(info.num, n)).setLabel(`${n}`).setEmoji('⭐').setStyle(ButtonStyle.Secondary))));
    await u?.send({ flags: V2, components: [dm], files: [new AttachmentBuilder(html, { name: fileName })] }).catch(() => {});

    setTimeout(() => ch.delete(`Ticket #${tk.pad(info.num)} fechado por ${i.user.tag}`).catch(() => {}), 5000);
  }

  async function rate(i: ButtonInteraction) {
    const r = tk.decodeRate(i.customId);
    if (!r) return;
    const c = new ContainerBuilder().setAccentColor(BRAND);
    text(c, `💛 Obrigado! Você avaliou o ticket **#${tk.pad(r.num)}** com ${'⭐'.repeat(r.stars)}.`);
    await i.update({ components: [c] });
    const log = await logChannel();
    await log?.send({ content: `⭐ Ticket **#${tk.pad(r.num)}** avaliado por <@${i.user.id}>: ${'⭐'.repeat(r.stars)} (${r.stars}/5)`,
      allowedMentions: { parse: [] } }).catch(() => {});
  }

  // ------------------------------------------------------------------ roteador
  /** Devolve true se a interação era de ticket. */
  async function handle(i: Interaction): Promise<boolean> {
    if (i.isStringSelectMenu()) {
      if (i.customId === tk.OPEN_ID) return openModal(i).then(() => true);
      if (i.customId === tk.PRIORITY_SELECT) return setPriority(i).then(() => true);
    }
    if (i.isUserSelectMenu()) {
      if (i.customId === tk.ADD_SELECT) return applyUser(i, true).then(() => true);
      if (i.customId === tk.REMOVE_SELECT) return applyUser(i, false).then(() => true);
    }
    if (i.isModalSubmit()) {
      if (i.customId.startsWith('tk:modal:')) return create(i).then(() => true);
      if (i.customId === tk.CLOSE_REASON_MODAL) return close(i, i.fields.getTextInputValue('reason').trim()).then(() => true);
    }
    if (i.isButton()) {
      const map: Record<string, (b: ButtonInteraction) => Promise<unknown>> = {
        [tk.CLAIM_ID]: (b) => claim(b, true), [tk.UNCLAIM_ID]: (b) => claim(b, false),
        [tk.ADD_ID]: (b) => pickUser(b, true), [tk.REMOVE_ID]: (b) => pickUser(b, false),
        [tk.NOTIFY_ID]: notify, [tk.TRANSCRIPT_ID]: transcriptNow,
        [tk.CLOSE_ID]: askClose, [tk.CLOSE_REASON_ID]: askReason, [tk.CLOSE_CONFIRM_ID]: (b) => close(b, null),
      };
      const fn = map[i.customId] ?? (i.customId.startsWith('tk:rate:') ? rate : null);
      if (fn) { await fn(i); return true; }
    }
    return false;
  }

  return { ensurePanel, handle };
}
