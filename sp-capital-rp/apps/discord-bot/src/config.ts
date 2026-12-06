import { z } from 'zod';

const Snowflake = z.string().regex(/^\d{17,20}$/);
export const Config = z.object({
  DISCORD_TOKEN: z.string().min(10),
  DISCORD_GUILD_ID: Snowflake,
  CHANNEL_FORM_ID: Snowflake,
  CHANNEL_REVIEW_ID: Snowflake,
  CHANNEL_RESULT_ID: Snowflake,
  CHANNEL_TICKET_ID: Snowflake,
  CHANNEL_TICKET_LOG_ID: Snowflake,
  CATEGORY_TICKETS_ID: Snowflake,
  CHANNEL_STATUS_ID: Snowflake,
  ROLE_CITIZEN_ID: Snowflake,
  ROLE_REVIEW_ID: Snowflake,
  SPC_API_URL: z.string().url(),
  SPC_API_TOKEN: z.string().min(32),
  /** Endereço HTTP do servidor FiveM (monitor de status). */
  FIVEM_URL: z.string().url().default('http://127.0.0.1:30120'),
  /** Link https para entrar (ex.: https://cfx.re/join/xxxxxx). Opcional: sem ele o botão não aparece. */
  CONNECT_URL: z.string().url().startsWith('https://').optional().or(z.literal('').transform(() => undefined)),
});
export type Config = z.infer<typeof Config>;
