// Monta o servidor do Discord: cargos, canais, permissões e mensagens fixas. Idempotente (procura por nome).
// Uso: npm run setup   (lê DISCORD_TOKEN e DISCORD_GUILD_ID do .env; grava os IDs de canais/cargos no .env)
// Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §4
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ChannelType, Client, EmbedBuilder, GatewayIntentBits, GuildDefaultMessageNotifications, GuildExplicitContentFilter,
  GuildFeature, GuildVerificationLevel, PermissionFlagsBits, type ForumChannel, type CategoryChannel, type Guild, type GuildBasedChannel, type Role,
  type TextChannel, type VoiceChannel,
} from 'discord.js';
import { z } from 'zod';
import { COLORS, contentFor } from './content.js';
import { CATEGORIES, DEFAULT_CATEGORY_NAMES, ROLE_ENV, ROLES, findChannelDef, overwritesFor, type Access } from './layout.js';

const ENV_FILE = join(import.meta.dirname, '..', '.env');
const env = z.object({ DISCORD_TOKEN: z.string().min(10), DISCORD_GUILD_ID: z.string().regex(/^\d{17,20}$/) })
  .parse(process.env);

const log = (msg: string) => console.log(`[setup] ${msg}`);

async function ensureRoles(guild: Guild) {
  const byName = new Map<string, Role>();
  await guild.roles.fetch();
  for (const def of ROLES) {
    let role = guild.roles.cache.find((r) => r.name === def.name);
    if (!role) {
      role = await guild.roles.create({ name: def.name, color: def.color, hoist: def.hoist ?? false,
        mentionable: def.mentionable ?? false, permissions: [], reason: 'SP Capital setup' });
      log(`cargo criado: ${def.name}`);
    } else if (role.color !== def.color || role.hoist !== (def.hoist ?? false)) {
      await role.edit({ color: def.color, hoist: def.hoist ?? false });
    }
    byName.set(def.name, role);
  }
  // Ordena logo abaixo do cargo do bot (de cima para baixo como em ROLES)
  const top = guild.members.me!.roles.highest.position;
  const positions = ROLES.map((def, i) => ({ role: byName.get(def.name)!.id, position: Math.max(1, top - 1 - i) }));
  await guild.roles.setPositions(positions).catch(async () => {
    // Plano B: move um por um, de baixo para cima (a API em lote às vezes recusa)
    for (const p of [...positions].reverse()) {
      const r = guild.roles.cache.get(p.role)!;
      if (r.position !== p.position) await r.setPosition(p.position).catch((e) => log(`aviso: não movi o cargo ${r.name} (${e.message})`));
    }
  });
  return byName;
}

function toOverwrites(guild: Guild, roles: Map<string, Role>, access: Access, type: 'text' | 'voice' | 'forum') {
  return overwritesFor(access, type).map((o) => ({
    id: o.role === 'everyone' ? guild.roles.everyone.id : roles.get(o.role)!.id,
    allow: o.allow.map((p) => PermissionFlagsBits[p as keyof typeof PermissionFlagsBits]),
    deny: o.deny.map((p) => PermissionFlagsBits[p as keyof typeof PermissionFlagsBits]),
  }));
}

async function removeDefaults(guild: Guild) {
  const channels = await guild.channels.fetch();
  for (const cat of channels.filter((c) => c?.type === ChannelType.GuildCategory).values()) {
    if (!cat || !DEFAULT_CATEGORY_NAMES.includes(cat.name.toLowerCase())) continue;
    const children = channels.filter((c) => c?.parentId === cat.id);
    // Só apaga o padrão do Discord (até 2 canais, sem mensagens de gente)
    if (children.size > 2) continue;
    for (const ch of children.values()) {
      if (ch?.isTextBased()) {
        const msgs = await (ch as TextChannel).messages.fetch({ limit: 5 }).catch(() => null);
        if (msgs && msgs.some((m) => !m.author.bot && !m.system)) { log(`mantido (tem mensagens): #${ch.name}`); continue; }
      }
      await ch?.delete('SP Capital setup: canal padrão');
      log(`canal padrão removido: ${ch?.name}`);
    }
    const left = (await guild.channels.fetch()).filter((c) => c?.parentId === cat.id).size;
    if (left === 0) await cat.delete('SP Capital setup: categoria padrão').catch(() => {});
  }
}

async function ensureChannels(guild: Guild, roles: Map<string, Role>) {
  const ids: Record<string, string> = {};
  const created = new Map<string, GuildBasedChannel>();
  let position = 0;
  const used = new Set<string>();
  for (const catDef of CATEGORIES) {
    if (catDef.name === '') { await placeChannels(null); continue; }
    const all = await guild.channels.fetch();
    const catNames = [catDef.name, ...(catDef.aliases ?? [])];
    let cat = all.find((c) => c?.type === ChannelType.GuildCategory && catNames.includes(c.name) && !used.has(c.id)) as CategoryChannel | undefined;
    const catOverwrites = toOverwrites(guild, roles, catDef.access, 'text');
    if (!cat) {
      cat = await guild.channels.create({ name: catDef.name, type: ChannelType.GuildCategory, permissionOverwrites: catOverwrites });
      log(`categoria criada: ${catDef.name}`);
    } else {
      if (cat.name !== catDef.name) { log(`categoria renomeada: ${cat.name} → ${catDef.name}`); await cat.setName(catDef.name); }
      await cat.permissionOverwrites.set(catOverwrites);
    }
    used.add(cat.id);
    if (catDef.envKey) ids[catDef.envKey] = cat.id;
    await cat.setPosition(position++).catch(() => {});
    await placeChannels(cat);

    async function placeChannels(cat: CategoryChannel | null) {
    let childPos = 0;
    for (const chDef of catDef.channels) {
      const type = chDef.type === 'voice' ? ChannelType.GuildVoice : chDef.type === 'forum' ? ChannelType.GuildForum : ChannelType.GuildText;
      const access = chDef.access ?? catDef.access;
      const overwrites = toOverwrites(guild, roles, access, chDef.type);
      const names = [chDef.name, ...(chDef.aliases ?? [])];
      // Procura no servidor todo (o canal pode ter mudado de categoria); prefere o nome atual
      const candidates = [...(await guild.channels.fetch()).values()].filter((c) => c && (c.type === type || (type === ChannelType.GuildForum && c.type === ChannelType.GuildText)) && names.includes(c.name) && !used.has(c.id)
        && !DEFAULT_CATEGORY_NAMES.includes((c.parent?.name ?? '').toLowerCase()));
      let ch = (candidates.find((c) => c!.name === chDef.name) ?? candidates[0]) as TextChannel | VoiceChannel | ForumChannel | undefined;
      // Texto que deveria ser fórum: o Discord não converte; recria se não houver conversa de gente
      if (ch && ch.type !== type) {
        const msgs = await (ch as TextChannel).messages.fetch({ limit: 20 }).catch(() => null);
        if (msgs && msgs.some((m) => !m.author.bot && !m.system)) { log(`mantido como texto (tem mensagens): #${ch.name}`); }
        else { await ch.delete('SP Capital setup: vira fórum'); log(`recriando como fórum: ${ch.name}`); ch = undefined; }
      }
      if (!ch) {
        ch = await guild.channels.create({ name: chDef.name, type: type as ChannelType.GuildText, parent: cat?.id ?? null, topic: chDef.topic,
          permissionOverwrites: overwrites }) as TextChannel | VoiceChannel | ForumChannel;
        log(`canal criado: ${catDef.name || '(topo)'} / ${chDef.name}`);
      } else {
        if (ch.name !== chDef.name || ch.parentId !== (cat?.id ?? null)) {
          log(`canal ajustado: ${ch.name} → ${catDef.name || '(topo)'} / ${chDef.name}`);
          await ch.edit({ name: chDef.name, parent: cat?.id ?? null, lockPermissions: false });
        }
        await ch.permissionOverwrites.set(overwrites);
        if (chDef.topic && ch.type !== ChannelType.GuildVoice && ch.topic !== chDef.topic) await ch.setTopic(chDef.topic);
      }
      used.add(ch.id);
      await ch.setPosition(childPos++).catch(() => {});
      created.set(chDef.name, ch);
      if (chDef.envKey) ids[chDef.envKey] = ch.id;
    }
    }
  }
  return { ids, channels: created };
}

async function publishContent(guild: Guild, channels: Map<string, GuildBasedChannel>) {
  const mention = (key: string) => {
    const def = findChannelDef(key);
    const c = def && channels.get(def.name);
    return c ? `<#${c.id}>` : `#${def?.name ?? key}`;
  };
  for (const catDef of CATEGORIES) {
    for (const chDef of catDef.channels) {
      if (!chDef.content && !chDef.intro) continue;
      const raw = chDef.content ? contentFor(chDef.content, mention) : [{ title: chDef.name, description: chDef.intro! }];
      const embedsOf = () => raw.map((e) => new EmbedBuilder()
        .setColor(chDef.content === 'regras' || chDef.content === 'codigo-penal' ? COLORS.info : COLORS.brand)
        .setTitle(e.title.slice(0, 256)).setDescription(e.description));
      const any = channels.get(chDef.name)!;
      if (any.type === ChannelType.GuildForum) {
        const forum = any as ForumChannel;
        const active = await forum.threads.fetchActive();
        const archived = await forum.threads.fetchArchived().catch(() => null);
        for (const th of [...active.threads.values(), ...(archived?.threads.values() ?? [])]) {
          if (th.parentId === forum.id && th.ownerId === guild.client.user.id) await th.delete().catch(() => {});
        }
        const embeds = embedsOf();
        // O Discord lista a postagem mais nova primeiro: cria de trás para frente para a 1ª ficar no topo
        for (const e of [...embeds].reverse()) {
          const th = await forum.threads.create({ name: e.data.title!.slice(0, 100), message: { embeds: [e] } });
          await th.setLocked(true).catch(() => {});
        }
        if (chDef.content === 'sugestoes') await forum.setDefaultReactionEmoji({ id: null, name: '👍' }).catch(() => {});
        log(`postagens criadas no fórum ${chDef.name} (${embeds.length})`);
        continue;
      }
      if (any.type !== ChannelType.GuildText) continue;
      const ch = any as TextChannel;
      // Republica: apaga as mensagens antigas do bot e envia as atuais (os documentos podem ter mudado)
      const old = await ch.messages.fetch({ limit: 100 });
      for (const m of old.filter((m) => m.author.id === guild.client.user.id).values()) await m.delete().catch(() => {});
      const embeds = embedsOf();
      for (const e of embeds) await ch.send({ embeds: [e] });
      log(`mensagens publicadas em #${chDef.name} (${embeds.length})`);
    }
  }
}

/** Permissões base do @everyone: só o básico. Quem vê/escreve onde é decidido canal a canal. */
const EVERYONE_BASE = ['ViewChannel', 'ReadMessageHistory', 'SendMessages', 'SendMessagesInThreads', 'AddReactions', 'EmbedLinks',
  'AttachFiles', 'UseExternalEmojis', 'UseApplicationCommands', 'Connect', 'Speak', 'UseVAD', 'Stream', 'ChangeNickname', 'CreateInstantInvite'] as const;
async function lockEveryone(guild: Guild) {
  await guild.roles.everyone.setPermissions(EVERYONE_BASE.map((p) => PermissionFlagsBits[p]), 'SP Capital setup: permissões base');
  log('permissões base do @everyone ajustadas (sem @everyone/@here, sem criar threads, sem gerenciar nada)');
}

/** Fóruns só existem em servidor Comunidade. Exige canal de regras e de avisos do Discord (staff). */
async function ensureCommunity(guild: Guild) {
  if (guild.features.includes(GuildFeature.Community)) return;
  const all = await guild.channels.fetch();
  const find = (key: string) => { const d = findChannelDef(key)!; return all.find((c) => c?.type === ChannelType.GuildText && [d.name, ...(d.aliases ?? [])].includes(c.name)); };
  const rules = find('regras'); const updates = find('logs-admin');
  if (!rules || !updates) { log('aviso: rode o setup de novo para ativar Comunidade (faltam canais)'); return; }
  await guild.edit({ features: [...guild.features, GuildFeature.Community], rulesChannel: rules.id, publicUpdatesChannel: updates.id,
    preferredLocale: 'pt-BR' as never });
  log('modo Comunidade ativado (necessário para fóruns)');
}

function writeEnv(values: Record<string, string>) {
  let text = readFileSync(ENV_FILE, 'utf8');
  for (const [k, v] of Object.entries(values)) {
    const re = new RegExp(`^${k}=.*$`, 'm');
    text = re.test(text) ? text.replace(re, `${k}=${v}`) : `${text.replace(/\s*$/, '\n')}${k}=${v}\n`;
  }
  writeFileSync(ENV_FILE, text);
}

const client = new Client({ intents: [GatewayIntentBits.Guilds] });
client.once('ready', async () => {
  try {
    const guild = await client.guilds.fetch(env.DISCORD_GUILD_ID);
    log(`servidor: ${guild.name}`);
    if (!guild.members.me?.permissions.has(PermissionFlagsBits.Administrator)) {
      throw new Error('o bot precisa da permissão Administrator (convide de novo com ela marcada)');
    }
    await guild.edit({
      verificationLevel: GuildVerificationLevel.Medium,
      explicitContentFilter: GuildExplicitContentFilter.AllMembers,
      defaultMessageNotifications: GuildDefaultMessageNotifications.OnlyMentions,
    }).catch((e) => log(`aviso: configurações gerais não aplicadas (${e.message})`));

    const roles = await ensureRoles(guild);
    await ensureCommunity(guild);
    await lockEveryone(guild);
    await removeDefaults(guild);
    const { ids, channels } = await ensureChannels(guild, roles);
    const welcome = channels.get(findChannelDef('boas-vindas')!.name);
    if (welcome) await guild.edit({ systemChannel: welcome.id }).catch(() => {});
    await publishContent(guild, channels);

    for (const [name, key] of Object.entries(ROLE_ENV)) ids[key] = roles.get(name)!.id;
    writeEnv(ids);
    log(`IDs gravados no .env: ${Object.keys(ids).join(', ')}`);
    log('pronto ✅');
  } catch (e) {
    console.error('[setup] ERRO:', e instanceof Error ? e.message : e);
    process.exitCode = 1;
  } finally {
    await client.destroy();
  }
});
await client.login(env.DISCORD_TOKEN);
