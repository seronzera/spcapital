// Bot de whitelist da SP Capital.
// Specs: docs/sp-capital-rp/specs/api-e-bot-whitelist.md · discord-servidor-e-prova.md
import {
  ActionRowBuilder, ActivityType, AttachmentBuilder, ButtonBuilder, ButtonStyle, ChannelType, Client, EmbedBuilder, Events,
  GatewayIntentBits, PermissionFlagsBits, ModalBuilder, StringSelectMenuBuilder, TextInputBuilder, TextInputStyle,
  type ButtonInteraction, type ChatInputCommandInteraction, type GuildMember, type ModalSubmitInteraction,
  type StringSelectMenuInteraction, type TextChannel,
} from 'discord.js';
import { SpcApi, type QuizSummary } from './api.js';
import { Config } from './config.js';
import { COLORS } from './content.js';
import { STAFF_ROLES } from './layout.js';
import * as st from './status.js';
import * as tk from './tickets.js';
import * as wl from './whitelist.js';

const cfg = Config.parse(process.env);
const api = new SpcApi(cfg.SPC_API_URL, cfg.SPC_API_TOKEN);
const client = new Client({ intents: [GatewayIntentBits.Guilds] });

// ---------------------------------------------------------------------------
// Prova
// ---------------------------------------------------------------------------

/** Avisa "tempo esgotado" na mensagem da prova quando o prazo da pergunta passa sem resposta. */
const timers = new Map<number, NodeJS.Timeout>();

function quizMessage(v: wl.QuizView) {
  if (v.status === 'in_progress') {
    const b = wl.questionBody(v);
    return {
      content: b.timer,
      embeds: [new EmbedBuilder().setColor(COLORS.brand).setTitle(b.title).setDescription(b.description).setFooter({ text: b.footer })],
      components: [new ActionRowBuilder<ButtonBuilder>().addComponents(wl.LETTERS.map((l, i) =>
        new ButtonBuilder().setCustomId(wl.answerId(v.sessionId, v.index, i)).setLabel(l).setStyle(ButtonStyle.Primary)))],
    };
  }
  const components = v.status === 'passed'
    ? [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setCustomId(wl.formButtonId(v.sessionId)).setLabel('Preencher formulário').setStyle(ButtonStyle.Success))]
    : [];
  return { content: wl.resultText(v), embeds: [], components };
}

async function showQuiz(i: ButtonInteraction, v: wl.QuizView) {
  await i.editReply(quizMessage(v));
  const old = timers.get(v.sessionId);
  if (old) clearTimeout(old);
  timers.delete(v.sessionId);
  if (v.status !== 'in_progress') return;
  const ms = new Date(v.questionDeadline).getTime() - Date.now() + 1500;
  timers.set(v.sessionId, setTimeout(async () => {
    timers.delete(v.sessionId);
    const now = await api.getQuiz(v.sessionId, i.user.id).catch(() => null);
    if (now?.ok && now.data.status === 'timeout') await i.editReply(quizMessage(now.data)).catch(() => {});
  }, Math.max(ms, 1000)));
}

async function startQuiz(i: ButtonInteraction) {
  await i.deferReply({ ephemeral: true });
  const res = await api.startQuiz(i.user.id);
  if (!res.ok) return i.editReply(wl.errorMessage(res.data.error, res.data));
  return showQuiz(i, res.data);
}

async function answer(i: ButtonInteraction) {
  const a = wl.decodeAnswer(i.customId);
  if (!a) return;
  await i.deferUpdate();
  const res = await api.answerQuiz(a.sessionId, i.user.id, a.index, a.choice);
  if (!res.ok) return i.followUp({ content: wl.errorMessage(res.data.error, res.data), ephemeral: true });
  return showQuiz(i, res.data);
}

// ---------------------------------------------------------------------------
// Formulário e cartão de revisão
// ---------------------------------------------------------------------------

async function showForm(i: ButtonInteraction) {
  const sessionId = wl.decodeSession(i.customId, 'wlf');
  if (!sessionId) return;
  const modal = new ModalBuilder().setCustomId(wl.formModalId(sessionId)).setTitle('Whitelist — SP Capital');
  for (const f of wl.FORM_FIELDS) {
    modal.addComponents(new ActionRowBuilder<TextInputBuilder>().addComponents(
      new TextInputBuilder().setCustomId(f.id).setLabel(f.label).setRequired(true).setMaxLength(f.max)
        .setStyle(f.style === 'short' ? TextInputStyle.Short : TextInputStyle.Paragraph)));
  }
  await i.showModal(modal);
}

function reviewButtons(appId: number, discordId: string, disabled = false) {
  return new ActionRowBuilder<ButtonBuilder>().addComponents(
    new ButtonBuilder().setCustomId(wl.encodeId('approve', appId, discordId)).setLabel('Aprovar').setStyle(ButtonStyle.Success).setDisabled(disabled),
    new ButtonBuilder().setCustomId(wl.encodeId('reject', appId, discordId)).setLabel('Reprovar').setStyle(ButtonStyle.Danger).setDisabled(disabled),
  );
}

async function member(discordId: string) {
  const guild = await client.guilds.fetch(cfg.DISCORD_GUILD_ID);
  return guild.members.fetch(discordId).catch(() => null);
}

async function submitForm(i: ModalSubmitInteraction) {
  const sessionId = wl.decodeSession(i.customId, 'wlm');
  if (!sessionId) return;
  await i.deferReply({ ephemeral: true });
  const answers = Object.fromEntries(wl.FORM_FIELDS.map((f) => [f.id, i.fields.getTextInputValue(f.id).trim()]));
  const ageError = wl.validateAge(answers.idade ?? '');
  if (ageError) return i.editReply(ageError);

  const res = await api.createApplication(i.user.id, answers, sessionId);
  if (!res.ok) return i.editReply(wl.errorMessage(res.data.error, res.data));

  const ageDays = wl.accountAgeDays(i.user.id);
  const embed = new EmbedBuilder().setColor(COLORS.info).setTitle(`Whitelist #${res.data.id}`)
    .setDescription(`<@${i.user.id}> (${i.user.tag}) · conta Discord com ${ageDays} dia(s)\n`
      + (res.data.accountId ? `ID no jogo: **${res.data.accountId}** (já tentou entrar)` : 'Ainda não tentou entrar no jogo — a conta será criada na aprovação.'))
    .addFields(
      { name: '📝 Prova', value: wl.quizSummary(res.data.quiz as QuizSummary) },
      ...wl.FORM_FIELDS.map((f) => ({ name: f.label, value: answers[f.id]?.slice(0, 1024) || '—' })),
    );
  if (ageDays < wl.RECENT_ACCOUNT_DAYS) embed.addFields({ name: '⚠️ Conta recente', value: 'Revisão extra: possível conta alternativa.' });

  const review = (await client.channels.fetch(cfg.CHANNEL_REVIEW_ID)) as TextChannel;
  await review.send({ embeds: [embed], components: [reviewButtons(res.data.id, i.user.id)] });
  await (await member(i.user.id))?.roles.add(cfg.ROLE_REVIEW_ID, `Whitelist #${res.data.id} enviada`).catch(() => {});
  await i.editReply('📨 **Whitelist enviada!** Um admin vai analisar. Você recebe o resultado por mensagem direta (deixe as DMs abertas).');
}

async function dm(discordId: string, text: string) {
  try { await (await client.users.fetch(discordId)).send(text); } catch { /* DM fechada */ }
}

async function closeCard(i: ButtonInteraction | ModalSubmitInteraction, result: string) {
  if (!i.message) return;
  const parsed = wl.decodeId(i.message.components[0]?.components[0]?.customId ?? '');
  const embed = EmbedBuilder.from(i.message.embeds[0]!).addFields({ name: 'Resultado', value: `${result} por <@${i.user.id}>` });
  await i.message.edit({ embeds: [embed], components: parsed ? [reviewButtons(parsed.appId, parsed.discordId, true)] : [] });
}

/** Aprovado: cargo Cidadão (tira Em análise), DM com o ID e aviso público em #resultado. */
async function welcome(discordId: string, accountId: number | null, reason: string) {
  const m = await member(discordId);
  let roleOk = false;
  if (m) {
    roleOk = await m.roles.add(cfg.ROLE_CITIZEN_ID, reason).then(() => true, () => false);
    await m.roles.remove(cfg.ROLE_REVIEW_ID, reason).catch(() => {});
  }
  await dm(discordId, `✅ Sua whitelist da SP Capital foi **aprovada**!${accountId ? ` Seu ID **${accountId}** já está liberado.` : ''}\n`
    + 'Abra o Discord, depois o **FiveM for GTAV Enhanced**, e entre na cidade. Bom RP!');
  const result = await client.channels.fetch(cfg.CHANNEL_RESULT_ID).catch(() => null) as TextChannel | null;
  await result?.send(`✅ <@${discordId}> foi aprovado(a) na whitelist. Bem-vindo(a) à SP Capital!`).catch(() => {});
  return roleOk;
}

async function review(i: ButtonInteraction) {
  const id = wl.decodeId(i.customId);
  if (!id) return;
  if (id.action === 'reject') {
    const modal = new ModalBuilder().setCustomId(wl.encodeId('rejectReason', id.appId, id.discordId)).setTitle(`Reprovar whitelist #${id.appId}`)
      .addComponents(new ActionRowBuilder<TextInputBuilder>().addComponents(
        new TextInputBuilder().setCustomId('reason').setLabel('Motivo (enviado ao candidato)').setStyle(TextInputStyle.Paragraph).setMinLength(5).setMaxLength(500).setRequired(true)));
    return i.showModal(modal);
  }

  await i.deferReply({ ephemeral: true });
  const res = await api.approve(id.appId, i.user.id);
  if (!res.ok) return i.editReply(wl.errorMessage(res.data.error));
  const roleOk = await welcome(id.discordId, res.data.accountId, `Whitelist #${id.appId} aprovada por ${i.user.tag}`);
  await closeCard(i, `✅ Aprovada (ID ${res.data.accountId} liberado)`);
  return i.editReply(`Whitelist aprovada — ID **${res.data.accountId}** liberado no jogo.`
    + (roleOk ? '' : '\n⚠️ Não consegui dar o cargo Cidadão (a pessoa saiu do servidor?).'));
}

async function rejectWithReason(i: ModalSubmitInteraction) {
  const id = wl.decodeId(i.customId);
  if (!id) return;
  await i.deferReply({ ephemeral: true });
  const reason = i.fields.getTextInputValue('reason').trim();
  const res = await api.reject(id.appId, i.user.id, reason);
  if (!res.ok) return i.editReply(wl.errorMessage(res.data.error));
  await (await member(id.discordId))?.roles.remove(cfg.ROLE_REVIEW_ID, `Whitelist #${id.appId} reprovada`).catch(() => {});
  await dm(id.discordId, `❌ Sua whitelist da SP Capital foi reprovada.\nMotivo: ${reason}\nVocê pode tentar novamente em 7 dias.`);
  await closeCard(i, '❌ Reprovada');
  return i.editReply('Whitelist reprovada.');
}

// ---------------------------------------------------------------------------
// Comandos de barra
// ---------------------------------------------------------------------------

async function liberar(i: ChatInputCommandInteraction) {
  const id = i.options.getInteger('id', true);
  await i.deferReply();
  const res = await api.approveAccount(id, i.user.id);
  if (!res.ok) return i.editReply(wl.accountErrorMessage(res.data.error, res.data));
  const role = await welcome(res.data.discordId, id, `Whitelist ID ${id} liberada por ${i.user.tag}`);
  return i.editReply(`✅ ID **${id}** liberado (<@${res.data.discordId}>).` + (role ? '' : '\n⚠️ Não consegui dar o cargo Cidadão (a pessoa está no servidor?).'));
}

async function negar(i: ChatInputCommandInteraction) {
  const id = i.options.getInteger('id', true);
  const motivo = i.options.getString('motivo', true);
  await i.deferReply({ ephemeral: true });
  const res = await api.rejectAccount(id, i.user.id, motivo);
  if (!res.ok) return i.editReply(wl.accountErrorMessage(res.data.error, res.data));
  await dm(res.data.discordId, `❌ Sua whitelist da SP Capital foi negada.\nMotivo: ${motivo}`);
  return i.editReply(`ID **${id}** negado.`);
}

async function consultar(i: ChatInputCommandInteraction) {
  const id = i.options.getInteger('id', true);
  const res = await api.getAccount(id, i.user.id);
  if (!res.ok) return i.reply({ content: wl.accountErrorMessage(res.data.error), ephemeral: true });
  const d = res.data;
  const created = Math.floor(new Date(d.createdAt).getTime() / 1000);
  return i.reply({ ephemeral: true, content:
    `**ID ${d.id}** · <@${d.discordId}>\nSituação: ${wl.statusLabel(d.status)}\nCriada: <t:${created}:R> · Personagens: ${d.characters}\nConta Discord com ${wl.accountAgeDays(d.discordId)} dia(s)` });
}

async function status(i: ChatInputCommandInteraction) {
  const s = tracker.last;
  await i.reply({ ephemeral: true, content: !s ? 'Ainda verificando a cidade, tente em alguns segundos.'
    : s.online ? `🟢 SP Capital online — **${s.players}/${s.max}** na cidade.` : '🔴 A cidade está offline no momento.' });
}

// ---------------------------------------------------------------------------
// Status da cidade (mensagem fixa + presença do bot)
// ---------------------------------------------------------------------------

const tracker = new st.StatusTracker();
let statusMessageId: string | null = null;

async function checkStatus() {
  const at = Date.now();
  const snap = await fetch(`${cfg.FIVEM_URL}/dynamic.json`, { signal: AbortSignal.timeout(5000) })
    .then((r) => (r.ok ? r.json() : null)).then((j) => st.parseDynamic(j, at)).catch(() => st.parseDynamic(null, at));
  const change = tracker.push(snap);
  client.user?.setActivity(st.presenceText(tracker.last), { type: ActivityType.Watching });

  const channel = await client.channels.fetch(cfg.CHANNEL_STATUS_ID).catch(() => null) as TextChannel | null;
  if (!channel) return;
  const e = st.statusEmbed(tracker.last, tracker.since, cfg.CONNECT_URL);
  const payload = {
    embeds: [new EmbedBuilder().setColor(e.color).setTitle(e.title).setDescription(e.description).setFooter({ text: 'status' })],
    components: cfg.CONNECT_URL ? [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setStyle(ButtonStyle.Link).setURL(cfg.CONNECT_URL).setLabel('Entrar na cidade').setEmoji('🎮'))] : [],
  };
  if (!statusMessageId) {
    const recent = await channel.messages.fetch({ limit: 20 });
    const mine = recent.filter((m) => m.author.id === client.user?.id && m.embeds[0]?.footer?.text === 'status');
    statusMessageId = mine.first()?.id ?? null;
  }
  const edited = statusMessageId && await channel.messages.edit(statusMessageId, payload).then(() => true, () => false);
  if (!edited) statusMessageId = (await channel.send(payload)).id;
  if (change) await channel.send(change === 'up' ? '🟢 **A cidade voltou!** Pode conectar.' : '🔴 **A cidade caiu.** A staff já foi avisada; acompanhe por aqui.')
    .then((m) => setTimeout(() => m.delete().catch(() => {}), 6 * 60 * 60 * 1000)).catch(() => {});
}

// ---------------------------------------------------------------------------
// Tickets
// ---------------------------------------------------------------------------

const STAFF_ROLE_NAMES = new Set(STAFF_ROLES);
function isStaff(m: GuildMember | null) {
  return !!m && (m.permissions.has(PermissionFlagsBits.Administrator) || m.roles.cache.some((r) => STAFF_ROLE_NAMES.has(r.name)));
}

async function ensureTicketPanel() {
  const channel = await client.channels.fetch(cfg.CHANNEL_TICKET_ID);
  if (!channel || channel.type !== ChannelType.GuildText) throw new Error('CHANNEL_TICKET_ID não é um canal de texto');
  const recent = await channel.messages.fetch({ limit: 20 });
  for (const m of recent.filter((m) => m.author.id === client.user?.id).values()) {
    if (m.embeds[0]?.footer?.text === 'tickets v1') return;
    await m.delete().catch(() => {});
  }
  await channel.send({
    embeds: [new EmbedBuilder().setColor(COLORS.brand).setTitle('🎫 Central de atendimento')
      .setDescription([
        'Escolha o tipo de atendimento no menu abaixo. Um canal **privado** é aberto só entre você e a staff.',
        '',
        ...tk.TICKET_TYPES.map((t) => `${t.emoji} **${t.label}** — ${t.description}`),
        '',
        '• Um ticket aberto por vez. Denúncia sem prova (vídeo/print com horário) é arquivada.',
        '• Punição se discute só aqui, nunca em canal público (Regulamento 6.2).',
        '• A staff **nunca** pede senha ou Pix.',
      ].join('\n')).setFooter({ text: 'tickets v1' })],
    components: [new ActionRowBuilder<StringSelectMenuBuilder>().addComponents(new StringSelectMenuBuilder()
      .setCustomId(tk.OPEN_ID).setPlaceholder('Escolha o tipo de atendimento')
      .addOptions(tk.TICKET_TYPES.map((t) => ({ label: t.label, value: t.id, emoji: t.emoji, description: t.description }))))],
  });
}

async function openTicketModal(i: StringSelectMenuInteraction) {
  const type = tk.typeOf(i.values[0] ?? '');
  if (!type) return;
  // Sem tamanho mínimo no campo: o Discord recusa com "Algo deu errado" sem explicar. O bot valida e explica.
  const modal = new ModalBuilder().setCustomId(tk.modalId(type.id)).setTitle(`${type.emoji} ${type.label}`).addComponents(
    new ActionRowBuilder<TextInputBuilder>().addComponents(new TextInputBuilder().setCustomId('desc')
      .setLabel('Descreva (com horário e ID, se tiver)').setStyle(TextInputStyle.Paragraph)
      .setMaxLength(tk.MAX_DESCRIPTION).setRequired(true)));
  await i.showModal(modal); // tem que ser a 1ª resposta, em até 3 s
  // Volta o menu ao estado inicial para a próxima pessoa
  await i.message.edit({ components: i.message.components }).catch(() => {});
}

async function createTicket(i: ModalSubmitInteraction) {
  const type = tk.decodeModal(i.customId);
  if (!type || !i.guild) return i.reply({ content: 'Algo deu errado. Tente abrir o ticket de novo.', ephemeral: true });
  const desc = i.fields.getTextInputValue('desc').trim();
  if (desc.length < tk.MIN_DESCRIPTION) {
    return i.reply({ ephemeral: true, content: `Descreva um pouco mais (mínimo ${tk.MIN_DESCRIPTION} caracteres): o que aconteceu, quando e com quem.` });
  }
  await i.deferReply({ ephemeral: true });
  const all = await i.guild.channels.fetch();
  const open = all.find((c) => c?.parentId === cfg.CATEGORY_TICKETS_ID && c.type === ChannelType.GuildText
    && tk.decodeTopic((c as TextChannel).topic)?.discordId === i.user.id);
  if (open) return i.editReply(`Você já tem um ticket aberto: <#${open.id}>. Feche ele antes de abrir outro.`);

  const staffRoles = i.guild.roles.cache.filter((r) => STAFF_ROLE_NAMES.has(r.name));
  const talk = [PermissionFlagsBits.ViewChannel, PermissionFlagsBits.ReadMessageHistory, PermissionFlagsBits.SendMessages,
    PermissionFlagsBits.AttachFiles, PermissionFlagsBits.EmbedLinks];
  const info: tk.TicketInfo = { discordId: i.user.id, type, openedAt: Date.now() };
  const ch = await i.guild.channels.create({
    name: tk.channelName(type, i.user.username), type: ChannelType.GuildText, parent: cfg.CATEGORY_TICKETS_ID, topic: tk.encodeTopic(info),
    permissionOverwrites: [
      { id: i.guild.roles.everyone.id, deny: [PermissionFlagsBits.ViewChannel] },
      { id: i.user.id, allow: talk },
      ...staffRoles.map((r) => ({ id: r.id, allow: [...talk, PermissionFlagsBits.ManageMessages] })),
    ],
  });
  const t = tk.typeOf(type)!;
  await ch.send({
    content: `<@${i.user.id}>`,
    embeds: [new EmbedBuilder().setColor(COLORS.info).setTitle(`${t.emoji} Ticket — ${t.label}`)
      .setDescription(`${i.fields.getTextInputValue('desc').trim()}\n\nA staff vai responder aqui. Mande prints/vídeos neste canal.`)
      .setFooter({ text: `Aberto por ${i.user.tag}` }).setTimestamp()],
    components: [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setCustomId(tk.CLAIM_ID).setLabel('Assumir').setEmoji('🙋').setStyle(ButtonStyle.Primary),
      new ButtonBuilder().setCustomId(tk.CLOSE_ID).setLabel('Fechar').setEmoji('🔒').setStyle(ButtonStyle.Danger))],
    allowedMentions: { users: [i.user.id] },
  });
  return i.editReply(`✅ Ticket aberto: <#${ch.id}>`);
}

async function claimTicket(i: ButtonInteraction) {
  if (!isStaff(i.member as GuildMember)) return i.reply({ content: 'Só a staff pode assumir um ticket.', ephemeral: true });
  const embed = EmbedBuilder.from(i.message.embeds[0]!).addFields({ name: 'Atendido por', value: `<@${i.user.id}>` });
  const row = ActionRowBuilder.from<ButtonBuilder>(i.message.components[0] as never);
  row.components[0]?.setDisabled(true);
  await i.update({ embeds: [embed], components: [row] });
  await (i.channel as TextChannel).send(`🙋 <@${i.user.id}> assumiu o seu atendimento.`);
}

async function askClose(i: ButtonInteraction) {
  const info = tk.decodeTopic((i.channel as TextChannel).topic);
  if (!info) return;
  if (info.discordId !== i.user.id && !isStaff(i.member as GuildMember)) return i.reply({ content: 'Sem permissão.', ephemeral: true });
  await i.reply({ ephemeral: true, content: 'Fechar este ticket? A conversa é salva e o canal é apagado.',
    components: [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setCustomId(tk.CLOSE_CONFIRM_ID).setLabel('Sim, fechar').setStyle(ButtonStyle.Danger))] });
}

async function closeTicket(i: ButtonInteraction) {
  const ch = i.channel as TextChannel;
  const info = tk.decodeTopic(ch.topic);
  if (!info) return;
  if (info.discordId !== i.user.id && !isStaff(i.member as GuildMember)) return i.reply({ content: 'Sem permissão.', ephemeral: true });
  await i.update({ content: '🔒 Fechando…', components: [] });

  const lines: tk.TranscriptLine[] = [];
  let before: string | undefined;
  for (let page = 0; page < 10; page++) {
    const batch = await ch.messages.fetch({ limit: 100, before });
    for (const m of batch.values()) {
      lines.push({ at: m.createdTimestamp, author: m.author.tag, bot: m.author.bot, attachments: [...m.attachments.values()].map((a) => a.url),
        content: m.content || m.embeds.map((e) => [e.title, e.description].filter(Boolean).join(' — ')).join(' | ') });
    }
    if (batch.size < 100) break;
    before = batch.last()?.id;
  }
  const file = new AttachmentBuilder(Buffer.from(tk.transcript(info, ch.name, lines), 'utf8'), { name: `${ch.name}.txt` });
  const t = tk.typeOf(info.type)!;
  const log = await client.channels.fetch(cfg.CHANNEL_TICKET_LOG_ID).catch(() => null) as TextChannel | null;
  await log?.send({ files: [file], embeds: [new EmbedBuilder().setColor(COLORS.info).setTitle(`${t.emoji} Ticket fechado — ${t.label}`)
    .setDescription(`Aberto por <@${info.discordId}> <t:${Math.floor(info.openedAt / 1000)}:R>\nFechado por <@${i.user.id}> · ${lines.length} mensagem(ns)`)
    .setFooter({ text: ch.id })] }).catch(() => {});
  await (await client.users.fetch(info.discordId).catch(() => null))?.send({
    content: `🔒 Seu ticket **${t.label}** na SP Capital foi fechado. A conversa está em anexo.\nComo foi o atendimento?`,
    files: [new AttachmentBuilder(Buffer.from(tk.transcript(info, ch.name, lines), 'utf8'), { name: `${ch.name}.txt` })],
    components: [new ActionRowBuilder<ButtonBuilder>().addComponents([1, 2, 3, 4, 5].map((n) =>
      new ButtonBuilder().setCustomId(tk.rateId(ch.id, n)).setLabel('⭐'.repeat(n)).setStyle(ButtonStyle.Secondary)))],
  }).catch(() => {});
  setTimeout(() => ch.delete(`Ticket fechado por ${i.user.tag}`).catch(() => {}), 5000);
}

async function rateTicket(i: ButtonInteraction) {
  const r = tk.decodeRate(i.customId);
  if (!r) return;
  await i.update({ content: `${i.message.content}\n\nObrigado! Você avaliou com ${'⭐'.repeat(r.stars)}.`, components: [] });
  const log = await client.channels.fetch(cfg.CHANNEL_TICKET_LOG_ID).catch(() => null) as TextChannel | null;
  await log?.send(`⭐ Avaliação do ticket \`${r.channelId}\` por <@${i.user.id}>: ${'⭐'.repeat(r.stars)} (${r.stars}/5)`).catch(() => {});
}

// ---------------------------------------------------------------------------

async function ensureFormMessage() {
  const channel = await client.channels.fetch(cfg.CHANNEL_FORM_ID);
  if (!channel || channel.type !== ChannelType.GuildText) throw new Error('CHANNEL_FORM_ID não é um canal de texto');
  const recent = await channel.messages.fetch({ limit: 20 });
  // Republica se a mensagem antiga é de uma versão anterior (sem a prova)
  for (const m of recent.filter((m) => m.author.id === client.user?.id).values()) {
    if (m.embeds[0]?.footer?.text === 'v1.2') return;
    await m.delete().catch(() => {});
  }
  await channel.send({
    embeds: [new EmbedBuilder().setColor(COLORS.brand).setTitle('🎫 Whitelist da SP Capital')
      .setDescription([
        'Clique em **Fazer whitelist** para começar a **prova**: 10 perguntas sobre o regulamento',
        '(3 min por pergunta · 15 min no total). Passou? Preencha o formulário curto e aguarde um admin.',
        '',
        '• Para passar: **8 acertos** e no máximo **1 erro** nas perguntas essenciais.',
        '• Reprovou: nova tentativa em 24 h · Tempo esgotado: em 1 h.',
        '• Leia o regulamento antes. As perguntas mudam a cada tentativa.',
      ].join('\n')).setFooter({ text: 'v1.2' })],
    components: [new ActionRowBuilder<ButtonBuilder>().addComponents(
      new ButtonBuilder().setCustomId(wl.START_ID).setLabel('Fazer whitelist').setStyle(ButtonStyle.Primary).setEmoji('📝'))],
  });
}

client.once(Events.ClientReady, async (c) => {
  console.log(`[bot] conectado como ${c.user.tag}`);
  const guild = await c.guilds.fetch(cfg.DISCORD_GUILD_ID);
  await guild.commands.set(wl.slashCommands(PermissionFlagsBits.ManageRoles) as any);
  await ensureFormMessage();
  await ensureTicketPanel();
  await checkStatus().catch((e) => console.error('[bot] status', e));
  setInterval(() => checkStatus().catch((e) => console.error('[bot] status', e)), 60_000);
  console.log('[bot] pronto');
});

client.on(Events.InteractionCreate, async (i) => {
  try {
    if (i.isButton()) {
      if (i.customId === wl.START_ID) return await startQuiz(i);
      if (i.customId.startsWith('wlq:')) return await answer(i);
      if (i.customId.startsWith('wlf:')) return await showForm(i);
      if (i.customId.startsWith('wl:')) return await review(i);
      if (i.customId === tk.CLAIM_ID) return await claimTicket(i);
      if (i.customId === tk.CLOSE_ID) return await askClose(i);
      if (i.customId === tk.CLOSE_CONFIRM_ID) return await closeTicket(i);
      if (i.customId.startsWith('tk:rate:')) return await rateTicket(i);
    }
    if (i.isStringSelectMenu() && i.customId === tk.OPEN_ID) return await openTicketModal(i);
    if (i.isModalSubmit()) {
      if (i.customId.startsWith('tk:modal:')) return await createTicket(i);
      if (i.customId.startsWith('wlm:')) return await submitForm(i);
      if (i.customId.startsWith('wl:rejectReason:')) return await rejectWithReason(i);
    }
    if (i.isChatInputCommand()) {
      if (i.commandName === 'status') return await status(i);
      if (i.commandName === 'liberar') return await liberar(i);
      if (i.commandName === 'negar') return await negar(i);
      if (i.commandName === 'wl') return await consultar(i);
    }
  } catch (e) {
    console.error('[bot] erro na interação', e);
    if (i.isRepliable()) {
      const msg = { content: 'Algo deu errado. Tente novamente.', ephemeral: true };
      await (i.deferred || i.replied ? i.followUp(msg) : i.reply(msg)).catch(() => {});
    }
  }
});

await client.login(cfg.DISCORD_TOKEN);
