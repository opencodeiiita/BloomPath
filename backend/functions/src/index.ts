import { onRequest } from "firebase-functions/v2/https";
import { readConfig } from "./config";

export { generateRoadmap } from "./generateRoadmap";
export { onUserCreated } from "./triggers/onUserCreated";

export const healthCheck = onRequest((_request, response) => {
  const { provider } = readConfig(process.env);
  response.json({
    status: "ok",
    provider,
    timestamp: new Date().toISOString(),
  });
});
