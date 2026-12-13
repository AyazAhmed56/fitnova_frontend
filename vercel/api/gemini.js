// Holds the Gemini keys so they never ship inside the web app or the APK.
// Set in the Vercel project: GEMINI_API_KEY_DIET, GEMINI_API_KEY_WORKOUT,
// SUPABASE_URL and SUPABASE_ANON_KEY.

const MODELS = ["gemini-2.5-flash"];

export default async function handler(req, res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization");
  res.setHeader("Access-Control-Allow-Methods", "POST, OPTIONS");
  if (req.method === "OPTIONS") return res.status(204).end();
  if (req.method !== "POST") return res.status(405).json({ error: "POST only" });

  const { SUPABASE_URL, SUPABASE_ANON_KEY } = process.env;
  const authorization = req.headers.authorization || "";

  // Only signed-in FitNova users may spend the Gemini quota.
  const user = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: SUPABASE_ANON_KEY, Authorization: authorization },
  });
  if (!user.ok) return res.status(401).json({ error: "Please sign in again." });

  const { purpose, model, request } = req.body || {};
  const key =
    purpose === "diet"
      ? process.env.GEMINI_API_KEY_DIET
      : purpose === "workout"
        ? process.env.GEMINI_API_KEY_WORKOUT
        : null;
  if (!key || !MODELS.includes(model) || !request) {
    return res.status(400).json({ error: "Bad request" });
  }

  const upstream = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify(request),
    },
  );
  res.status(upstream.status);
  res.setHeader("Content-Type", "application/json");
  return res.send(await upstream.text());
}
