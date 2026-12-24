const express = require("express");
const os = require("os");
const { MongoClient } = require("mongodb");

const PORT = Number(process.env.PORT || 3000);
const MONGO_URI = process.env.MONGO_URI || "mongodb://mongodb:27017";
const DB_NAME = process.env.DB_NAME || "fruitsdb";

const app = express();
const client = new MongoClient(MONGO_URI, { serverSelectionTimeoutMS: 5000 });

let fruitsCollection;
let httpRequestsTotal = 0;

app.use((_req, _res, next) => {
  httpRequestsTotal += 1;
  next();
});

app.get("/health", async (_req, res) => {
  try {
    await client.db(DB_NAME).command({ ping: 1 });
    res.status(200).json({ status: "ok", replica: os.hostname() });
  } catch (err) {
    res.status(503).json({ status: "error", message: err.message });
  }
});

app.get("/metrics", async (_req, res) => {
  try {
    const doc = await fruitsCollection.findOne({ name: "apples" });
    const appleCount = doc ? doc.qty : 0;
    const lines = [
      "# HELP apples_inventory_count Current number of apples in MongoDB",
      "# TYPE apples_inventory_count gauge",
      `apples_inventory_count ${appleCount}`,
      "# HELP http_requests_total Total HTTP requests handled by this replica",
      "# TYPE http_requests_total counter",
      `http_requests_total{replica="${os.hostname()}"} ${httpRequestsTotal}`,
      "# HELP process_uptime_seconds NodeJS process uptime in seconds",
      "# TYPE process_uptime_seconds gauge",
      `process_uptime_seconds ${Math.floor(process.uptime())}`,
      ""
    ];
    res.set("Content-Type", "text/plain; version=0.0.4; charset=utf-8");
    res.status(200).send(lines.join("\n"));
  } catch (err) {
    res.status(503).send(`# error querying mongodb: ${err.message}\n`);
  }
});

app.get("/", async (_req, res) => {
  try {
    const doc = await fruitsCollection.findOne({ name: "apples" });
    const appleCount = doc ? doc.qty : 0;

    res.status(200).send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Hello World - Apples Inventory</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; background: #0f172a; color: #f8fafc; display: grid; place-items: center; min-height: 100vh; margin: 0; }
    .card { background: #1e293b; border: 1px solid #334155; border-radius: 16px; padding: 2.5rem 3rem; text-align: center; box-shadow: 0 20px 50px rgba(0,0,0,0.4); max-width: 440px; }
    h1 { margin: 0 0 0.5rem; font-size: 2rem; }
    .count { font-size: 3.5rem; font-weight: 800; color: #4ade80; margin: 1rem 0; }
    .meta { font-size: 0.85rem; color: #94a3b8; margin-top: 1.5rem; }
    code { background: #0f172a; padding: 0.2rem 0.45rem; border-radius: 6px; color: #38bdf8; }
  </style>
</head>
<body>
  <main class="card">
    <h1>Hello World! 🍎</h1>
    <p>Number of apples in MongoDB:</p>
    <div class="count" data-testid="apple-count">${appleCount}</div>
    <p class="meta">Served by container: <code>${os.hostname()}</code></p>
  </main>
</body>
</html>`);
  } catch (err) {
    console.error("Failed to query apples:", err);
    res.status(500).send("<h1>Database error</h1>");
  }
});

async function start() {
  await client.connect();
  fruitsCollection = client.db(DB_NAME).collection("fruits");
  console.log(`Connected to MongoDB (${DB_NAME})`);

  const server = app.listen(PORT, "0.0.0.0", () => {
    console.log(`Apples app listening on port ${PORT} (replica ${os.hostname()})`);
  });

  const shutdown = async () => {
    server.close();
    await client.close();
    process.exit(0);
  };
  process.on("SIGTERM", shutdown);
  process.on("SIGINT", shutdown);
}

start().catch((err) => {
  console.error("Startup failed:", err);
  process.exit(1);
});
