// Monta o servidor do Discord: cargos, canais, permissões e mensagens fixas. Idempotente (procura por nome).
// Uso: npm run setup   (lê DISCORD_TOKEN e DISCORD_GUILD_ID do .env; grava os IDs de canais/cargos no .env)
// Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §4
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  ChannelType, Client, EmbedBuilder, GatewayIntentBits, GuildDefaultMessageNotifications, GuildExplicitContentFilter,
  GuildVerificationLevel, PermissionFlagsBits, type CategoryChannel, type Guild, type GuildBasedChannel, type Role,
  type TextChannel, type VoiceChannel,
} from 'discord.js';
import { z } from 'zod';
import { COLORS, contentFor } from './content.js';
import { CATEGORIES, DEFAULT_CATEGORY_NAMES, ROLE_ENV, ROLES, overwritesFor, type Access } from './layout.js';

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
  await guild.roles.setPositions(positions).catch((e) => log(`aviso: não consegui ordenar os cargos (${e.message})`));
  return byName;
}

function toOverwrites(guild: Guild, roles: Map<string, Role>, access: Access, type: 'text' | 'voice') {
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
  for (const catDef of CATEGORIES) {
    const all = await guild.channels.fetch();
    let cat = all.find((c) => c?.type === ChannelType.GuildCategory && c.name === catDef.name) as CategoryChannel | undefined;
    const catOverwrites = toOverwrites(guild, roles, catDef.access, 'text');
    if (!cat) {
      cat = await guild.channels.create({ name: catDef.name, type: ChannelType.GuildCategory, permissionOverwrites: catOverwrites });
      log(`categoria criada: ${catDef.name}`);
    } else {
      await cat.permissionOverwrites.set(catOverwrites);
    }
    await cat.setPosition(position++).catch(() => {});

    let childPos = 0;
    for (const chDef of catDef.channels) {
      const type = chDef.type === 'voice' ? ChannelType.GuildVoice : ChannelType.GuildText;
      const access = chDef.access ?? catDef.access;
      const overwrites = toOverwrites(guild, roles, access, chDef.type);
      let ch = (await guild.channels.fetch()).find((c) => c?.parentId === cat!.id && c.name === chDef.name && c.type === type) as
        TextChannel | VoiceChannel | undefined;
      if (!ch) {
        ch = await guild.channels.create({ name: chDef.name, type, parent: cat.id, topic: chDef.topic,
          permissionOverwrites: overwrites }) as TextChannel | VoiceChannel;
        log(`canal criado: ${catDef.name} / ${chDef.name}`);
      } else {
        await ch.permissionOverwrites.set(overwrites);
        if (chDef.topic && ch.type === ChannelType.GuildText && ch.topic !== chDef.topic) await ch.setTopic(chDef.topic);
      }
      await ch.setPosition(childPos++).catch(() => {});
      created.set(chDef.name, ch);
      if (chDef.envKey) ids[chDef.envKey] = ch.id;
    }
  }
  return { ids, channels: created };
}

async function publishContent(guild: Guild, channels: Map<string, GuildBasedChannel>) {
  const mention = (name: string) => (channels.get(name) ? `<#${channels.get(name)!.id}>` : `#${name}`);
  for (const catDef of CATEGORIES) {
    for (const chDef of catDef.channels) {
      if (!chDef.content) continue;
      const ch = channels.get(chDef.name) as TextChannel;
      // Republica: apaga as mensagens antigas do bot e envia as atuais (os documentos podem ter mudado)
      const old = await ch.messages.fetch({ limit: 100 });
      for (const m of old.filter((m) => m.author.id === guild.client.user.id).values()) await m.delete().catch(() => {});
      const embeds = contentFor(chDef.content, mention);
      for (const e of embeds) {
        await ch.send({ embeds: [new EmbedBuilder().setColor(chDef.content === 'regras' || chDef.content === 'codigo-penal' ? COLORS.info : COLORS.brand)
          .setTitle(e.title.slice(0, 256)).setDescription(e.description)] });
      }
      log(`mensagens publicadas em #${chDef.name} (${embeds.length})`);
    }
  }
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
    await removeDefaults(guild);
    const { ids, channels } = await ensureChannels(guild, roles);
    const welcome = channels.get('boas-vindas');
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
