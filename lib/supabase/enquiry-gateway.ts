import "server-only";

import postgres from "postgres";
import { readFileSync } from "node:fs";
import { join } from "node:path";

let gatewayConnection:
  | ReturnType<typeof postgres>
  | undefined;

export function getEnquiryGateway() {
  if (gatewayConnection) {
    return gatewayConnection;
  }

  const databaseUrl =
    process.env.BYNATEK_ENQUIRY_DATABASE_URL;

  if (!databaseUrl) {
    throw new Error(
      "Enquiry gateway configuration is missing."
    );
  }

  const certificate = readFileSync(
    join(
      process.cwd(),
      "certificates",
      "supabase-ca.crt"
    ),
    "utf8"
  );

  gatewayConnection = postgres(databaseUrl, {
    ssl: {
      ca: certificate,
      rejectUnauthorized: true,
      servername: new URL(databaseUrl).hostname,
    },
    prepare: false,
    max: 1,
    connect_timeout: 10,
    idle_timeout: 20,
  });

  return gatewayConnection;
}