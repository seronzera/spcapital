// Auditoria do servidor real: quem vê e quem escreve em cada canal, e cargos com poder demais.
// Uso: npm run audit   (só lê; não muda nada)
import { ChannelType, Client, GatewayIntentBits, PermissionFlagsBits, type GuildBasedChannel, type NonThreadGuildBasedChannel, type Role } from 'discord.js';
import { z } from 'zod';
import { CATEGORIES, STAFF_ROLES } from './layout.js';

const env = z.object({ DISCORD_TOKEN: z.string().min(10), DISCORD_GUILD_ID: z.string() }).parse(process.env);
const P = PermissionFlagsBits;
const DANGER = { Administrator: P.Administrator, ManageGuild: P.ManageGuild, ManageRoles: P.ManageRoles, ManageChannels: P.ManageChannels,
  BanMembers: P.BanMembers, KickMembers: P.KickMembers, MentionEveryone: P.MentionEveryone, ManageWebhooks: P.ManageWebhooks,
  ManageMessages: P.ManageMessages, ModerateMembers: P.ModerateMembers };

const client = new Client({ intents: [GatewayIntentBits.Guilds] });
client.once('ready', async () => {
  const problems: string[] = [];
  try {
    const guild = await client.guilds.fetch(env.DISCORD_GUILD_ID);
    await guild.roles.fetch();
    const channels = [...(await guild.channels.fetch()).values()].filter((c): c is NonThreadGuildBasedChannel => !!c);
    const role = (n: string) => guild.roles.cache.find((r) => r.name === n);
    const everyone = guild.roles.everyone;
    const citizen = role('Cidadão')!;
    const botRole = guild.members.me!.roles.highest;

    // 1. Cargos com permissão perigosa fora da staff
    for (const r of guild.roles.cache.values()) {
      if (r.managed || r.id === botRole.id || STAFF_ROLES.includes(r.name)) continue;
      const bad = Object.entries(DANGER).filter(([, bit]) => r.permissions.has(bit, false)).map(([k]) => k);
      if (bad.length) problems.push(`cargo "${r.name === '@everyone' ? '@everyone' : r.name}" tem: ${bad.join(', ')}`);
    }

    // 2. Canal a canal, contra o layout
    const defs = new Map(CATEGORIES.flatMap((c) => c.channels.map((d) => [d.name, { cat: c, def: d }] as const)));
    const can = (ch: GuildBasedChannel, r: Role, bit: bigint) => ch.permissionsFor(r)?.has(bit) ?? false;
    // Cidadão = @everyone + Cidadão: o Discord soma as permissões dos dois
    // Sobrescrita do cargo Cidadão vence a do @everyone (negação dele esconde o canal mesmo que o @everyone veja)
    const citizenCan = (ch: NonThreadGuildBasedChannel, bit: bigint) => {
      const o = ch.permissionOverwrites.cache.get(citizen.id);
      if (o?.allow.has(bit)) return true;
      if (o?.deny.has(bit)) return false;
      return can(ch, everyone, bit) || can(ch, citizen, bit);
    };
    const rows: string[] = [];
    for (const ch of channels.sort((a, b) => a.rawPosition - b.rawPosition)) {
      if (ch.type === ChannelType.GuildCategory) continue;
      const write = ch.type === ChannelType.GuildVoice ? P.Speak : P.SendMessages;
      const v = { ev: can(ch, everyone, P.ViewChannel), ew: can(ch, everyone, P.ViewChannel) && can(ch, everyone, write),
        cv: citizenCan(ch, P.ViewChannel), cw: citizenCan(ch, P.ViewChannel) && citizenCan(ch, write) };
      const parent = ch.parent?.name ?? '';
      rows.push(`${v.ev ? '👁' : '·'}${v.ew ? '✍' : '·'} ${v.cv ? '👁' : '·'}${v.cw ? '✍' : '·'}  ${parent ? parent + ' / ' : ''}${ch.name}`);
      const isTicket = ch.parentId && guild.channels.cache.get(ch.parentId)?.name.includes('TICKETS');
      if (!defs.has(ch.name) && !isTicket) problems.push(`canal fora do layout: ${parent} / ${ch.name}`);
      if (/STAFF$|TICKETS/.test(parent) && (v.ev || v.cv)) problems.push(`staff visível para não-staff: ${ch.name}`);
      if (parent.includes('INSTITUIÇÕES') && (v.ev || v.cv)) problems.push(`instituição visível para todos: ${ch.name}`);
      const hideDef = defs.get(ch.name);
      if (hideDef && (hideDef.def.access ?? hideDef.cat.access).hide?.includes('Cidadão') && v.cv) problems.push(`cidadão ainda vê canal de whitelist: ${ch.name}`);
      if (v.ew && ch.name !== '⏳ Aguardando suporte') problems.push(`visitante sem whitelist escreve em: ${ch.name}`);
      if (can(ch, everyone, P.MentionEveryone) || can(ch, citizen, P.MentionEveryone)) problems.push(`@everyone/@here liberado em: ${ch.name}`);
      if (ch.type === ChannelType.GuildText && (can(ch, everyone, P.CreatePublicThreads) || can(ch, citizen, P.CreatePublicThreads)))
        problems.push(`membros criam threads em: ${ch.name}`);
    }
    console.log('Legenda: [visitante sem WL] [cidadão]  👁 vê · ✍ escreve/fala\n');
    console.log(rows.join('\n'));
    console.log(problems.length ? `\n⚠️ ${problems.length} problema(s):\n- ${problems.join('\n- ')}` : '\n✅ Nenhum problema de permissão encontrado.');
  } catch (e) {
    console.error('[audit] ERRO:', e instanceof Error ? e.message : e);
    process.exitCode = 1;
  } finally {
    await client.destroy();
  }
});
await client.login(env.DISCORD_TOKEN);
